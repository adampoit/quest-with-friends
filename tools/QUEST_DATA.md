# Quest-data reference

This page collects shipped coverage, source-field interpretation and approved variant decisions.

## Shipped coverage

| Measurement               | Retail / ATT | Forever / QuestieDB |
| ------------------------- | -----------: | ------------------: |
| Inventory IDs             |       56,420 |               6,150 |
| Approved variant families |            6 |                   0 |
| Approved variant IDs      |           54 |                   0 |
| Camping classifications   |            0 |                  94 |
| Additional Camping leads  |            0 |                   7 |
| Crafting classifications  |            0 |                 150 |

`src/QuestEquivalences.lua` defines the Retail families below. Other quests and Forever compare by exact ID. `src/QuestCategories.lua` classifies the 94 reviewed Forever Camping IDs and 150 Craftsman's Writs as profession quests; `tests/fixtures/forever_profession_quests.json` records revision/snapshot pins and hashes each ID/title/category tuple.

## Minimum-level tables

[Retail](data/quest_levels/retail.csv) and [Forever](data/quest_levels/forever.csv) map exact quest IDs to the source's minimum player level, **not** the displayed or scaled quest difficulty. The [manifest](data/quest_levels/manifest.json) pins the two inventories and their generated file hashes.

| Source inventory    | Quests with a minimum | No minimum found | Unusable minimum | Conflicting minima |
| ------------------- | --------------------: | ---------------: | ---------------: | -----------------: |
| Retail / ATT        |                35,190 |           20,004 |              505 |                721 |
| Forever / QuestieDB |                 6,149 |                1 |                0 |                  0 |

- **Retail:** Use ATT's [minimum level field `lvl`](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/shared/functions/Shortcuts.lua#L179) on a quest's own constructor or reward catalog record. Take the lower bound of a level tuple, or the [post-Shadowlands argument of `lvlsquish`](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/shared/functions/Shortcuts.lua#L1231-L1254) when all arguments are literal. Do not inherit values from enclosing groups or read requirements from rewards or nested quests. Omit IDs with disagreeing source minima, unresolved expressions, or values outside 1–90.
- **Forever:** Use the corrected, materialized [`requiredLevel`](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/meta/questMeta.lua#L23-L27) only where the field is present, within 1–60. Never substitute `questLevel`.

These inventories include historical and conditional definitions; their counts are not coverage of currently playable quests. A missing ID means **unknown**, not unrestricted. The tables have not been validated against live party shares or Retail scaling modes. The bundled Lua lookup uses the same tables to show hints and support an opt-in View filter; it never prevents a Share attempt. See [reproduction instructions](README.md#generate-minimum-level-tables) and [source attribution](data/quest_levels/NOTICE.md).

## All The Things

Pinned contributor revision: [`66063f5dc1fc5d8010c11891f593d39e05ad3037`](https://github.com/ATTWoWAddon/AllTheThings/tree/66063f5dc1fc5d8010c11891f593d39e05ad3037). Field and example links below cite the earlier review revision `c269971e`. Since then ATT writes bare `key = value` fields as well as `["key"] = value`. The review reader accepts both forms.

The static inventory reads `.contrib/.db/standard/` for Retail or `.contrib/.db/forever/`, plus the Retail reward catalog. Its source IDs include historical and conditional definitions. Raw constructor blocks, paths, lines, titles and duplicates preserve the context for reviewing wrappers, constants, inherited fields and timelines.

| Evidence                                        | Interpretation                                                                                     |
| ----------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `classes`, `races`, wrappers and conditions     | Select the character branches in their contributor context                                         |
| `qg`, `qgs`, NPC/item/object providers          | Establish quest givers; branch reviews record turn-ins as unknown                                  |
| `objective(...)` children                       | The first argument is the slot's `objectiveID`; explicit `0/N` comments supply reviewed quantities |
| Item providers and costs                        | Review each item's role as helper, cost or required target                                         |
| `sourceQuest(s)` and `altQuests`                | Review progression, alternate branches and lockouts                                                |
| Repeatable/daily/weekly/monthly/yearly metadata | Establish one-time status for family approval                                                      |

Examples at the original review revision:

- [Northshire mage variant](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/standard/02%20-%20Outdoor%20Zones/02%20Eastern%20Kingdoms/Elwynn%20Forest.lua#L184-L205) and [objective shortcut](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/shared/functions/Shortcuts.lua#L2537-L2553): starter, restrictions, target, quantity comment and slot encoding.
- [Provider processing](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/src/Parser/Framework/Framework.Processing.cs#L2422-L2443): NPC providers become quest givers.
- [Ruby Feast](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/standard/02%20-%20Outdoor%20Zones/14%20Dragon%20Isles/1%20-%20Valdrakken/Quests.lua#L66-L90) and [The Weave of a Tale](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/standard/02%20-%20Outdoor%20Zones/14%20Dragon%20Isles/The%20Azure%20Span/Quests.lua#L2415-L2429): alternates represent daily lockouts or hidden answer-choice flags.
- [Objectives build option](https://github.com/ATTWoWAddon/AllTheThings/blob/c269971e856a1da16883cc94cba33d2ec5a90b02/.contrib/.db/standard/.config/options/objectives.config): preserves available rows in generated databases; our importer reads contributor rows directly.

### Retail variants

Each approved Northshire family contains nine variants in the standard `QUESTS` context, with a shared starter and reviewed class/race branches. `reviewed_quest_groups.json` pins each member and witness and records source lines, permalinks and rationales.

| Family              | Progress policy | Source evidence                                                                                                              |
| ------------------- | --------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| Beating Them Back!  | objectives      | Six Blackrock Worgs (49871), Marshal McBride (197), matching Lions for Lambs successors                                      |
| Lions for Lambs     | objectives      | Eight Blackrock Spies (49874), Marshal McBride (197), matching Join the Battle! successors                                   |
| Join the Battle!    | state           | Transition from Lions for Lambs to They Sent Assassins, Marshal McBride (197), corresponding successors                      |
| They Sent Assassins | objectives      | Eight Goblin Assassins (50039), Sergeant Willem (823), matching The Rear is Clear successors                                 |
| Fear No Evil        | objectives      | Four infantry revivals (50047), Brother Paxton (951), prayer-book helper 65733, corresponding Join the Battle! prerequisites |
| The Rear is Clear   | state           | Transition after They Sent Assassins, Sergeant Willem (823), all nine listed as Blackrock Invasion source alternatives       |

Four families compare objective progress; two compare readiness across variants. Identical IDs compare their own objectives normally. All six share completed-step status through `history = true` and a separate `att_review.completion` rationale scoped to `party-comparison`. Fear No Evil represents the specific aid task, independently of the main chain; its generic and Kul Tiran variants share prerequisite 29080 and the revival target/helper.

An active variant takes precedence over a completed variant, and sharing retains the real active ID. WoW completion flags remain per quest ID.

The source review records one contiguous counted slot per objective family, symbolic class/race selectors and one-time status inferred from ordinary constructors, addition timelines and finite story progression. Some generic/Kul Tiran selectors overlap or leave eligibility details for further review. Evidence status is `turn_in = "unknown"` and `live_client = false`.

`att_reviews.py` replays the constructor pins, starters, restrictions, objective rows and adjacent-step witnesses. Source changes trigger re-review through the workflow in [tools/README.md](./README.md#review-a-family).

## QuestieDB

Pinned revision: [`05524aea41ad5189ea65738efa94297ecd2dbf87`](https://github.com/Questie/QuestieDB/tree/05524aea41ad5189ea65738efa94297ecd2dbf87).

The Forever exporter executes trusted upstream Lua through its TOC/emulator. [Source materialization](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/read/source.lua#L90-L143) applies Static Corrections and active Derived passes, yielding 5,010 quests versus 4,244 in the raw Forever payload. It captures corrected English fields before getter normalization; consumer Dynamic Corrections and Baked releases are separate layers.

The [quest schema](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/meta/questMeta.lua#L20-L93) supplies starters, finishers, restrictions, objective summaries, target groups, relationships and recurrence flags:

- Objective tuples are `{targetID, text, iconFile}`. Family reviews add required quantities and global client slot order.
- Materialized field presence distinguishes authored values from missing data normalized by getters.
- [Derived race restrictions](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/derived/requiredRaces.lua#L24-L83) can be inferred from starter faction; the importer marks that provenance.
- Skyborne [mask bits 32/33](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/corrections/enum/expansions.lua#L7-L39) are retained at full width.

**Field Duty: 8507 / 8731** carries the repeatable special flag and stays exact-ID. **The Great Cat Spirit: 98342 / 98396** has three target rows in its [source records](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/corrections/Forever/generated/foreverBaseQuest.lua#L16981-L16993); a family review would add quantities and slot order.

### Camping

QuestieDB defines [Camping as `zoneOrSort = -666`](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/corrections/enum/quests.lua#L107-L110). The effective source has 101 Camping records; the reviewed category registry selects 94. Seven **The Adventurer** records are queued in [TODO.md](../TODO.md#quest-data-updates).

**98287, Camping 101: Engineering**, has an [authored correction](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/src/corrections/Forever/foreverQuestFixes.lua#L8825-L8831) supplying the category, interaction target and profession/spell restrictions. Its `??` marker and partial endpoints are recorded for any later equivalence review.

### Crafting

The 150 **Craftsman's Writ** quests (94004–94360) carry `zoneOrSort = 16941`, the client's `CraftingQuestNameOnly` area. Each writ's quest map points at its delivery customer anywhere in the world, so the zone filter alone shows a writ wherever its customer stands. Classifying them as profession quests hides them unless **Show profession quests** is on.

**You're Hired!** (100361) and **Special Deliveries** (100362/100363) are trade-hub quests filed under The Barrens and Redridge Mountains; they stay ordinary zone quests.
