"""Network-free tests for minimum-level extraction and checked-in tables."""

from __future__ import annotations

import csv
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from typing import cast

import tools.generate_quest_levels as levels
from tools.quest_sources import Catalog, QuestRecord, SourceError

DATA = Path(__file__).resolve().parents[1] / "data" / "quest_levels"
REVISION = "a" * 40


def quest(*blocks: str, **fields: object) -> QuestRecord:
	return {
		"titles": [],
		"records": [{"block": block} for block in blocks],
		"fields": fields,
		"repeatable": None,
		"restrictions_inferred": True,
	}


class QuestLevelTests(unittest.TestCase):
	def test_att_uses_only_root_minimum_not_nested_fields(self) -> None:
		block = """q(10, { -- ["lvl"] = 90,
			["description"] = 'pretend: ["lvl"] = 90,',
			["questLevel"] = 20,
			["g"] = { q(11, { ["lvl"] = 18 }) },
			["lvl"] = { 5, 80, },
		})"""
		self.assertEqual(levels.att_root_levels(block), [[5, 80]])
		self.assertEqual(levels.att_root_levels("q(10, { g = {{lvl = 8}} })"), [])
		self.assertEqual(levels.att_root_levels("q(10, { lvl = 5 })"), [5])
		self.assertEqual(
			levels.att_root_levels("q(10, { lvl = lvlsquish(60, 55, 20) })"), [20]
		)
		self.assertEqual(
			levels.att_root_levels("q(10, { lvl = lvlsquish(60, 55, CURRENT) })"),
			[None],
		)
		self.assertEqual(levels.att_root_levels("q(10, { lvl = 5 + 3 })"), [None])

	def test_retail_omits_conflicts_and_unusable_values(self) -> None:
		agreement = quest("q(15, {lvl = lvlsquish(30, 30, 10)})")
		agreement["records"].extend(
			[
				{"reward_record": {"lvl": [10, 80]}},
				{"constructor": "qNYI", "block": "qNYI(15, {lvl = 90})"},
			]
		)
		catalog = Catalog(
			"att",
			"retail",
			REVISION,
			{},
			{
				15: agreement,
				9: quest("q(9, {lvl = 1})"),
				4: quest("q(4, {lvl = 1})", "q(4, {lvl = 2})"),
				3: quest("q(3, {lvl = 255})"),
				2: quest("q(2, {lvl = UNKNOWN})"),
				1: quest("q(1, {g = {{lvl = 20}}})"),
			},
		)
		text, meta = levels.build_table(catalog)
		self.assertEqual(text.splitlines(), ["quest_id,minimum_level", "9,1", "15,10"])
		self.assertEqual(
			meta["counts"],
			{"included": 2, "missing": 1, "unusable": 2, "conflicting": 1},
		)
		for invalid in ([], [10, 2], [1, False], [1, 2, 3], True, 0, "10", 10.5):
			self.assertIsNone(levels.minimum("retail", invalid))

	def test_forever_requires_authored_required_level(self) -> None:
		catalog = Catalog(
			"questiedb",
			"forever",
			REVISION,
			{},
			{
				1: quest(
					presentFields={"requiredLevel": True},
					requiredLevel=4,
					questLevel=15,
				),
				2: quest(
					presentFields={"questLevel": True}, questLevel=15, requiredLevel=4
				),
				3: quest(presentFields={"requiredLevel": True}, requiredLevel=61),
				4: quest(presentFields={"requiredLevel": True}, requiredLevel=True),
			},
		)
		text, meta = levels.build_table(catalog)
		self.assertEqual(text.splitlines(), ["quest_id,minimum_level", "1,4"])
		self.assertEqual(
			meta["counts"],
			{"included": 1, "missing": 1, "unusable": 2, "conflicting": 0},
		)

	def test_report_validation_preserves_numeric_order_in_snapshot_hash(self) -> None:
		catalog = Catalog("att", "retail", REVISION, {}, {10: quest(), 2: quest()})
		report = catalog.manifest() | {
			"schema": 3,
			"quest_count": 2,
			"quests": catalog.quests,
			"source_sha256": catalog.sha256,
		}
		with tempfile.TemporaryDirectory() as directory:
			path = Path(directory) / "report.json"
			_ = path.write_text(json.dumps(report, sort_keys=True), encoding="utf-8")
			self.assertEqual(levels.read_report(path, "retail"), catalog)
			with self.assertRaisesRegex(SourceError, "forever/questiedb"):
				_ = levels.read_report(path, "forever")
			_ = path.write_text(
				json.dumps(report | {"source_sha256": "wrong"}), encoding="utf-8"
			)
			with self.assertRaisesRegex(SourceError, "snapshot hash"):
				_ = levels.read_report(path, "retail")

	def test_bundled_lookup_matches_checked_in_csvs(self) -> None:
		csv_by_game = {
			game: (DATA / f"{game}.csv").read_text(encoding="utf-8")
			for game in levels.SOURCES
		}
		lookup = DATA.parents[2] / "src" / "QuestMinimumLevels.lua"
		self.assertTrue(
			lookup.read_text(encoding="utf-8") == levels.render_lua(csv_by_game)
		)

	def test_checked_in_tables_match_manifest_and_keep_clients_separate(self) -> None:
		manifest = cast(
			dict[str, dict[str, dict[str, object]]],
			json.loads((DATA / "manifest.json").read_text(encoding="utf-8")),
		)
		for game, (source, limit) in levels.SOURCES.items():
			with self.subTest(game=game):
				meta = manifest["games"][game]
				self.assertEqual(meta["source"], source)
				self.assertEqual(meta["maximum_player_level"], limit)
				path = DATA / f"{game}.csv"
				self.assertEqual(
					meta["csv_sha256"], hashlib.sha256(path.read_bytes()).hexdigest()
				)
				with path.open(newline="", encoding="utf-8") as file:
					reader = csv.reader(file)
					self.assertEqual(next(reader), ["quest_id", "minimum_level"])
					rows = [(int(id), int(minimum)) for id, minimum in reader]
				counts = cast(dict[str, int], meta["counts"])
				self.assertEqual(len(rows), counts["included"])
				self.assertEqual(sum(counts.values()), meta["source_quests"])
				self.assertEqual([id for id, _ in rows], sorted({id for id, _ in rows}))
				self.assertTrue(
					all(id > 0 and 1 <= minimum <= limit for id, minimum in rows)
				)
				# Sharptalon's Claw has the same ID but a different minimum on each client.
				self.assertEqual(dict(rows)[2], 7 if game == "retail" else 20)
