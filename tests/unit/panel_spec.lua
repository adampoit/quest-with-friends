describe("Quest With Friends panel", function()
	local panel, buttons, fontStrings, textures, panelFontCount
	local contextMenu, originalMenuUtil
	local now, originalGetTime

	local NAME_COLOR, YOU_COLOR = "|cffccc4b8", "|cffffffff"

	local function plain(text)
		return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end

	local function widget()
		local w = {}
		function w:SetSize(width, height)
			self.size = { width, height }
			self.width, self.height = width, height
			if self.OnSizeChanged then
				self.OnSizeChanged(self, width, height)
			end
		end
		function w:SetParent(parent)
			self.parent = parent
		end
		function w:GetParent()
			return self.parent
		end
		function w:GetEffectiveScale()
			return self.scale or 1
		end
		function w:SetScale(scale)
			self.scale = scale
		end
		function w:GetScale()
			return self.scale or 1
		end
		function w:GetWidth()
			return self.width
		end
		function w:GetHeight()
			return self.height
		end
		function w:RegisterEvent(...) end
		function w:SetResizable(value)
			self.resizable = value
		end
		function w:SetResizeBounds(...)
			self.bounds = { ... }
		end
		function w:StartSizing(corner)
			self.sizing = corner
		end
		function w:EnableMouseWheel(value)
			self.mouseWheel = value
		end
		function w:SetScrollChild(child)
			self.scrollChild = child
		end
		function w:GetVerticalScroll()
			return self.scroll or 0
		end
		function w:GetVerticalScrollRange()
			local top = self.points.TOPLEFT[4]
			local bottom = self.points.BOTTOMRIGHT[4]
			local viewport = self.parent:GetHeight() + top - bottom
			return math.max(0, self.scrollChild:GetHeight() - viewport)
		end
		function w:SetVerticalScroll(value)
			self.scroll = value
		end
		function w:SetMinMaxValues(low, high)
			self.range = { low, high }
		end
		function w:SetValue(value)
			self.value = value
		end
		function w:GetValue()
			return self.value or 0
		end
		function w:SetNormalTexture(...) end
		function w:SetHighlightTexture(...) end
		function w:SetPushedTexture(...) end
		function w:GetScript(event)
			return self[event]
		end
		function w:SetShown(value)
			if value then
				self:Show()
			else
				self:Hide()
			end
		end
		function w:IsShown()
			return self.shown == true
		end
		function w:IsMouseMotionFocus()
			return self.motionFocus == true
		end
		function w:SetPoint(point, relativeTo, relativePoint, x, y)
			self.point = { point, relativePoint, x, y }
			self.points = self.points or {}
			self.points[point] = { relativeTo, relativePoint, x, y }
			if self == panel and relativeTo == UIParent then
				-- Like WoW, report edges in the panel's own scaled coordinate space.
				local scale = self.scale or 1
				self.left = point == "TOPRIGHT" and UIParent.width / scale - self.width + x or UIParent.left / scale + x
				self.top = UIParent.top / scale + y
			end
		end
		function w:SetFrameStrata(...) end
		function w:SetBackdrop(...) end
		function w:SetBackdropColor(...)
			self.backdropColor = { ... }
		end
		function w:SetBackdropBorderColor(...)
			self.backdropBorderColor = { ... }
		end
		function w:SetMovable(...) end
		function w:EnableMouse(value)
			self.mouseEnabled = value
		end
		function w:SetMouseClickEnabled(value)
			self.mouseClickEnabled = value
		end
		function w:RegisterForDrag(...) end
		function w:RegisterForClicks(...)
			self.clicks = { ... }
		end
		function w:SetClampedToScreen(...) end
		function w:StartMoving()
			self.moving = true
		end
		function w:StopMovingOrSizing()
			self.stopped = true
		end
		function w:GetLeft()
			return self.left
		end
		function w:GetTop()
			return self.top
		end
		function w:SetText(text)
			self.text = text
		end
		function w:SetEnabled(enabled)
			self.enabled = enabled
		end
		function w:SetTextColor(...)
			self.color = { ... }
		end
		function w:SetFontObject(fontObject)
			self.fontObject = fontObject
			self.justifyH = "CENTER"
		end
		function w:SetTexture(texture)
			self.texture = texture
		end
		function w:SetTexCoord(...)
			self.texCoord = { ... }
		end
		function w:SetRotation(rotation)
			self.rotation = rotation
		end
		function w:SetVertexColor(...)
			self.color = { ... }
		end
		function w:SetDesaturated(value)
			self.desaturated = value
		end
		function w:SetWidth(width)
			self.width = width
			if self.OnSizeChanged then
				self.OnSizeChanged(self, width, self.height)
			end
		end
		function w:SetJustifyH(value)
			self.justifyH = value
		end
		function w:SetJustifyV(...) end
		function w:SetWordWrap(value)
			self.wordWrap = value
		end
		function w:SetAllPoints(...) end
		function w:SetColorTexture(...) end
		function w:GetStringWidth()
			return #plain(self.text or "") * 6
		end
		function w:Show()
			self.shown = true
		end
		function w:Hide()
			local wasShown = self.shown
			self.shown = false
			if wasShown and self.OnHide then
				self.OnHide(self)
			end
		end
		function w:ClearAllPoints()
			self.points = {}
		end
		function w:SetHeight(height)
			self.height = height
			if self.OnSizeChanged then
				self.OnSizeChanged(self, self.width, height)
			end
		end
		function w:GetStringHeight()
			return self.wordWrap == false and 15
				or math.max(1, math.ceil(self:GetStringWidth() / (self.width or 10000))) * 15
		end
		function w:SetScript(event, callback)
			self[event] = callback
		end
		function w:OverrideText(text)
			self.text = text
		end
		function w:SetupMenu(generator)
			self.menuGenerator = generator
		end
		function w:GenerateMenu()
			local entries = {}
			local root = { titles = {} }
			function root:CreateCheckbox(text, isSelected, responder)
				local entry = { text = text, isSelected = isSelected, responder = responder, kind = "checkbox" }
				function entry:SetEnabled(enabled)
					self.enabled = enabled
				end
				function entry:SetTooltip(callback)
					self.tooltip = callback
				end
				entries[#entries + 1] = entry
				return entry
			end
			function root:CreateButton(text, responder)
				local entry = self:CreateCheckbox(text, nil, responder)
				entry.kind = "button"
				return entry
			end
			function root:CreateRadio(text, isSelected, responder)
				local entry = self:CreateCheckbox(text, isSelected, responder)
				entry.kind = "radio"
				return entry
			end
			function root:CreateDivider() end
			function root:CreateTitle(text)
				self.titles[#self.titles + 1] = text
			end
			self.menuGenerator(self, root)
			self.menuTitles = root.titles
			self.entries = entries
		end
		function w:OpenMenu()
			self:GenerateMenu()
			self.menuOpen = true
		end
		function w:CloseMenu()
			self.menuOpen = false
		end
		function w:CreateTexture(_, _)
			local texture = widget()
			texture.parent = self
			if self == panel or self == panel.content then
				textures[#textures + 1] = texture
			end
			return texture
		end
		function w:CreateFontString(_, _, fontObject)
			local text = widget()
			text.parent = self
			text.fontObject = fontObject
			if self == panel then
				panelFontCount = panelFontCount + 1
			end
			if (self == panel and panelFontCount ~= 4) or self == panel.content then
				fontStrings[#fontStrings + 1] = text
			end
			return text
		end
		return w
	end

	local function loadPanel()
		_G.QuestWithFriends = { db = QuestWithFriendsDB }
		assert(loadfile("src/Appearance.lua"))()
		assert(loadfile("src/Panel.lua"))()
		QuestWithFriends.Panel.show({}, true, true, function() end)
	end

	local function group(id, differences)
		return {
			questID = id or 42,
			title = "Errand",
			shareQuestID = id,
			differences = differences or { { player = "Julia", kind = "missing", reason = "missing" } },
		}
	end

	local function advance(seconds)
		now = now + seconds
		if panel:IsShown() and panel.OnUpdate then
			panel.OnUpdate(panel, seconds)
		end
	end

	local function undoPresentation(onUndo)
		return { undoBatch = {}, undoCount = 12, ignoredCount = 12, onUndo = onUndo }
	end

	before_each(function()
		originalGetTime = _G.GetTime
		now = 0
		rawset(_G, "GetTime", function()
			return now
		end)
		originalMenuUtil = _G.MenuUtil
		contextMenu = nil
		_G.MenuUtil = {
			CreateContextMenu = function(owner, generator)
				contextMenu = widget()
				contextMenu.owner = owner
				contextMenu:SetupMenu(generator)
				contextMenu:GenerateMenu()
				return contextMenu
			end,
		}
		buttons, fontStrings, textures, panelFontCount = {}, {}, {}, 0
		_G.GameTooltip = widget()
		function GameTooltip:SetOwner(owner, anchor)
			assert.are.equal("ANCHOR_RIGHT", anchor)
			self.owner = owner
		end
		function GameTooltip:IsOwned(owner)
			return self.owner == owner
		end
		function GameTooltip:AddLine(text, r, g, b, wrap)
			assert.same({ 1, 1, 1, true }, { r, g, b, wrap })
			self.line = text
		end
		_G.UIParent = widget()
		UIParent.left, UIParent.top = 0, 900
		UIParent.width, UIParent.height = 1600, 900
		_G.QuestWithFriendsDB = {}
		rawset(_G, "CreateFrame", function(kind, name, parent, template)
			local w = widget()
			w.kind, w.template, w.parent = kind, template, parent
			if name == "QuestWithFriendsPanel" then
				panel = w
				panelFontCount = 0
			elseif kind == "ScrollFrame" then
				w.ScrollBar = widget()
				w.ScrollBar:SetWidth(16)
				w.ScrollBar.ScrollUpButton = widget()
				w.ScrollBar.ScrollUpButton:SetSize(18, 16)
				w.ScrollBar.ScrollDownButton = widget()
				w.ScrollBar.ScrollDownButton:SetSize(18, 16)
				if template == "UIPanelScrollFrameTemplate" then
					-- The native range callback runs after geometry updates and also owns visibility.
					w:SetScript("OnScrollRangeChanged", function(self, _, yrange)
						local bar = self.ScrollBar
						yrange = math.floor(yrange or self:GetVerticalScrollRange())
						bar:SetMinMaxValues(0, yrange)
						bar:SetValue(math.min(bar:GetValue(), yrange))
						if yrange == 0 and self.scrollBarHideable then
							bar:Hide()
							bar.ScrollUpButton:Hide()
							bar.ScrollDownButton:Hide()
						elseif yrange == 0 then
							bar.ScrollUpButton:SetEnabled(false)
							bar.ScrollDownButton:SetEnabled(false)
							bar.ScrollUpButton:Show()
							bar.ScrollDownButton:Show()
						else
							bar:Show()
							bar.ScrollUpButton:Show()
							bar.ScrollDownButton:Show()
						end
					end)
				end
			elseif kind == "Button" or kind == "DropdownButton" then
				local layoutButton = parent == panel and #buttons == 1 and not panel.resize
				if not layoutButton then
					buttons[#buttons + 1] = w
				end
			end
			return w
		end)
	end)

	after_each(function()
		_G.MenuUtil = originalMenuUtil
		_G.GetTime = originalGetTime
	end)

	it("offers personal ignore actions alongside abandonment and guards retained callbacks", function()
		loadPanel()
		local ignored
		local presentation = {
			onIgnore = function(id)
				ignored = id
			end,
			getAbandonQuestID = function()
				return 42
			end,
			onAbandon = function() end,
		}
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
		local heading = fontStrings[4].toggleButton
		heading.OnClick(heading, "RightButton")
		assert.are.equal("Ignore quest", contextMenu.entries[1].text)
		assert.are.equal("Abandon quest…", contextMenu.entries[2].text)
		local old = contextMenu.entries[1].responder
		old()
		assert.are.equal(42, ignored)
		ignored = nil
		QuestWithFriends.Panel.show({ group(43) }, true, true, nil, nil, nil, nil, presentation)
		old()
		assert.is_nil(ignored)
		presentation.preview = true
		QuestWithFriends.Panel.show({ group(43) }, true, true, nil, nil, nil, nil, presentation)
		contextMenu = nil
		heading.OnClick(heading, "RightButton")
		assert.is_nil(contextMenu)
	end)

	it("keeps ignore menus usable across refreshes but not across party sessions", function()
		loadPanel()
		local session, ignored = {}, false
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, {
			ignoreSession = session,
			onIgnore = function()
				error("Old render callback must not run")
			end,
		})
		local heading = fontStrings[4].toggleButton
		heading.OnClick(heading, "RightButton")
		local action = contextMenu.entries[1].responder
		local current = {
			ignoreSession = session,
			onIgnore = function()
				ignored = true
			end,
		}
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, current)
		action()
		assert.is_true(ignored)
		ignored = false
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, {
			ignoreSession = {},
			onIgnore = current.onIgnore,
		})
		action()
		assert.is_false(ignored)
	end)

	it("exposes a separate ignored view with restore actions and an honest empty state", function()
		loadPanel()
		local selected, restored
		local presentation = {
			ignoredView = true,
			ignoredCount = 1,
			onView = function(value)
				selected = value
			end,
			onRestore = function(id)
				restored = id or "all"
			end,
		}
		QuestWithFriendsDB.collapsedQuests[42] = true
		local ignored = { questID = 42, title = "Old quest", ignored = true, differences = {} }
		QuestWithFriends.Panel.show({ ignored }, true, true, nil, nil, nil, nil, presentation)
		assert.are.equal("Ignored quests (1)", panel.status.text)
		assert.is_false(panel.scope.shown)
		assert.is_false(panel.sessionText.shown)
		assert.are.equal("Restore all", panel.sessionAction.text)
		assert.same({ "TOPRIGHT", "TOPRIGHT", -14, -36 }, panel.sessionAction.point)
		assert.are.equal(2, #panel.filter.entries)
		assert.are.equal("Ignored quests (1)", panel.filter.entries[2].text)
		assert.is_true(panel.filter.entries[2].isSelected())
		panel.filter.entries[1].responder()
		assert.is_false(selected)
		local row
		for _, candidate in ipairs(fontStrings) do
			if candidate.groupID == 42 then
				row = candidate
			end
		end
		assert.are.equal("Restore", row.shareButton.text)
		assert.is_false(row.toggleButton.summary.shown)
		assert.is_false(row.toggleButton.indicator.shown)
		assert.are.equal("Hidden from your quest comparisons", row.summaryText)
		row.shareButton.OnClick()
		assert.are.equal(42, restored)
		row.toggleButton.OnClick(row.toggleButton, "RightButton")
		assert.are.equal("Restore quest", contextMenu.entries[1].text)
		contextMenu.entries[1].responder()
		assert.are.equal(42, restored)
		panel.sessionAction.OnClick()
		assert.are.equal("all", restored)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.are.equal("Ignored quests (0)", panel.status.text)
		assert.is_false(panel.sessionAction.shown)
		local empty
		for _, candidate in ipairs(fontStrings) do
			empty = empty or (candidate.shown and candidate.text == "No ignored quests.")
		end
		assert.is_true(empty)
	end)

	it("reclaims ignored-view labels and restores live scope and undo text when switching back", function()
		loadPanel()
		local presentation = undoPresentation()
		presentation.updating = true
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
		local liveTop = panel.scroll.points.TOPLEFT[4]
		assert.is_true(panel.scope.shown)
		assert.is_true(panel.sessionText.shown)
		assert.is_true(panel.updating.shown)

		presentation.ignoredView = true
		local ignored = { questID = 42, title = "Old quest", ignored = true, differences = {} }
		QuestWithFriends.Panel.show({ ignored }, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.scope.shown)
		assert.is_false(panel.sessionText.shown)
		assert.is_false(panel.updating.shown)
		assert.is_true(panel.scroll.points.TOPLEFT[4] > liveTop)
		local ignoredTop = panel.scroll.points.TOPLEFT[4]
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.scope.shown)
		assert.is_false(panel.sessionText.shown)
		assert.is_false(panel.sessionAction.shown)
		assert.is_true(panel.scroll.points.TOPLEFT[4] >= ignoredTop)

		presentation.ignoredView = false
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
		assert.is_true(panel.scope.shown)
		assert.are.equal("Current zone · Standard quests · 12 ignored", panel.scope.text)
		assert.is_true(panel.sessionText.shown)
		assert.are.equal("12 quest differences ignored", panel.sessionText.text)
		assert.are.equal("Undo", panel.sessionAction.text)
		assert.are.equal(liveTop, panel.scroll.points.TOPLEFT[4])
	end)

	it("shows an immediate undo action without putting it inside the scrolling list", function()
		loadPanel()
		local undone = false
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, {
			undoBatch = {},
			undoCount = 12,
			onUndo = function()
				undone = true
			end,
			ignoredCount = 12,
		})
		assert.are.equal("Undo", panel.sessionAction.text)
		assert.are.equal("12 quest differences ignored", panel.sessionText.text)
		assert.are.equal(panel, panel.sessionAction.parent)
		panel.sessionAction.OnClick()
		assert.is_true(undone)
		assert.is_not_nil(panel.scope.text:find("12 ignored", 1, true))
	end)

	it("dismisses undo after 15 seconds and reclaims its space without removing restore access", function()
		loadPanel()
		local presentation = undoPresentation()
		presentation.onView = function() end
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
		local pinned = panel.scroll.points.TOPLEFT[4]
		advance(14)
		assert.is_true(panel.sessionAction.shown)
		advance(1)
		assert.is_false(panel.sessionAction.shown)
		assert.is_false(panel.sessionText.shown)
		assert.is_nil(panel.OnUpdate)
		assert.is_true(panel.scroll.points.TOPLEFT[4] > pinned)
		assert.is_not_nil(panel.scope.text:find("12 ignored", 1, true))
		assert.are.equal("Ignored quests (12)", panel.filter.entries[2].text)
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("does not restart undo on refresh or when part of the batch is restored", function()
		loadPanel()
		local presentation = undoPresentation()
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		advance(10)
		local refreshed = {}
		for key, value in pairs(presentation) do
			refreshed[key] = value
		end
		refreshed.undoCount = 11
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, refreshed)
		assert.are.equal("11 quest differences ignored", panel.sessionText.text)
		advance(5)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("restarts undo for another batch of the same size and uses its current callback", function()
		loadPanel()
		local presentation = undoPresentation(function()
			error("Must not undo an earlier batch")
		end)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		advance(14)
		local undone = false
		presentation = undoPresentation(function()
			undone = true
		end)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		advance(1)
		assert.is_true(panel.sessionAction.shown)
		panel.sessionAction.OnClick()
		assert.is_true(undone)
		advance(14)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("pauses undo dismissal while the button is hovered or focused", function()
		loadPanel()
		local presentation = undoPresentation()
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		advance(14)
		panel.sessionAction.motionFocus = true
		advance(20)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.is_true(panel.sessionAction.shown)
		panel.sessionAction.motionFocus = false
		advance(1)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("never times out Restore all or revives undo after visiting the ignored view", function()
		loadPanel()
		local presentation = undoPresentation()
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		presentation.ignoredView = true
		local ignored = { questID = 42, title = "Old quest", ignored = true, differences = {} }
		QuestWithFriends.Panel.show({ ignored }, true, true, nil, nil, nil, nil, presentation)
		panel.sessionAction.motionFocus = true
		advance(20)
		assert.is_true(panel.sessionAction.shown)
		assert.are.equal("Restore all", panel.sessionAction.text)
		presentation.ignoredView = false
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("does not revive expired undo after hiding the panel or entering preview", function()
		loadPanel()
		local presentation = undoPresentation()
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		QuestWithFriends.Panel.hide()
		advance(20)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.sessionAction.shown)
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, { preview = true })
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
		assert.is_false(panel.sessionAction.shown)
	end)

	it("clears undo when the batch is fully restored or the party session ends", function()
		for _, endSession in ipairs({ false, true }) do
			loadPanel()
			local presentation = undoPresentation()
			QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
			presentation.undoCount = 0
			if endSession then
				presentation.undoBatch = nil
			end
			QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, presentation)
			assert.is_false(panel.sessionAction.shown)
			assert.is_nil(panel.OnUpdate)
		end
	end)

	it("uses a native popup whose accept and cancel callbacks carry their own data", function()
		loadPanel()
		local oldDialogs, oldShow, oldHide = _G.StaticPopupDialogs, _G.StaticPopup_Show, _G.StaticPopup_Hide
		local shown, hidden, accepted, cancelled
		_G.StaticPopupDialogs = {}
		_G.StaticPopup_Show = function(name, count, _, data)
			shown = { name = name, count = count, data = data, dialog = _G.StaticPopupDialogs[name] }
		end
		_G.StaticPopup_Hide = function(name)
			hidden = name
		end
		local ok, err = pcall(function()
			QuestWithFriends.Panel.promptIgnore(12, function()
				accepted = true
			end, function()
				cancelled = true
			end)
			assert.are.equal("12 existing quests aren't shared by everyone.", shown.count)
			assert.are.equal("Ignore quests", shown.dialog.button1)
			assert.are.equal("Keep showing", shown.dialog.button2)
			assert.is_true(shown.dialog.hideOnEscape)
			shown.dialog.OnAccept(nil, shown.data)
			shown.dialog.OnCancel(nil, shown.data)
			assert.is_true(accepted)
			assert.is_true(cancelled)
			QuestWithFriends.Panel.hideIgnorePrompt()
			assert.are.equal(shown.name, hidden)
		end)
		_G.StaticPopupDialogs, _G.StaticPopup_Show, _G.StaticPopup_Hide = oldDialogs, oldShow, oldHide
		assert(ok, err)
	end)

	it("offers abandonment in a right-click menu without changing collapse or Share", function()
		loadPanel()
		local requested, shared
		local presentation = {
			getAbandonQuestID = function(id)
				assert.are.equal(42, id)
				return 43
			end,
			onAbandon = function(id)
				requested = id
			end,
		}
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, function(id)
			shared = id
		end, nil, nil, presentation)
		local heading = fontStrings[4].toggleButton
		assert.same({ "LeftButtonUp", "RightButtonUp" }, heading.clicks)
		heading.OnEnter(heading)
		assert.are.equal("Right-click for quest actions", GameTooltip.line)
		heading.OnClick(heading, "RightButton")
		assert.is_nil(QuestWithFriendsDB.collapsedQuests[42])
		assert.is_false(GameTooltip.shown)
		assert.are.equal(heading, contextMenu.owner)
		assert.same({ "Errand" }, contextMenu.menuTitles)
		assert.are.equal(1, #contextMenu.entries)
		assert.are.equal("Abandon quest…", contextMenu.entries[1].text)
		assert.is_nil(requested)
		contextMenu.entries[1].responder()
		assert.are.equal(43, requested)
		assert.is_nil(shared)
		fontStrings[4].shareButton.OnClick()
		assert.are.equal(42, shared)
		heading.OnClick(heading, "LeftButton")
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
		heading.OnClick(heading, "RightButton")
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
	end)

	it("does not offer abandonment for ineligible quests, preview or screenshot samples", function()
		loadPanel()
		local presentation = {
			getAbandonQuestID = function() end,
			onAbandon = function()
				error("Must not abandon sample quests")
			end,
		}
		for _, mode in ipairs({ "live", "preview", "screenshot" }) do
			presentation.preview = mode ~= "live"
			presentation.screenshot = mode == "screenshot"
			QuestWithFriends.Panel.show({ group(42) }, true, true, nil, nil, nil, nil, presentation)
			local heading = fontStrings[4].toggleButton
			heading.OnClick(heading, "RightButton")
			assert.is_nil(contextMenu)
			heading.OnEnter(heading)
			assert.are.equal("Click to collapse", GameTooltip.line)
			presentation.getAbandonQuestID = function()
				return 42
			end
		end
	end)

	it("keeps menu targets immutable and rejects callbacks after row reuse, hiding or preview", function()
		loadPanel()
		local requested = {}
		local presentation = {
			getAbandonQuestID = function(id)
				return id
			end,
			onAbandon = function(id)
				requested[#requested + 1] = id
			end,
		}
		local function show(id)
			QuestWithFriends.Panel.show({ group(id) }, true, true, nil, nil, nil, nil, presentation)
		end
		show(42)
		local heading = fontStrings[4].toggleButton
		heading.OnClick(heading, "RightButton")
		local oldAction = contextMenu.entries[1].responder
		show(7)
		oldAction()
		assert.same({}, requested)
		heading.OnClick(heading, "RightButton")
		local currentAction = contextMenu.entries[1].responder
		QuestWithFriends.Panel.hide()
		currentAction()
		assert.same({}, requested)
		show(7)
		heading.OnClick(heading, "RightButton")
		currentAction = contextMenu.entries[1].responder
		presentation.preview = true
		show(7)
		currentAction()
		assert.same({}, requested)
		presentation.preview = false
		show(7)
		heading.OnClick(heading, "RightButton")
		contextMenu.entries[1].responder()
		assert.same({ 7 }, requested)
	end)

	it("puts three independent checkbox filters in one native dropdown", function()
		loadPanel()
		local zone, professions, classes = true, false, false
		local function show()
			QuestWithFriends.Panel.show(
				{},
				true,
				zone,
				function()
					zone = not zone
					show()
				end,
				nil,
				nil,
				{
					professions = professions,
					classes = classes,
					toggleProfessions = function()
						professions = not professions
						show()
					end,
					toggleClasses = function()
						classes = not classes
						show()
					end,
				}
			)
		end
		show()
		assert.are.equal(1, #buttons)
		assert.are.equal("DropdownButton", panel.filter.kind)
		assert.are.equal("WowStyle1DropdownTemplate", panel.filter.template)
		assert.are.equal("View", panel.filter.text)
		assert.same({ 92, 24 }, panel.filter.size)
		assert.same({ "TOPRIGHT", "TOPRIGHT", -10, -10 }, panel.filter.point)
		assert.same({ panel, "TOPLEFT", 14, -22 }, fontStrings[1].points.LEFT)
		assert.are.equal(30, panel.header.height)
		assert.are.equal("Quest With Friends", fontStrings[1].text)
		assert.are.equal("GameFontNormal", fontStrings[1].fontObject)
		assert.same({ 0.94, 0.95, 0.97 }, fontStrings[1].color)
		assert.are.equal("GameFontHighlight", panel.status.fontObject)
		assert.are.equal("Party in sync", panel.status.text)
		panel.filter:OpenMenu()
		local entries = panel.filter.entries
		assert.are.equal(8, #entries)
		assert.are.equal("Current zone only", entries[1].text)
		assert.are.equal("Show profession quests", entries[2].text)
		assert.are.equal("Show class quests", entries[3].text)
		assert.is_true(entries[1].isSelected())
		assert.is_false(entries[2].isSelected())
		assert.is_false(entries[3].isSelected())
		for index = 1, 3 do
			assert.is_true(entries[index].enabled)
		end
		entries[1].responder()
		assert.is_false(zone)
		assert.is_false(panel.filter.entries[1].isSelected())
		assert.are.equal("All zones · Standard quests", panel.scope.text)
		panel.filter.entries[2].responder()
		assert.is_true(professions)
		assert.is_false(classes)
		assert.are.equal("All zones · Includes profession quests", panel.scope.text)
		panel.filter.entries[3].responder()
		assert.is_true(classes)
		assert.are.equal("All zones · All quest types", panel.scope.text)
		assert.is_true(panel.filter.menuOpen)
		assert.are.equal("View", panel.filter.text)
	end)

	it("shows listed minimums beside missing players and provides a level filter", function()
		loadPanel()
		local filtered, shared = false, nil
		local data = group(42)
		data.shareQuestID, data.shareLevelLimited = 42, true
		data.differences[1].shareLevel, data.differences[1].shareMinimumLevel = 19, 20
		local function show()
			QuestWithFriends.Panel.show(
				filtered and {} or { data },
				true,
				true,
				nil,
				function(id)
					shared = id
				end,
				nil,
				{
					hideLowLevel = filtered,
					levelHidden = filtered and 1 or 0,
					toggleLowLevel = function()
						filtered = not filtered
						show()
					end,
				}
			)
		end
		show()
		assert.are.equal("Julia: Missing · Level 19 (min. 20)", plain(fontStrings[5].text))
		local row = fontStrings[4]
		assert.is_true(row.shareButton.enabled)
		row.shareButton.OnClick()
		assert.are.equal(42, shared)
		row.toggleButton.OnClick()
		assert.are.equal("1 below listed level", row.toggleButton.summary.text)
		panel.filter:OpenMenu()
		local checkbox = panel.filter.entries[4]
		assert.are.equal("Hide quests with low-level share targets", checkbox.text)
		assert.is_false(checkbox.isSelected())
		checkbox.responder()
		assert.is_true(panel.filter.entries[4].isSelected())
		assert.are.equal("Current zone · Standard quests · 1 hidden by level", panel.scope.text)
		assert.are.equal("Party in sync", panel.status.text)
	end)

	it("offers exclusive Smart and Title A–Z sort choices and redraws the selection", function()
		loadPanel()
		local mode = "smart"
		local function show()
			QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, {
				sortMode = mode,
				onSort = function(selected)
					mode = selected
					show()
				end,
			})
		end
		show()
		panel.filter:OpenMenu()
		assert.same({ "Show", "Sort by", "Objective progress" }, panel.filter.menuTitles)
		local smart, title = panel.filter.entries[4], panel.filter.entries[5]
		assert.are.equal("Smart", smart.text)
		assert.are.equal("Title A–Z", title.text)
		assert.are.equal("radio", smart.kind)
		assert.is_true(smart.enabled)
		assert.is_true(title.enabled)
		assert.is_true(smart.isSelected())
		assert.is_false(title.isSelected())
		title.responder()
		assert.are.equal("title", mode)
		assert.is_false(panel.filter.entries[4].isSelected())
		assert.is_true(panel.filter.entries[5].isSelected())
		panel.filter.entries[4].responder()
		assert.are.equal("smart", mode)
		assert.is_true(panel.filter.entries[4].isSelected())
	end)

	it("offers exclusive objective-progress radios with tooltips and redraws the selection", function()
		loadPanel()
		local mode = "anyone"
		local function show()
			QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, {
				objectiveProgress = mode,
				onObjectiveProgress = function(selected)
					mode = selected
					show()
				end,
			})
		end
		show()
		panel.filter:OpenMenu()
		for offset, label in ipairs({ "When anyone finishes", "When I finish", "Always" }) do
			local entry = panel.filter.entries[5 + offset]
			assert.are.equal(label, entry.text)
			assert.are.equal("radio", entry.kind)
			assert.is_true(entry.enabled)
			assert.is_function(entry.tooltip)
		end
		assert.is_true(panel.filter.entries[6].isSelected())
		for offset, expected in ipairs({ "self", "always", "anyone" }) do
			local index = ({ 7, 8, 6 })[offset]
			panel.filter.entries[index].responder()
			assert.are.equal(expected, mode)
			for other = 6, 8 do
				assert.are.equal(other == index, panel.filter.entries[other].isSelected())
			end
		end
	end)

	it("renders informational counts without changing party status or collapsed affected counts", function()
		loadPanel()
		local tracking = group(42, {
			{
				player = "You",
				kind = "progress",
				reason = "objective",
				informational = true,
				objective = { text = "Gnolls", have = 3, need = 8 },
			},
			{
				player = "Julia",
				kind = "progress",
				reason = "objective",
				informational = true,
				objective = { text = "Gnolls", have = 2, need = 8 },
			},
		})
		QuestWithFriends.Panel.show({ tracking }, true, true, nil, nil, nil, nil, { hasDifferences = false })
		assert.are.equal("Party in sync", panel.status.text)
		local found = false
		for _, text in ipairs(fontStrings) do
			found = found or (text.shown and plain(text.text) == "You: Gnolls 3/8")
		end
		assert.is_true(found)
		QuestWithFriendsDB.collapsedQuests[42] = true
		QuestWithFriends.Panel.show({ tracking }, true, true, nil, nil, nil, nil, { hasDifferences = false })
		assert.are.equal("2 tracking", fontStrings[4].toggleButton.summary.text)
		tracking.differences[2].informational = nil
		tracking.differences[2].kind = "needs"
		QuestWithFriends.Panel.show({ tracking }, true, true, nil, nil, nil, nil, { hasDifferences = true })
		assert.are.equal("Party out of sync", panel.status.text)
		assert.are.equal("1 needs progress", fontStrings[4].toggleButton.summary.text)
		QuestWithFriends.Panel.show({ tracking }, false, true, nil, nil, nil, nil, { hasDifferences = false })
		assert.are.equal("Party status incomplete", panel.status.text)
	end)

	it("summarizes every zone and category combination without changing status", function()
		loadPanel()
		for _, zone in ipairs({ true, false }) do
			for _, case in ipairs({
				{ false, false, "Standard quests" },
				{ true, false, "Includes profession quests" },
				{ false, true, "Includes class quests" },
				{ true, true, "All quest types" },
			}) do
				QuestWithFriends.Panel.show({}, true, zone, nil, nil, nil, { professions = case[1], classes = case[2] })
				assert.are.equal((zone and "Current zone" or "All zones") .. " · " .. case[3], panel.scope.text)
				assert.are.equal("Party in sync", panel.status.text)
				assert.are.equal("View", panel.filter.text)
			end
		end
		QuestWithFriends.Panel.show({}, false, true)
		assert.are.equal("Party status incomplete", panel.status.text)
	end)

	it("disables menu entries without callbacks and closes the menu when hidden or dragged", function()
		loadPanel()
		QuestWithFriends.Panel.show({}, true, true)
		panel.filter:OpenMenu()
		for _, entry in ipairs(panel.filter.entries) do
			assert.is_false(entry.enabled)
		end
		QuestWithFriends.Panel.hide()
		assert.is_false(panel.filter.menuOpen)
		loadPanel()
		panel.filter:OpenMenu()
		QuestWithFriends.Panel.setLocked(false)
		panel.header.OnDragStart(panel.header)
		assert.is_false(panel.filter.menuOpen)
	end)

	it("puts one Share button on the quest heading and safely reuses it", function()
		loadPanel()
		local shared
		local function show(id)
			QuestWithFriends.Panel.show(
				{
					group(id, {
						{ player = "Julia", kind = "missing", reason = "missing" },
						{ player = "Bob", kind = "missing", reason = "missing" },
					}),
				},
				true,
				true,
				nil,
				function(questID)
					shared = questID
				end
			)
		end
		show(42)
		assert.are.equal(3, #buttons)
		local shareButton, heading = buttons[2], fontStrings[4]
		assert.are.equal("Share", shareButton.text)
		assert.is_true(shareButton.shown)
		assert.are.equal(242, heading.width)
		assert.are.equal("Errand", heading.text)
		assert.is_nil(heading.icon)
		assert.are.equal("Julia: Missing", plain(fontStrings[5].text))
		assert.are.equal("Bob: Missing", plain(fontStrings[6].text))
		assert.is_nil(shared)
		shareButton.OnClick()
		assert.are.equal(42, shared)
		show(7)
		shareButton.OnClick()
		assert.are.equal(7, shared)
		assert.are.equal(3, #buttons)
		shareButton.OnEnter(shareButton)
		assert.is_true(GameTooltip.shown)
		assert.matches("Offers this quest to the party", GameTooltip.line)
		show(nil)
		assert.is_false(GameTooltip.shown)
		assert.is_false(shareButton.shown)
		assert.are.equal(302, heading.width)
		shared = nil
		shareButton.OnClick()
		assert.is_nil(shared)
	end)

	it("uses structured reasons and distinct icons, not text parsing", function()
		loadPanel()
		local cases = {
			{
				"missing",
				"missing",
				"Missing",
				"Interface\\GossipFrame\\AvailableQuestIcon",
				{ 0.98, 0.73, 0.40 },
				true,
			},
			{
				"needs",
				"active",
				"Still in progress",
				"Interface\\QuestFrame\\UI-Quest-BulletPoint",
				{ 0.57, 0.78, 1.00 },
			},
			{
				"ahead",
				"ready",
				"Ready to turn in",
				"Interface\\GossipFrame\\ActiveQuestIcon",
				{ 0.52, 0.87, 0.62 },
				true,
			},
			{ "ahead", "completed", "Completed", "Interface\\RaidFrame\\ReadyCheck-Ready", { 0.52, 0.87, 0.62 } },
		}
		for _, case in ipairs(cases) do
			QuestWithFriends.Panel.show(
				{ group(nil, { { player = "You", kind = case[1], reason = case[2] } }) },
				true,
				true
			)
			local row = fontStrings[5]
			assert.are.equal("You: " .. case[3], plain(row.text))
			assert.same(case[5], row.color)
			assert.same(case[6] and { 1, 1, 1 } or case[5], row.icon.color)
			assert.are.equal(case[4], row.icon.texture)
			assert.are.equal(not case[6], row.icon.desaturated)
			assert.is_true(row.icon.shown)
			assert.are.equal(row.points.TOPLEFT[2] + 2, row.icon.points.TOPLEFT[4])
			assert.are.equal(292, row.width)
		end
		assert.are.equal(1, #textures)
		assert.same({ 0.94, 0.95, 0.97 }, fontStrings[4].color)
		QuestWithFriends.Panel.show({}, true, true)
		assert.is_false(textures[1].shown)
	end)

	it("shows neutral names with a status-colored remainder and a brighter You", function()
		loadPanel()
		local objective = { text = "Gnolls slain", have = 5, need = 8 }
		for _, case in ipairs({
			{ "missing", "missing", "Missing", { 0.98, 0.73, 0.40 } },
			{ "needs", "objective", "Gnolls slain 5/8", { 0.57, 0.78, 1.00 } },
			{ "progress", "objective", "Gnolls slain 5/8", { 0.72, 0.78, 0.85 } },
			{ "ahead", "ready", "Ready to turn in", { 0.52, 0.87, 0.62 } },
		}) do
			local differences = {}
			for index, player in ipairs({ "You", "Alex" }) do
				differences[index] = {
					player = player,
					kind = case[1],
					reason = case[2],
					objective = case[2] == "objective" and objective or nil,
					informational = case[1] == "progress" or nil,
				}
			end
			for _, ignored in ipairs({ false, true }) do
				local quest = group(nil, differences)
				quest.ignored = ignored
				QuestWithFriends.Panel.show({ quest }, true, true, nil, nil, nil, nil, { ignoredView = ignored })
				assert.are.equal(YOU_COLOR .. "You:|r " .. case[3], fontStrings[5].text)
				assert.are.equal(NAME_COLOR .. "Alex:|r " .. case[3], fontStrings[6].text)
				assert.same(case[4], fontStrings[5].color)
				assert.same(case[4], fontStrings[6].color)
			end
		end
		QuestWithFriends.Panel.show({}, false, true, nil, nil, {
			{ player = "You", reason = "oversized" },
			{ player = "Alex", reason = "stale" },
		})
		assert.are.equal(YOU_COLOR .. "You:|r Quest log too large to share · status unknown", fontStrings[4].text)
		assert.are.equal(NAME_COLOR .. "Alex:|r Quest data stale · /qwf to refresh", fontStrings[5].text)
		assert.same({ 1.00, 0.52, 0.45 }, fontStrings[4].color)
		assert.same({ 0.94, 0.95, 0.97 }, fontStrings[5].color)
	end)

	it("wraps a long row in one string aligned under its name", function()
		loadPanel()
		QuestWithFriends.Panel.show({
			group(nil, {
				{
					player = "Alex",
					kind = "needs",
					reason = "objective",
					objective = { text = ("Supplies "):rep(8) .. "recovered", have = 1, need = 8 },
				},
				{ player = "You", kind = "needs", reason = "active" },
			}),
		}, true, true)
		local long, following = fontStrings[5], fontStrings[6]
		assert.is_true(long.wordWrap)
		assert.are.equal("LEFT", long.justifyH)
		assert.are.equal(292, long.width)
		assert.are.equal(41, long.points.TOPLEFT[1])
		assert.are.equal(41, following.points.TOPLEFT[1])
		assert.are.equal(30, long:GetStringHeight())
		assert.are.equal(long.points.TOPLEFT[2] - 33, following.points.TOPLEFT[2])
		assert.is_nil(fontStrings[7])
	end)

	it("displays objective counts and separates connection warnings from quests", function()
		loadPanel()
		QuestWithFriends.Panel.show({
			group(nil, {
				{
					player = "Julia",
					kind = "needs",
					reason = "objective",
					objective = { text = "Gnolls slain", have = 5, need = 8 },
				},
			}),
		}, false, true, nil, nil, { { player = "Bob", reason = "unknown" }, { player = "You", reason = "oversized" } })
		assert.are.equal("Bob: Quest With Friends not detected", plain(fontStrings[4].text))
		assert.are.equal("You: Quest log too large to share · status unknown", plain(fontStrings[5].text))
		for index = 4, 5 do
			assert.are.equal("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", fontStrings[index].icon.texture)
		end
		assert.are.equal("Errand", fontStrings[6].text)
		assert.are.equal("Julia: Gnolls slain 5/8", plain(fontStrings[7].text))
		assert.are.equal("Party status incomplete", panel.status.text)
	end)

	it("caps tradeable progress and appends only positive confirmed spare counts", function()
		loadPanel()
		for _, case in ipairs({
			{ have = 10, spare = 2, expected = "10/10 · 2 spare" },
			{ have = 12, spare = 2, expected = "10/10 · 2 spare" },
			{ have = 10, spare = 0, expected = "10/10" },
			{ have = 12, expected = "12/10" },
		}) do
			QuestWithFriends.Panel.show({
				group(nil, {
					{
						player = "You",
						kind = "ahead",
						reason = "objective",
						objective = { text = "Linen Cloth", have = case.have, need = 10, spare = case.spare },
					},
				}),
			}, true, true)
			assert.are.equal("You: Linen Cloth " .. case.expected, plain(fontStrings[5].text))
			assert.same({ 0.52, 0.87, 0.62 }, fontStrings[5].color)
		end
	end)

	it("reports the exact objective row text and whether its quest is collapsed", function()
		loadPanel()
		local diagnostics
		local groups = {
			group(42, {
				{
					player = "You",
					kind = "ahead",
					reason = "objective",
					objective = { text = "Linen Cloth", have = 12, need = 10, spare = 2 },
				},
			}),
		}
		local function show()
			QuestWithFriends.Panel.show(groups, true, true, nil, nil, nil, nil, {
				onObjectiveRows = function(rows)
					diagnostics = rows
				end,
			})
		end
		show()
		assert.are.equal(plain(fontStrings[5].text), diagnostics[1].text)
		assert.are.equal("You: Linen Cloth 10/10 · 2 spare", diagnostics[1].text)
		assert.are.equal("rendered", diagnostics[1].result)
		assert.are.equal(42, diagnostics[1].questID)
		assert.are.equal(12, diagnostics[1].have)
		assert.are.equal(10, diagnostics[1].need)
		QuestWithFriendsDB.collapsedQuests[42] = true
		show()
		assert.are.equal("quest_collapsed", diagnostics[1].result)
		assert.is_false(fontStrings[5].shown)
		groups = {}
		show()
		assert.same({}, diagnostics)
	end)

	it("shows background updating without changing the header, quest geometry or scroll position", function()
		loadPanel()
		QuestWithFriendsDB.panelSize = { width = 300, height = 150 }
		local groups = {}
		for id = 1, 12 do
			groups[#groups + 1] = group(id)
		end
		for _, data in ipairs({ {}, groups }) do
			QuestWithFriends.Panel.show(data, true, true)
			panel.scroll:SetVerticalScroll(#data > 0 and 20 or 0)
			local header, height, scopeWidth = panel.status.text, panel.height, panel.scope.width
			local pinned, scroll = panel.scroll.points.TOPLEFT[4], panel.scroll.scroll
			QuestWithFriends.Panel.show(data, false, true, nil, nil, {}, nil, { updating = true })
			assert.are.equal(header, panel.status.text)
			assert.are.equal(height, panel.height)
			assert.are.equal(scopeWidth, panel.scope.width)
			assert.are.equal(pinned, panel.scroll.points.TOPLEFT[4])
			assert.are.equal(scroll, panel.scroll.scroll)
			assert.is_true(panel.updating.shown)
			panel.updating.OnEnter(panel.updating)
			assert.are.equal("Updating quest data", GameTooltip.text)
			assert.are.equal("Showing the last complete snapshots while new data arrives.", GameTooltip.line)
			QuestWithFriends.Panel.show(data, true, true)
			assert.is_false(panel.updating.shown)
			assert.is_false(GameTooltip.shown)
			assert.are.equal(header, panel.status.text)
			assert.are.equal(height, panel.height)
		end
	end)

	it("does not hide connection warnings or leak updating into sample views", function()
		loadPanel()
		QuestWithFriends.Panel.show(
			{},
			false,
			true,
			nil,
			nil,
			{ { player = "Bob", reason = "offline" } },
			nil,
			{ updating = true }
		)
		assert.are.equal("Party status incomplete", panel.status.text)
		assert.are.equal("Bob: Offline · sync resumes when online", plain(fontStrings[4].text))
		assert.is_true(panel.updating.shown)
		for _, screenshot in ipairs({ false, true }) do
			QuestWithFriends.Panel.show(
				{},
				true,
				true,
				nil,
				nil,
				{},
				nil,
				{ preview = true, screenshot = screenshot, updating = true }
			)
			assert.is_false(panel.updating.shown)
		end
	end)

	it("distinguishes offline members and sync health without claiming the party is in sync", function()
		loadPanel()
		local info = { { 0.72, 0.78, 0.85 }, "Interface\\FriendsFrame\\InformationIcon" }
		local attention = { { 0.94, 0.95, 0.97 }, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" }
		local action = { { 1.00, 0.52, 0.45 }, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" }
		local cases = {
			{ "waiting", info, "Waiting for quest snapshot · /qwf to refresh", "Waiting for quest snapshot", "/qwf" },
			{
				"refreshing",
				info,
				"Refreshing · showing last snapshot",
				"Refreshing quest data",
				"last complete snapshot",
			},
			{
				"native",
				info,
				"Limited Blizzard quest data · install QWF for full comparison",
				"Limited quest data",
				"installed and enabled",
			},
			{ "offline", info, "Offline · sync resumes when online", "Player offline", "resumes automatically" },
			{ "stale", attention, "Quest data stale · /qwf to refresh", "Quest data may be out of date", "/qwf" },
			{ "unknown", attention, "Quest With Friends not detected", "Addon not detected", "installed and enabled" },
			{
				"incompatible",
				action,
				"Incompatible addon protocol · update addon",
				"Incompatible addon version",
				"Update the addon",
			},
			{
				"oversized",
				action,
				"Quest log too large to share · status unknown",
				"Quest log too large",
				"They need to abandon some quests",
			},
			{ "future", attention, "Quest status unknown · /qwf to refresh", "Quest status unknown", "/qwf" },
		}
		for _, case in ipairs(cases) do
			local reason, severity, label, title, fix = unpack(case)
			QuestWithFriends.Panel.show(
				{ group(nil) },
				false,
				true,
				nil,
				nil,
				{ { player = "Julia", reason = reason } }
			)
			assert.are.equal("Party status incomplete", panel.status.text)
			local row = fontStrings[4]
			assert.are.equal("Julia: " .. label, plain(row.text))
			assert.same(severity[1], row.color)
			assert.are.equal(severity[2], row.icon.texture)
			assert.same(severity[1], row.icon.color)
			assert.is_true(row.icon.desaturated)
			assert.is_true(row.icon.shown)
			assert.are.equal("Errand", fontStrings[5].text)
			local hover = row.noticeHover
			assert.is_true(hover.shown)
			hover.OnEnter(hover)
			assert.is_true(GameTooltip.shown)
			assert.is_true(GameTooltip:IsOwned(hover))
			assert.are.equal(title, GameTooltip.text)
			assert.is_not_nil(GameTooltip.line:find(fix, 1, true), reason)
			hover.OnLeave(hover)
			assert.is_false(GameTooltip.shown)
		end
	end)

	it("covers wrapped notices with a hover area that leaves clicks alone and addresses you directly", function()
		loadPanel()
		QuestWithFriendsDB.panelSize = { width = 300, height = 360 }
		QuestWithFriends.Panel.show({ group(nil) }, false, true, nil, nil, {
			{ player = "You", reason = "oversized" },
			{ player = "Julia", reason = "native" },
		})
		local first, second = fontStrings[4], fontStrings[5]
		assert.is_true(second:GetStringHeight() > 15)
		assert.same({ panel, "TOPLEFT", 23, first.points.TOPLEFT[2] }, first.noticeHover.points.TOPLEFT)
		assert.are.equal(second.points.TOPLEFT[2], second.noticeHover.points.TOPLEFT[4])
		assert.are.equal(second.width + 18, second.noticeHover.width)
		assert.is_true(second.noticeHover.height >= second:GetStringHeight())
		assert.is_true(first.noticeHover.mouseEnabled)
		assert.is_false(first.noticeHover.mouseClickEnabled)
		first.noticeHover.OnEnter(first.noticeHover)
		assert.are.equal(
			"Your quest log is too large to share with the party. Abandon some quests until it fits.",
			GameTooltip.line
		)
	end)

	it("clears icons, styling and actions when warning rows become quest headings", function()
		loadPanel()
		QuestWithFriends.Panel.show({}, false, true, nil, nil, { { player = "Bob", reason = "unknown" } })
		local row, icon = fontStrings[4], fontStrings[4].icon
		assert.is_true(icon.shown)
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, function() end)
		assert.are.equal("Errand", row.text)
		assert.is_false(icon.shown)
		assert.are.equal(242, row.width)
		assert.same({ 0.94, 0.95, 0.97 }, row.color)
		QuestWithFriends.Panel.show({}, false, true, nil, nil, { { player = "Bob", reason = "unknown" } })
		assert.is_false(row.shareButton.shown)
		assert.is_nil(row.questID)
	end)

	it("keeps long headings on one line beside Share and exposes the full title on hover", function()
		loadPanel()
		local data = group(42)
		data.title = string.rep("Long quest title ", 20)
		QuestWithFriends.Panel.show({ data }, true, true, nil, function() end)
		local row = fontStrings[4]
		assert.are.equal(242, row.width)
		assert.is_false(row.wordWrap)
		assert.are.equal(125, panel.height)
		row.toggleButton.OnEnter(row.toggleButton)
		assert.are.equal(data.title, GameTooltip.text)
		assert.are.equal("Click to collapse", GameTooltip.line)
		row.toggleButton.OnLeave(row.toggleButton)
		assert.is_false(GameTooltip.shown)
	end)

	it("hides share buttons for rows no longer visible and requires a callback", function()
		loadPanel()
		QuestWithFriends.Panel.show({ group(42) }, true, true)
		assert.are.equal(2, #buttons)
		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, function() end)
		assert.is_true(buttons[3].shown)
		QuestWithFriends.Panel.show({}, true, true)
		assert.is_false(buttons[3].shown)
	end)

	it("keeps every quest and action reachable by scrolling and clears reused rows", function()
		loadPanel()
		local groups = {}
		for index = 1, 25 do
			groups[index] = group(index)
			groups[index].title = "Errand " .. index
		end
		QuestWithFriends.Panel.show(groups, true, true, nil, function() end)
		assert.are.equal(51, #buttons)
		assert.are.equal(25, #textures)
		assert.are.equal("Errand 25", fontStrings[52].text)
		assert.are.equal("Julia: Missing", plain(fontStrings[53].text))
		assert.are.equal(360, panel.height)
		assert.is_true(panel.scroll.ScrollBar.shown)
		panel.scroll.OnMouseWheel(panel.scroll, -1000)
		assert.are.equal(panel.scrollRange, panel.scroll.scroll)
		assert.are.equal(panel.content, fontStrings[52]:GetParent())
		assert.are.equal(218, fontStrings[52].width)
		QuestWithFriends.Panel.show({}, true, true)
		for index = 2, #buttons do
			assert.is_false(buttons[index].shown)
		end
		for _, icon in ipairs(textures) do
			assert.is_false(icon.shown)
		end
	end)

	it("renders every detail of an oversized quest and pins connection notices outside the scroll body", function()
		loadPanel()
		local differences = {}
		for index = 1, 25 do
			differences[index] = {
				player = "Julia",
				kind = "needs",
				reason = "objective",
				objective = { text = "Task " .. index, have = 0, need = 1 },
			}
		end
		QuestWithFriends.Panel.show(
			{ group(42, differences), group(43) },
			false,
			true,
			nil,
			function() end,
			{ { player = "Bob", reason = "unknown" } }
		)
		assert.are.equal("Errand", fontStrings[5].text)
		assert.are.equal("Julia: Task 25 0/1", plain(fontStrings[30].text))
		assert.are.equal("Errand", fontStrings[31].text)
		assert.are.equal(5, #buttons)
		assert.are.equal(panel, fontStrings[4]:GetParent())
		assert.are.equal(panel.content, fontStrings[5]:GetParent())
		assert.are.equal(panel.content, fontStrings[30]:GetParent())
		assert.is_true(panel.scrollRange > 0)
		local noticePoint = fontStrings[4].point
		panel.scroll.OnMouseWheel(panel.scroll, -3)
		assert.same(noticePoint, fontStrings[4].point)
	end)

	it("toggles independently while keeping Share and the comparison status visible", function()
		loadPanel()
		local shared
		QuestWithFriends.Panel.show({ group(42), group(43) }, true, true, nil, function(id)
			shared = id
		end)
		local first, second = fontStrings[4], fontStrings[6]
		assert.are.equal(-math.pi / 2, first.toggleButton.indicator.rotation)
		assert.are.equal(
			"Interface\\AddOns\\QuestWithFriends\\Media\\QuestToggle",
			first.toggleButton.indicator.texture
		)
		assert.is_nil(first.toggleButton.indicator.texCoord)
		assert.same({ 12, 12 }, first.toggleButton.indicator.size)
		assert.same({ "LEFT", "LEFT", 0, 2 }, first.toggleButton.indicator.point)
		assert.same({ 0.72, 0.79, 0.88 }, first.toggleButton.indicator.color)
		assert.is_false(first.toggleButton.summary.shown)
		first.toggleButton.OnClick()
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
		assert.is_nil(QuestWithFriendsDB.collapsedQuests[43])
		assert.are.equal(0, first.toggleButton.indicator.rotation)
		assert.same({ "LEFT", "LEFT", 0, 2 }, first.toggleButton.indicator.point)
		assert.are.equal(20, first.toggleButton.size[2])
		assert.are.equal("1 missing", first.toggleButton.summary.text)
		assert.is_true(first.toggleButton.summary.shown)
		assert.is_true(first.shareButton.shown)
		first.shareButton.OnClick()
		assert.are.equal(42, shared)
		assert.is_true(first.collapsed)
		assert.are.equal("Errand", fontStrings[5].text)
		assert.are.equal("Julia: Missing", plain(second.text))
		assert.are.equal("Party out of sync", panel.status.text)
		first.toggleButton.OnClick()
		assert.is_nil(QuestWithFriendsDB.collapsedQuests[42])
		assert.are.equal(-math.pi / 2, first.toggleButton.indicator.rotation)
		assert.is_false(first.toggleButton.summary.shown)
		assert.are.equal("Julia: Missing", plain(fontStrings[5].text))
	end)

	it("remembers group IDs across reloads, filters, temporary disappearance and progress updates", function()
		loadPanel()
		local data = group(42)
		data.shareQuestID = 77
		QuestWithFriends.Panel.show({ data }, true, true, nil, function() end)
		fontStrings[4].toggleButton.OnClick()
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
		assert.is_nil(QuestWithFriendsDB.collapsedQuests[77])
		QuestWithFriends.Panel.show({}, true, false)
		QuestWithFriends.Panel.hide()
		buttons, fontStrings, textures = {}, {}, {}
		loadPanel()
		data.title = "Renamed errand"
		data.differences = { { player = "Bob", kind = "needs", reason = "active" } }
		QuestWithFriends.Panel.show({ data, group(43) }, true, false)
		local row = fontStrings[4]
		assert.are.equal("Renamed errand", row.text)
		assert.is_true(row.collapsed)
		assert.are.equal("1 needs progress", row.toggleButton.summary.text)
		assert.is_false(fontStrings[5].collapsed)
		assert.are.equal("Julia: Missing", plain(fontStrings[6].text))
	end)

	it("counts distinct affected players rather than objective rows", function()
		loadPanel()
		QuestWithFriendsDB.collapsedQuests[42] = true
		local objective = { text = "Gnolls", have = 3, need = 8 }
		QuestWithFriends.Panel.show({
			group(42, {
				{ player = "Julia", kind = "needs", reason = "objective", objective = objective },
				{ player = "Julia", kind = "needs", reason = "objective", objective = objective },
				{ player = "You", kind = "needs", reason = "objective", objective = objective },
			}),
		}, true, true)
		local row = fontStrings[4]
		assert.are.equal("2 need progress", row.toggleButton.summary.text)
		assert.are.equal(302 - #"2 need progress" * 6 - 8, row.width)
		assert.is_nil(fontStrings[5])
		QuestWithFriends.Panel.show({
			group(42, {
				{ player = "You", kind = "needs", reason = "active" },
				{ player = "Julia", kind = "ahead", reason = "ready" },
			}),
		}, true, true)
		assert.are.equal("2 affected", row.toggleButton.summary.text)
	end)

	it("keeps readiness visible in collapsed headings only when every affected player is ready", function()
		loadPanel()
		QuestWithFriendsDB.collapsedQuests[42] = true
		local function ready(player)
			return { player = player, kind = "ahead", reason = "ready" }
		end
		local function objective(player, kind, informational)
			return {
				player = player,
				kind = kind,
				reason = "objective",
				informational = informational,
				objective = { text = "Linen Cloth", have = 10, need = 10, spare = 2 },
			}
		end
		for _, case in ipairs({
			{ "1 ready", { ready("You") } },
			{ "2 ready", { ready("You"), ready("Julia") } },
			{ "1 ready", { objective("You", "ahead"), ready("You") } },
			{ "1 ready", { ready("You"), objective("Julia", "progress", true) } },
			{ "2 affected", { ready("You"), objective("Julia", "ahead") } },
			{ "2 affected", { ready("You"), { player = "Julia", kind = "ahead", reason = "completed" } } },
			{ "2 affected", { ready("You"), { player = "Julia", kind = "missing", reason = "missing" } } },
		}) do
			QuestWithFriends.Panel.show({ group(42, case[2]) }, true, true)
			assert.are.equal(case[1], fontStrings[4].toggleButton.summary.text)
		end
	end)

	it("does not count finished item holders as needing progress in collapsed summaries", function()
		loadPanel()
		QuestWithFriendsDB.collapsedQuests[42] = true
		QuestWithFriends.Panel.show({
			group(42, {
				{
					player = "You",
					kind = "ahead",
					reason = "objective",
					objective = { text = "Linen Cloth", have = 10, need = 10, spare = 2 },
				},
				{
					player = "Julia",
					kind = "needs",
					reason = "objective",
					objective = { text = "Linen Cloth", have = 3, need = 10 },
				},
			}),
		}, true, true)
		assert.are.equal("2 affected", fontStrings[4].toggleButton.summary.text)
	end)

	it("uses one row per collapsed quest and expands the scroll range with its details", function()
		loadPanel()
		local groups = {}
		for index = 1, 25 do
			groups[index] = group(index)
			groups[index].title = "Errand " .. index
			QuestWithFriendsDB.collapsedQuests[index] = true
		end
		QuestWithFriends.Panel.show(groups, true, true)
		assert.are.equal("Errand 25", fontStrings[28].text)
		local range = panel.scrollRange
		fontStrings[4].toggleButton.OnClick()
		assert.are.equal("Julia: Missing", plain(fontStrings[5].text))
		assert.are.equal("Errand 25", fontStrings[29].text)
		assert.are.equal(range + 18, panel.scrollRange)
	end)

	it("keeps notices visible and clears heading actions and tooltips when rows are reused", function()
		loadPanel()
		QuestWithFriendsDB.collapsedQuests[42] = true
		QuestWithFriends.Panel.show({ group(42) }, false, true, nil, nil, { { player = "Bob", reason = "stale" } })
		assert.are.equal("Bob: Quest data stale · /qwf to refresh", plain(fontStrings[4].text))
		assert.are.equal("Party status incomplete", panel.status.text)
		local row = fontStrings[5]
		row.toggleButton.OnEnter(row.toggleButton)
		assert.are.equal("Click to expand", GameTooltip.line)
		assert.is_true(GameTooltip.shown)
		QuestWithFriends.Panel.show({}, false, true, nil, nil, {
			{ player = "Bob", reason = "stale" },
			{ player = "Julia", reason = "waiting" },
		})
		assert.is_false(GameTooltip.shown)
		assert.is_false(row.toggleButton.shown)
		assert.is_nil(row.groupID)
		assert.is_true(row.wordWrap)
		row.toggleButton.OnClick()
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
		local notice = fontStrings[4]
		notice.noticeHover.OnEnter(notice.noticeHover)
		assert.is_true(GameTooltip.shown)
		QuestWithFriends.Panel.show({ group(43) }, true, true)
		assert.is_false(GameTooltip.shown)
		assert.is_false(notice.noticeHover.shown)
		notice.toggleButton.OnEnter(notice.toggleButton)
		assert.are.equal("Errand", GameTooltip.text)
		assert.is_true(GameTooltip:IsOwned(notice.toggleButton))
		notice.toggleButton.OnLeave(notice.toggleButton)
		assert.is_false(GameTooltip.shown)
		assert.is_false(fontStrings[4].collapsed)
		assert.are.equal("Julia: Missing", plain(row.text))
		assert.is_false(row.toggleButton.shown)
	end)

	it("ignores invalid saved collapse preferences", function()
		QuestWithFriendsDB.collapsedQuests = "invalid"
		loadPanel()
		assert.same({}, QuestWithFriendsDB.collapsedQuests)
		QuestWithFriendsDB.collapsedQuests[42] = "true"
		QuestWithFriends.Panel.show({ group(42) }, true, true)
		assert.is_false(fontStrings[4].collapsed)
	end)

	it("saves a dragged position and restores it after a reload", function()
		loadPanel()
		assert.same({ "TOPLEFT", "TOPLEFT", 1216, -180 }, panel.point)
		QuestWithFriends.Panel.setLocked(false)
		panel.header.OnDragStart(panel.header)
		panel.left, panel.top = 140, 620
		panel.header.OnDragStop(panel.header)
		assert.is_true(panel.stopped)
		assert.same({ x = 140, y = -280 }, QuestWithFriendsDB.panelPosition)
		assert.same({ "TOPLEFT", "TOPLEFT", 140, -280 }, panel.point)
		assert.are.equal(1460, panel.bounds[3])
		loadPanel()
		assert.same({ "TOPLEFT", "TOPLEFT", 140, -280 }, panel.point)
	end)

	it("labels preview data, disables sharing and keeps sample collapse choices out of saved settings", function()
		loadPanel()
		local shared, stopped = false, false
		local collapsed = {}
		QuestWithFriends.Panel.show(
			{ group(-1) },
			true,
			true,
			nil,
			function()
				shared = true
			end,
			nil,
			nil,
			{
				preview = true,
				collapsedQuests = collapsed,
				onStop = function()
					stopped = true
					QuestWithFriends.Panel.hide()
				end,
			}
		)
		assert.are.equal("Preview · Sample party data", panel.status.text)
		assert.are.equal("GameFontHighlightSmall", panel.status.fontObject)
		assert.are.equal("LEFT", panel.status.justifyH)
		assert.same({ 0.72, 0.78, 0.85 }, panel.status.color)
		assert.same({ panel.stopPreview, "RIGHT", 8, 0 }, panel.status.points.LEFT)
		assert.is_nil(panel.status.points.TOPLEFT)
		assert.are.equal(-36, panel.scope.points.TOPLEFT[2])
		assert.are.equal(-56, panel.scroll.points.TOPLEFT[4])
		local row = fontStrings[4]
		assert.is_true(row.shareButton.shown)
		assert.is_false(row.shareButton.enabled)
		row.shareButton.OnClick()
		assert.is_false(shared)
		row.shareButton.OnEnter(row.shareButton)
		assert.are.equal("Sample quest only. Sharing is disabled in preview.", GameTooltip.line)
		row.toggleButton.OnClick()
		assert.is_true(collapsed[-1])
		assert.same({}, QuestWithFriendsDB.collapsedQuests)
		assert.is_true(row.collapsed)
		assert.is_true(panel.stopPreview.shown)
		panel.stopPreview.OnClick()
		assert.is_true(stopped)
		assert.is_false(panel.shown)

		QuestWithFriends.Panel.show({ group(42) }, true, true, nil, function() end)
		assert.are.equal("Party out of sync", panel.status.text)
		assert.are.equal("GameFontHighlight", panel.status.fontObject)
		assert.are.equal("LEFT", panel.status.justifyH)
		assert.same({ 0.98, 0.73, 0.40 }, panel.status.color)
		assert.is_false(panel.stopPreview.shown)
		assert.are.equal(-36, panel.status.points.TOPLEFT[2])
		assert.is_nil(panel.status.points.LEFT)
		assert.are.equal(-54, panel.scope.points.TOPLEFT[2])
		assert.are.equal(-74, panel.scroll.points.TOPLEFT[4])
		assert.is_true(row.shareButton.enabled)
		assert.is_false(row.collapsed)
		row.toggleButton.OnClick()
		assert.is_true(QuestWithFriendsDB.collapsedQuests[42])
	end)

	it("makes screenshot samples look live without allowing sharing or saving sample collapse choices", function()
		loadPanel()
		local shared, stopped = false, false
		local collapsed = {}
		local presentation = {
			preview = true,
			collapsedQuests = collapsed,
			onStop = function()
				stopped = true
			end,
		}
		local function show(groups, complete)
			QuestWithFriends.Panel.show(groups, complete, true, nil, function()
				shared = true
			end, nil, nil, presentation)
		end
		show({ group(-1) }, true)
		assert.is_true(panel.stopPreview.shown)
		panel.scroll:SetVerticalScroll(20)
		presentation.screenshot = true
		show({ group(-1) }, true)
		assert.are.equal(0, panel.scroll:GetVerticalScroll())
		assert.are.equal("Party out of sync", panel.status.text)
		assert.are.equal("GameFontHighlight", panel.status.fontObject)
		assert.same({ 0.98, 0.73, 0.40 }, panel.status.color)
		assert.are.equal(-36, panel.status.points.TOPLEFT[2])
		assert.is_nil(panel.status.points.LEFT)
		assert.are.equal(-54, panel.scope.points.TOPLEFT[2])
		assert.are.equal(-74, panel.scroll.points.TOPLEFT[4])
		assert.are.equal(8, panel.scroll.points.BOTTOMRIGHT[4])
		assert.is_false(panel.stopPreview.shown)
		assert.is_false(stopped)
		local row = fontStrings[4]
		assert.is_true(row.shareButton.shown)
		assert.is_true(row.shareButton.enabled)
		row.shareButton.OnClick()
		assert.is_false(shared)
		row.shareButton.OnEnter(row.shareButton)
		assert.are.equal("Offers this quest to the party. WoW determines who can accept it.", GameTooltip.line)
		row.toggleButton.OnClick()
		assert.is_true(collapsed[-1])
		assert.same({}, QuestWithFriendsDB.collapsedQuests)
		panel.scroll:SetVerticalScroll(20)
		presentation.scenario = "synced"
		show({}, true)
		assert.are.equal(0, panel.scroll:GetVerticalScroll())
		assert.are.equal("Party in sync", panel.status.text)
		show({}, false)
		assert.are.equal("Party status incomplete", panel.status.text)
		presentation.screenshot = false
		show({ group(-1) }, true)
		assert.are.equal("Preview · Sample party data", panel.status.text)
		assert.is_true(panel.stopPreview.shown)
		assert.is_false(row.shareButton.enabled)
	end)

	it("keeps the preview notice in the footer even without an exit callback", function()
		loadPanel()
		QuestWithFriends.Panel.show({ group(-1) }, true, true, nil, nil, nil, nil, { preview = true })
		assert.are.equal("Preview · Sample party data", panel.status.text)
		assert.same({ panel, "BOTTOMLEFT", 14, 19 }, panel.status.points.LEFT)
		assert.are.equal(35, panel.scroll.points.BOTTOMRIGHT[4])
		assert.is_nil(panel.stopPreview)
	end)

	local function setAppearance(key, value)
		QuestWithFriends.Appearance.set(key, value)
	end

	it("applies saved background opacity and color live without fading the border", function()
		loadPanel()
		assert.same({ 6 / 255, 9 / 255, 14 / 255, 0.94 }, panel.backdropColor)
		assert.are.equal(0.8, panel.backdropBorderColor[4])
		setAppearance("panelOpacity", 47)
		assert.are.equal(47, QuestWithFriendsDB.panelOpacity)
		assert.are.equal(0.47, panel.backdropColor[4])
		assert.are.equal(0.8, panel.backdropBorderColor[4])
		setAppearance("panelOpacity", 250)
		assert.are.equal(100, QuestWithFriendsDB.panelOpacity)
		setAppearance("panelColor", "ff336699")
		assert.are.equal("336699", QuestWithFriendsDB.panelColor)
		assert.same({ 0.2, 0.4, 0.6, 1 }, panel.backdropColor)
		setAppearance("panelColor", "not a color")
		assert.are.equal("06090e", QuestWithFriendsDB.panelColor)
	end)

	it("switches border styles and colors independently of the background", function()
		local backdrops = {}
		loadPanel()
		function panel:SetBackdrop(backdrop)
			backdrops[#backdrops + 1] = backdrop
		end
		setAppearance("panelBorder", "thin")
		local thin = backdrops[#backdrops]
		assert.are.equal("Interface\\Buttons\\WHITE8X8", thin.edgeFile)
		assert.are.equal(1, thin.edgeSize)
		assert.are.equal(1, thin.insets.left)
		setAppearance("panelBorderColor", "ff804000")
		assert.is_true(math.abs(panel.backdropBorderColor[1] - 128 / 255) < 1e-9)
		assert.is_true(math.abs(panel.backdropBorderColor[2] - 64 / 255) < 1e-9)
		assert.are.equal(0, panel.backdropBorderColor[3])
		local before = panel.backdropBorderColor
		setAppearance("panelBorder", "none")
		local none = backdrops[#backdrops]
		assert.is_nil(none.edgeFile)
		assert.are.equal(0, none.insets.left)
		assert.are.equal(before, panel.backdropBorderColor)
		setAppearance("panelBorder", "rounded")
		assert.are.equal("tooltip", QuestWithFriendsDB.panelBorder)
		assert.are.equal("Interface\\Tooltips\\UI-Tooltip-Border", backdrops[#backdrops].edgeFile)
	end)

	it("scales the panel around its saved top-left corner", function()
		QuestWithFriendsDB.panelPosition = { x = 300, y = -20 }
		QuestWithFriendsDB.panelScale = 125
		loadPanel()
		assert.are.equal(1.25, panel:GetScale())
		assert.same({ "TOPLEFT", "TOPLEFT", 300, -20 }, panel.point)
		setAppearance("panelScale", 150)
		assert.are.equal(1.5, panel:GetScale())
		assert.are.equal(250, QuestWithFriendsDB.panelPosition.x)
		assert.is_true(math.abs(QuestWithFriendsDB.panelPosition.y + 50 / 3) < 1e-9)
		setAppearance("panelScale", 10)
		assert.are.equal(50, QuestWithFriendsDB.panelScale)
		assert.are.equal(0.5, panel:GetScale())
	end)

	it("uses addon font objects for text size, font and outline and restores alignment", function()
		local fonts = {}
		local function font(path, size, flags)
			local object = { path = path, size = size, flags = flags }
			function object:GetFont()
				return self.path, self.size, self.flags
			end
			function object:CopyFontObject(other)
				self.path, self.size, self.flags = other:GetFont()
			end
			function object:SetFont(newPath, newSize, newFlags)
				self.path, self.size, self.flags = newPath, newSize, newFlags
			end
			return object
		end
		_G.GameFontNormal = font("Fonts\\FRIZQT__.TTF", 12, "")
		_G.GameFontHighlight = font("Fonts\\FRIZQT__.TTF", 12, "")
		_G.GameFontHighlightSmall = font("Fonts\\FRIZQT__.TTF", 10, "")
		_G.CreateFont = function(name)
			fonts[name] = font()
			return fonts[name]
		end
		local ok, err = pcall(function()
			QuestWithFriendsDB.panelTextScale = 120
			loadPanel()
			local small = fonts.QuestWithFriendsFont_small
			assert.are.equal("QuestWithFriendsFont_small", panel.scope.fontObject)
			assert.are.equal(12, small.size)
			assert.are.equal("Fonts\\FRIZQT__.TTF", small.path)
			panel.scope.justifyH = nil
			setAppearance("panelFont", "arialn")
			setAppearance("panelTextOutline", "thick")
			assert.are.equal("Fonts\\ARIALN.TTF", small.path)
			assert.are.equal("THICKOUTLINE", small.flags)
			assert.are.equal("LEFT", panel.scope.justifyH)
			setAppearance("panelTextScale", 150)
			assert.are.equal(15, small.size)
			assert.are.equal(18, fonts.QuestWithFriendsFont_normal.size)
			setAppearance("panelFont", "lsm:Missing")
			assert.are.equal("Fonts\\FRIZQT__.TTF", small.path)
		end)
		_G.CreateFont, _G.GameFontNormal, _G.GameFontHighlight, _G.GameFontHighlightSmall = nil, nil, nil, nil
		assert(ok, err)
	end)

	it("offers built-in fonts only on Latin clients and adds shared-media fonts", function()
		loadPanel()
		local function keys()
			local result = {}
			for _, choice in ipairs(QuestWithFriends.Appearance.fontChoices()) do
				result[#result + 1] = choice.key
			end
			return table.concat(result, ",")
		end
		local locale = "koKR"
		_G.GetLocale = function()
			return locale
		end
		assert.are.equal("default", keys())
		locale = "enUS"
		_G.LibStub = setmetatable({}, {
			__call = function()
				return {
					List = function()
						return { "Arial Narrow", "Expressway" }
					end,
				}
			end,
		})
		assert.are.equal("default,arialn,frizqt,morpheus,skurri,lsm:Expressway", keys())
		_G.GetLocale, _G.LibStub = nil, nil
	end)

	it("only permits moving and resizing while unlocked and shrinks again when locked", function()
		loadPanel()
		assert.are.equal(83, panel.height)
		assert.is_false(panel.header.mouseEnabled)
		assert.is_true(panel.lock.shown)
		assert.is_false(panel.hint.shown)
		assert.same({ 0, 0.5, 0, 1 }, panel.lock.icon.texCoord)
		assert.is_false(panel.resize.shown)
		panel.header.OnDragStart(panel.header)
		panel.resize.OnMouseDown(panel.resize, "LeftButton")
		assert.is_nil(panel.moving)
		assert.is_nil(panel.sizing)
		panel.lock.OnClick()
		assert.is_false(QuestWithFriendsDB.panelLocked)
		assert.are.equal(360, panel.height)
		assert.is_true(panel.header.mouseEnabled)
		assert.is_true(panel.lock.shown)
		assert.is_true(panel.hint.shown)
		assert.same({ 0.5, 1, 0, 1 }, panel.lock.icon.texCoord)
		assert.is_true(panel.resize.shown)
		panel.resize.OnMouseDown(panel.resize, "RightButton")
		assert.is_nil(panel.sizing)
		panel.resize.OnMouseDown(panel.resize, "LeftButton")
		assert.are.equal("BOTTOMRIGHT", panel.sizing)
		panel:SetSize(420, 240)
		panel.resize.OnMouseUp(panel.resize)
		assert.same({ width = 420, height = 240 }, QuestWithFriendsDB.panelSize)
		assert.are.equal(240, panel.height)
		panel.lock.OnClick()
		assert.is_true(QuestWithFriendsDB.panelLocked)
		assert.are.equal(83, panel.height)
		assert.are.equal(420, panel.width)
		assert.is_false(panel.resize.shown)
		QuestWithFriends.Panel.setLocked(false)
		assert.are.equal(240, panel.height)
	end)

	it("aligns the scroll controls with the header and keeps preview exit clear of resizing", function()
		loadPanel()
		for _, width in ipairs({ 300, 348, 480 }) do
			QuestWithFriendsDB.panelSize = { width = width, height = 360 }
			for _, unlocked in ipairs({ false, true }) do
				QuestWithFriends.Panel.setLocked(not unlocked)
				for _, count in ipairs({ 1, 25 }) do
					local groups = {}
					for index = 1, count do
						groups[index] = group(index)
					end
					QuestWithFriends.Panel.show(groups, true, true, nil, nil, nil, nil, {
						preview = true,
						onStop = function() end,
					})
					local noticeHeight = panel.status:GetStringHeight()
					local footer = math.max(35, noticeHeight + 16)
					assert.same(
						{ "BOTTOMLEFT", "BOTTOMLEFT", 14, 8 + math.max(0, (noticeHeight - 22) / 2) },
						panel.stopPreview.point
					)
					assert.are.equal(100, panel.stopPreview.width)
					assert.same({ panel.stopPreview, "RIGHT", 8, 0 }, panel.status.points.LEFT)
					assert.are.equal(width - 122 - (unlocked and 30 or 14), panel.status.width)
					assert.are.equal(panel, panel.status.parent)
					assert.are.equal(footer, panel.scroll.points.BOTTOMRIGHT[4])
					assert.are.equal(unlocked, panel.resize.shown)
					local scrollBar = panel.scroll.ScrollBar
					local top, bottom = scrollBar.points.TOPRIGHT, scrollBar.points.BOTTOMRIGHT
					assert.are.equal(-11, top[3])
					assert.are.equal(-11, bottom[3])
					assert.are.equal(footer + 16, bottom[4])
					assert.are.equal(panel.scroll.points.TOPLEFT[4] - 16, top[4])
					assert.are.equal(count > 1, scrollBar.shown)
					assert.are.equal(width - (count > 1 and 24 or 0), panel.content.width)
				end
			end
		end
	end)

	it("keeps a header-only panel's scrollbar hidden after a deferred native range update", function()
		loadPanel()
		local scroll = panel.scroll
		local height = panel:GetHeight()
		assert.are.equal(0, panel.scrollRange)
		assert.is_false(scroll.ScrollBar:IsShown())

		-- Native range updates must agree with our layout even when there are no quest rows.
		scroll:GetScript("OnScrollRangeChanged")(scroll, 0, scroll:GetVerticalScrollRange())

		assert.is_false(scroll.ScrollBar:IsShown())
		assert.is_false(scroll.ScrollBar.ScrollUpButton:IsShown())
		assert.is_false(scroll.ScrollBar.ScrollDownButton:IsShown())
		assert.are.equal(0, scroll:GetVerticalScrollRange())
		assert.are.equal(0, scroll.ScrollBar.range[2])
		assert.are.equal(height, panel:GetHeight())
	end)

	it("does not resurrect the scrollbar after an overflowing quest list becomes empty", function()
		loadPanel()
		local groups = {}
		for index = 1, 25 do
			groups[index] = group(index)
		end
		QuestWithFriends.Panel.show(groups, true, true)
		local scroll = panel.scroll
		scroll:GetScript("OnScrollRangeChanged")(scroll, 0, scroll:GetVerticalScrollRange())
		assert.is_true(scroll.ScrollBar:IsShown())
		assert.is_true(scroll.ScrollBar.range[2] > 0)
		scroll:SetVerticalScroll(20)

		QuestWithFriends.Panel.show({}, true, true)
		assert.is_false(scroll.ScrollBar:IsShown())
		assert.are.equal(0, scroll:GetVerticalScroll())
		scroll:GetScript("OnScrollRangeChanged")(scroll, 0, scroll:GetVerticalScrollRange())

		assert.is_false(scroll.ScrollBar:IsShown())
		assert.is_false(scroll.ScrollBar.ScrollUpButton:IsShown())
		assert.is_false(scroll.ScrollBar.ScrollDownButton:IsShown())
		assert.are.equal(0, scroll.ScrollBar.range[2])
		assert.are.equal(0, scroll:GetVerticalScroll())

		QuestWithFriends.Panel.show(groups, true, true)
		scroll:GetScript("OnScrollRangeChanged")(scroll, 0, scroll:GetVerticalScrollRange())
		assert.is_true(scroll.ScrollBar:IsShown())
		assert.is_true(scroll.ScrollBar.ScrollUpButton:IsShown())
		assert.is_true(scroll.ScrollBar.ScrollDownButton:IsShown())
		assert.are.equal(panel.scrollRange, scroll.ScrollBar.range[2])
	end)

	it("updates the lock tooltip and icon when toggled or changed externally", function()
		loadPanel()
		assert.same({ 24, 24 }, panel.lock.size)
		assert.are.equal("Interface\\AddOns\\QuestWithFriends\\Media\\PanelLock", panel.lock.icon.texture)
		assert.same({ "RIGHT", "LEFT", -4, 0 }, panel.lock.point)
		panel.lock.OnEnter(panel.lock)
		assert.are.equal("Unlock to move and resize", GameTooltip.text)
		assert.is_true(GameTooltip.shown)
		local lockedColor = panel.lock.icon.color
		panel.filter:OpenMenu()
		panel.lock.OnClick()
		assert.is_false(panel.filter.menuOpen)
		assert.are.equal("Lock panel", GameTooltip.text)
		assert.are_not.same(lockedColor, panel.lock.icon.color)
		QuestWithFriends.Panel.setLocked(true)
		assert.are.equal("Unlock to move and resize", GameTooltip.text)
		assert.same(lockedColor, panel.lock.icon.color)
		panel.lock.OnLeave(panel.lock)
		assert.is_false(GameTooltip.shown)
		QuestWithFriends.Panel.setLocked(false)
		assert.is_false(GameTooltip.shown)
		panel.lock.OnEnter(panel.lock)
		panel.lock:Hide()
		assert.is_false(GameTooltip.shown)
	end)

	it("passes both lock states through the presentation callback", function()
		loadPanel()
		local locks = {}
		QuestWithFriends.Panel.show({}, true, true, nil, nil, nil, nil, {
			onLock = function(locked)
				locks[#locks + 1] = locked
				QuestWithFriends.Panel.setLocked(locked)
			end,
		})
		panel.lock.OnClick()
		assert.is_false(QuestWithFriendsDB.panelLocked)
		panel.lock.OnClick()
		assert.is_true(QuestWithFriendsDB.panelLocked)
		assert.same({ false, true }, locks)
	end)

	it("restores account-wide size and lock preferences after reloading", function()
		QuestWithFriendsDB.panelSize = { width = 480, height = 220 }
		QuestWithFriendsDB.panelLocked = false
		loadPanel()
		assert.are.equal(480, panel.width)
		assert.are.equal(220, panel.height)
		loadPanel()
		assert.are.equal(480, panel.width)
		assert.are.equal(220, panel.height)
		QuestWithFriends.Panel.setLocked(true)
		loadPanel()
		assert.are.equal(480, panel.width)
		assert.are.equal(83, panel.height)
	end)

	it("reflows wrapped objectives on resize without scaling text or changing sharing", function()
		loadPanel()
		QuestWithFriends.Panel.show({
			group(42, {
				{
					player = "Julia",
					kind = "needs",
					reason = "objective",
					objective = {
						text = string.rep("Long objective ", 12),
						have = 2,
						need = 8,
					},
				},
			}),
		}, true, true, nil, function() end)
		local narrow = panel.content.height
		QuestWithFriends.Panel.setLocked(false)
		panel.resize.OnMouseDown(panel.resize, "LeftButton")
		panel:SetSize(600, 360)
		panel.resize.OnMouseUp(panel.resize)
		assert.is_true(panel.content.height < narrow)
		assert.are.equal(544, fontStrings[5].width)
		assert.is_true(fontStrings[4].shareButton.shown)
	end)

	it("preserves the visible quest when activity sorting or notices change", function()
		loadPanel()
		local groups = {}
		for index = 1, 15 do
			groups[index] = group(index)
		end
		QuestWithFriends.Panel.show(groups, true, true)
		panel.scroll:SetVerticalScroll(43 * 4 + 5)
		local last = table.remove(groups)
		table.insert(groups, 1, last)
		QuestWithFriends.Panel.show(groups, false, true, nil, nil, { { player = "Bob", reason = "offline" } })
		assert.are.equal(43 * 5 + 5, panel.scroll.scroll)
		QuestWithFriends.Panel.show({}, true, true)
		assert.are.equal(0, panel.scroll.scroll)
		assert.is_false(panel.scroll.ScrollBar.shown)
	end)

	it("raises the usable minimum for pinned notices without overwriting the saved ceiling", function()
		QuestWithFriendsDB.panelSize = { width = 300, height = 150 }
		loadPanel()
		local notices = {}
		for index = 1, 4 do
			notices[index] = { player = "Friend " .. index, reason = "waiting" }
		end
		local differences = {}
		for index = 1, 20 do
			differences[index] = { player = "Julia", kind = "missing", reason = "missing" }
		end
		QuestWithFriends.Panel.show({ group(nil, differences) }, false, true, nil, nil, notices)
		assert.is_true(panel.height > 150)
		assert.are.equal(150, QuestWithFriendsDB.panelSize.height)
		assert.is_true(panel.scrollRange > 0)
		for index = 4, 7 do
			assert.are.equal(panel, fontStrings[index]:GetParent())
		end
		QuestWithFriends.Panel.show({ group(nil, differences) }, true, true)
		assert.are.equal(150, panel.height)
	end)

	it("validates non-finite and out-of-range saved dimensions and clamps offscreen positions", function()
		for _, size in ipairs({ "bad", { width = 0 / 0, height = math.huge }, { width = -1, height = -1 } }) do
			QuestWithFriendsDB.panelSize = size
			QuestWithFriendsDB.panelPosition = { x = 100000, y = -100000 }
			loadPanel()
			assert.is_true(panel.width >= 300 and panel.width <= UIParent.width)
			assert.is_true(panel.height >= 83 and panel.height <= UIParent.height)
			assert.is_true(QuestWithFriendsDB.panelPosition.x <= UIParent.width - panel.width)
			assert.is_true(QuestWithFriendsDB.panelPosition.y >= panel.height - UIParent.height)
		end
	end)

	it("adapts to display and UI-scale changes without discarding the preferred size", function()
		QuestWithFriendsDB.panelSize = { width = 800, height = 700 }
		QuestWithFriendsDB.panelLocked = false
		loadPanel()
		UIParent.width, UIParent.height = 640, 480
		panel.OnEvent(panel, "DISPLAY_SIZE_CHANGED")
		assert.are.equal(640, panel.width)
		assert.are.equal(480, panel.height)
		assert.same({ width = 800, height = 700 }, QuestWithFriendsDB.panelSize)
		UIParent.width, UIParent.height = 1600, 900
		panel.OnEvent(panel, "DISPLAY_SIZE_CHANGED")
		assert.are.equal(800, panel.width)
		assert.are.equal(700, panel.height)
		panel.scale = 2
		panel.OnEvent(panel, "UI_SCALE_CHANGED")
		assert.are.equal(800, panel.width)
		assert.are.equal(450, panel.height)
	end)

	it("does not reopen a hidden panel when unlocking and safely ends an interrupted resize", function()
		loadPanel()
		QuestWithFriends.Panel.hide()
		QuestWithFriends.Panel.setLocked(false)
		assert.is_false(panel.shown)
		QuestWithFriends.Panel.show({}, true, true)
		panel.resize.OnMouseDown(panel.resize, "LeftButton")
		panel:SetSize(420, 260)
		QuestWithFriends.Panel.hide()
		assert.is_true(panel.stopped)
		assert.same({ width = 420, height = 260 }, QuestWithFriendsDB.panelSize)
		QuestWithFriends.Panel.show({}, true, true)
		assert.are.equal(260, panel.height)
	end)

	it("uses the default position if saved coordinates are invalid", function()
		QuestWithFriendsDB.panelPosition = { x = "bad", y = -280 }
		loadPanel()
		assert.same({ "TOPLEFT", "TOPLEFT", 1216, -180 }, panel.point)
	end)
end)
