"""Find Retail dungeon quests in the published, generated ATT instance catalog."""

from __future__ import annotations

import csv
import hashlib
import io
import re
from collections import defaultdict
from collections.abc import Iterator
from pathlib import Path

from tools.quest_sources import (
	SourceError,
	constructor_end,
	mapping,
	mask_lua,
	validate_revision,
)

INPUT_FILES = ("Instances.lua", "Map.csv", "JournalInstance.csv", "QuestV2.csv")
OPEN = "({["
CLOSE = ")}]"
CALL = re.compile(r"\b(?P<kind>inst|h|q)(?=\((-?\d+)(?:,|\)))|[(){}\[\]]")
FIELD = re.compile(r"\b([a-zA-Z]\w*)\s*=\s*(\d+)(?=\s*[,}])|[(){}\[\]]")


def calls(code: str, kind: str, *depths: int) -> Iterator[tuple[int, str]]:
	level = 0
	for token in CALL.finditer(code):
		if token[0] in OPEN:
			level += 1
		elif token[0] in CLOSE:
			level -= 1
		elif token["kind"] == kind and (not depths or level in depths):
			yield (
				int(token[2]),
				code[token.start() : constructor_end(code, token.end() + 1)],
			)


def available(code: str, patch: int) -> bool:
	level = 0
	fields: dict[str, int] = {}
	for token in FIELD.finditer(code):
		if token[0] in OPEN:
			level += 1
		elif token[0] in CLOSE:
			level -= 1
		elif level == 2:
			fields[token[1]] = int(token[2])
	return (
		not fields.get("u")
		and not fields.get("isBreadcrumb")
		and fields.get("awp", 0) <= patch < fields.get("rwp", float("inf"))
	)


def retail_candidates(
	instances: str,
	journal_maps: dict[int, int],
	party_maps: dict[int, str],
	quest_ids: set[int],
	patch: int,
) -> dict[int, set[int]]:
	matches: dict[int, set[int]] = defaultdict(set)
	for journal_id, instance in calls(mask_lua(instances), "inst"):
		instance_id = journal_maps.get(journal_id)
		if (
			instance_id is None
			or instance_id not in party_maps
			or not available(instance, patch)
		):
			continue
		# In the compiled catalog h(-45) is the Quests header. Only take the
		# instance's own header, not difficulty reward/meta or boss loot groups.
		for header_id, header in calls(instance, "h", 2, 3):
			if header_id != -45 or not available(header, patch):
				continue
			for quest_id, quest in calls(header, "q", 2, 3):
				if quest_id in quest_ids and available(quest, patch):
					matches[instance_id].add(quest_id)
	return dict(matches)


def load_retail_sources(
	directory: Path, review: dict[str, object]
) -> tuple[dict[int, str], set[int], dict[int, set[int]]]:
	build = review.get("client_build")
	if not isinstance(build, str) or not re.fullmatch(
		r"\d+\.\d{1,2}\.\d{1,2}\.\d+", build
	):
		raise SourceError("Retail dungeon review must identify a client build")
	major, minor, patch, _ = map(int, build.split("."))
	validate_revision(str(review.get("att_revision")))
	pinned = mapping(review["files"])
	if review.get("schema") != 1 or set(pinned) != set(INPUT_FILES):
		raise SourceError("Retail dungeon review must pin all input file hashes")
	data: dict[str, str] = {}
	for filename in INPUT_FILES:
		content = (directory / filename).read_bytes()
		if hashlib.sha256(content).hexdigest() != pinned[filename]:
			raise SourceError(
				f"{filename} does not match the Retail dungeon review hash"
			)
		data[filename] = content.decode("utf-8-sig")

	def csv_rows(filename: str) -> csv.DictReader[str]:
		return csv.DictReader(io.StringIO(data[filename], newline=""))

	party_maps = {
		int(row["ID"]): row["MapName_lang"]
		for row in csv_rows("Map.csv")
		if row["InstanceType"] == "1"
	}
	journal_maps = {
		int(row["ID"]): int(row["MapID"]) for row in csv_rows("JournalInstance.csv")
	}
	quest_ids = {int(row["ID"]) for row in csv_rows("QuestV2.csv")}
	matches = retail_candidates(
		data["Instances.lua"],
		journal_maps,
		party_maps,
		quest_ids,
		major * 10000 + minor * 100 + patch,
	)
	if not matches:
		raise SourceError("The Retail inputs contain no matching dungeon quests")
	return party_maps, quest_ids, matches
