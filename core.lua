-- By D4KiR
local _, LocMessages = ...
local function IsSecretClient()
	return (LocMessages.IsForever and LocMessages:IsForever()) or (LocMessages.GetWoWBuildNr and LocMessages:GetWoWBuildNr() >= 120000)
end

local function IsRestrictionActive(kind)
	if kind == nil or C_RestrictedActions == nil then return false end
	if type(C_RestrictedActions.GetAddOnRestrictionState) == "function" then
		local ok, state = pcall(C_RestrictedActions.GetAddOnRestrictionState, kind)
		if not ok or LocMessages:IsSecret(state) then return true end
		local inactive = Enum and Enum.AddOnRestrictionState and Enum.AddOnRestrictionState.Inactive or 0

		return state ~= inactive
	end

	if type(C_RestrictedActions.IsAddOnRestrictionActive) == "function" then
		local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, kind)
		if not ok or LocMessages:IsSecret(active) then return true end

		return active == true
	end

	return false
end

local function IsChatMessagingLocked()
	if C_ChatInfo ~= nil and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
		local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
		if not ok or LocMessages:IsSecret(locked) or locked == true then return true end
	end

	if C_RestrictedActions ~= nil and Enum ~= nil and Enum.AddOnRestrictionType ~= nil then
		local types = Enum.AddOnRestrictionType
		if IsRestrictionActive(types.Chat) or IsRestrictionActive(types.Encounter) or IsRestrictionActive(types.ChallengeMode) or IsRestrictionActive(types.PvPMatch) then return true end
	end

	return false
end

local function IsPlayerInCombat()
	if InCombatLockdown and InCombatLockdown() then return true end
	if type(UnitAffectingCombat) == "function" then
		local ok, inCombat = pcall(UnitAffectingCombat, "player")
		if not ok or LocMessages:IsSecret(inCombat) or inCombat == true then return true end
	end

	return false
end

local function ResolveAutoChannel()
	if LE_PARTY_CATEGORY_INSTANCE ~= nil and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
		return "INSTANCE_CHAT"
	elseif IsInRaid() then
		return "RAID"
	elseif IsInGroup() then
		return "PARTY"
	end

	return nil
end

local function CanSendInContext(inInstance, debugPrefix)
	if GetNumGroupMembers() <= 0 and GetNumSubgroupMembers() <= 0 then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": not in a group") end

		return false
	end

	local inArena = IsActiveBattlefieldArena and IsActiveBattlefieldArena()
	local inBg = (inArena == nil or inArena == false) and UnitInBattleground("player")
	local inRaid = UnitInRaid("player")
	if LocMessages:GetConfig("printnothing", false) == true then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": messages turned off") end

		return false
	elseif inArena and LocMessages:GetConfig("showinarenas", true) == false then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled in arenas") end

		return false
	elseif inBg and LocMessages:GetConfig("showinbgs", false) == false then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled in battlegrounds") end

		return false
	elseif inRaid and LocMessages:GetConfig("showinraids", false) == false then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled in raids") end

		return false
	elseif not inInstance and LocMessages:GetConfig("showoutsideofinstance", false) == false then
		if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled outside of instances") end

		return false
	end

	if UnitGroupRolesAssigned and (LocMessages:GetWoWBuildNr() > 19999 or (LocMessages.IsForever and LocMessages:IsForever())) then
		local role = UnitGroupRolesAssigned("PLAYER")
		if role == "HEALER" and not LocMessages:GetConfig("showashealer", true) then
			if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled for role HEALER") end

			return false
		elseif role == "DAMAGER" and not LocMessages:GetConfig("showasdamager", true) then
			if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled for role DAMAGER") end

			return false
		elseif role == "TANK" and not LocMessages:GetConfig("showastank", true) then
			if debugPrefix then LocMessages:Debug(debugPrefix .. ": disabled for role TANK") end

			return false
		end
	end

	return true
end

local function SendHelpEmote()
	if not LocMessages:GetConfig("showlocemote", true) or not LocMessages:AllowedTo() then return end
	if IsChatMessagingLocked() then
		LocMessages:Debug("Emote not sent: chat messaging lockdown active (Blizzard restriction)")

		return
	end

	local inInstance = IsInInstance()
	if not CanSendInContext(inInstance, "Emote not sent") then return end
	if IsSecretClient() then
		if IsPlayerInCombat() then
			LocMessages:Debug("Emote not sent: restricted in combat on secret client")

			return
		end

		if C_RestrictedActions ~= nil and Enum ~= nil and Enum.AddOnRestrictionType ~= nil then
			local types = Enum.AddOnRestrictionType
			if IsRestrictionActive(types.Combat) or IsRestrictionActive(types.Map) then
				LocMessages:Debug("Emote not sent: combat/map addon restriction active")

				return
			end
		end

		if not inInstance then
			LocMessages:Debug("Emote not sent: restricted outside instance on secret client")

			return
		end
	end

	if C_ChatInfo ~= nil and type(C_ChatInfo.PerformEmote) == "function" then
		C_ChatInfo.PerformEmote("helpme")
	elseif type(DoEmote) == "function" then
		DoEmote("helpme")
	end
end

function LocMessages:AllowedTo()
	local _channel = LocMessages:GetConfig("channelchat", "AUTO")
	if (GetNumGroupMembers() > 0 or GetNumSubgroupMembers() > 0) and LocMessages:GetConfig("printnothing", false) == false then return true end

	return false
end

function LocMessages:DebugValue(value)
	if LocMessages:IsSecret(value) then return "<secret>" end

	return tostring(value)
end

function LocMessages:Debug(msg)
	if LOCTABPC and LOCTABPC["debug"] then
		print("|cff00ccff[LOC Debug]|r " .. msg)
	end
end

SLASH_LOCMESSAGESDEBUG1 = "/locdebug"
SlashCmdList["LOCMESSAGESDEBUG"] = function()
	LOCTABPC = LOCTABPC or {}
	LOCTABPC["debug"] = not LOCTABPC["debug"]
	print("|cff00ccff[LOC Debug]|r " .. (LOCTABPC["debug"] and "ON" or "OFF"))
end

function LocMessages:ToCurrentChat(msg)
	if IsChatMessagingLocked() then
		LocMessages:Debug("Not sent: chat messaging lockdown active (Blizzard restriction)")

		return
	end

	if msg == nil or LocMessages:IsSecret(msg) then
		LocMessages:Debug("Not sent: message is nil or secret")

		return
	end

	local inInstance = IsInInstance()
	if not CanSendInContext(inInstance, "Not sent") then return false end
	local _channel = LocMessages:GetConfig("channelchat", "AUTO")
	if _channel == "AUTO" then
		_channel = ResolveAutoChannel()
	elseif (_channel == "SAY" or _channel == "YELL") and not inInstance then
		local fallback = ResolveAutoChannel()
		LocMessages:Debug("Fallback from " .. tostring(_channel) .. " outside instance to " .. tostring(fallback))
		_channel = fallback
	end

	if type(_channel) ~= "string" or _channel == "" or _channel == "AUTO" or LocMessages:IsSecret(_channel) then
		LocMessages:Debug("Not sent: no valid chat channel")

		return
	end

	local prefix = LocMessages:GetConfig("prefix", "[LOC]")
	local suffix = LocMessages:GetConfig("suffix", "")
	if type(prefix) ~= "string" or prefix == " " then
		prefix = ""
	elseif prefix ~= "" then
		prefix = prefix .. " "
	end

	if type(suffix) ~= "string" or suffix == " " then
		suffix = ""
	elseif suffix ~= "" then
		suffix = " " .. suffix
	end

	local mes = prefix .. msg .. suffix
	if mes ~= nil and not LocMessages:IsSecret(mes) then
		LocMessages:Debug("Sending to " .. tostring(_channel) .. ": " .. LocMessages:DebugValue(mes))
		if C_ChatInfo and C_ChatInfo.SendChatMessage then
			C_ChatInfo.SendChatMessage(mes, _channel)
		elseif SendChatMessage then
			SendChatMessage(mes, _channel)
		end
	end
end

function LocMessages:SetupLOC()
	if LocMessages:GetSetup() then
		if not InCombatLockdown() then
			LocMessages:SetSetup(false)
			LocMessages:InitSetting()
		else
			C_Timer.After(
				0.1,
				function()
					LocMessages:SetupLOC()
				end
			)
		end
	end
end

local function LOCGetAuraDispel(index)
	local _, _, _, dispelType, _, _, _, _, _, spellId = LocMessages:UnitAura("player", index, "HARMFUL")

	return dispelType, spellId
end

local function PlainValue(value)
	if value == nil or LocMessages:IsSecret(value) then return nil end

	return value
end

local function LOCGetSchoolType(sid)
	if sid == nil or LocMessages:IsSecret(sid) then return nil end
	for i = 1, 6 do
		local ok, dispelType, spellId = pcall(LOCGetAuraDispel, i)
		if not ok then return nil end
		if spellId ~= nil and not LocMessages:IsSecret(spellId) and spellId == sid then
			return PlainValue(dispelType)
		end
	end

	return nil
end

local LOCTypes = {"CHARM", "CONFUSE", "DISARM", "FEAR", "FEAR_MECHANIC", "NONE", "PACIFY", "PACIFYSILENCE", "POSSESS", "ROOT", "SCHOOL_INTERRUPT", "SILENCE", "STUN", "STUN_MECHANIC"}
local locsEng = {
	["CHARM"] = "Charmed",
	["CONFUSE"] = "Confused",
	["DISARM"] = "Disarmed",
	["FEAR"] = "Feared",
	["FEAR_MECHANIC"] = "Feared",
	["NONE"] = "None",
	["PACIFY"] = "Pacified",
	["PACIFYSILENCE"] = "Disabled",
	["POSSESS"] = "Possessed",
	["ROOT"] = "Rooted",
	["SCHOOL_INTERRUPT"] = "Interrupted",
	["SILENCE"] = "Silenced",
	["STUN"] = "Stunned",
	["STUN_MECHANIC"] = "Stunned",
}

local locEng = "%s (For %i seconds)"
local secretFallbackNext = 0
local function FormatLOCMessage(text, duration)
	if type(duration) == "number" then
		if LocMessages:GetConfig("showinenglishonly", false) then
			return string.format(locEng, text, LocMessages:MathR(duration, 1))
		end

		return string.format(LocMessages:Trans("LID_loctext"), text, LocMessages:MathR(duration, 1))
	end

	return text
end

function LocMessages:SendSecretFallback(readableText, readableDuration)
	if not LocMessages:GetConfig("showsecretfallback", true) then
		LocMessages:Debug("Skipped: generic message for secret data is disabled")

		return
	end

	if LocMessages:GetConfig("printnothing", false) then return end
	if GetTime() < secretFallbackNext then
		LocMessages:Debug("Skipped: generic message on cooldown")

		return
	end

	secretFallbackNext = GetTime() + 5
	if LocMessages:GetConfig("showlocchat", true) and LocMessages:AllowedTo() then
		if type(readableText) == "string" and strtrim(readableText) ~= "" then
			LocMessages:ToCurrentChat(FormatLOCMessage(strtrim(readableText), readableDuration))
		else
			local customText = LocMessages:GetConfig("secretfallbacktext", "")
			if type(customText) == "string" and strtrim(customText) ~= "" then
				LocMessages:ToCurrentChat(strtrim(customText))
			elseif LocMessages:GetConfig("showinenglishonly", false) then
				LocMessages:ToCurrentChat("Lost control!")
			else
				LocMessages:ToCurrentChat(LocMessages:Trans("LID_locsecret"))
			end
		end
	end

	SendHelpEmote()
end

local locs = {}
local f_loc = CreateFrame("FRAME")
f_loc.past = {}
f_loc:SetScript(
	"OnEvent",
	function(self, event, unitToken, eventIndex, ...)
		local loctype, text, duration, spellID, dispelType
		if eventIndex == nil then
			eventIndex = unitToken
		end

		if eventIndex == nil then return end
		if LocMessages:IsSecret(eventIndex) then
			LocMessages:Debug("Loss of control eventIndex is secret")
			LocMessages:SendSecretFallback()

			return
		end

		if C_LossOfControl then
			if C_LossOfControl.GetEventInfo ~= nil then
				loctype, spellID, text, _, _, _, duration, _, _, _ = C_LossOfControl.GetEventInfo(eventIndex)
			elseif C_LossOfControl.GetActiveLossOfControlData ~= nil or nil then
				if LocMessages:IsSecret(unitToken) or unitToken ~= "player" then return end
				local tab = C_LossOfControl.GetActiveLossOfControlData(eventIndex)
				if LocMessages:IsSecret(tab) then
					LocMessages:Debug("Loss of control table is secret")
					LocMessages:SendSecretFallback()

					return
				elseif tab ~= nil then
					loctype = tab["locType"]
					text = tab["displayText"]
					duration = tab["duration"]
					spellID = tab["spellID"]
				else
					print("[LOC] C_LossOfControl.GetActiveLossOfControlData is broken?", tab)
				end
			else
				print("[LOC] FAILED - API BROKEN? NO FUNCTION FOUND")
			end
		else
			print("[LOC] C_LossOfControl is not valid.")
		end

		LocMessages:Debug(format("%s type=%s text=%s duration=%s spellID=%s", event, LocMessages:DebugValue(loctype), LocMessages:DebugValue(text), LocMessages:DebugValue(duration), LocMessages:DebugValue(spellID)))
		local hadSecret = LocMessages:IsSecret(loctype) or LocMessages:IsSecret(text) or LocMessages:IsSecret(duration) or LocMessages:IsSecret(spellID)
		loctype = PlainValue(loctype)
		text = PlainValue(text)
		duration = PlainValue(duration)
		spellID = PlainValue(spellID)
		if loctype == nil then
			if hadSecret then
				LocMessages:Debug("Loss of control type is secret")
				LocMessages:SendSecretFallback(text, duration)
			end

			return
		end

		dispelType = LOCGetSchoolType(spellID)
		if text == nil then
			if LocMessages:GetConfig("showinenglishonly", false) and locsEng[loctype] then
				text = locsEng[loctype]
			elseif locsEng[loctype] then
				text = LocMessages:Trans("LID_" .. string.lower(loctype))
			end
		elseif LocMessages:GetConfig("showinenglishonly", false) then
			if locsEng[loctype] then
				if dispelType ~= nil then
					dispelType = locsEng[loctype]
				end

				text = locsEng[loctype]
			else
				LocMessages:MSG(format("MISSING TRANSLATION FOR %s", loctype))
			end
		end

		if text ~= nil then
			if dispelType ~= nil and string.lower(text) ~= string.lower(dispelType) then
				dispelType = string.upper(dispelType)
				if LocMessages:GetConfig("showdispelltype", true) then
					text = text .. " [" .. dispelType .. "]"
				end
			end

			if tContains(LOCTypes, loctype) then
				local cooldown = type(duration) == "number" and duration or 5
				if locs[text] ~= nil then
					if locs[text] < GetTime() then
						locs[text] = nil
					elseif locs[text] > GetTime() then
						LocMessages:Debug("Skipped: same effect still active")

						return
					end
				else
					locs[text] = GetTime() + cooldown
				end

				if (not self.past[text] or GetTime() > self.past[text]) and LocMessages:GetConfig(string.lower(loctype), true) and not LocMessages:GetConfig("printnothing", false) and loctype ~= "NONE" then
					self.past[text] = GetTime() + cooldown
					if LocMessages:GetConfig("showlocchat", true) and LocMessages:AllowedTo() then
						local loctypePrefix = LocMessages:GetConfig("prefix_" .. loctype, "")
						if loctypePrefix ~= "" then
							text = loctypePrefix .. " " .. text
						end

						local loctypeSuffix = LocMessages:GetConfig("suffix_" .. loctype, "")
						if loctypeSuffix ~= "" then
							text = text .. " " .. loctypeSuffix
						end

						LocMessages:ToCurrentChat(FormatLOCMessage(text, duration))
					else
						LocMessages:Debug("Not sent: chat output disabled or not in a group")
					end

					SendHelpEmote()
				else
					LocMessages:Debug(format("Skipped: type %s disabled, turned off or repeated", LocMessages:DebugValue(loctype)))
				end
			elseif not tContains(LOCTypes, loctype) then
				local gam = "CLASSIC"
				if LocMessages:GetWoWBuild() ~= "CLASSIC" then
					gam = "RETAIL"
				end

				print("[SEND THIS TO THE DEV OF: " .. "LossOfControlMessages" .. "] [" .. gam .. "]")
				print("Missing LOC Type: " .. loctype .. " text: " .. text)
				print("[SEND THIS TO THE DEV OF: " .. "LossOfControlMessages" .. "] [" .. gam .. "]")
			end
		end
	end
)

if f_loc.RegisterUnitEvent then
	f_loc:RegisterUnitEvent("LOSS_OF_CONTROL_ADDED", "player")
else
	f_loc:RegisterEvent("LOSS_OF_CONTROL_ADDED")
end

-- CMDS --
local cmds = {}
cmds["!loc"] = function()
	LocMessages:MSG("------------------------------------------")
	LocMessages:MSG("!loc help => Shows Help Text")
	LocMessages:MSG("!loc off => Turns LOC Messages off")
	LocMessages:MSG("!loc on => Turns LOC Messages on")
	LocMessages:MSG("------------------------------------------")
end

cmds["!loc help"] = cmds["!loc"]
cmds["!loc off"] = function()
	LocMessages:SetConfig("printnothing", true)
	LocMessages:MSG("Turned off")
end

cmds["!loc on"] = function()
	LocMessages:SetConfig("printnothing", false)
	LocMessages:MSG("Turned on")
end
