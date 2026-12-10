#!/usr/bin/env python3
"""Generate separate instance-to-quest lookups for Forever and Retail."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import NamedTuple, cast

if not __package__:
	sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from tools.generate_quest_equivalences import atomic_write
from tools.generate_quest_levels import read_report
from tools.quest_sources import Catalog, SourceError, mapping
from tools.retail_dungeon_quests import INPUT_FILES, load_retail_sources

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = ROOT / "tools/data/dungeon_quests"
LUA_OUTPUT = ROOT / "src/QuestDungeons.lua"


class Dungeon(NamedTuple):
	instance_id: int
	name: str
	quests: set[int]


def review_ids(value: object, label: str) -> set[int]:
	if not isinstance(value, list):
		raise SourceError(f"{label} must be a list of IDs")
	ids: set[int] = set()
	for id in cast(list[object], value):
		if type(id) is not int or id <= 0 or id in ids:
			raise SourceError(f"{label}: invalid or duplicate ID {id!r}")
		ids.add(id)
	return ids


def build_lookup(catalog: Catalog, review: dict[str, object]) -> list[Dungeon]:
	if catalog.game != "forever" or catalog.source != "questiedb":
		raise SourceError("Expected a Forever QuestieDB inventory report")
	if review.get("schema") != 1 or review.get("source_sha256") != catalog.sha256:
		raise SourceError("Dungeon review does not match the pinned inventory hash")
	build = review.get("client_build")
	if not isinstance(build, str) or not re.fullmatch(r"1\.60\.\d+\.\d+", build):
		raise SourceError("Dungeon review must identify a Forever client build")
	rows = review.get("dungeons")
	if not isinstance(rows, list) or not rows:
		raise SourceError("Dungeon review must list at least one dungeon")

	area_quests: dict[int, set[int]] = {}
	for quest_id, quest in catalog.quests.items():
		fields = quest["fields"]
		area = fields.get("zoneOrSort")
		present = mapping(fields["presentFields"])
		if type(area) is int and area > 0 and present.get("zoneOrSort") is True:
			area_quests.setdefault(area, set()).add(quest_id)

	dungeons: list[Dungeon] = []
	instance_ids: set[int] = set()
	area_ids: set[int] = set()
	for value in cast(list[object], rows):
		row = mapping(value)
		instance_id, name = row.get("instance_id"), row.get("name")
		if (
			type(instance_id) is not int
			or instance_id <= 0
			or instance_id in instance_ids
		):
			raise SourceError(f"Invalid or duplicate instance ID {instance_id!r}")
		if not isinstance(name, str) or not name.strip() or name.splitlines() != [name]:
			raise SourceError(f"Invalid name for instance {instance_id}")
		if unexpected := row.keys() - {
			"instance_id",
			"name",
			"area_ids",
			"include",
			"exclude",
		}:
			raise SourceError(
				f"{name} has unexpected review fields: {sorted(unexpected)}"
			)
		areas = review_ids(row.get("area_ids"), f"{name} area_ids")
		if not areas or areas & area_ids:
			raise SourceError(
				f"{name} has no area IDs or shares an area with another dungeon"
			)
		instance_ids.add(instance_id)
		area_ids.update(areas)
		baseline = {
			quest_id for area in areas for quest_id in area_quests.get(area, ())
		}
		include = review_ids(row.get("include", []), f"{name} include")
		exclude = review_ids(row.get("exclude", []), f"{name} exclude")
		if unknown := include - catalog.quests.keys():
			raise SourceError(f"{name} includes unknown quest IDs: {sorted(unknown)}")
		if redundant := (include & baseline) | (exclude - baseline):
			raise SourceError(f"{name} has redundant overrides: {sorted(redundant)}")
		quests = (baseline - exclude) | include
		if not quests:
			raise SourceError(f"{name} has no quest matches")
		dungeons.append(Dungeon(instance_id, name, quests))
	return sorted(dungeons, key=lambda dungeon: dungeon.instance_id)


def build_retail_lookup(directory: Path, review: dict[str, object]) -> list[Dungeon]:
	party_maps, valid_quests, matches = load_retail_sources(directory, review)
	overrides = review.get("overrides", [])
	if not isinstance(overrides, list):
		raise SourceError("Retail overrides must be a list")
	seen: set[int] = set()
	for value in cast(list[object], overrides):
		row = mapping(value)
		instance_id = row.get("instance_id")
		if (
			type(instance_id) is not int
			or instance_id not in party_maps
			or instance_id in seen
		):
			raise SourceError(
				f"Invalid or duplicate Retail dungeon ID: {instance_id!r}"
			)
		seen.add(instance_id)
		if row.keys() - {"instance_id", "include", "exclude"}:
			raise SourceError(
				f"Unexpected Retail override fields for instance {instance_id}"
			)
		baseline = matches.get(instance_id, set())
		include = review_ids(row.get("include", []), f"Retail {instance_id} include")
		exclude = review_ids(row.get("exclude", []), f"Retail {instance_id} exclude")
		if (include - valid_quests) or (include & baseline) or (exclude - baseline):
			raise SourceError(
				f"Unknown or redundant Retail quest overrides for instance {instance_id}"
			)
		matches[instance_id] = (baseline - exclude) | include
	return [
		Dungeon(id, party_maps[id], quests)
		for id, quests in sorted(matches.items())
		if quests
	]


def render_lua(forever: list[Dungeon], retail: list[Dungeon]) -> str:
	lines = [
		"-- Generated by tools/generate_dungeon_quests.py; see tools/data/dungeon_quests/README.md.",
		"local _, QWF = ...",
		"QWF = QWF or QuestWithFriends",
		"if QWF.disabled then",
		"\treturn",
		"end",
	]
	for clause, game, dungeons in (
		("if", "forever", forever),
		("elseif", "retail", retail),
	):
		lines.extend(
			[
				f'{clause} QWF.QuestEquivalencesGame == "{game}" then',
				"\tQWF.DungeonQuests = {",
			]
		)
		for dungeon in dungeons:
			lines.append(f"\t\t[{dungeon.instance_id}] = {{ -- {dungeon.name}")
			lines.extend(
				f"\t\t\t[{quest_id}] = true," for quest_id in sorted(dungeon.quests)
			)
			lines.append("\t\t},")
		lines.append("\t}")
	return "\n".join([*lines, "end", ""])


def main(argv: list[str] | None = None) -> int:
	parser = argparse.ArgumentParser(description=__doc__)
	_ = parser.add_argument("--report", required=True, type=Path)
	_ = parser.add_argument(
		"--review", type=Path, default=DATA_DIR / "forever_review.json"
	)
	_ = parser.add_argument("--retail-input-dir", required=True, type=Path)
	_ = parser.add_argument(
		"--retail-review", type=Path, default=DATA_DIR / "retail_review.json"
	)
	_ = parser.add_argument("--output", type=Path, default=LUA_OUTPUT)
	_ = parser.add_argument(
		"--check", action="store_true", help="Verify without writing"
	)
	args: dict[str, object] = vars(parser.parse_args(argv))
	report = cast(Path, args["report"]).resolve()
	review_path = cast(Path, args["review"]).resolve()
	retail_input = cast(Path, args["retail_input_dir"]).resolve()
	retail_review_path = cast(Path, args["retail_review"]).resolve()
	output = cast(Path, args["output"]).resolve()
	if output in (
		report,
		review_path,
		retail_review_path,
		*((retail_input / name).resolve() for name in INPUT_FILES),
	):
		parser.error("Output path cannot replace an input file")
	try:
		catalog = read_report(report, "forever")
		review = mapping(
			cast(object, json.loads(review_path.read_text(encoding="utf-8")))
		)
		forever = build_lookup(catalog, review)
		retail_review = mapping(
			cast(object, json.loads(retail_review_path.read_text(encoding="utf-8")))
		)
		retail = build_retail_lookup(retail_input, retail_review)
		lua = render_lua(forever, retail)
		if args["check"]:
			if output.read_text(encoding="utf-8") != lua:
				raise SourceError(f"Generated data differs from {output}")
		else:
			atomic_write(output, lua)
	except (OSError, ValueError, TypeError, KeyError) as error:
		print(f"Dungeon quest generation failed: {error}", file=sys.stderr)
		return 1
	for game, dungeons in (("Forever", forever), ("Retail", retail)):
		print(
			f"{game}: {len(dungeons)} dungeons; {sum(len(d.quests) for d in dungeons)} quest associations"
		)
	return 0


if __name__ == "__main__":
	raise SystemExit(main())
