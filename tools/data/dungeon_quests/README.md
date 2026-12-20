# Dungeon quest lookups

[`src/QuestDungeons.lua`](../../../src/QuestDungeons.lua) maps **instance map ID → set of quest IDs** separately for each client. The outer key is the eighth return of [`GetInstanceInfo()`](https://warcraft.wiki.gg/wiki/API:GetInstanceInfo), not a UI map, AreaTable ID, or Encounter Journal ID. Wings that share a map share an entry. Current zone uses the lookup in supported dungeons and falls back to the normal map filter elsewhere. Outdoors, raids, and other types of instances are unchanged.

## Forever

The lookup covers all 28 launch dungeons (19 Classic, [9 added in Forever](https://worldofwarcraft.blizzard.com/en-us/news/24301455/)). Unannounced and test maps are out of scope.

A match means a quest has a dungeon objective, a turn-in inside, or a quest-starting item available inside. Being in a dungeon's quest-log category is a starting point for review, not enough on its own. For example, Wailing Caverns keeps _Leaders of the Fang_ and _The Glowing Shard_, but skips the Thunder Bluff breadcrumbs and _Trouble at the Docks_ (Mad Magglish is outside the portal). A quest can match more than one instance: _The Orb of Soran'ruk_ has objectives in both Shadowfang Keep and Blackfathom Deeps. The roster covers all launch dungeons; the quest lists reflect the reviewed source snapshot, not live verification of every quest or future content.

### Sources

- Instance IDs: [Map DB2](https://wago.tools/db2/Map/csv?build=1.60.1.71346) and [AreaTable DB2](https://wago.tools/db2/AreaTable/csv?build=1.60.1.71346) for Forever build `1.60.1.71346`; the [Forever dungeon roster](https://wow-forever.gg/dungeons/) distinguishes launch dungeons from unreleased maps.
- Quest IDs and category aliases: materialized [QuestieDB](https://github.com/Questie/QuestieDB/tree/05524aea41ad5189ea65738efa94297ecd2dbf87) inventory and its [Forever dungeon definitions](https://github.com/Questie/QuestieDB/blob/05524aea41ad5189ea65738efa94297ecd2dbf87/support/Forever/Zones/dungeons.lua). Some quests are filed under a different area ID from the dungeon's root, e.g. `1717` for Razorfen Kraul quests.
- Candidate cross-check: installed All The Things 5.5.2, `db/Camelot/Categories/Instances.lua` (SHA-256 `6c627c0e4c58ae7c1f08812077b69a8e28e2faf67705895bb41a90819b89e40c`), the [Forever dungeon quest guide](https://www.wowhead.com/forever/guide/dungeons/every-dungeon-quest-location), and quest objective text. No upstream code, text, or assets are included in the lookup.

[`forever_review.json`](forever_review.json) pins the inventory hash and records the area aliases and per-dungeon additions/removals. When updating the inventory, review changed category members and overrides before advancing the hash.

## Retail

The lookup has 108 dungeons with known quest matches, including the original Midnight dungeons and Altar of Fangs. It is not an exhaustive list of Retail quests or maps. The importer reads the explicit **Quests** headers from the published [All The Things Retail instance catalog](https://github.com/ATTWoWAddon/AllTheThings/blob/51611c22e7d64ebb0edf87e2ab06a3cf96f6d0b4/db/Standard/Categories/Instances.lua). It joins Encounter Journal IDs to party-dungeon map IDs using Retail `JournalInstance` and `Map` DB2, checks quest IDs against `QuestV2`, and skips entries marked as breadcrumbs, removed, unreleased, or otherwise unavailable in the catalog. Quest records outside a dungeon's header are not automatically linked to it.

[`retail_review.json`](retail_review.json) pins the source files and records supplemental story or weekly quests, such as [Magisters' Terrace: Homecoming](https://www.wowhead.com/quest=86543/magisters-terrace-homecoming) and [Windrunner Spire](https://www.wowhead.com/quest=93751/windrunner-spire). These quest IDs are checked against the same client build. Even when an instance ID is shared between Forever and Retail, its quests are never merged.

## Regenerate

Use a trusted checkout of the pinned QuestieDB revision and the following Retail inputs. Rerun with `--check` to verify the checked-in output without writing it.

```sh
python3 tools/generate_quest_equivalences.py --game forever \
  --questiedb-source /path/to/QuestieDB \
  --revision 05524aea41ad5189ea65738efa94297ecd2dbf87 \
  --report .cache/dungeon-quests/forever-current.json

retail=.cache/dungeon-quests/retail-12.1.7.71319
mkdir -p "$retail"
curl -fsSLo "$retail/Instances.lua" \
  https://raw.githubusercontent.com/ATTWoWAddon/AllTheThings/51611c22e7d64ebb0edf87e2ab06a3cf96f6d0b4/db/Standard/Categories/Instances.lua
for table in Map JournalInstance QuestV2; do
  curl -fsSLo "$retail/$table.csv" "https://wago.tools/db2/$table/csv?build=12.1.7.71319"
done
python3 tools/generate_dungeon_quests.py \
  --report .cache/dungeon-quests/forever-current.json --retail-input-dir "$retail"
```
