#!/usr/bin/env python3
"""Export minimum-level tables from pinned QWF quest inventory reports."""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from collections import Counter
from pathlib import Path
from typing import cast

if not __package__:
	sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.generate_quest_equivalences import atomic_write, json_text
from tools.quest_sources import (
	LEX,
	Catalog,
	QuestRecord,
	SourceError,
	integer,
	mapping,
	validate_revision,
)

SOURCES = {"retail": ("att", 90), "forever": ("questiedb", 60)}
ATT_ROOT = re.compile(r"\w+\s*\(\s*\d+\s*,\s*\{")
ATT_TOKENS = re.compile(r"""\[\s*(?:"lvl"|'lvl')\s*\]\s*=|\blvl\s*=|[{}()\[\],;]""")
ATT_LEVEL = re.compile(
	r"\s*(?:([0-9]+)|\{\s*([0-9]+)\s*(?:[,;]\s*([0-9]+)\s*)?[,;]?\s*\})(?=\s*[,;}])"
)
ATT_SQUISH = re.compile(
	r"\s*lvlsquish\s*\(\s*[0-9]+\s*,\s*[0-9]+\s*,\s*([0-9]+)\s*\)(?=\s*[,;}])"
)


def read_report(path: Path, game: str) -> Catalog:
	report = mapping(cast(object, json.loads(path.read_text(encoding="utf-8"))))
	source, _ = SOURCES[game]
	if (
		report.get("schema") != 3
		or report.get("game") != game
		or report.get("source") != source
	):
		raise SourceError(f"Expected a schema 3 {game}/{source} inventory report")
	revision = str(report["revision"])
	validate_revision(revision)
	quests: dict[int, QuestRecord] = {}
	for key, value in mapping(report["quests"]).items():
		if not re.fullmatch(r"[1-9][0-9]*", key):
			raise SourceError(f"Invalid quest ID: {key!r}")
		quests[int(key)] = cast(QuestRecord, cast(object, mapping(value)))
	catalog = Catalog(
		source, game, revision, cast(dict[str, str], mapping(report["files"])), quests
	)
	if (
		integer(report["quest_count"]) != len(quests)
		or report.get("source_sha256") != catalog.sha256
	):
		raise SourceError(
			f"{game} inventory report does not match its quest count or snapshot hash"
		)
	return catalog


def att_root_levels(block: str) -> list[object]:
	# Keep field names but mask comments and string contents before checking nesting.
	code = LEX.sub(
		lambda match: (
			match[0] if match[0] in ('"lvl"', "'lvl'") else " " * len(match[0])
		),
		block,
	)
	root = ATT_ROOT.match(code)
	if not root:
		return []
	levels: list[object] = []
	depth, field_start = 0, root.end()
	for token in ATT_TOKENS.finditer(code, root.end()):
		if token[0] in ("{", "(", "["):
			depth += 1
		elif token[0] in ("}", ")", "]"):
			if depth == 0:
				break
			depth -= 1
		elif depth == 0 and token[0] in (",", ";"):
			field_start = token.end()
		elif depth == 0 and not code[field_start : token.start()].strip():
			level = ATT_LEVEL.match(code, token.end())
			if level and level[1]:
				levels.append(int(level[1]))
			elif level:
				levels.append(
					[int(value) for value in level.groups()[1:] if value is not None]
				)
			elif squish := ATT_SQUISH.match(code, token.end()):
				# ATT uses the third argument on post-Shadowlands clients.
				levels.append(int(squish[1]))
			else:
				levels.append(None)
	return levels


def source_levels(game: str, quest: QuestRecord) -> list[object]:
	if game == "forever":
		fields = quest["fields"]
		present = mapping(fields["presentFields"])
		return (
			[fields.get("requiredLevel")]
			if present.get("requiredLevel") is True
			else []
		)
	levels: list[object] = []
	for record in quest["records"]:
		if "reward_record" in record:
			reward = mapping(record["reward_record"])
			if "lvl" in reward:
				levels.append(reward["lvl"])
		elif record.get("constructor") != "qNYI" and isinstance(
			block := record.get("block"), str
		):
			levels.extend(att_root_levels(block))
	return levels


def minimum(game: str, value: object) -> int | None:
	if game == "retail" and isinstance(value, list):
		bounds = cast(list[object], value)
		if len(bounds) not in (1, 2) or any(type(bound) is not int for bound in bounds):
			return None
		if len(bounds) == 2 and cast(int, bounds[1]) < cast(int, bounds[0]):
			return None
		value = bounds[0]
	if type(value) is int and 1 <= value <= SOURCES[game][1]:
		return value
	return None


def build_table(catalog: Catalog) -> tuple[str, dict[str, object]]:
	counts: Counter[str] = Counter(
		{"included": 0, "missing": 0, "unusable": 0, "conflicting": 0}
	)
	rows = ["quest_id,minimum_level\n"]
	for id, quest in sorted(catalog.quests.items()):
		values = source_levels(catalog.game, quest)
		minimums = {minimum(catalog.game, value) for value in values}
		if not values:
			counts["missing"] += 1
		elif None in minimums:
			counts["unusable"] += 1
		elif len(minimums) != 1:
			counts["conflicting"] += 1
		else:
			counts["included"] += 1
			rows.append(f"{id},{minimums.pop()}\n")
	if not counts["included"]:
		raise SourceError(f"{catalog.game} inventory has no usable minimum levels")
	csv = "".join(rows)
	return csv, {
		"source": catalog.source,
		"revision": catalog.revision,
		"source_sha256": catalog.sha256,
		"source_quests": len(catalog.quests),
		"maximum_player_level": SOURCES[catalog.game][1],
		"counts": dict(counts),
		"csv_sha256": hashlib.sha256(csv.encode()).hexdigest(),
	}


def render_lua(csv_by_game: dict[str, str]) -> str:
	lines = [
		"-- Generated by tools/generate_quest_levels.py; see tools/data/quest_levels/NOTICE.md.",
		"local _, QWF = ...",
		"QWF = QWF or QuestWithFriends",
		"if QWF.disabled then",
		"\treturn",
		"end",
		'local packed = QWF.QuestEquivalencesGame == "forever"',
		"\t\tand [[",
	]
	for game in ("forever", "retail"):
		rows = csv_by_game[game].splitlines()[1:]
		lines.extend(" ".join(rows[i : i + 8]) for i in range(0, len(rows), 8))
		lines.append("]]")
		if game == "forever":
			lines.append("\tor [[")
	lines.extend(
		[
			"local minimums",
			"function QWF.questMinimumLevel(questID)",
			"\tif not minimums then",
			"\t\tminimums = {}",
			'\t\tfor id, level in packed:gmatch("(%d+),(%d+)") do',
			"\t\t\tminimums[tonumber(id)] = tonumber(level)",
			"\t\tend",
			'\t\tpacked = ""',
			"\tend",
			"\treturn minimums[questID]",
			"end",
			"",
		]
	)
	return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
	parser = argparse.ArgumentParser(description=__doc__)
	for game in SOURCES:
		_ = parser.add_argument(
			f"--{game}-report",
			type=Path,
			default=Path(f".cache/quest-sources/{game}/report.json"),
		)
	_ = parser.add_argument(
		"--output-dir", type=Path, default=Path(".cache/quest-levels/tables")
	)
	_ = parser.add_argument(
		"--lua-output",
		type=Path,
		help="Generate the bundled lookup from the same tables",
	)
	args = parser.parse_args(argv)
	lua_output = cast(Path | None, args.lua_output)
	output_dir = cast(Path, args.output_dir).resolve()
	reports = {
		game: cast(Path, getattr(args, f"{game}_report")).resolve() for game in SOURCES
	}
	outputs = {game: output_dir / f"{game}.csv" for game in SOURCES}
	manifest = output_dir / "manifest.json"
	paths = [
		path.resolve() for path in [*outputs.values(), manifest, lua_output] if path
	]
	if len(set(paths)) != len(paths) or set(paths) & set(reports.values()):
		parser.error("Output paths must be distinct and cannot replace input reports")
	try:
		tables = {
			game: build_table(read_report(path, game)) for game, path in reports.items()
		}
		lua_text = (
			render_lua({game: csv for game, (csv, _) in tables.items()})
			if lua_output
			else None
		)
		for game, (csv, _) in tables.items():
			atomic_write(outputs[game], csv)
		if lua_output is not None and lua_text is not None:
			atomic_write(lua_output, lua_text)
		atomic_write(
			manifest,
			json_text(
				{
					"schema": 1,
					"games": {game: stats for game, (_, stats) in tables.items()},
				}
			),
		)
	except (OSError, ValueError, KeyError, TypeError) as error:
		print(f"Quest level generation failed: {error}", file=sys.stderr)
		return 1
	for game, (_, stats) in tables.items():
		print(
			f"{outputs[game]}: {mapping(stats['counts'])['included']} of {stats['source_quests']} source quests"
		)
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
