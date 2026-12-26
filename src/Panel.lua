local _, QWF = ...
QWF = QWF or QuestWithFriends
if QWF.disabled then
	return
end
QWF.Panel = {}
local panel
local rows = {}
local activeRows = 0
local toggleFilter
local currentZoneOnly
local questFilters = {}
local shareQuest
local getAbandonQuestID
local abandonQuest
local redraw
local isPreview = false
local isScreenshot = false
local previewScenario
local collapsedQuests
local stopPreview
local sortMode = "smart"
local selectSort
local DEFAULT_WIDTH = 348
local DEFAULT_HEIGHT = 360
local MIN_WIDTH = 300
local MIN_HEIGHT = 150
local MIN_QUEST_HEIGHT = 60
local DETAIL_X = 41
local PANEL_INSET = 14
local CONTROL_INSET = 10
local SCROLLBAR_GAP = 6
local STATUS_Y = 36
local HEADER_BODY_GAP = 5
local UPDATING_WIDTH = 68
local UPDATING_GAP = 8
local layoutBusy = false
local resizing = false
local moving = false
local onLock
local groupOffsets = {}
local reflow
local ignoreActions = {}
local ignoredView = false
local UNDO_DURATION = 15
local undoBatch
local undoExpiresAt
local ignorePopupName = (QWF.name or "QuestWithFriends") .. "_IGNORE_QUESTS"

function QWF.Panel.promptIgnore(count, accept, cancel)
	if not _G.StaticPopupDialogs or not _G.StaticPopup_Show then
		return
	end
	_G.StaticPopupDialogs[ignorePopupName] = {
		text = "Start fresh together?\n\n%s Ignore these missing-quest differences?\n\nIncludes all zones and quest types. Shared progress and new pickups will still appear. Ignores last until you leave the party.",
		button1 = "Ignore quests",
		button2 = "Keep showing",
		OnAccept = function(_, data)
			data.accept()
		end,
		OnCancel = function(_, data)
			data.cancel()
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}
	local summary = count == 1 and "1 existing quest isn't shared by everyone."
		or (count .. " existing quests aren't shared by everyone.")
	_G.StaticPopup_Show(ignorePopupName, summary, nil, { accept = accept, cancel = cancel })
end

function QWF.Panel.hideIgnorePrompt()
	if _G.StaticPopup_Hide then
		_G.StaticPopup_Hide(ignorePopupName)
	end
end

local function finite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function clamp(value, low, high)
	return math.max(low, math.min(high, value))
end

local function screenSize()
	local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return UIParent:GetWidth() / scale, UIParent:GetHeight() / scale
end

local function savePosition()
	local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local x = panel:GetLeft() - UIParent:GetLeft() / scale
	local y = panel:GetTop() - UIParent:GetTop() / scale
	local width, height = screenSize()
	x = clamp(x, 0, math.max(0, width - panel:GetWidth()))
	y = clamp(y, math.min(0, panel:GetHeight() - height), 0)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
	QWF.db.panelPosition = { x = x, y = y }
end

local function finishLayout()
	if moving or resizing then
		panel:StopMovingOrSizing()
		if resizing then
			QWF.db.panelSize = { width = panel:GetWidth(), height = panel:GetHeight() }
		end
		moving, resizing = false, false
		savePosition()
	end
end

local BORDER_ALPHA = 0.8
local borders = {
	tooltip = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, inset = 3 },
	thin = { edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1, inset = 1 },
	none = { inset = 0 },
}
local themedStrings = {}

-- Font objects reset justification and color, so restore each string's own presentation.
local function setThemedFont(text, role, justifyH)
	themedStrings[text] = { role = role, justifyH = justifyH }
	local color = text.GetTextColor and { text:GetTextColor() }
	local fontName = QWF.Appearance.font(role)
	text:SetFontObject(fontName)
	-- Not every client re-reads a font object's later changes, so apply the resolved font directly too.
	local object = _G[fontName]
	if object and object.GetFont and text.SetFont then
		local path, size, flags = object:GetFont()
		if path and size then
			text:SetFont(path, size, flags or "")
		end
	end
	if justifyH then
		text:SetJustifyH(justifyH)
	end
	if color and color[1] then
		text:SetTextColor(unpack(color))
	end
end

local function themedText(parent, role, justifyH)
	local text = parent:CreateFontString(nil, "OVERLAY", QWF.Appearance.font(role))
	setThemedFont(text, role, justifyH)
	return text
end

local function applyBackdrop()
	local Appearance = QWF.Appearance
	local border = borders[Appearance.get("panelBorder")]
	panel:SetBackdrop({
		bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
		edgeFile = border.edgeFile,
		tile = true,
		tileSize = 16,
		edgeSize = border.edgeSize,
		insets = { left = border.inset, right = border.inset, top = border.inset, bottom = border.inset },
	})
	local r, g, b = Appearance.colorComponents(Appearance.get("panelColor"))
	panel:SetBackdropColor(r, g, b, Appearance.get("panelOpacity") / 100)
	if border.edgeFile then
		r, g, b = Appearance.colorComponents(Appearance.get("panelBorderColor"))
		panel:SetBackdropBorderColor(r, g, b, BORDER_ALPHA)
	end
end

-- Saved offsets are in the panel's own scaled units; convert them so the top-left corner stays put.
local function applyScale()
	local target = QWF.Appearance.get("panelScale") / 100
	local current = panel:GetScale()
	if math.abs(target - current) < 0.001 then
		return false
	end
	panel:SetScale(target)
	local position = QWF.db.panelPosition
	if type(position) == "table" and finite(position.x) and finite(position.y) then
		local x, y = position.x * current / target, position.y * current / target
		panel:ClearAllPoints()
		panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
		QWF.db.panelPosition = { x = x, y = y }
	end
	return true
end

function QWF.Panel.applyAppearance()
	if not panel then
		return
	end
	applyScale()
	applyBackdrop()
	for text, theme in pairs(themedStrings) do
		setThemedFont(text, theme.role, theme.justifyH)
	end
	if redraw and panel:IsShown() then
		redraw()
	end
end

function QWF.Panel.setLocked(locked)
	QWF.db.panelLocked = locked ~= false
	if panel then
		finishLayout()
		if redraw and panel:IsShown() then
			redraw()
		end
	end
end
-- Quest-giver symbols are reserved for the quest states they mean in WoW, in their native gold.
local styles = {
	missing = {
		color = { 0.98, 0.73, 0.40 },
		icon = "Interface\\GossipFrame\\AvailableQuestIcon",
		nativeIconColor = true,
	},
	ready = {
		color = { 0.52, 0.87, 0.62 },
		icon = "Interface\\GossipFrame\\ActiveQuestIcon",
		nativeIconColor = true,
	},
	needs = { color = { 0.57, 0.78, 1.00 }, icon = "Interface\\QuestFrame\\UI-Quest-BulletPoint" },
	progress = { color = { 0.72, 0.78, 0.85 }, icon = "Interface\\QuestFrame\\UI-Quest-BulletPoint" },
	ahead = { color = { 0.52, 0.87, 0.62 }, icon = "Interface\\RaidFrame\\ReadyCheck-Ready" },
	noticeInfo = { color = { 0.72, 0.78, 0.85 }, icon = "Interface\\FriendsFrame\\InformationIcon" },
	noticeAttention = { color = { 0.94, 0.95, 0.97 }, icon = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" },
	-- Soft red, because an amber warning would read as a Missing row.
	noticeAction = { color = { 1.00, 0.52, 0.45 }, icon = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" },
}

-- Warm gray stays distinct from the cool gray of muted rows and leaves pure white for You.
local NAME_COLOR = "ffccc4b8"
local YOU_COLOR = "ffffffff"

-- |r falls back to the row's own text color, which carries the status.
local function playerRowText(player, status)
	return "|c" .. (player == "You" and YOU_COLOR or NAME_COLOR) .. player .. ":|r " .. status
end

local function scopeText()
	local categories = "Standard quests"
	if questFilters.professions and questFilters.classes then
		categories = "All quest types"
	elseif questFilters.professions then
		categories = "Includes profession quests"
	elseif questFilters.classes then
		categories = "Includes class quests"
	end
	return (currentZoneOnly and "Current zone" or "All zones")
		.. " · "
		.. categories
		.. (questFilters.hideLowLevel and ((questFilters.levelHidden or 0) > 0 and (" · " .. questFilters.levelHidden .. " hidden by level") or " · Level filter on") or "")
		.. ((ignoreActions.ignoredCount or 0) > 0 and (" · " .. ignoreActions.ignoredCount .. " ignored") or "")
end

local function generateFilterMenu(_, root)
	if ignoreActions.onView then
		root:CreateTitle("View")
		for _, option in ipairs({
			{ false, "Quest differences" },
			{ true, "Ignored quests (" .. (ignoreActions.ignoredCount or 0) .. ")" },
		}) do
			local ignored, label = option[1], option[2]
			root:CreateRadio(label, function()
				return ignoredView == ignored
			end, function()
				ignoreActions.onView(ignored)
			end)
		end
		if ignoredView then
			return
		end
		root:CreateDivider()
	end
	root:CreateTitle("Show")
	root:CreateCheckbox("Current zone only", function()
		return currentZoneOnly
	end, function()
		if toggleFilter then
			toggleFilter()
		end
	end):SetEnabled(toggleFilter ~= nil)
	root:CreateCheckbox("Show profession quests", function()
		return questFilters.professions == true
	end, function()
		if questFilters.toggleProfessions then
			questFilters.toggleProfessions()
		end
	end):SetEnabled(questFilters.toggleProfessions ~= nil)
	root:CreateCheckbox("Show class quests", function()
		return questFilters.classes == true
	end, function()
		if questFilters.toggleClasses then
			questFilters.toggleClasses()
		end
	end):SetEnabled(questFilters.toggleClasses ~= nil)
	if questFilters.toggleLowLevel then
		local label = "Hide quests with low-level share targets"
		local entry = root:CreateCheckbox(label, function()
			return questFilters.hideLowLevel == true
		end, function()
			questFilters.toggleLowLevel()
		end)
		entry:SetTooltip(function(tooltip)
			tooltip:SetText(label)
			tooltip:AddLine(
				"Hide quests when the only differences are missing players below the listed minimum. WoW still decides who can accept a share.",
				1,
				1,
				1,
				true
			)
		end)
	end
	root:CreateDivider()
	root:CreateTitle("Sort by")
	for _, option in ipairs({ { "smart", "Smart" }, { "title", "Title A–Z" } }) do
		local mode, label = option[1], option[2]
		root:CreateRadio(label, function()
			return sortMode == mode
		end, function()
			if selectSort then
				selectSort(mode)
			end
		end):SetEnabled(selectSort ~= nil)
	end
	root:CreateDivider()
	root:CreateTitle("Objective progress")
	for _, option in ipairs({
		{ "anyone", "When anyone finishes", "Show remaining counts when any party member finishes an objective." },
		{
			"self",
			"When I finish",
			"Hide objective rows, including your own, until you finish that objective. Missing-quest and readiness/completion notices stay visible.",
		},
		{
			"always",
			"Always",
			"Show everyone's counts on shared objectives while anyone still needs progress, even when nobody has finished.",
		},
	}) do
		local mode, label, description = option[1], option[2], option[3]
		local entry = root:CreateRadio(label, function()
			return (ignoreActions.objectiveProgress or "anyone") == mode
		end, function()
			if ignoreActions.onObjectiveProgress then
				ignoreActions.onObjectiveProgress(mode)
			end
		end)
		entry:SetEnabled(ignoreActions.onObjectiveProgress ~= nil)
		entry:SetTooltip(function(tooltip)
			tooltip:SetText(label)
			tooltip:AddLine(description, 1, 1, 1, true)
		end)
	end
	if ignoreActions.onIgnoreMissing then
		root:CreateDivider()
		root:CreateButton("Ignore current missing quests (" .. (ignoreActions.missingCount or 0) .. ")", function()
			ignoreActions.onIgnoreMissing()
		end):SetEnabled((ignoreActions.missingCount or 0) > 0)
	end
end

local function lockTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(QWF.db.panelLocked == false and "Lock panel" or "Unlock to move and resize")
	GameTooltip:Show()
end

local function createPanel()
	QWF.db.collapsedQuests = type(QWF.db.collapsedQuests) == "table" and QWF.db.collapsedQuests or {}
	panel = CreateFrame("Frame", "QuestWithFriendsPanel", UIParent, "BackdropTemplate")
	-- Saved offsets were recorded at the saved scale, so apply it before anchoring.
	panel:SetScale(QWF.Appearance.get("panelScale") / 100)
	panel:SetSize(DEFAULT_WIDTH, 78)
	local position = QWF.db.panelPosition
	if type(position) == "table" and finite(position.x) and finite(position.y) then
		panel:SetPoint("TOPLEFT", UIParent, "TOPLEFT", position.x, position.y)
	else
		panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -36, -180)
	end
	panel:SetFrameStrata("MEDIUM")
	applyBackdrop()
	panel:SetMovable(true)
	panel:SetResizable(true)
	panel:SetClampedToScreen(true)
	panel.header = CreateFrame("Frame", nil, panel)
	panel.header:SetPoint("TOPLEFT", 4, -4)
	panel.header:SetPoint("TOPRIGHT", -4, -4)
	panel.header:SetHeight(30)
	panel.header:EnableMouse(true)
	panel.header:RegisterForDrag("LeftButton")
	panel.header:SetScript("OnDragStart", function()
		if QWF.db.panelLocked == false then
			panel.filter:CloseMenu()
			savePosition()
			moving = true
			panel:StartMoving()
		end
	end)
	panel.header:SetScript("OnDragStop", function()
		if moving then
			finishLayout()
			reflow()
		end
	end)
	panel:SetScript("OnSizeChanged", function()
		if not layoutBusy and reflow then
			reflow()
		end
	end)
	panel:RegisterEvent("DISPLAY_SIZE_CHANGED")
	panel:RegisterEvent("UI_SCALE_CHANGED")
	panel:SetScript("OnEvent", function()
		if reflow then
			reflow()
		end
	end)

	local heading = themedText(panel, "normal", "LEFT")
	heading:SetPoint("LEFT", panel, "TOPLEFT", PANEL_INSET, -CONTROL_INSET - 12)
	heading:SetText(QWF.title or "Quest With Friends")
	heading:SetTextColor(0.94, 0.95, 0.97)
	panel.heading = heading

	panel.filter = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
	panel.filter:SetSize(92, 24)
	panel.filter:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -CONTROL_INSET, -CONTROL_INSET)
	panel.filter:OverrideText("View")
	panel.filter:SetupMenu(generateFilterMenu)
	panel:SetScript("OnHide", function(self)
		self.filter:CloseMenu()
		finishLayout()
	end)

	panel.status = themedText(panel, "highlight", "LEFT")
	panel.status:SetPoint("TOPLEFT", PANEL_INSET, -STATUS_Y)
	panel.status:SetWidth(DEFAULT_WIDTH - 2 * PANEL_INSET)

	panel.scope = themedText(panel, "small", "LEFT")
	panel.scope:SetPoint("TOPLEFT", PANEL_INSET, -STATUS_Y - 18)
	panel.scope:SetWidth(DEFAULT_WIDTH - 2 * PANEL_INSET)
	panel.scope:SetTextColor(0.72, 0.78, 0.85)

	panel.updating = CreateFrame("Frame", nil, panel)
	panel.updating:SetSize(UPDATING_WIDTH, 15)
	panel.updating:EnableMouse(true)
	local updatingText = themedText(panel.updating, "small", "RIGHT")
	updatingText:SetAllPoints()
	updatingText:SetTextColor(0.72, 0.78, 0.85)
	updatingText:SetText("Updating")
	panel.updating:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Updating quest data")
		GameTooltip:AddLine("Showing the last complete snapshots while new data arrives.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	panel.updating:SetScript("OnLeave", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)
	panel.updating:SetScript("OnHide", panel.updating:GetScript("OnLeave"))

	panel.lock = CreateFrame("Button", nil, panel)
	panel.lock:SetSize(24, 24)
	panel.lock:SetPoint("RIGHT", panel.filter, "LEFT", -4, 0)
	panel.lock.icon = panel.lock:CreateTexture(nil, "ARTWORK")
	panel.lock.icon:SetSize(20, 20)
	panel.lock.icon:SetPoint("CENTER")
	panel.lock.icon:SetTexture((QWF.assetPath or "Interface\\AddOns\\QuestWithFriends\\Media\\") .. "PanelLock")
	local lockHighlight = panel.lock:CreateTexture(nil, "HIGHLIGHT")
	lockHighlight:SetAllPoints()
	lockHighlight:SetColorTexture(1, 1, 1, 0.08)
	heading:SetPoint("RIGHT", panel.lock, "LEFT", -8, 0)
	heading:SetWordWrap(false)
	panel.lock:RegisterForClicks("LeftButtonUp")
	panel.lock:SetScript("OnClick", function()
		panel.filter:CloseMenu()
		local locked = QWF.db.panelLocked == false
		if onLock then
			onLock(locked)
		else
			QWF.Panel.setLocked(locked)
		end
	end)
	panel.lock:SetScript("OnEnter", lockTooltip)
	panel.lock:SetScript("OnLeave", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)
	panel.lock:SetScript("OnHide", panel.lock:GetScript("OnLeave"))
	panel.hint = themedText(panel, "small", "LEFT")
	panel.hint:SetTextColor(0.72, 0.78, 0.85)
	panel.hint:SetText("Drag header or corner")

	panel.scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	panel.scroll.scrollBarHideable = true
	panel.content = CreateFrame("Frame", nil, panel.scroll)
	panel.content:SetSize(DEFAULT_WIDTH, 1)
	panel.scroll:SetScrollChild(panel.content)
	panel.scroll:EnableMouseWheel(true)
	panel.scroll:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(clamp(self:GetVerticalScroll() - delta * 36, 0, panel.scrollRange or 0))
	end)

	panel.resize = CreateFrame("Button", nil, panel)
	panel.resize:SetSize(20, 20)
	panel.resize:SetPoint("BOTTOMRIGHT", -4, 4)
	panel.resize:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	panel.resize:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	panel.resize:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	panel.resize:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" and QWF.db.panelLocked == false then
			panel.filter:CloseMenu()
			savePosition()
			resizing = true
			panel:StartSizing("BOTTOMRIGHT")
		end
	end)
	panel.resize:SetScript("OnMouseUp", function()
		if resizing then
			finishLayout()
			reflow()
		end
	end)
	panel.resize:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Drag to resize")
		GameTooltip:AddLine(
			"Sets the width and maximum height. Lock the panel to shrink it to fit its contents.",
			1,
			1,
			1,
			true
		)
		GameTooltip:Show()
	end)
	panel.resize:SetScript("OnLeave", function(self)
		if GameTooltip:IsOwned(self) then
			GameTooltip:Hide()
		end
	end)
	panel.resize:SetScript("OnHide", panel.resize:GetScript("OnLeave"))
end

local function hideTooltip(self)
	if GameTooltip:IsOwned(self) then
		GameTooltip:Hide()
	end
end

local function allPlayersReady(differences)
	local ready = {}
	for _, difference in ipairs(differences) do
		if not difference.informational and difference.reason == "ready" then
			ready[difference.player] = true
		end
	end
	for _, difference in ipairs(differences) do
		-- Ready players can also have spare-item rows, so check players rather than rows.
		if not difference.informational and not ready[difference.player] then
			return false
		end
	end
	return next(ready) ~= nil
end

local function collapsedSummary(group)
	local players, count, reason = {}, 0, nil
	local tracked = {}
	for _, difference in ipairs(group.differences) do
		tracked[difference.player] = true
		if not difference.informational then
			if not players[difference.player] then
				players[difference.player] = true
				count = count + 1
			end
			if reason == nil then
				reason = difference.reason
			end
			if difference.reason ~= reason or difference.kind == "ahead" then
				reason = false
			end
		end
	end
	if count == 0 then
		for _ in pairs(tracked) do
			count = count + 1
		end
		return count .. " tracking", styles.progress.color
	end
	if reason == "missing" then
		if group.shareQuestID and group.shareLevelLimited then
			return count .. " below listed level", styles.missing.color
		end
		return count .. " missing", styles.missing.color
	elseif reason == "active" or reason == "objective" then
		return count .. " need" .. (count == 1 and "s" or "") .. " progress", styles.needs.color
	elseif allPlayersReady(group.differences) then
		return count .. " ready", styles.ready.color
	end
	return count .. " affected", { 0.72, 0.78, 0.85 }
end

local function setQuestHeading(row, group, collapsed, y, width)
	if not row.toggleButton then
		local button = CreateFrame("Button", nil, panel.content)
		row.toggleButton = button
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		local highlight = button:CreateTexture(nil, "HIGHLIGHT")
		highlight:SetAllPoints()
		highlight:SetColorTexture(1, 1, 1, 0.06)
		button.indicator = button:CreateTexture(nil, "OVERLAY")
		button.indicator:SetPoint("LEFT", button, "LEFT", 0, 2)
		button.indicator:SetSize(12, 12)
		button.indicator:SetTexture((QWF.assetPath or "Interface\\AddOns\\QuestWithFriends\\Media\\") .. "QuestToggle")
		button.indicator:SetVertexColor(0.72, 0.79, 0.88)
		button.summary = themedText(button, "small", "RIGHT")
		button.summary:SetPoint("RIGHT", 0, 0)
		button.summary:SetWordWrap(false)
		button:SetScript("OnClick", function(self, mouseButton)
			if mouseButton == "RightButton" then
				local id = not isPreview and getAbandonQuestID and row.groupID and getAbandonQuestID(row.groupID)
				local onIgnore = not isPreview and ignoreActions.onIgnore
				local onRestore = not isPreview and ignoredView and ignoreActions.onRestore
				if (id and abandonQuest) or onIgnore or onRestore then
					hideTooltip(self)
					local groupID, onAbandon, session = row.groupID, abandonQuest, ignoreActions.ignoreSession
					MenuUtil.CreateContextMenu(self, function(_, root)
						root:CreateTitle(row.title)
						local function valid()
							return not isPreview
								and panel:IsShown()
								and self:IsShown()
								and row.groupID == groupID
								and ignoreActions.ignoreSession == session
						end
						if onRestore then
							root:CreateButton("Restore quest", function()
								if valid() and ignoredView and ignoreActions.onRestore then
									ignoreActions.onRestore(groupID)
								end
							end)
						elseif onIgnore then
							root:CreateButton("Ignore quest", function()
								if valid() and not ignoredView and ignoreActions.onIgnore then
									ignoreActions.onIgnore(groupID)
								end
							end)
						end
						if id and onAbandon then
							root:CreateButton("Abandon quest…", function()
								if
									not isPreview
									and panel:IsShown()
									and self:IsShown()
									and row.groupID == groupID
									and abandonQuest == onAbandon
								then
									onAbandon(id)
								end
							end)
						end
					end)
				end
				return
			end
			if row.groupID and not ignoredView then
				local saved = collapsedQuests
				saved[row.groupID] = saved[row.groupID] ~= true or nil
				redraw()
			end
		end)
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(row.title)
			GameTooltip:AddLine(row.summaryText, 1, 1, 1, true)
			GameTooltip:AddLine(
				ignoredView and "Ignored until restored or you leave the party"
					or (row.collapsed and "Click to expand" or "Click to collapse"),
				1,
				1,
				1,
				true
			)
			if
				not isPreview
				and (
					ignoreActions.onIgnore
					or ignoreActions.onRestore
					or (abandonQuest and getAbandonQuestID and getAbandonQuestID(row.groupID))
				)
			then
				GameTooltip:AddLine("Right-click for quest actions", 1, 1, 1, true)
			end
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", hideTooltip)
		button:SetScript("OnHide", hideTooltip)
	end
	local button = row.toggleButton
	row.groupID, row.title, row.collapsed = group.questID, group.title, collapsed
	local summary, color = collapsedSummary(group)
	row.summaryText = group.ignored and "Hidden from your quest comparisons" or summary
	button:ClearAllPoints()
	if button:GetParent() ~= row:GetParent() then
		button:SetParent(row:GetParent())
	end
	button:SetPoint("TOPLEFT", row:GetParent(), "TOPLEFT", 15, -y)
	button:SetSize(width + 16, 20)
	button.indicator:SetShown(not ignoredView)
	button.indicator:SetRotation(collapsed and 0 or -math.pi / 2)
	local summaryWidth = 0
	if collapsed then
		button.summary:SetText(summary)
		button.summary:SetTextColor(unpack(color))
		summaryWidth = math.min(130, button.summary:GetStringWidth())
		button.summary:SetWidth(summaryWidth)
		button.summary:Show()
	else
		button.summary:Hide()
	end
	row:SetWidth(width - (collapsed and summaryWidth + 8 or 0))
	button:Show()
end

local function addRow(text, y, kind, questID, group, collapsed, parent, availableWidth)
	activeRows = activeRows + 1
	local row = rows[activeRows]
	if not row then
		row = themedText(parent, "small", "LEFT")
		row:SetJustifyV("TOP")
		row:SetWordWrap(true)
		rows[#rows + 1] = row
	end
	if row:GetParent() ~= parent then
		row:SetParent(parent)
	end
	row.questID = questID
	row.restoreID = group and group.ignored and group.questID or nil
	row.shareLevelLimited = group and group.shareLevelLimited or nil
	if questID and not row.shareButton then
		row.shareButton = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		row.shareButton:SetSize(52, 20)
		row.shareButton:SetText("Share")
		row.shareButton:RegisterForClicks("LeftButtonUp")
		row.shareButton:SetScript("OnClick", function()
			if row.restoreID and ignoreActions.onRestore and not isPreview then
				ignoreActions.onRestore(row.restoreID)
			elseif row.questID and shareQuest and not isPreview then
				shareQuest(row.questID)
			end
		end)
		row.shareButton:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(row.restoreID and "Restore quest" or "Share quest")
			GameTooltip:AddLine(
				row.restoreID and "Include this quest in comparisons again."
					or isPreview and not isScreenshot and "Sample quest only. Sharing is disabled in preview."
					or "Offers this quest to the party. WoW determines who can accept it.",
				1,
				1,
				1,
				true
			)
			if not row.restoreID and row.shareLevelLimited then
				GameTooltip:AddLine("All known share targets are below the listed minimum level.", 1, 0.82, 0.55, true)
			end
			GameTooltip:Show()
		end)
		row.shareButton:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)
		row.shareButton:SetScript("OnHide", function(self)
			if GameTooltip:IsOwned(self) then
				GameTooltip:Hide()
			end
		end)
	end
	local style = styles[kind]
	if style and not row.icon then
		row.icon = parent:CreateTexture(nil, "OVERLAY")
		row.icon:SetSize(14, 14)
	end
	if style then
		if row.icon:GetParent() ~= parent then
			row.icon:SetParent(parent)
		end
		row.icon:ClearAllPoints()
		row.icon:SetPoint("TOPLEFT", parent, "TOPLEFT", DETAIL_X - 18, -y + 2)
		row.icon:SetTexture(style.icon)
		row.icon:SetDesaturated(not style.nativeIconColor)
		if style.nativeIconColor then
			row.icon:SetVertexColor(1, 1, 1)
		else
			row.icon:SetVertexColor(unpack(style.color))
		end
		row.icon:Show()
	end
	local x = group and 31 or (style and DETAIL_X or 15)
	local width = availableWidth - x - 15 - (row.restoreID and 72 or (questID and 60 or 0))
	row:SetWidth(width)
	row:SetWordWrap(not group)
	if questID then
		if row.shareButton:GetParent() ~= parent then
			row.shareButton:SetParent(parent)
		end
		row.shareButton:ClearAllPoints()
		row.shareButton:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -15, -y)
		-- Screenshot controls look live, but the click handler still rejects sample quests.
		row.shareButton:SetText(row.restoreID and "Restore" or "Share")
		row.shareButton:SetSize(row.restoreID and 60 or 52, 20)
		row.shareButton:SetEnabled(not isPreview or isScreenshot)
		row.shareButton:Show()
	end
	row:SetPoint("TOPLEFT", x, -y - (group and 3 or 0))
	row:SetText(text)
	if group then
		setQuestHeading(row, group, collapsed, y, width)
	end
	if style then
		row:SetTextColor(unpack(style.color))
	elseif kind == "muted" then
		row:SetTextColor(0.72, 0.78, 0.85)
	else
		row:SetTextColor(0.94, 0.95, 0.97)
	end
	row:Show()
	local height = math.max(group and 20 or 15, row:GetStringHeight() + (group and 5 or 0))
	if group then
		-- Larger text sizes need a taller click target than the default heading row.
		row.toggleButton:SetHeight(height)
	end
	return y + height + (kind == "quest" and 2 or 3)
end

function QWF.Panel.hide()
	if panel then
		panel:Hide()
	end
end

local connectionNotices = {
	waiting = {
		style = "noticeInfo",
		label = "Waiting for quest snapshot · /qwf to refresh",
		title = "Waiting for quest snapshot",
		help = "This player's quests have not arrived yet. They usually arrive on their own; type /qwf to request them again.",
	},
	refreshing = {
		style = "noticeInfo",
		label = "Refreshing · showing last snapshot",
		title = "Refreshing quest data",
		help = "The last complete snapshot stays visible while new data arrives. No action needed.",
	},
	native = {
		style = "noticeInfo",
		label = "Limited Blizzard quest data · install QWF for full comparison",
		title = "Limited quest data",
		help = "Only Blizzard's limited quest data is available for this player. "
			.. "They need Quest With Friends installed and enabled for a full comparison.",
	},
	offline = {
		style = "noticeInfo",
		label = "Offline · sync resumes when online",
		title = "Player offline",
		help = "Sync resumes automatically when this player reconnects. No action needed.",
	},
	stale = {
		style = "noticeAttention",
		label = "Quest data stale · /qwf to refresh",
		title = "Quest data may be out of date",
		help = "No recent update has arrived from this player, so the last snapshot is shown. Type /qwf to refresh.",
	},
	unknown = {
		style = "noticeAttention",
		label = "Quest With Friends not detected",
		title = "Addon not detected",
		help = "This player's quests are unknown. They need Quest With Friends installed and enabled to compare quests.",
	},
	incompatible = {
		style = "noticeAction",
		label = "Incompatible addon protocol · update addon",
		title = "Incompatible addon version",
		help = "You and this player have versions of Quest With Friends that cannot sync. "
			.. "Update the addon on both sides to compare quests.",
	},
	oversized = {
		style = "noticeAction",
		label = "Quest log too large to share · status unknown",
		title = "Quest log too large",
		help = "This player's quest log is too large to share. They need to abandon some quests until it fits.",
		selfHelp = "Your quest log is too large to share with the party. Abandon some quests until it fits.",
	},
}
local unknownNotice = {
	style = "noticeAttention",
	label = "Quest status unknown · /qwf to refresh",
	title = "Quest status unknown",
	help = "This player's quest status could not be determined. Type /qwf to refresh.",
}

local function setNoticeTooltip(row, notice, player, y, height)
	if not row.noticeHover then
		local hover = CreateFrame("Frame", nil, panel)
		row.noticeHover = hover
		hover:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.title)
			GameTooltip:AddLine(self.help, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		hover:SetScript("OnLeave", hideTooltip)
		hover:SetScript("OnHide", hideTooltip)
		-- Hover only: clicks keep passing through the panel to the game world.
		hover:EnableMouse(true)
		hover:SetMouseClickEnabled(false)
	end
	local hover = row.noticeHover
	hover.title = notice.title
	hover.help = player == "You" and notice.selfHelp or notice.help
	hover:ClearAllPoints()
	hover:SetPoint("TOPLEFT", panel, "TOPLEFT", DETAIL_X - 18, -y)
	hover:SetSize(row:GetWidth() + 18, height)
	hover:Show()
end

local labels = {
	missing = "Missing",
	active = "Still in progress",
	ready = "Ready to turn in",
	completed = "Completed",
}

local function differenceStatus(difference)
	local objective = difference.objective
	local text = labels[difference.reason] or "Status unknown"
	if difference.shareMinimumLevel then
		text = text .. " · Level " .. difference.shareLevel .. " (min. " .. difference.shareMinimumLevel .. ")"
	elseif objective then
		local have = objective.spare ~= nil and math.min(objective.have, objective.need) or objective.have
		text = objective.text .. " " .. have .. "/" .. objective.need
		if objective.spare and objective.spare > 0 then
			text = text .. " · " .. objective.spare .. " spare"
		end
	end
	return text
end

function QWF.Panel.show(groups, complete, zoneFilter, onToggle, onShare, notices, filters, presentation)
	presentation = presentation or {}
	local viewChanged = ignoredView ~= (presentation.ignoredView == true)
	ignoredView = presentation.ignoredView == true
	ignoreActions = presentation
	local previewChanged = isPreview ~= (presentation.preview == true)
		or isScreenshot ~= (presentation.screenshot == true)
		or previewScenario ~= presentation.scenario
	previewScenario = presentation.scenario
	isPreview = presentation.preview == true
	isScreenshot = isPreview and presentation.screenshot == true
	local showPreviewNotice = isPreview and not isScreenshot
	stopPreview = presentation.onStop
	sortMode = presentation.sortMode or "smart"
	selectSort = presentation.onSort
	redraw = function()
		QWF.Panel.show(groups, complete, zoneFilter, onToggle, onShare, notices, filters, presentation)
	end
	toggleFilter = onToggle
	currentZoneOnly = zoneFilter == true
	questFilters = filters or {}
	shareQuest = onShare
	getAbandonQuestID = presentation.getAbandonQuestID
	abandonQuest = presentation.onAbandon
	if not panel then
		createPanel()
	end
	panel.heading:SetText(isScreenshot and "Quest With Friends" or QWF.title or "Quest With Friends")
	if previewChanged or viewChanged then
		panel.scroll:SetVerticalScroll(0)
		groupOffsets = {}
	end
	collapsedQuests = presentation.collapsedQuests or QWF.db.collapsedQuests
	panel.scope:SetShown(not ignoredView)
	panel.scope:SetText(ignoredView and "" or scopeText())
	local updating = not isPreview and not ignoredView and presentation.updating == true
	local comparisonKnown = complete or (updating and #(notices or {}) == 0)
	local hasDifferences = presentation.hasDifferences
	if hasDifferences == nil then
		hasDifferences = #groups > 0
	end
	panel.updating:SetShown(updating)
	panel.filter:GenerateMenu()
	setThemedFont(panel.status, showPreviewNotice and "small" or "highlight", "LEFT")
	if ignoredView then
		panel.status:SetText("Ignored quests (" .. #groups .. ")")
		panel.status:SetTextColor(0.72, 0.78, 0.85)
	elseif showPreviewNotice then
		panel.status:SetText("Preview · Sample party data")
		panel.status:SetTextColor(0.72, 0.78, 0.85)
	elseif not hasDifferences and comparisonKnown then
		panel.status:SetText("Party in sync")
		panel.status:SetTextColor(0.52, 0.87, 0.62)
	else
		panel.status:SetText(comparisonKnown and "Party out of sync" or "Party status incomplete")
		panel.status:SetTextColor(0.98, 0.73, 0.40)
	end
	onLock = presentation.onLock
	if not isPreview then
		-- Batch identity distinguishes another ignore from a routine comparison refresh.
		if undoBatch ~= presentation.undoBatch then
			undoBatch = presentation.undoBatch
			undoExpiresAt = undoBatch and (GetTime() + UNDO_DURATION) or nil
		end
		if (presentation.undoCount or 0) == 0 then
			undoExpiresAt = nil
		end
	end
	if undoExpiresAt and GetTime() >= undoExpiresAt then
		undoExpiresAt = nil
	end
	panel:SetScript("OnUpdate", undoExpiresAt and function(_, elapsed)
		local action = panel.sessionAction
		if not isPreview and not ignoredView and action and action:IsShown() and action:IsMouseMotionFocus() then
			undoExpiresAt = undoExpiresAt + elapsed
		end
		if GetTime() >= undoExpiresAt then
			undoExpiresAt = nil
			panel:SetScript("OnUpdate", nil)
			redraw()
		end
	end or nil)
	local showSessionAction = not isPreview
		and ((ignoredView and #groups > 0) or (not ignoredView and undoExpiresAt ~= nil))
	if showSessionAction and not panel.sessionAction then
		panel.sessionAction = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		panel.sessionAction:SetSize(85, 22)
		panel.sessionAction:SetScript("OnClick", function()
			if ignoredView and ignoreActions.onRestore then
				ignoreActions.onRestore()
			elseif ignoreActions.onUndo then
				ignoreActions.onUndo()
			end
		end)
		panel.sessionText = themedText(panel, "small", "LEFT")
		panel.sessionText:SetTextColor(0.72, 0.78, 0.85)
	end
	if panel.sessionAction then
		panel.sessionAction:SetShown(showSessionAction)
		panel.sessionText:SetShown(showSessionAction and not ignoredView)
		panel.sessionAction:SetText(ignoredView and "Restore all" or "Undo")
		local undoCount = presentation.undoCount or 0
		panel.sessionText:SetText(
			undoCount .. (undoCount == 1 and " quest difference ignored" or " quest differences ignored")
		)
	end
	if showPreviewNotice and stopPreview then
		if not panel.stopPreview then
			panel.stopPreview = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
			panel.stopPreview:SetSize(100, 22)
			panel.stopPreview:SetText("End preview")
			panel.stopPreview:RegisterForClicks("LeftButtonUp")
			panel.stopPreview:SetScript("OnClick", function()
				if stopPreview then
					stopPreview()
				end
			end)
		end
		panel.stopPreview:Show()
	elseif panel.stopPreview then
		panel.stopPreview:Hide()
	end
	reflow = function()
		if layoutBusy then
			return
		end
		layoutBusy = true
		local scroll = panel.scroll:GetVerticalScroll()
		-- Anchor to a quest, not an absolute offset, when Smart sorting moves groups.
		local anchorID, anchorDelta
		if scroll > 0 then
			for _, offset in ipairs(groupOffsets) do
				if offset.y <= scroll then
					anchorID, anchorDelta = offset.id, scroll - offset.y
				end
			end
		end
		local unlocked = QWF.db.panelLocked == false
		local screenWidth, screenHeight = screenSize()
		local saved = type(QWF.db.panelSize) == "table" and QWF.db.panelSize or {}
		local width = resizing and panel:GetWidth() or (finite(saved.width) and saved.width or DEFAULT_WIDTH)
		width = clamp(width, math.min(MIN_WIDTH, screenWidth), screenWidth)
		local ceiling = resizing and panel:GetHeight() or (finite(saved.height) and saved.height or DEFAULT_HEIGHT)
		panel:SetWidth(width)
		panel.status:ClearAllPoints()
		local footer = unlocked and 24 or 8
		if showPreviewNotice then
			local noticeX = PANEL_INSET + (stopPreview and panel.stopPreview:GetWidth() + 8 or 0)
			panel.status:SetWidth(math.max(1, width - noticeX - (unlocked and 30 or PANEL_INSET)))
			local noticeHeight = panel.status:GetStringHeight()
			local footerCenter = 8 + math.max(22, noticeHeight) / 2
			footer = math.max(35, noticeHeight + 16)
			if stopPreview then
				panel.stopPreview:ClearAllPoints()
				panel.stopPreview:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", PANEL_INSET, footerCenter - 11)
				panel.status:SetPoint("LEFT", panel.stopPreview, "RIGHT", 8, 0)
			else
				panel.status:SetPoint("LEFT", panel, "BOTTOMLEFT", PANEL_INSET, footerCenter)
			end
		else
			panel.status:SetWidth(width - 2 * PANEL_INSET - (ignoredView and showSessionAction and 93 or 0))
			panel.status:SetPoint("TOPLEFT", PANEL_INSET, -STATUS_Y)
		end
		-- Reserve activity space even when idle so routine updates never rewrap the scope or move quest rows.
		panel.scope:SetWidth(width - 2 * PANEL_INSET - (isPreview and 0 or UPDATING_WIDTH + UPDATING_GAP))
		local scopeY = STATUS_Y + (showPreviewNotice and 0 or math.max(15, panel.status:GetStringHeight()) + 3)
		panel.scope:ClearAllPoints()
		panel.scope:SetPoint("TOPLEFT", PANEL_INSET, -scopeY)
		panel.updating:ClearAllPoints()
		panel.updating:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PANEL_INSET, -scopeY)
		local headerHeight = scopeY
			+ (ignoredView and 0 or math.max(15, panel.scope:GetStringHeight()))
			+ HEADER_BODY_GAP
		if showSessionAction and ignoredView then
			panel.sessionAction:ClearAllPoints()
			panel.sessionAction:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PANEL_INSET, -STATUS_Y)
			headerHeight = math.max(headerHeight, STATUS_Y + 22 + HEADER_BODY_GAP)
		elseif showSessionAction then
			panel.sessionText:ClearAllPoints()
			panel.sessionText:SetPoint("TOPLEFT", PANEL_INSET, -headerHeight - 4)
			panel.sessionText:SetWidth(width - 2 * PANEL_INSET - 93)
			panel.sessionAction:ClearAllPoints()
			panel.sessionAction:SetPoint("TOPRIGHT", -PANEL_INSET, -headerHeight)
			headerHeight = headerHeight + math.max(22, panel.sessionText:GetStringHeight() + 4) + 6
		end
		panel.lock:Show()
		panel.lock.icon:SetTexCoord(unlocked and 0.5 or 0, unlocked and 1 or 0.5, 0, 1)
		if unlocked then
			panel.lock.icon:SetVertexColor(0.98, 0.73, 0.40)
		else
			panel.lock.icon:SetVertexColor(0.72, 0.79, 0.88)
		end
		if GameTooltip:IsShown() and GameTooltip:IsOwned(panel.lock) then
			lockTooltip(panel.lock)
		end
		panel.hint:SetShown(unlocked)
		panel.resize:SetShown(unlocked)
		panel.header:EnableMouse(unlocked)
		if unlocked then
			panel.hint:ClearAllPoints()
			panel.hint:SetPoint("TOPLEFT", 15, -headerHeight - 4)
			panel.hint:SetWidth(width - 30)
			headerHeight = headerHeight + 28
		end
		local function draw(bodyWidth)
			for _, row in ipairs(rows) do
				row:Hide()
				row:ClearAllPoints()
				row.questID, row.groupID = nil, nil
				if row.toggleButton then
					row.toggleButton:Hide()
				end
				if row.icon then
					row.icon:Hide()
				end
				if row.shareButton then
					row.shareButton:Hide()
				end
				if row.noticeHover then
					row.noticeHover:Hide()
				end
			end
			activeRows = 0
			local pinned = headerHeight
			for _, notice in ipairs(notices or {}) do
				local top, details = pinned, connectionNotices[notice.reason] or unknownNotice
				local text = playerRowText(notice.player, details.label)
				pinned = addRow(text, top, details.style, nil, nil, nil, panel, width)
				setNoticeTooltip(rows[activeRows], details, notice.player, top, pinned - top)
			end
			if #(notices or {}) > 0 then
				pinned = pinned + 3
			end
			local y = 0
			if ignoredView and #groups == 0 then
				y = addRow("No ignored quests.", y, "muted", nil, nil, nil, panel.content, bodyWidth)
			end
			groupOffsets = {}
			for _, group in ipairs(groups) do
				groupOffsets[#groupOffsets + 1] = { id = group.questID, y = y }
				local collapsed = not group.ignored and collapsedQuests[group.questID] == true
				local questID = group.ignored and group.questID or ((onShare or isPreview) and group.shareQuestID)
				y = addRow(group.title, y, "quest", questID, group, collapsed, panel.content, bodyWidth)
				if not collapsed then
					for _, difference in ipairs(group.differences) do
						y = addRow(
							playerRowText(difference.player, differenceStatus(difference)),
							y,
							difference.reason == "ready" and "ready" or difference.kind,
							nil,
							nil,
							nil,
							panel.content,
							bodyWidth
						)
					end
				end
				y = y + 3
			end
			return pinned, y
		end
		local pinned, contentHeight = draw(width)
		-- Notices may raise the effective ceiling without changing the saved allowance.
		local minimum = math.min(screenHeight, math.max(MIN_HEIGHT, pinned + MIN_QUEST_HEIGHT + footer))
		ceiling = clamp(ceiling, minimum, screenHeight)
		-- Match the scroll child's one-pixel minimum so an empty body has no native scroll range.
		local height = unlocked and ceiling or math.min(ceiling, pinned + math.max(1, contentHeight) + footer)
		local viewport = math.max(1, height - pinned - footer)
		local overflow = contentHeight > viewport
		local scrollBar = panel.scroll.ScrollBar
		local controlWidth =
			math.max(scrollBar:GetWidth(), scrollBar.ScrollUpButton:GetWidth(), scrollBar.ScrollDownButton:GetWidth())
		local gutter = overflow and (controlWidth + SCROLLBAR_GAP) or 0
		if overflow then
			-- Only overflowing lists give up text width to the native scrollbar.
			pinned, contentHeight = draw(width - gutter)
		end
		local scale = panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local left = panel:GetLeft() - UIParent:GetLeft() / scale
		local top = panel:GetTop() - UIParent:GetTop() / scale
		panel:SetResizeBounds(
			math.min(MIN_WIDTH, screenWidth),
			minimum,
			math.max(math.min(MIN_WIDTH, screenWidth), screenWidth - math.max(0, left)),
			math.max(minimum, screenHeight + math.min(0, top))
		)
		panel:SetHeight(height)
		panel.content:SetSize(width - gutter, math.max(1, contentHeight))
		panel.scroll:ClearAllPoints()
		panel.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -pinned)
		panel.scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -gutter, footer)
		-- Center the wider arrow buttons on the slider while aligning their outer edge.
		local scrollRight = CONTROL_INSET + (controlWidth - scrollBar:GetWidth()) / 2
		scrollBar:ClearAllPoints()
		scrollBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -scrollRight, -pinned - scrollBar.ScrollUpButton:GetHeight())
		scrollBar:SetPoint(
			"BOTTOMRIGHT",
			panel,
			"BOTTOMRIGHT",
			-scrollRight,
			footer + scrollBar.ScrollDownButton:GetHeight()
		)
		scrollBar:SetShown(overflow)
		panel.scrollRange = math.max(0, contentHeight - viewport)
		for _, offset in ipairs(groupOffsets) do
			if offset.id == anchorID then
				scroll = offset.y + anchorDelta
				break
			end
		end
		scroll = clamp(scroll, 0, panel.scrollRange)
		panel.scroll.ScrollBar:SetMinMaxValues(0, panel.scrollRange)
		panel.scroll:SetVerticalScroll(scroll)
		panel.scroll.ScrollBar:SetValue(scroll)
		if not moving and not resizing then
			savePosition()
		end
		layoutBusy = false
		if presentation.onObjectiveRows then
			local diagnostics = {}
			for _, group in ipairs(groups) do
				for index, difference in ipairs(group.differences) do
					local objective = difference.objective
					if objective then
						diagnostics[#diagnostics + 1] = {
							questID = group.questID,
							rowIndex = index,
							player = difference.player,
							kind = difference.kind,
							reason = difference.reason,
							text = difference.player .. ": " .. differenceStatus(difference),
							have = objective.have,
							need = objective.need,
							spare = objective.spare,
							result = collapsedQuests[group.questID] == true and "quest_collapsed" or "rendered",
						}
					end
				end
			end
			presentation.onObjectiveRows(diagnostics)
		end
	end
	reflow()
	panel:Show()
end
