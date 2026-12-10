"""Network-free tests for dungeon lookup generation."""

from __future__ import annotations

import shutil
import subprocess
import unittest

from tools.generate_dungeon_quests import LUA_OUTPUT, Dungeon, build_lookup, render_lua
from tools.quest_sources import Catalog, QuestRecord, SourceError
from tools.retail_dungeon_quests import retail_candidates


def quest(area: int, *, present: bool = True) -> QuestRecord:
	return {
		"titles": [],
		"records": [],
		"fields": {"presentFields": {"zoneOrSort": present}, "zoneOrSort": area},
		"repeatable": None,
		"restrictions_inferred": False,
	}


def fixture() -> tuple[Catalog, dict[str, object], list[dict[str, object]]]:
	catalog = Catalog(
		"questiedb",
		"forever",
		"a" * 40,
		{},
		{
			1: quest(718),
			2: quest(718),
			3: quest(491),
			4: quest(1717),
			5: quest(-61),
			6: quest(718, present=False),
			7: quest(17),
		},
	)
	dungeons: list[dict[str, object]] = [
		{
			"instance_id": 47,
			"name": "Razorfen Kraul",
			"area_ids": [491, 1717],
			"include": [5],
		},
		{
			"instance_id": 43,
			"name": "Wailing Caverns",
			"area_ids": [718],
			"exclude": [2],
			"include": [5],
		},
	]
	return (
		catalog,
		{
			"schema": 1,
			"client_build": "1.60.1.71346",
			"source_sha256": catalog.sha256,
			"dungeons": dungeons,
		},
		dungeons,
	)


class DungeonQuestTests(unittest.TestCase):
	def test_checked_in_lua_covers_launch_dungeons(self) -> None:
		lua = shutil.which("lua")
		if lua is None:
			self.skipTest("Lua not installed")
		result = subprocess.run(
			[lua, "-"],
			cwd=LUA_OUTPUT.parent,
			input="""
local load = assert(loadfile("QuestDungeons.lua"))
for _, game in ipairs({ "forever", "retail" }) do
	local addon = { QuestEquivalencesGame = game }
	load("QuestWithFriends", addon)
	for instance, quests in pairs(addon.DungeonQuests) do
		assert(next(quests))
		for quest, included in pairs(quests) do
			assert(included == true)
			print(game, instance, quest)
		end
	end
end
""",
			capture_output=True,
			text=True,
			check=True,
		)
		games: dict[str, dict[int, set[int]]] = {"forever": {}, "retail": {}}
		for line in result.stdout.splitlines():
			game, instance, quest_id = line.split()
			games[game].setdefault(int(instance), set()).add(int(quest_id))
		matches = games["forever"]
		self.assertEqual(
			set(matches),
			{
				33,
				34,
				36,
				43,
				47,
				48,
				70,
				90,
				109,
				129,
				189,
				209,
				229,
				230,
				289,
				329,
				349,
				389,
				429,
				2959,
				2970,
				2974,
				2994,
				2998,
				2999,
				3001,
				3039,
				3065,
			},
		)
		self.assertEqual(matches[43], {914, 962, 1486, 1487, 1491, 6981})
		self.assertEqual(matches[33], {1013, 1014, 1098, 1740, 78261})
		self.assertIn(1740, matches[48])
		self.assertIn(96393, matches[3065])
		retail = games["retail"]
		self.assertEqual(retail[43], {26870, 26872, 26873})
		self.assertNotIn(3065, retail)
		self.assertNotIn(1013, retail[33])
		self.assertEqual(retail[2805], {93751, 93850})
		self.assertIn(86543, retail[2811])
		self.assertNotIn(
			86543, retail[585]
		)  # Burning Crusade version of Magisters' Terrace
		self.assertIn(93417, retail[2993])

	def test_retail_reads_dungeon_headers_and_respects_availability(self) -> None:
		source = """
		inst(101,{g={
			h(-45,{q(1),q(2,{g={i(42,{u=2})}}),q(3,{u=2}),q(4,{rwp=120107}),
				q(5,{awp=120108}),q(6,{isBreadcrumb=1}),q(7),hqt(8)}),
			d(1,{g={h(-45,{q(9)})}}),
			q(10),
		}})
		inst(102,{g={h(-45,{q(11)})}})
		inst(103,{rwp=120105,g={h(-45,{q(12)})}})
		inst(104,{g={h(-45,{g={q(13,{awp=120107})}})}})
		-- inst(101,{h(-45,{q(14)})})
		local ignored = 'inst(101,{h(-45,{q(14)})})'
		"""
		self.assertEqual(
			retail_candidates(
				source,
				{101: 43, 102: 999, 103: 1000, 104: 33},
				{43: "Dungeon", 1000: "Retired Dungeon", 33: "Another Dungeon"},
				set(range(1, 15)) - {7},
				120107,
			),
			{43: {1, 2}, 33: {13}},
		)

	def test_category_aliases_overrides_and_cross_dungeon_quests(self) -> None:
		catalog, review, _ = fixture()
		dungeons = build_lookup(catalog, review)
		self.assertEqual(
			dungeons,
			[
				Dungeon(43, "Wailing Caverns", {1, 5}),
				Dungeon(47, "Razorfen Kraul", {3, 4, 5}),
			],
		)
		self.assertEqual(
			render_lua(dungeons, []).splitlines()[8:13],
			[
				"\t\t[43] = { -- Wailing Caverns",
				"\t\t\t[1] = true,",
				"\t\t\t[5] = true,",
				"\t\t},",
				"\t\t[47] = { -- Razorfen Kraul",
			],
		)

	def test_inventory_change_requires_review(self) -> None:
		catalog, review, _ = fixture()
		catalog.quests[8] = quest(718)
		with self.assertRaisesRegex(SourceError, "pinned inventory hash"):
			_ = build_lookup(catalog, review)

	def test_rejects_invalid_review_entries(self) -> None:
		catalog, review, (kraul, wailing) = fixture()
		for key, value, message in (
			("instance_id", 47, "duplicate instance ID"),
			("area_ids", [491], "shares an area"),
			("include", [True], "invalid or duplicate ID"),
			("include", [5, 5], "invalid or duplicate ID"),
			("include", [99], "unknown quest IDs"),
			("include", [1], "redundant overrides"),
			("exclude", [7], "redundant overrides"),
			("excludes", [2], "unexpected review fields"),
		):
			with self.subTest(key=key, value=value):
				invalid = {**review, "dungeons": [kraul, {**wailing, key: value}]}
				with self.assertRaisesRegex(SourceError, message):
					_ = build_lookup(catalog, invalid)
