local _, LocMessages = ...
local DEFAULT_PREFIX = "[LOC]"
local LOCTYPES = {"CHARM", "CONFUSE", "DISARM", "FEAR", "FEAR_MECHANIC", "PACIFY", "PACIFYSILENCE", "POSSESS", "ROOT", "SCHOOL_INTERRUPT", "SILENCE", "STUN", "STUN_MECHANIC"}
LocMessages.LOCTYPES = LOCTYPES
LocMessages.DEFAULT_PREFIX = DEFAULT_PREFIX

local GLOBAL_KEYS = {
	["ADDONCOMPARTMENT"] = true,
	["DESIGN"] = true,
	["MMBTN"] = true,
}

local CHAR_KEYS = {
	["ACTIVEPROFILE"] = true,
	["COLLAPSED"] = true,
	["LANGUAGE"] = true,
	["PREFIXDEFAULTAPPLIED"] = true,
	["PROFILEMIGRATED"] = true,
	["WHATSNEW"] = true,
	["WINDOWHEIGHT"] = true,
	["WINDOWWIDTH"] = true,
	["debug"] = true,
}

local PROFILE_DEFAULTS = {
	["channelchat"] = "AUTO",
	["prefix"] = DEFAULT_PREFIX,
	["printnothing"] = false,
	["secretfallbacktext"] = "",
	["showasdamager"] = false,
	["showashealer"] = true,
	["showastank"] = false,
	["showdispelltype"] = true,
	["showinarenas"] = true,
	["showinbgs"] = false,
	["showinenglishonly"] = false,
	["showinraids"] = false,
	["showlocchat"] = true,
	["showlocemote"] = true,
	["showoutsideofinstance"] = false,
	["showsecretfallback"] = false,
	["suffix"] = "",
}

for _, loctype in ipairs(LOCTYPES) do
	PROFILE_DEFAULTS[string.lower(loctype)] = true
	PROFILE_DEFAULTS["prefix_" .. loctype] = ""
	PROFILE_DEFAULTS["suffix_" .. loctype] = ""
end

local profilesReady = false

local function TrimName(name)
	if type(name) ~= "string" then return "" end
	if strtrim then return strtrim(name) end
	return string.match(name, "^%s*(.-)%s*$") or ""
end

local function CreateDefaultProfile()
	local profile = {}
	for key, val in pairs(PROFILE_DEFAULTS) do
		profile[key] = val
	end

	return profile
end

local function CopyProfileValues(source, target)
	for key in pairs(PROFILE_DEFAULTS) do
		target[key] = nil
	end

	for key, defaultVal in pairs(PROFILE_DEFAULTS) do
		if source[key] ~= nil then
			target[key] = source[key]
		else
			target[key] = defaultVal
		end
	end
end

local function HasLegacySettings(tab)
	if type(tab) ~= "table" then return false end
	if tab["PREFIXDEFAULTAPPLIED"] ~= nil then return true end
	for key in pairs(PROFILE_DEFAULTS) do
		if tab[key] ~= nil then return true end
	end

	return false
end

local function UniqueProfileName(profiles, base)
	if profiles[base] == nil then return base end
	local index = 2
	while profiles[base .. " (" .. index .. ")"] ~= nil do
		index = index + 1
	end

	return base .. " (" .. index .. ")"
end

local function ResolveRenamedProfile(profiles, name)
	local renames = type(LOCTAB) == "table" and LOCTAB["PROFILERENAMES"] or nil
	if type(renames) ~= "table" then return name end
	local current = name
	local seen = {}
	local hops = 0
	while current ~= nil and profiles[current] == nil and renames[current] ~= nil and not seen[current] and hops < 16 do
		seen[current] = true
		current = renames[current]
		hops = hops + 1
	end

	return current
end

function LocMessages:GetCharacterProfileName()
	local name = UnitName and UnitName("player") or nil
	local realm = GetRealmName and GetRealmName() or nil
	name = TrimName(name)
	realm = TrimName(realm)
	if name ~= "" and realm ~= "" then return name .. " - " .. realm end
	if name ~= "" then return name end
	return "Default"
end

function LocMessages:InitProfiles()
	LOCTAB = LOCTAB or {}
	LOCTABPC = LOCTABPC or {}
	LOCTAB["PROFILES"] = LOCTAB["PROFILES"] or {}
	local profiles = LOCTAB["PROFILES"]

	if LOCTAB["MMBTNMIGRATED"] == nil then
		LOCTAB["MMBTNMIGRATED"] = true
		if LOCTAB["MMBTN"] == nil and LOCTABPC["MMBTN"] ~= nil then LOCTAB["MMBTN"] = LOCTABPC["MMBTN"] end
		if LOCTAB["minimapPos"] == nil and LOCTABPC["minimapPos"] ~= nil then LOCTAB["minimapPos"] = LOCTABPC["minimapPos"] end
		if LOCTAB["D4MMBTNALWAYSSHOW"] == nil and LOCTABPC["D4MMBTNALWAYSSHOW"] ~= nil then LOCTAB["D4MMBTNALWAYSSHOW"] = LOCTABPC["D4MMBTNALWAYSSHOW"] end
	end

	if LOCTAB["MMBTN"] == nil then LOCTAB["MMBTN"] = true end

	local charName = LocMessages:GetCharacterProfileName()
	if LOCTABPC["PROFILEMIGRATED"] == nil then
		if HasLegacySettings(LOCTABPC) then
			if LOCTABPC["PREFIXDEFAULTAPPLIED"] == nil then
				LOCTABPC["PREFIXDEFAULTAPPLIED"] = true
				if LOCTABPC["prefix"] == nil or LOCTABPC["prefix"] == "" then LOCTABPC["prefix"] = DEFAULT_PREFIX end
			end

			local targetName = UniqueProfileName(profiles, charName)
			local migrated = {}
			for key in pairs(PROFILE_DEFAULTS) do
				if LOCTABPC[key] ~= nil then migrated[key] = LOCTABPC[key] end
			end

			if migrated["prefix"] == nil then migrated["prefix"] = DEFAULT_PREFIX end
			profiles[targetName] = migrated
			LOCTABPC["ACTIVEPROFILE"] = targetName
		else
			local defaultName = LOCTAB["DEFAULTPROFILE"]
			if type(defaultName) == "string" and profiles[defaultName] ~= nil then
				LOCTABPC["ACTIVEPROFILE"] = defaultName
			else
				if profiles[charName] == nil then profiles[charName] = CreateDefaultProfile() end
				LOCTABPC["ACTIVEPROFILE"] = charName
			end
		end

		LOCTABPC["PROFILEMIGRATED"] = true
	end

	local active = LOCTABPC["ACTIVEPROFILE"]
	if type(active) == "string" and profiles[active] == nil then
		active = ResolveRenamedProfile(profiles, active)
		if type(active) == "string" and profiles[active] ~= nil then LOCTABPC["ACTIVEPROFILE"] = active end
	end

	if type(active) ~= "string" or profiles[active] == nil then
		local defaultName = LOCTAB["DEFAULTPROFILE"]
		if type(defaultName) == "string" and profiles[defaultName] ~= nil then
			active = defaultName
		else
			if profiles[charName] == nil then profiles[charName] = CreateDefaultProfile() end
			active = charName
		end

		LOCTABPC["ACTIVEPROFILE"] = active
	end

	if profiles[active]["prefix"] == nil then profiles[active]["prefix"] = DEFAULT_PREFIX end
	profilesReady = true
	return profiles[active], active
end

function LocMessages:GetActiveProfile()
	if not profilesReady then return LocMessages:InitProfiles() end
	local active = type(LOCTABPC) == "table" and LOCTABPC["ACTIVEPROFILE"] or nil
	local profiles = type(LOCTAB) == "table" and LOCTAB["PROFILES"] or nil
	if type(active) == "string" and type(profiles) == "table" and profiles[active] ~= nil then return profiles[active], active end
	return LocMessages:InitProfiles()
end

function LocMessages:GetActiveProfileName()
	local _, name = LocMessages:GetActiveProfile()
	return name
end

function LocMessages:GetProfileNames()
	if not profilesReady then LocMessages:InitProfiles() end
	local names = {}
	for name in pairs(LOCTAB["PROFILES"]) do
		tinsert(names, name)
	end

	table.sort(names, function(a, b)
		local la, lb = string.lower(a), string.lower(b)
		if la ~= lb then return la < lb end
		return a < b
	end)

	return names
end

function LocMessages:GetDefaultProfileName()
	if not profilesReady then LocMessages:InitProfiles() end
	local name = LOCTAB["DEFAULTPROFILE"]
	if type(name) == "string" and LOCTAB["PROFILES"][name] ~= nil then return name end
	return nil
end

function LocMessages:SetDefaultProfile(name)
	if not profilesReady then LocMessages:InitProfiles() end
	if name == nil or name == "" then
		LOCTAB["DEFAULTPROFILE"] = nil
		return true
	end

	if LOCTAB["PROFILES"][name] == nil then return false end
	LOCTAB["DEFAULTPROFILE"] = name
	return true
end

function LocMessages:SelectProfile(name)
	if not profilesReady then LocMessages:InitProfiles() end
	if type(name) ~= "string" or LOCTAB["PROFILES"][name] == nil then return false end
	LOCTABPC["ACTIVEPROFILE"] = name
	if LOCTAB["PROFILES"][name]["prefix"] == nil then LOCTAB["PROFILES"][name]["prefix"] = DEFAULT_PREFIX end
	return true
end

function LocMessages:CreateProfile(name, copyCurrent)
	if not profilesReady then LocMessages:InitProfiles() end
	name = TrimName(name)
	if name == "" then return false, "LID_PROFILEEMPTY" end
	if LOCTAB["PROFILES"][name] ~= nil then return false, "LID_PROFILEEXISTS" end
	local profile = CreateDefaultProfile()
	if copyCurrent ~= false then
		local current = LocMessages:GetActiveProfile()
		CopyProfileValues(current, profile)
	end

	LOCTAB["PROFILES"][name] = profile
	if type(LOCTAB["PROFILERENAMES"]) == "table" then LOCTAB["PROFILERENAMES"][name] = nil end
	LOCTABPC["ACTIVEPROFILE"] = name
	return true
end

function LocMessages:CopyFromProfile(sourceName)
	if not profilesReady then LocMessages:InitProfiles() end
	if type(sourceName) ~= "string" or LOCTAB["PROFILES"][sourceName] == nil then return false end
	local activeName = LocMessages:GetActiveProfileName()
	if sourceName == activeName then return false end
	CopyProfileValues(LOCTAB["PROFILES"][sourceName], LOCTAB["PROFILES"][activeName])
	return true
end

function LocMessages:RenameProfile(oldName, newName)
	if not profilesReady then LocMessages:InitProfiles() end
	newName = TrimName(newName)
	if newName == "" then return false, "LID_PROFILEEMPTY" end
	if oldName == newName then return true end
	if type(oldName) ~= "string" or LOCTAB["PROFILES"][oldName] == nil then return false end
	if LOCTAB["PROFILES"][newName] ~= nil then return false, "LID_PROFILEEXISTS" end
	LOCTAB["PROFILES"][newName] = LOCTAB["PROFILES"][oldName]
	LOCTAB["PROFILES"][oldName] = nil
	LOCTAB["PROFILERENAMES"] = LOCTAB["PROFILERENAMES"] or {}
	for fromName, toName in pairs(LOCTAB["PROFILERENAMES"]) do
		if toName == oldName then LOCTAB["PROFILERENAMES"][fromName] = newName end
	end

	LOCTAB["PROFILERENAMES"][oldName] = newName
	LOCTAB["PROFILERENAMES"][newName] = nil
	if LOCTABPC["ACTIVEPROFILE"] == oldName then LOCTABPC["ACTIVEPROFILE"] = newName end
	if LOCTAB["DEFAULTPROFILE"] == oldName then LOCTAB["DEFAULTPROFILE"] = newName end
	return true
end

function LocMessages:DeleteProfile(name)
	if not profilesReady then LocMessages:InitProfiles() end
	if type(name) ~= "string" or LOCTAB["PROFILES"][name] == nil then return false end
	if name == LocMessages:GetActiveProfileName() then return false end
	LOCTAB["PROFILES"][name] = nil
	if LOCTAB["DEFAULTPROFILE"] == name then LOCTAB["DEFAULTPROFILE"] = nil end
	if type(LOCTAB["PROFILERENAMES"]) == "table" then
		for fromName, toName in pairs(LOCTAB["PROFILERENAMES"]) do
			if toName == name then LOCTAB["PROFILERENAMES"][fromName] = nil end
		end
	end

	return true
end

function LocMessages:ResetProfile()
	if not profilesReady then LocMessages:InitProfiles() end
	local active = LocMessages:GetActiveProfile()
	for key in pairs(active) do
		active[key] = nil
	end

	for key, val in pairs(PROFILE_DEFAULTS) do
		active[key] = val
	end

	return true
end

function LocMessages:GetConfig(str, val)
	if GLOBAL_KEYS[str] then
		LOCTAB = LOCTAB or {}
		if LOCTAB[str] == nil then LOCTAB[str] = val end
		return LOCTAB[str]
	end

	if CHAR_KEYS[str] then
		LOCTABPC = LOCTABPC or {}
		if LOCTABPC[str] == nil then LOCTABPC[str] = val end
		return LOCTABPC[str]
	end

	if not profilesReady then
		LOCTABPC = LOCTABPC or {}
		if LOCTABPC[str] == nil then return val end
		return LOCTABPC[str]
	end

	local profile = LocMessages:GetActiveProfile()
	if profile[str] == nil then profile[str] = val end
	return profile[str]
end

function LocMessages:SetConfig(str, val)
	if GLOBAL_KEYS[str] then
		LOCTAB = LOCTAB or {}
		LOCTAB[str] = val
		return
	end

	if CHAR_KEYS[str] then
		LOCTABPC = LOCTABPC or {}
		LOCTABPC[str] = val
		return
	end

	if not profilesReady then
		LOCTABPC = LOCTABPC or {}
		LOCTABPC[str] = val
		return
	end

	local profile = LocMessages:GetActiveProfile()
	profile[str] = val
end
