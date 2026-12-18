local _, QWF = ...
QWF = QWF or QuestWithFriends
if QWF.disabled then
	return
end

local Appearance = {}
QWF.Appearance = Appearance

Appearance.DEFAULT_OPACITY = 94
Appearance.DEFAULT_COLOR = "06090e"

local opacityEntries = setmetatable({}, { __mode = "k" })

local function finite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function Appearance.normalizeOpacity(value)
	if not finite(value) then
		return Appearance.DEFAULT_OPACITY
	end
	return math.max(0, math.min(100, math.floor(value + 0.5)))
end

-- Accepts RRGGBB or the AARRGGBB strings produced by Blizzard color swatches; opacity is stored separately.
function Appearance.normalizeColor(value)
	local hex = type(value) == "string" and (value:match("^%x%x(%x%x%x%x%x%x)$") or value:match("^%x%x%x%x%x%x$"))
	return hex and hex:lower() or Appearance.DEFAULT_COLOR
end

function Appearance.colorComponents(hex)
	hex = Appearance.normalizeColor(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function Appearance.normalizeSaved(db)
	db.panelOpacity = Appearance.normalizeOpacity(db.panelOpacity)
	db.panelColor = Appearance.normalizeColor(db.panelColor)
end

local function refreshOpacityEntries()
	for entry in pairs(opacityEntries) do
		if entry:IsShown() and not entry:HasFocus() then
			entry:SetText(tostring(QWF.db.panelOpacity))
		end
	end
end

-- Blizzard's vertical-layout slider has no text field, so pair it with a numeric box for exact values.
local function attachOpacityEntry(frame, setting)
	local sliderGroup = frame.SliderWithSteppers
	if not sliderGroup or not sliderGroup.Slider then
		return
	end
	local entry
	for candidate in pairs(opacityEntries) do
		if candidate:GetParent() == frame then
			entry = candidate
		end
	end
	if not entry then
		local ok, created = pcall(CreateFrame, "EditBox", nil, frame, "InputBoxTemplate")
		if not ok or not created then
			return
		end
		entry = created
		entry:SetSize(34, 20)
		entry:SetAutoFocus(false)
		entry:SetNumeric(true)
		entry:SetMaxLetters(3)
		entry:SetJustifyH("RIGHT")
		entry:SetPoint("LEFT", sliderGroup.Slider, "RIGHT", 26, 0)
		local suffix = entry:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		suffix:SetPoint("LEFT", entry, "RIGHT", 3, 0)
		suffix:SetText("%")
		opacityEntries[entry] = true
	end
	entry:SetScript("OnEnterPressed", function(self)
		local typed = tonumber(self:GetText())
		if typed then
			setting:SetValue(Appearance.normalizeOpacity(typed))
		end
		self:ClearFocus()
	end)
	entry:SetScript("OnEscapePressed", entry.ClearFocus)
	entry:SetScript("OnEditFocusLost", function(self)
		self:SetText(tostring(setting:GetValue()))
	end)
	entry:SetText(tostring(setting:GetValue()))
	entry:Show()
end

local function detachOpacityEntry(frame)
	for entry in pairs(opacityEntries) do
		if entry:GetParent() == frame then
			entry:ClearFocus()
			entry:Hide()
		end
	end
end

function Appearance.addSettings(category, variablePrefix)
	if not (Settings and Settings.RegisterProxySetting) then
		return
	end
	if Settings.CreateColorSwatch and ColorPickerFrame then
		local colorSetting = Settings.RegisterProxySetting(
			category,
			variablePrefix .. "PanelColor",
			Settings.VarType.String,
			"Background color",
			"ff" .. Appearance.DEFAULT_COLOR,
			function()
				return "ff" .. QWF.db.panelColor
			end,
			function(value)
				QWF.Panel.setColor(value)
			end
		)
		Settings.CreateColorSwatch(
			category,
			colorSetting,
			"Choose the panel background color. The picker accepts hex codes. Shared across characters."
		)
	end
	if Settings.CreateSlider and Settings.CreateSliderOptions and Settings.VarType.Number then
		local opacitySetting = Settings.RegisterProxySetting(
			category,
			variablePrefix .. "PanelOpacity",
			Settings.VarType.Number,
			"Background opacity",
			Appearance.DEFAULT_OPACITY,
			function()
				return QWF.db.panelOpacity
			end,
			function(value)
				QWF.Panel.setOpacity(value)
				refreshOpacityEntries()
			end
		)
		local initializer = Settings.CreateSlider(
			category,
			opacitySetting,
			Settings.CreateSliderOptions(0, 100, 1),
			"Drag the slider or type a percentage, then press Enter. Fades the panel background and border; "
				.. "text and buttons stay fully visible. Shared across characters."
		)
		if type(initializer) == "table" and initializer.InitFrame and initializer.Resetter then
			-- Pooled Blizzard rows are reused by other settings, so the box is shown only for this row.
			---@type fun(initializer: table, frame: table)
			local initFrame = initializer.InitFrame
			---@type fun(initializer: table, frame: table)
			local resetter = initializer.Resetter
			function initializer:InitFrame(frame)
				initFrame(self, frame)
				attachOpacityEntry(frame, opacitySetting)
			end
			function initializer:Resetter(frame)
				detachOpacityEntry(frame)
				resetter(self, frame)
			end
		end
	end
end
