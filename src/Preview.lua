local _, QWF = ...
QWF = QWF or QuestWithFriends
if QWF.disabled then
	return
end
QWF.Preview = {}
QWF.Preview.activity = { [-1] = 3, [-2] = 2, [-3] = 1 }

local function quest(title, state, objectives, category, mapID)
	return {
		title = title,
		state = state,
		objectives = objectives or {},
		category = category,
		mapID = mapID or 1,
	}
end

-- Negative IDs keep sample quests separate from real quests and saved collapse choices.
local mine = {
	[-1] = quest("The Lost Supplies", "active"),
	[-2] = quest("Gnoll Hunt", "active", {
		{ text = "Gnolls slain", have = 8, need = 8 },
		{ text = "Linen Cloth", have = 10, need = 10, itemID = 2589, spare = 2 },
		{ text = "Gnoll camps cleared", have = 1, need = 4 },
	}),
	[-3] = quest("The Missing Scout", "active", {
		{ text = "Scouts rescued", have = 0, need = 1 },
	}),
	[-4] = quest("A Bridge to Safety", "completed"),
	[-5] = quest("Fresh Fish for the Camp", "active", nil, "profession"),
	[-6] = quest("A Lesson in Courage", "active", nil, "class"),
}
local members = {
	{
		name = "Alex",
		quests = {
			[-2] = quest("Gnoll Hunt", "active", {
				{ text = "Gnolls slain", have = 5, need = 8 },
				{ text = "Linen Cloth", have = 3, need = 10 },
				{ text = "Gnoll camps cleared", have = 2, need = 4 },
			}),
			[-3] = quest("The Missing Scout", "ready", {
				{ text = "Scouts rescued", have = 1, need = 1 },
			}),
			[-4] = quest("A Bridge to Safety", "active", {
				{ text = "Bridge timbers collected", have = 4, need = 6 },
			}),
			[-7] = quest("Delivery to the Next Town", "active", nil, nil, 2),
		},
	},
	{
		name = "Sam",
		quests = {
			[-2] = mine[-2],
			[-3] = mine[-3],
			[-4] = mine[-4],
			[-7] = quest("Delivery to the Next Town", "active", nil, nil, 2),
		},
	},
}
-- One notice per severity, limited to states that keep a snapshot so the sample comparison stays plausible.
local sampleNotices = {
	{ player = "You", reason = "oversized" },
	{ player = "Alex", reason = "refreshing" },
	{ player = "Sam", reason = "stale" },
}
local syncedMembers = { { name = "Alex", quests = mine }, { name = "Sam", quests = mine } }

function QWF.Preview.compare(zoneFilter, professions, classes, scenario, progressMode)
	local roster = scenario == "synced" and syncedMembers or members
	local groups, complete, notices, indices = QWF.Core.compare(mine, roster, zoneFilter and 1 or nil, progressMode)
	if scenario == "notices" then
		complete = false
		for _, notice in ipairs(sampleNotices) do
			notices[#notices + 1] = { player = notice.player, reason = notice.reason }
		end
	end
	local visible = {}
	for _, group in ipairs(groups) do
		local category = mine[group.questID] and mine[group.questID].category
		if (category ~= "profession" or professions) and (category ~= "class" or classes) then
			if not scenario and group.shareQuestID == -1 then
				QWF.Core.annotateShareLevel(group, indices, { 18, 19 }, false, 20)
			end
			visible[#visible + 1] = group
		end
	end
	return visible, complete, notices
end
