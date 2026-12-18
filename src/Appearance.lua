local _, QWF = ...
QWF = QWF or QuestWithFriends
if QWF.disabled then
	return
end

local Appearance = {}
QWF.Appearance = Appearance

local fields = {
	panelScale = { kind = "percent", default = 100, min = 50, max = 200 },
	panelTextScale = { kind = "percent", default = 100, min = 80, max = 150 },
	panelOpacity = { kind = "percent", default = 94, min = 0, max = 100 },
	panelColor = { kind = "color", default = "06090e" },
	panelBorder = { kind = "choice", default = "tooltip", choices = { tooltip = true, thin = true, none = true } },
	panelBorderColor = { kind = "color", default = "47576e" },
	panelFont = { kind = "font", default = "default" },
	panelTextOutline = {
		kind = "choice",
		default = "none",
		choices = { none = true, outline = true, thick = true },
	},
}
Appearance.fields = fields

-- WoW's alternative fonts only cover Latin script; other clients keep the localized default.
local BUILTIN_FONTS = {
	{ key = "arialn", label = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
	{ key = "frizqt", label = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "morpheus", label = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
	{ key = "skurri", label = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local LATIN_LOCALES = {
	enUS = true,
	enGB = true,
	deDE = true,
	frFR = true,
	esES = true,
	esMX = true,
	ptBR = true,
	itIT = true,
}
local OUTLINE_FLAGS = { outline = "OUTLINE", thick = "THICKOUTLINE" }
local FONT_ROLES = {
	normal = "GameFontNormal",
	highlight = "GameFontHighlight",
	small = "GameFontHighlightSmall",
}

local function finite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function sharedMedia()
	local libStub = _G.LibStub
	return type(libStub) == "table" and libStub("LibSharedMedia-3.0", true) or nil
end

local function builtinFontsAvailable()
	local getLocale = _G.GetLocale
	return LATIN_LOCALES[type(getLocale) == "function" and getLocale() or "enUS"] == true
end

function Appearance.normalize(key, value)
	local field = fields[key]
	if field.kind == "percent" then
		if not finite(value) then
			return field.default
		end
		return math.max(field.min, math.min(field.max, math.floor(value + 0.5)))
	elseif field.kind == "color" then
		-- Accepts RRGGBB or the AARRGGBB strings produced by Blizzard color swatches.
		local hex = type(value) == "string" and (value:match("^%x%x(%x%x%x%x%x%x)$") or value:match("^%x%x%x%x%x%x$"))
		return hex and hex:lower() or field.default
	elseif field.kind == "font" then
		if value == "default" then
			return value
		end
		for _, font in ipairs(BUILTIN_FONTS) do
			if value == font.key then
				return value
			end
		end
		-- Shared-media fonts may register after login, so keep the choice and resolve it when drawing.
		if type(value) == "string" and value:match("^lsm:.+") then
			return value
		end
		return field.default
	end
	return field.choices[value] and value or field.default
end

function Appearance.get(key)
	return Appearance.normalize(key, QWF.db[key])
end

function Appearance.normalizeSaved(db)
	for key in pairs(fields) do
		db[key] = Appearance.normalize(key, db[key])
	end
end

function Appearance.colorComponents(hex)
	hex = Appearance.normalize("panelColor", hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function Appearance.fontChoices()
	local choices = { { key = "default", label = "Game default" } }
	if builtinFontsAvailable() then
		for _, font in ipairs(BUILTIN_FONTS) do
			choices[#choices + 1] = font
		end
	end
	local media = sharedMedia()
	if media and media.List then
		local seen = {}
		for _, font in ipairs(BUILTIN_FONTS) do
			seen[font.label] = true
		end
		for _, name in ipairs(media:List("font") or {}) do
			if not seen[name] then
				choices[#choices + 1] = { key = "lsm:" .. name, label = name }
			end
		end
	end
	return choices
end

local function fontPath(key)
	if key ~= "default" and builtinFontsAvailable() then
		for _, font in ipairs(BUILTIN_FONTS) do
			if font.key == key then
				return font.path
			end
		end
	end
	local name = type(key) == "string" and key:match("^lsm:(.+)")
	local media = name and sharedMedia()
	if media and media.IsValid and media:IsValid("font", name) then
		return media:Fetch("font", name)
	end
end

local fontObjects = {}

local function configureFont(role)
	local object = fontObjects[role]
	local base = _G[FONT_ROLES[role]]
	if not object or not base or not base.GetFont then
		return
	end
	object:CopyFontObject(base)
	local path, size, flags = base:GetFont()
	if not path or not size then
		return
	end
	local outline = OUTLINE_FLAGS[Appearance.get("panelTextOutline")]
	object:SetFont(
		fontPath(Appearance.get("panelFont")) or path,
		size * Appearance.get("panelTextScale") / 100,
		outline or flags or ""
	)
end

-- Returns a template name for CreateFontString/SetFontObject. Without CreateFont, the stock object is used.
function Appearance.font(role)
	if not fontObjects[role] and type(_G.CreateFont) == "function" and _G[FONT_ROLES[role]] then
		local name = (QWF.name or "QuestWithFriends") .. "Font_" .. role
		fontObjects[role] = _G[name] or _G.CreateFont(name)
		fontObjects[role].qwfName = name
		configureFont(role)
	end
	return fontObjects[role] and fontObjects[role].qwfName or FONT_ROLES[role]
end

function Appearance.refreshFonts()
	for role in pairs(fontObjects) do
		configureFont(role)
	end
end

function Appearance.set(key, value)
	QWF.db[key] = Appearance.normalize(key, value)
	if fields[key].kind == "font" or key == "panelTextScale" or key == "panelTextOutline" then
		Appearance.refreshFonts()
	end
	if QWF.Panel and QWF.Panel.applyAppearance then
		QWF.Panel.applyAppearance(key)
	end
	Appearance.refreshEntries()
end

-- WoW never collects frames, so a plain table is enough; weak tables also crash the Lua 5.1 sync benchmark.
local entries = {}

function Appearance.refreshEntries()
	for entry in pairs(entries) do
		if entry.setting and entry:IsShown() and not entry:HasFocus() then
			entry:SetText(tostring(entry.setting:GetValue()))
		end
	end
end

-- Blizzard's vertical-layout slider has no text field, so pair it with a numeric box for exact values.
local function attachEntry(frame, setting, key)
	local sliderGroup = frame.SliderWithSteppers
	if not sliderGroup or not sliderGroup.Slider then
		return
	end
	local entry
	for candidate in pairs(entries) do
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
		entries[entry] = true
	end
	-- Pooled rows can move between sliders, so rebind every time a row is initialized.
	entry.setting = setting
	entry:SetScript("OnEnterPressed", function(self)
		local typed = tonumber(self:GetText())
		if typed then
			setting:SetValue(Appearance.normalize(key, typed))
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

local function detachEntry(frame)
	for entry in pairs(entries) do
		if entry:GetParent() == frame then
			entry:ClearFocus()
			entry.setting = nil
			entry:Hide()
		end
	end
end

local function register(category, prefix, key, varType, name)
	local field = fields[key]
	local default = field.default
	local function get()
		return Appearance.get(key)
	end
	if field.kind == "color" then
		-- Blizzard color swatches store AARRGGBB; opacity is a separate setting.
		default = "ff" .. default
		get = function()
			return "ff" .. Appearance.get(key)
		end
	end
	return Settings.RegisterProxySetting(
		category,
		prefix .. key:gsub("^panel", "Panel"),
		varType,
		name,
		default,
		get,
		function(value)
			Appearance.set(key, value)
		end
	)
end

local function addPercentSlider(category, prefix, key, name, tooltip)
	local field = fields[key]
	local setting = register(category, prefix, key, Settings.VarType.Number, name)
	local initializer = Settings.CreateSlider(
		category,
		setting,
		Settings.CreateSliderOptions(field.min, field.max, 1),
		tooltip .. " Drag the slider or type a percentage, then press Enter."
	)
	if type(initializer) == "table" and initializer.InitFrame and initializer.Resetter then
		-- Pooled Blizzard rows are reused by other settings, so the box is shown only for these rows.
		---@type fun(initializer: table, frame: table)
		local initFrame = initializer.InitFrame
		---@type fun(initializer: table, frame: table)
		local resetter = initializer.Resetter
		function initializer:InitFrame(frame)
			initFrame(self, frame)
			attachEntry(frame, setting, key)
		end
		function initializer:Resetter(frame)
			detachEntry(frame)
			resetter(self, frame)
		end
	end
end

local function addDropdown(category, prefix, key, name, options, tooltip)
	local setting = register(category, prefix, key, Settings.VarType.String, name)
	Settings.CreateDropdown(category, setting, function()
		local container = Settings.CreateControlTextContainer()
		for _, option in ipairs(options()) do
			container:Add(option.key, option.label)
		end
		return container:GetData()
	end, tooltip)
end

local function addColor(category, prefix, key, name, tooltip)
	Settings.CreateColorSwatch(category, register(category, prefix, key, Settings.VarType.String, name), tooltip)
end

function Appearance.addSettings(category, prefix)
	if not (Settings and Settings.RegisterProxySetting) then
		return
	end
	local page = category
	if Settings.RegisterVerticalLayoutSubcategory then
		page = Settings.RegisterVerticalLayoutSubcategory(category, "Appearance")
	end
	local hint = " Use /qwf preview to see changes while solo. Shared across characters."
	local sliders = Settings.CreateSlider and Settings.CreateSliderOptions and Settings.VarType.Number
	local dropdowns = Settings.CreateDropdown and Settings.CreateControlTextContainer
	local colors = Settings.CreateColorSwatch and ColorPickerFrame
	if sliders then
		addPercentSlider(
			page,
			prefix,
			"panelScale",
			"Panel scale",
			"Scales the whole panel, including buttons. The top-left corner stays in place." .. hint
		)
		addPercentSlider(page, prefix, "panelTextScale", "Text size", "Scales quest and status text." .. hint)
	end
	if dropdowns then
		addDropdown(
			page,
			prefix,
			"panelFont",
			"Font",
			Appearance.fontChoices,
			"Fonts from LibSharedMedia appear when another addon provides them." .. hint
		)
		addDropdown(page, prefix, "panelTextOutline", "Text outline", function()
			return {
				{ key = "none", label = "None" },
				{ key = "outline", label = "Outline" },
				{ key = "thick", label = "Thick outline" },
			}
		end, "Outlines keep text readable over a transparent background." .. hint)
	end
	if colors then
		addColor(page, prefix, "panelColor", "Background color", "The picker also accepts hex codes." .. hint)
	end
	if sliders then
		addPercentSlider(
			page,
			prefix,
			"panelOpacity",
			"Background opacity",
			"Fades only the background; text and buttons stay fully visible." .. hint
		)
	end
	if dropdowns then
		addDropdown(page, prefix, "panelBorder", "Border", function()
			return {
				{ key = "tooltip", label = "Tooltip" },
				{ key = "thin", label = "Thin line" },
				{ key = "none", label = "None" },
			}
		end, "Border style around the panel." .. hint)
	end
	if colors then
		addColor(page, prefix, "panelBorderColor", "Border color", "The picker also accepts hex codes." .. hint)
	end
end
