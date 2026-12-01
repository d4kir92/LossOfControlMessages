-- By D4KiR
local AddonName, LocMessages = ...
local locset = nil
local DEFAULT_WIDTH = 640
local DEFAULT_HEIGHT = 520
local DEFAULT_PREFIX = "[LOC]"
local ADDED = "2026-12-01"
local LANGUAGES = {{"English", "enUS"}, {"Deutsch", "deDE"}, {"Español (España)", "esES"}, {"Español (México)", "esMX"}, {"Français", "frFR"}, {"Italiano", "itIT"}, {"한국어", "koKR"}, {"Português (Brasil)", "ptBR"}, {"Русский", "ruRU"}, {"简体中文", "zhCN"}, {"繁體中文", "zhTW"}}
local languageNames = {}
for _, info in ipairs(LANGUAGES) do
	languageNames[info[2]] = info[1]
end

function LocMessages:GetLanguage()
	local lang = type(LOCTABPC) == "table" and LOCTABPC["LANGUAGE"] or nil
	if lang ~= nil and languageNames[lang] ~= nil then return lang end
	if languageNames[GetLocale()] ~= nil then return GetLocale() end
	return "enUS"
end

LocMessages.LibTrans = LocMessages.Trans
function LocMessages:Trans(key, lang, ...)
	return LocMessages.LibTrans(self, key, lang or LocMessages:GetLanguage(), ...)
end

function LocMessages:SetLanguage(lang)
	if languageNames[lang] == nil or lang == LocMessages:GetLanguage() then return end
	LOCTABPC = LOCTABPC or {}
	if lang == GetLocale() then
		LOCTABPC["LANGUAGE"] = nil
	else
		LOCTABPC["LANGUAGE"] = lang
	end

	LocMessages:RefreshLanguage()
end

function LocMessages:RefreshLanguage()
	if locset ~= nil then
		locset:RefreshLanguage()
		if locset.locRefreshLanguageButton then locset.locRefreshLanguageButton() end
	end

	if LocMessages.WhatsNew then LocMessages.WhatsNew:RefreshLanguage() end
end

local function LanguageMenu(_, root)
	root:CreateTitle(LocMessages:Trans("LID_LANGUAGE"))
	for _, info in ipairs(LANGUAGES) do
		local lang = info[2]
		root:CreateRadio(format("%s (%s)", info[1], lang), function() return LocMessages:GetLanguage() == lang end, function() LocMessages:SetLanguage(lang) end)
	end
end

function LocMessages:AddLanguageButton(win)
	local parent = win.titleBar or win
	local button
	if LocMessages:GetWoWBuild() == "RETAIL" and LocMessages:CheckTemplates("WowStyle1DropdownTemplate") then
		button = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
		button:SetScale(0.8)
		button:SetSize(162.5, 25)
		button:SetPoint("TOPLEFT", parent, "TOPLEFT", 10, -1.25)
		button:SetSelectionText(function() return languageNames[LocMessages:GetLanguage()] end)
		button:SetTooltip(function(tooltip) tooltip:SetText(LocMessages:Trans("LID_LANGUAGE")) end)
		button:SetupMenu(LanguageMenu)
	else
		button = LocMessages:CreateButton(nil, parent)
		button:SetSize(130, 20)
		button:SetPoint("TOPLEFT", parent, "TOPLEFT", 7, -2)
		button.Arrow = button:CreateTexture(nil, "OVERLAY")
		button.Arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
		button.Arrow:SetSize(16, 16)
		button.Arrow:SetPoint("RIGHT", button, "RIGHT", -2, 0)
		button:SetScript("OnClick", function(sel)
			if MenuUtil and MenuUtil.CreateContextMenu then
				MenuUtil.CreateContextMenu(sel, LanguageMenu)
			else
				local current = 1
				for index, info in ipairs(LANGUAGES) do
					if info[2] == LocMessages:GetLanguage() then current = index end
				end

				LocMessages:SetLanguage(LANGUAGES[current % #LANGUAGES + 1][2])
			end
		end)

		button:SetScript("OnEnter", function(sel)
			GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
			GameTooltip:SetText(LocMessages:Trans("LID_LANGUAGE"))
			GameTooltip:Show()
		end)

		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	local function RefreshButton()
		button:SetText(languageNames[LocMessages:GetLanguage()])
	end

	RefreshButton()
	win.Language = button
	return RefreshButton
end

function LocMessages:ToggleSettings()
	if locset == nil then return end
	locset:Toggle()
end

local LOCTypes = {"CHARM", "CONFUSE", "DISARM", "FEAR", "FEAR_MECHANIC", "PACIFY", "PACIFYSILENCE", "POSSESS", "ROOT", "SCHOOL_INTERRUPT", "SILENCE", "STUN", "STUN_MECHANIC"}
local function GetCollapsed(key)
	if key == nil then return nil end
	if type(LOCTABPC) ~= "table" then return nil end
	if type(LOCTABPC["COLLAPSED"]) ~= "table" then return nil end
	return LOCTABPC["COLLAPSED"][key]
end

local function SetCollapsed(key, collapsed)
	if key == nil then return end
	if type(LOCTABPC) ~= "table" then return end
	if type(LOCTABPC["COLLAPSED"]) ~= "table" then LOCTABPC["COLLAPSED"] = {} end
	if collapsed then
		LOCTABPC["COLLAPSED"][key] = true
	else
		LOCTABPC["COLLAPSED"][key] = nil
	end
end

local function AddCategory(key, label, level, collapsed)
	locset:AddCategory({
		["label"] = label or ("LID_" .. key),
		["key"] = key,
		["search"] = key,
		["level"] = level,
		["collapsed"] = collapsed
	})
end

local function AddCheckbox(key, default, func)
	locset:AddCheckbox({
		["label"] = "LID_" .. key,
		["search"] = key,
		["value"] = LocMessages:GetConfig(key, default),
		["func"] = function(value)
			LOCTABPC[key] = value
			if func then func(value) end
		end
	})
end

local function AddEditbox(key, default, label, search, maxLetters, added)
	locset:AddEditbox({
		["label"] = label or ("LID_" .. key),
		["search"] = search or key,
		["added"] = added,
		["value"] = LocMessages:GetConfig(key, default),
		["maxLetters"] = maxLetters or 20,
		["func"] = function(value) LOCTABPC[key] = value end
	})
end

local function AddAffixes(prefix, default, label)
	AddCategory(string.upper(prefix), label, 2, true)
	AddEditbox(prefix, default, "LID_ALLTYPES", prefix)
	for _, loctype in ipairs(LOCTypes) do
		AddEditbox(prefix .. "_" .. loctype, "", "LID_" .. string.lower(loctype), prefix .. " " .. loctype)
	end
end

function LocMessages:InitSetting()
	LOCTABPC = LOCTABPC or {}
	LocMessages:InitWhatsNew()
	locset = LocMessages:CreateUIWindow({
		["name"] = "LossOfControlMessagesSettings",
		["pTab"] = {"CENTER"},
		["width"] = LocMessages:GetConfig("WINDOWWIDTH", DEFAULT_WIDTH),
		["height"] = LocMessages:GetConfig("WINDOWHEIGHT", DEFAULT_HEIGHT),
		["minWidth"] = 460,
		["minHeight"] = 240,
		["navigation"] = true,
		["onResize"] = function(width, height)
			LOCTABPC["WINDOWWIDTH"] = width
			LOCTABPC["WINDOWHEIGHT"] = height
		end,
		["getCollapsed"] = function(key) return GetCollapsed(key) end,
		["setCollapsed"] = function(key, collapsed) SetCollapsed(key, collapsed) end,
		["title"] = LocMessages:GetSettingsTitle()
	})

	locset.locRefreshLanguageButton = LocMessages:AddLanguageButton(locset)
	locset:SuspendLayout()
	locset:AddSearch()
	AddCategory("GENERAL")
	AddCheckbox("MMBTN", true, function(value)
		if value then
			LocMessages:ShowMMBtn("LocMessages")
		else
			LocMessages:HideMMBtn("LocMessages")
		end
	end)

	if LocMessages.WhatsNew then LocMessages.WhatsNew:AddSettingsCheckbox(locset, ADDED) end

	AddCheckbox("printnothing", false)
	AddCategory("LOCTYPES")
	for _, loctype in ipairs(LOCTypes) do
		AddCheckbox(string.lower(loctype), true)
	end

	AddCategory("VISIBILITY")
	AddCheckbox("showinarenas", true)
	AddCheckbox("showinbgs", false)
	AddCheckbox("showinraids", false)
	AddCheckbox("showoutsideofinstance", false)
	if UnitGroupRolesAssigned and LocMessages:GetWoWBuildNr() > 19999 then
		AddCategory("ROLES", nil, 2)
		AddCheckbox("showashealer", true)
		AddCheckbox("showasdamager", false)
		AddCheckbox("showastank", false)
	end

	AddCategory("OUTPUT")
	AddCheckbox("showlocchat", true)
	AddCheckbox("showlocemote", true)
	AddCheckbox("showdispelltype", true)
	AddCheckbox("showsecretfallback", false)
	AddEditbox("secretfallbacktext", "", nil, nil, 100, ADDED)
	AddCheckbox("showinenglishonly", false)
	locset:AddDropdown({
		["label"] = "LID_channelchat",
		["search"] = "channelchat",
		["value"] = LocMessages:GetConfig("channelchat", "AUTO"),
		["choices"] = {
			{
				["value"] = "AUTO",
				["label"] = "LID_tAUTO"
			},
			{
				["value"] = "PARTY",
				["label"] = "LID_tPARTY"
			},
			{
				["value"] = "RAID",
				["label"] = "LID_tRAID"
			},
			{
				["value"] = "RAID_WARNING",
				["label"] = "LID_tRAID_WARNING"
			},
			{
				["value"] = "INSTANCE_CHAT",
				["label"] = "LID_tINSTANCE_CHAT"
			},
			{
				["value"] = "YELL",
				["label"] = "LID_tYELL"
			},
			{
				["value"] = "SAY",
				["label"] = "LID_tSAY"
			},
		},
		["func"] = function(value) LOCTABPC["channelchat"] = value end
	})

	AddAffixes("prefix", DEFAULT_PREFIX, "LID_prefix")
	AddAffixes("suffix", "", "LID_suffix")
	locset:ResumeLayout()
	LocMessages:AddSlash("loc", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locm", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locmsg", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locmessages", LocMessages.ToggleSettings)
	C_Timer.After(2, function() LocMessages.WhatsNew:ShowIfNew() end)
end

function LocMessages:GetSettingsTitle()
	return format("|T%s:16:16:0:0|t LossOfControlMessages by |cff55d2ffD4KiR |T132115:16:16:0:0|t v%s", LocMessages:GetAddonIcon(), LocMessages:GetVersion())
end

function LocMessages:InitWhatsNew()
	if LocMessages.WhatsNew then return end
	LOCTABPC["WHATSNEW"] = LOCTABPC["WHATSNEW"] or {}
	LocMessages.WhatsNew = LocMessages:CreateUIWhatsNew({
		["name"] = "LossOfControlMessagesWhatsNew",
		["title"] = LocMessages:GetSettingsTitle(),
		["db"] = LOCTABPC["WHATSNEW"],
		["since"] = ADDED,
		["getSettings"] = function() return locset end,
		["addLanguageButton"] = function(win) return LocMessages:AddLanguageButton(win) end
	})
end

local LOCloaded = false
local LOCSETUP = false
function LocMessages:GetSetup()
	return LOCSETUP
end

function LocMessages:SetSetup(val)
	LOCSETUP = val
end

local frame = CreateFrame("FRAME")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
function frame:OnEvent(event, addonName, ...)
	if event == "ADDON_LOADED" and addonName == AddonName then
		frame:UnregisterEvent("ADDON_LOADED")
		LOCTABPC = LOCTABPC or {}
		if LOCTABPC["PREFIXDEFAULTAPPLIED"] == nil then
			LOCTABPC["PREFIXDEFAULTAPPLIED"] = true
			if LOCTABPC["prefix"] == nil or LOCTABPC["prefix"] == "" then LOCTABPC["prefix"] = DEFAULT_PREFIX end
		end

		LocMessages:SetVersion()
		LocMessages:CreateMinimapButton({
			["name"] = "LocMessages",
			["icon"] = LocMessages:GetAddonIcon(),
			["dbtab"] = LOCTABPC,
			["vTT"] = {{format("|T%s:16:16:0:0|t LossOfControlMessages", LocMessages:GetAddonIcon()),"v" .. LocMessages:GetVersion()}, {LocMessages:Trans("LID_LEFTCLICK"), LocMessages:Trans("LID_OPENSETTINGS")}, {LocMessages:Trans("LID_RIGHTCLICK"), LocMessages:Trans("LID_OPENSETTINGS")}, {LocMessages:Trans("LID_SHIFTRIGHTCLICK"), LocMessages:Trans("LID_HIDEMINIMAPBUTTON")}},
			["funcL"] = function() LocMessages:ToggleSettings() end,
			["funcR"] = function() LocMessages:ToggleSettings() end,
			["funcSR"] = function()
				LocMessages:SV(LOCTABPC, "MMBTN", false)
				LocMessages:MSG("Minimap Button is now hidden.")
				LocMessages:HideMMBtn("LocMessages")
			end,
			["dbkey"] = "MMBTN"
		})
	elseif event == "PLAYER_LOGIN" and not LOCloaded then
		frame:UnregisterEvent("PLAYER_LOGIN")
		LOCloaded = true
		C_Timer.After(0, function()
			LocMessages:SetSetup(true)
			LocMessages:SetupLOC()
		end)
	end
end

frame:SetScript("OnEvent", frame.OnEvent)
