"""Shipped profession overrides retain their pinned QuestieDB category evidence."""

import json
import re
import unittest
from pathlib import Path
from typing import TypedDict, cast

from tools.quest_sources import digest


class QuestRecord(TypedDict):
	id: int
	title: str
	category: int
	sha256: str


class SourceManifest(TypedDict):
	schema: int
	game: str
	source: str
	source_url: str
	revision: str
	source_sha256: str
	categories: dict[str, str]
	quests: list[QuestRecord]


class CategoryEntry(TypedDict):
	name: str
	zoneOrSort: int
	ids: list[int]


ROOT = Path(__file__).resolve().parents[2]
CAMPING, CRAFTING = -666, 16941
UNREVIEWED_CAMPING = {96627, 96628, 96630, 96638, 96652, 96656, 96659}


def source_manifest() -> SourceManifest:
	return cast(
		SourceManifest,
		json.loads(
			(ROOT / "tests/fixtures/forever_profession_quests.json").read_text()
		),
	)


def ids_in(manifest: SourceManifest, category: int) -> list[int]:
	return [row["id"] for row in manifest["quests"] if row["category"] == category]


class QuestCategoryTests(unittest.TestCase):
	def test_offline_category_allowlist_retains_exactly_the_reviewed_ids(self):
		review = cast(
			dict[str, object],
			json.loads(
				(ROOT / "tools/reviewed_quest_categories.forever.json").read_text()
			),
		)
		manifest = source_manifest()
		self.assertEqual("forever", review["game"])
		self.assertEqual("questiedb", review["source"])
		entries = cast(list[CategoryEntry], review["categories"])
		self.assertEqual(
			[("Camping", CAMPING), ("Crafting", CRAFTING)],
			[(entry["name"], entry["zoneOrSort"]) for entry in entries],
		)
		for entry in entries:
			self.assertEqual(ids_in(manifest, entry["zoneOrSort"]), entry["ids"])

	def test_category_evidence_is_source_pinned_and_self_verifying(self):
		manifest = source_manifest()
		self.assertEqual(2, manifest["schema"])
		self.assertEqual("forever", manifest["game"])
		self.assertEqual("questiedb", manifest["source"])
		self.assertEqual(
			{str(CAMPING): "Camping", str(CRAFTING): "Crafting"},
			manifest["categories"],
		)
		self.assertRegex(manifest["revision"], r"^[0-9a-f]{40}$")
		self.assertRegex(manifest["source_sha256"], r"^[0-9a-f]{64}$")
		self.assertEqual(
			f"https://github.com/Questie/QuestieDB/tree/{manifest['revision']}",
			manifest["source_url"],
		)
		for record in manifest["quests"]:
			with self.subTest(quest=record["id"]):
				self.assertIn(record["category"], (CAMPING, CRAFTING))
				self.assertTrue(record["title"])
				self.assertEqual(
					digest(
						{
							"id": record["id"],
							"title": record["title"],
							"category": record["category"],
						}
					),
					record["sha256"],
				)

	def test_crafting_category_holds_only_craftsmans_writs(self):
		for record in source_manifest()["quests"]:
			if record["category"] == CRAFTING:
				with self.subTest(quest=record["id"]):
					self.assertTrue(record["title"].startswith("Craftsman's Writ: "))

	def test_shipped_table_matches_the_reviewed_source_records(self):
		manifest = source_manifest()
		ids = [record["id"] for record in manifest["quests"]]
		self.assertEqual(94, len(ids_in(manifest, CAMPING)))
		self.assertEqual(150, len(ids_in(manifest, CRAFTING)))
		self.assertEqual(len(set(ids)), len(ids))
		source = (ROOT / "src/QuestCategories.lua").read_text()
		self.assertIn(manifest["revision"], source)
		self.assertIn(manifest["source_sha256"], source)
		match = re.search(r"local professionQuestIDs = \{([^}]+)\}", source)
		self.assertIsNotNone(match)
		if match is None:
			return
		body = re.sub(r"--[^\n]*", "", match.group(1))
		values = cast(list[str], re.findall(r"\d+", body))
		self.assertEqual(ids, [int(value) for value in values])
		self.assertIn("QWF.QuestCategories = { forever = {} }", source)
		self.assertIn('QWF.QuestCategories.forever[id] = "profession"', source)
		self.assertFalse(set(ids).intersection(UNREVIEWED_CAMPING))


if __name__ == "__main__":
	_ = unittest.main()
