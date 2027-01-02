local AddonName, LocMessages = ...
local locset = nil
local DEFAULT_WIDTH = 680
local DEFAULT_HEIGHT = 520
local DEFAULT_PREFIX = LocMessages.DEFAULT_PREFIX or "[LOC]"
local ADDED = "2026-12-01"
local PROFILE_ADDED = "2026-12-13"
local UI_ADDED = "2026-12-28"
local LANGUAGES = {{"English", "enUS"}, {"Deutsch", "deDE"}, {"Español (España)", "esES"}, {"Español (México)", "esMX"}, {"Français", "frFR"}, {"Italiano", "itIT"}, {"한국어", "koKR"}, {"Polski", "plPL"}, {"Português (Brasil)", "ptBR"}, {"Русский", "ruRU"}, {"Türkçe", "trTR"}, {"Українська", "ukUA"}, {"简体中文", "zhCN"}, {"繁體中文", "zhTW"}}
local languageNames = {}
for _, info in ipairs(LANGUAGES) do
	languageNames[info[2]] = info[1]
end

local settingRefreshers = {}
local profileRefreshers = {}
local profileDialog = nil
local dynamicPopupList = nil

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
	if locset ~= nil then locset:RefreshLanguage() end
	if LocMessages.WhatsNew then LocMessages.WhatsNew:RefreshLanguage() end
	if profileDialog and profileDialog:IsShown() then profileDialog:RefreshLanguage() end
end

function LocMessages:RefreshSettingsUI()
	for _, fn in ipairs(settingRefreshers) do
		fn()
	end

	for _, fn in ipairs(profileRefreshers) do
		fn()
	end
end

function LocMessages:ToggleSettings()
	if locset == nil then return end
	locset:Toggle()
end

local LOCTypes = LocMessages.LOCTYPES or {"CHARM", "CONFUSE", "DISARM", "FEAR", "FEAR_MECHANIC", "PACIFY", "PACIFYSILENCE", "POSSESS", "ROOT", "SCHOOL_INTERRUPT", "SILENCE", "STUN", "STUN_MECHANIC"}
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

local function OpenDynamicMenu(anchor, titleText, items, onSelect, width)
	local UI = LocMessages.UI
	if MenuUtil and MenuUtil.CreateContextMenu and not LocMessages:IsGamepadUI() then
		MenuUtil.CreateContextMenu(anchor, function(_, root)
			if titleText and titleText ~= "" then root:CreateTitle(titleText) end
			for _, item in ipairs(items) do
				local val = item.value
				if item.radio then
					root:CreateRadio(item.label, function() return item.checked == true end, function() onSelect(val) end)
				else
					root:CreateButton(item.label, function() onSelect(val) end)
				end
			end
		end)

		return
	end

	if dynamicPopupList ~= nil and dynamicPopupList:IsShown() and dynamicPopupList.owner == anchor then
		UI:CloseDropdowns()
		return
	end

	UI:CloseDropdowns()
	local itemHeight = 20
	local maxVisible = 10
	local count = #items
	if count == 0 then return end
	local visible = math.min(count, maxVisible)
	local listWidth = math.max(width or 200, anchor:GetWidth() or 200)
	local listHeight = visible * itemHeight + 4
	if dynamicPopupList == nil then
		dynamicPopupList = CreateFrame("Frame", "LossOfControlMessagesProfileMenu", UIParent)
		dynamicPopupList:SetFrameStrata("DIALOG")
		dynamicPopupList:EnableMouse(true)
		local bg = dynamicPopupList:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(dynamicPopupList)
		UI:SetSolidColor(bg, 0.05, 0.05, 0.05, 0.95)
		dynamicPopupList.bg = bg
		local scroll = CreateFrame("ScrollFrame", "LossOfControlMessagesProfileMenuScroll", dynamicPopupList)
		scroll:SetPoint("TOPLEFT", dynamicPopupList, "TOPLEFT", 2, -2)
		scroll:SetPoint("BOTTOMRIGHT", dynamicPopupList, "BOTTOMRIGHT", -2, 2)
		scroll:EnableMouseWheel(true)
		local content = CreateFrame("Frame", nil, scroll)
		scroll:SetScrollChild(content)
		dynamicPopupList.scroll = scroll
		dynamicPopupList.content = content
		dynamicPopupList.rows = {}
		scroll:SetScript("OnMouseWheel", function(sel, delta)
			local maxRange = math.max(0, (dynamicPopupList.totalHeight or 0) - (dynamicPopupList.viewHeight or 0))
			local offset = math.min(maxRange, math.max(0, sel:GetVerticalScroll() - delta * itemHeight))
			sel:SetVerticalScroll(offset)
		end)
	end

	local p = UI:GetPalette(locset)
	if dynamicPopupList.bg then
		local bgCol = p.native and {0.05, 0.05, 0.05, 0.95} or (p.cardBg or p.windowBg)
		UI:SetSolidColor(dynamicPopupList.bg, unpack(bgCol))
	end

	dynamicPopupList.owner = anchor
	dynamicPopupList:ClearAllPoints()
	dynamicPopupList:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	dynamicPopupList:SetSize(listWidth, listHeight)
	dynamicPopupList.totalHeight = count * itemHeight
	dynamicPopupList.viewHeight = visible * itemHeight
	dynamicPopupList.content:SetSize(listWidth - 4, math.max(1, dynamicPopupList.totalHeight))
	dynamicPopupList.scroll:SetVerticalScroll(0)

	for i = 1, count do
		local item = items[i]
		local row = dynamicPopupList.rows[i]
		if row == nil then
			row = CreateFrame("Button", nil, dynamicPopupList.content)
			row.Label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			row.Label:SetPoint("LEFT", row, "LEFT", 6, 0)
			row.Label:SetPoint("RIGHT", row, "RIGHT", -6, 0)
			row.Label:SetJustifyH("LEFT")
			local highlight = row:CreateTexture(nil, "HIGHLIGHT")
			highlight:SetAllPoints(row)
			UI:SetSolidColor(highlight, 1, 1, 1, 0.15)
			dynamicPopupList.rows[i] = row
		end

		row:SetSize(listWidth - 4, itemHeight)
		row:SetPoint("TOPLEFT", dynamicPopupList.content, "TOPLEFT", 0, -(i - 1) * itemHeight)
		local label = item.label
		if item.checked then
			row.Label:SetTextColor(unpack(p.textActive or p.accent))
		else
			row.Label:SetTextColor(unpack(p.text))
		end
		row.Label:SetText(label)
		local val = item.value
		row:SetScript("OnClick", function()
			UI:CloseDropdowns()
			onSelect(val)
		end)

		row:Show()
	end

	for i = count + 1, #dynamicPopupList.rows do
		dynamicPopupList.rows[i]:Hide()
	end

	dynamicPopupList:Show()
	UI.openList = dynamicPopupList
end

local function EnsureProfileDialog()
	if profileDialog ~= nil then return profileDialog end
	local template = LocMessages:CheckTemplates("BasicFrameTemplateWithInset") and "BasicFrameTemplateWithInset" or nil
	local dlg = CreateFrame("Frame", "LossOfControlMessagesProfileDialog", UIParent, template)
	dlg:SetSize(360, 155)
	dlg:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	dlg:SetFrameStrata("DIALOG")
	dlg:SetMovable(true)
	dlg:EnableMouse(true)
	dlg:RegisterForDrag("LeftButton")
	dlg:SetScript("OnDragStart", dlg.StartMoving)
	dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
	dlg:Hide()
	if template == nil then
		local bg = dlg:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(dlg)
		LocMessages.UI:SetSolidColor(bg, 0.08, 0.08, 0.08, 0.95)
	end

	local title = dlg.TitleText or dlg:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not dlg.TitleText then title:SetPoint("TOP", dlg, "TOP", 0, -6) end
	dlg.titleFS = title

	local prompt = dlg:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	prompt:SetPoint("TOPLEFT", dlg, "TOPLEFT", 18, -36)
	prompt:SetPoint("TOPRIGHT", dlg, "TOPRIGHT", -18, -36)
	prompt:SetJustifyH("LEFT")
	prompt:SetWordWrap(true)
	dlg.promptFS = prompt

	local editBox = CreateFrame("EditBox", "LossOfControlMessagesProfileDialogEdit", dlg, "InputBoxTemplate")
	editBox:SetHeight(24)
	editBox:SetPoint("TOPLEFT", prompt, "BOTTOMLEFT", 6, -10)
	editBox:SetPoint("TOPRIGHT", prompt, "BOTTOMRIGHT", -6, -10)
	editBox:SetAutoFocus(false)
	editBox:SetMaxLetters(40)
	dlg.editBox = editBox

	local errFS = dlg:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
	errFS:SetPoint("TOPLEFT", editBox, "BOTTOMLEFT", -6, -4)
	errFS:SetPoint("TOPRIGHT", editBox, "BOTTOMRIGHT", 6, -4)
	errFS:SetJustifyH("LEFT")
	dlg.errFS = errFS

	local okBtn = LocMessages:CreateButton("LossOfControlMessagesProfileDialogOK", dlg)
	okBtn:SetSize(110, 24)
	okBtn:SetPoint("BOTTOMRIGHT", dlg, "BOTTOM", -6, 14)
	dlg.okBtn = okBtn

	local cancelBtn = LocMessages:CreateButton("LossOfControlMessagesProfileDialogCancel", dlg)
	cancelBtn:SetSize(110, 24)
	cancelBtn:SetPoint("BOTTOMLEFT", dlg, "BOTTOM", 6, 14)
	cancelBtn:SetScript("OnClick", function() dlg:Hide() end)
	dlg.cancelBtn = cancelBtn

	if locset then
		if locset.SkinButton then
			locset:SkinButton(okBtn)
			locset:SkinButton(cancelBtn)
		end
		if locset.SkinEditBox then locset:SkinEditBox(editBox, false) end
	end

	dlg.modernBg = dlg:CreateTexture(nil, "BACKGROUND", nil, -6)
	dlg.modernBg:SetAllPoints(dlg)
	dlg.modernBg:Hide()
	dlg.modernEdges = {}
	for _, def in ipairs({{"TOPLEFT", "TOPRIGHT", nil, 1}, {"BOTTOMLEFT", "BOTTOMRIGHT", nil, 1}, {"TOPLEFT", "BOTTOMLEFT", 1, nil}, {"TOPRIGHT", "BOTTOMRIGHT", 1, nil}}) do
		local edge = dlg:CreateTexture(nil, "BORDER")
		edge:SetPoint(def[1], dlg, def[1], 0, 0)
		edge:SetPoint(def[2], dlg, def[2], 0, 0)
		if def[3] then edge:SetWidth(def[3]) end
		if def[4] then edge:SetHeight(def[4]) end
		edge:Hide()
		tinsert(dlg.modernEdges, edge)
	end

	function dlg:ApplyTheme()
		local p = LocMessages.UI:GetPalette(locset)
		local modern = p.native ~= true
		for _, key in ipairs({"Bg", "TitleBg", "TopTileStreaks", "NineSlice", "Inset", "InsetBg"}) do
			if dlg[key] and dlg[key].SetAlpha then dlg[key]:SetAlpha(modern and 0 or 1) end
		end
		dlg.modernBg:SetShown(modern)
		for _, edge in ipairs(dlg.modernEdges) do
			edge:SetShown(modern)
			if modern then LocMessages.UI:SetSolidColor(edge, unpack(p.windowBorder)) end
		end
		if modern then LocMessages.UI:SetSolidColor(dlg.modernBg, unpack(p.windowBg)) end
		prompt:SetTextColor(unpack(modern and p.text or {1, 0.82, 0}))
		title:SetTextColor(unpack(modern and (p.title or p.textActive) or {1, 0.82, 0}))
	end

	dlg:ApplyTheme()

	local function Submit()
		if not dlg.onConfirm then
			dlg:Hide()
			return
		end

		local ok, errKey
		if dlg.mode == "input" then
			ok, errKey = dlg.onConfirm(editBox:GetText())
		else
			ok, errKey = dlg.onConfirm()
		end

		if ok == false then
			dlg.errKey = errKey
			errFS:SetText(errKey and LocMessages:Trans(errKey) or "")
			errFS:Show()
			if dlg.mode == "input" then editBox:SetFocus() end
		else
			dlg:Hide()
		end
	end

	okBtn:SetScript("OnClick", Submit)
	editBox:SetScript("OnEnterPressed", Submit)
	editBox:SetScript("OnEscapePressed", function() dlg:Hide() end)
	if UISpecialFrames then tinsert(UISpecialFrames, "LossOfControlMessagesProfileDialog") end

	function dlg:RefreshLanguage()
		if dlg.titleKey then title:SetText(LocMessages:Trans(dlg.titleKey)) end
		if dlg.promptBuilder then prompt:SetText(dlg.promptBuilder()) end
		if dlg.errKey then errFS:SetText(LocMessages:Trans(dlg.errKey)) end
		okBtn:SetText(LocMessages:Trans("LID_PROFILEOK"))
		cancelBtn:SetText(LocMessages:Trans("LID_PROFILECANCEL"))
	end

	profileDialog = dlg
	return dlg
end

local function ShowProfileInputDialog(titleKey, promptBuilder, initialText, onConfirm)
	local dlg = EnsureProfileDialog()
	dlg.mode = "input"
	dlg.titleKey = titleKey
	dlg.promptBuilder = promptBuilder
	dlg.errKey = nil
	dlg.onConfirm = onConfirm
	dlg.errFS:SetText("")
	dlg.errFS:Hide()
	dlg.editBox:Show()
	dlg.editBox:SetText(initialText or "")
	dlg:SetHeight(165)
	dlg:RefreshLanguage()
	dlg:Show()
	dlg:Raise()
	dlg.editBox:SetFocus()
	dlg.editBox:HighlightText()
end

local function ShowProfileConfirmDialog(titleKey, promptBuilder, onConfirm)
	local dlg = EnsureProfileDialog()
	dlg.mode = "confirm"
	dlg.titleKey = titleKey
	dlg.promptBuilder = promptBuilder
	dlg.errKey = nil
	dlg.onConfirm = onConfirm
	dlg.errFS:SetText("")
	dlg.errFS:Hide()
	dlg.editBox:Hide()
	dlg:SetHeight(130)
	dlg:RefreshLanguage()
	dlg:Show()
	dlg:Raise()
end

local function AddDynamicDropdown(opts)
	local UI = LocMessages.UI
	local width = opts.width or 200
	local holder = CreateFrame("Frame", UI:NextName(locset, "ProfileDropdown"), locset.content)
	holder:SetSize(math.max(1, locset.contentWidth - 8), UI.ROW)
	local button = LocMessages:CreateButton(nil, holder)
	button:SetSize(width, UI.ROW)
	button:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	button.Arrow = button:CreateTexture(nil, "OVERLAY")
	button.Arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	button.Arrow:SetSize(16, 16)
	button.Arrow:SetPoint("RIGHT", button, "RIGHT", -3, 0)
	local fs = button:GetFontString()
	if fs then
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", button, "LEFT", 8, 0)
		fs:SetPoint("RIGHT", button, "RIGHT", -20, 0)
		fs:SetJustifyH("LEFT")
		if fs.SetWordWrap then fs:SetWordWrap(false) end
	end

	holder.Label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	holder.Label:SetPoint("LEFT", button, "RIGHT", 8, 0)
	holder.Label:SetText(LocMessages:Trans(opts.label))
	holder.control = button
	if locset.SkinDropdown then locset:SkinDropdown(button) end

	button:SetScript("OnClick", function(sel)
		local items = opts.getItems()
		OpenDynamicMenu(sel, LocMessages:Trans(opts.label), items, opts.onSelect, width)
	end)

	holder:HookScript("OnHide", function() UI:CloseDropdowns() end)

	if opts.tooltip then
		local function ShowTip(sel)
			GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
			GameTooltip:SetText(LocMessages:Trans(opts.tooltip), 1, 1, 1, 1, true)
			GameTooltip:Show()
		end

		local function HideTip(sel)
			if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
		end

		button:HookScript("OnEnter", ShowTip)
		button:HookScript("OnLeave", HideTip)
		button:HookScript("OnHide", HideTip)
	end

	function holder:Refresh()
		button:SetText(opts.getText() or "")
	end

	function holder:UpdateLabel()
		local newText = LocMessages:Trans(opts.label)
		holder.Label:SetText(newText)
		UI:SetLabel(holder.uiElement, newText)
		holder:Refresh()
	end

	function holder:SetEnabled(enabled)
		enabled = enabled ~= false
		button:SetEnabled(enabled)
		local p = UI:GetPalette(locset)
		holder.Label:SetTextColor(unpack(enabled and (p.labelText or p.text) or p.disabled))
	end

	function holder:ApplyTheme(p)
		p = p or UI:GetPalette(locset)
		local enabled = button:IsEnabled() ~= false
		holder.Label:SetTextColor(unpack(enabled and (p.labelText or p.text) or p.disabled))
	end

	local setting = {
		["label"] = opts.label,
		["whatsNew"] = opts.whatsNew,
	}

	UI:Add(locset, holder, UI.ROW, LocMessages:Trans(opts.label), true, opts.search, opts.added, setting)
	holder:Refresh()
	tinsert(profileRefreshers, function() holder:Refresh() end)
	return holder
end

local function AddProfileActions()
	local UI = LocMessages.UI
	local holder = CreateFrame("Frame", UI:NextName(locset, "ProfileActions"), locset.content)
	holder:SetSize(math.max(1, locset.contentWidth - 8), UI.ROW)
	local defs = {
		{
			["label"] = "LID_PROFILENEW",
			["onClick"] = function()
				ShowProfileInputDialog("LID_PROFILENEW", function() return LocMessages:Trans("LID_PROFILENEWPROMPT") end, "", function(name)
					local ok, errKey = LocMessages:CreateProfile(name, true)
					if not ok then return false, errKey end
					LocMessages:RefreshSettingsUI()
					return true
				end)
			end,
		},
		{
			["label"] = "LID_PROFILERENAME",
			["onClick"] = function()
				local oldName = LocMessages:GetActiveProfileName()
				ShowProfileInputDialog("LID_PROFILERENAME", function() return format(LocMessages:Trans("LID_PROFILERENAMEPROMPT"), oldName) end, oldName, function(newName)
					local ok, errKey = LocMessages:RenameProfile(oldName, newName)
					if not ok then return false, errKey end
					LocMessages:RefreshSettingsUI()
					return true
				end)
			end,
		},
		{
			["label"] = "LID_PROFILECOPYFROM",
			["needsOther"] = true,
			["onClick"] = function(sel)
				local active = LocMessages:GetActiveProfileName()
				local items = {}
				for _, name in ipairs(LocMessages:GetProfileNames()) do
					if name ~= active then
						tinsert(items, {
							["value"] = name,
							["label"] = name,
						})
					end
				end

				OpenDynamicMenu(sel, LocMessages:Trans("LID_PROFILECOPYFROM"), items, function(sourceName)
					ShowProfileConfirmDialog("LID_PROFILECOPYFROM", function() return format(LocMessages:Trans("LID_PROFILECOPYCONFIRM"), LocMessages:GetActiveProfileName(), sourceName) end, function()
						LocMessages:CopyFromProfile(sourceName)
						LocMessages:RefreshSettingsUI()
						return true
					end)
				end, 180)
			end,
		},
		{
			["label"] = "LID_PROFILERESET",
			["onClick"] = function()
				local active = LocMessages:GetActiveProfileName()
				ShowProfileConfirmDialog("LID_PROFILERESET", function() return format(LocMessages:Trans("LID_PROFILERESETCONFIRM"), active) end, function()
					LocMessages:ResetProfile()
					LocMessages:RefreshSettingsUI()
					return true
				end)
			end,
		},
		{
			["label"] = "LID_PROFILEDELETE",
			["needsOther"] = true,
			["onClick"] = function(sel)
				local active = LocMessages:GetActiveProfileName()
				local items = {}
				for _, name in ipairs(LocMessages:GetProfileNames()) do
					if name ~= active then
						tinsert(items, {
							["value"] = name,
							["label"] = name,
						})
					end
				end

				OpenDynamicMenu(sel, LocMessages:Trans("LID_PROFILEDELETE"), items, function(targetName)
					ShowProfileConfirmDialog("LID_PROFILEDELETE", function() return format(LocMessages:Trans("LID_PROFILEDELETECONFIRM"), targetName) end, function()
						LocMessages:DeleteProfile(targetName)
						LocMessages:RefreshSettingsUI()
						return true
					end)
				end, 180)
			end,
		},
	}

	local buttons = {}
	for _, def in ipairs(defs) do
		local btn = LocMessages:CreateButton(nil, holder)
		btn:SetHeight(UI.ROW)
		btn.def = def
		btn:SetScript("OnClick", function(sel) def.onClick(sel) end)
		if locset.SkinButton then locset:SkinButton(btn) end
		tinsert(buttons, btn)
	end

	local function SizeButtons()
		for _, btn in ipairs(buttons) do
			btn:SetText(LocMessages:Trans(btn.def.label))
			local fs = btn:GetFontString()
			local textW = fs and fs:GetStringWidth() or 60
			btn:SetWidth(math.max(66, math.ceil(textW) + 20))
		end
	end

	local function ArrangeButtons(availWidth)
		local gap = 6
		local x = 0
		local y = 0
		local maxW = math.max(120, availWidth or holder:GetWidth() or 360)
		for _, btn in ipairs(buttons) do
			local w = btn:GetWidth()
			if x > 0 and x + w > maxW then
				x = 0
				y = y - (UI.ROW + gap)
			end

			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", holder, "TOPLEFT", x, y)
			x = x + w + gap
		end

		local totalH = -y + UI.ROW
		holder:SetHeight(totalH)
		return totalH
	end

	function holder:OnLayout(width)
		SizeButtons()
		return ArrangeButtons(width)
	end

	function holder:Refresh()
		local hasOther = #LocMessages:GetProfileNames() > 1
		for _, btn in ipairs(buttons) do
			if btn.def.needsOther then btn:SetEnabled(hasOther) end
		end
	end

	function holder:UpdateLabel()
		SizeButtons()
		local parts = {}
		for _, btn in ipairs(buttons) do
			tinsert(parts, LocMessages:Trans(btn.def.label))
		end

		UI:SetLabel(holder.uiElement, table.concat(parts, " "))
		ArrangeButtons(holder:GetWidth())
	end

	SizeButtons()
	holder:HookScript("OnHide", function() UI:CloseDropdowns() end)
	UI:Add(locset, holder, UI.ROW, "profiles new rename copy reset delete", true, "profiles new rename copy reset delete", nil, {
		["whatsNew"] = false,
	})

	holder:Refresh()
	tinsert(profileRefreshers, function() holder:Refresh() end)
	return holder
end

local function AddCategory(key, label, level, collapsed, navIcon, navSection)
	locset:AddCategory({
		["label"] = label or ("LID_" .. key),
		["key"] = key,
		["search"] = key,
		["level"] = level,
		["collapsed"] = collapsed,
		["navIcon"] = navIcon,
		["navSection"] = navSection
	})
end

local function AddCheckbox(key, default, func)
	local cb = locset:AddCheckbox({
		["label"] = "LID_" .. key,
		["search"] = key,
		["value"] = LocMessages:GetConfig(key, default),
		["func"] = function(value)
			LocMessages:SetConfig(key, value)
			if func then func(value) end
		end
	})

	tinsert(settingRefreshers, function() cb:SetChecked(LocMessages:GetConfig(key, default) == true) end)
	return cb
end

local function AddEditbox(key, default, label, search, maxLetters, added)
	local box = locset:AddEditbox({
		["label"] = label or ("LID_" .. key),
		["search"] = search or key,
		["added"] = added,
		["value"] = LocMessages:GetConfig(key, default),
		["maxLetters"] = maxLetters or 20,
		["func"] = function(value) LocMessages:SetConfig(key, value) end
	})

	tinsert(settingRefreshers, function() box:SetValue(LocMessages:GetConfig(key, default) or "") end)
	return box
end

local function AddAffixes(prefix, default, label)
	AddCategory(string.upper(prefix), label, 2, true)
	AddEditbox(prefix, default, "LID_ALLTYPES", prefix)
	for _, loctype in ipairs(LOCTypes) do
		AddEditbox(prefix .. "_" .. loctype, "", "LID_" .. string.lower(loctype), prefix .. " " .. loctype)
	end
end

function LocMessages:InitSetting()
	LocMessages:InitProfiles()
	LocMessages:InitAddonDesign({
		["getDB"] = function()
			LOCTAB = LOCTAB or {}
			return LOCTAB
		end,
		["default"] = "modern",
		["onChange"] = function()
			if profileDialog and profileDialog.ApplyTheme then profileDialog:ApplyTheme() end
		end
	})
	LocMessages:InitWhatsNew()
	wipe(settingRefreshers)
	wipe(profileRefreshers)
	locset = LocMessages:CreateUIWindow({
		["name"] = "LossOfControlMessagesSettings",
		["pTab"] = {"CENTER"},
		["width"] = math.max(LocMessages:GetConfig("WINDOWWIDTH", DEFAULT_WIDTH), 600),
		["height"] = LocMessages:GetConfig("WINDOWHEIGHT", DEFAULT_HEIGHT),
		["minWidth"] = 600,
		["minHeight"] = 300,
		["navigation"] = "pages",
		["navWidth"] = 192,
		["design"] = LocMessages:GetDesign(),
		["onResize"] = function(width, height)
			LOCTABPC["WINDOWWIDTH"] = width
			LOCTABPC["WINDOWHEIGHT"] = height
		end,
		["getCollapsed"] = function(key) return GetCollapsed(key) end,
		["setCollapsed"] = function(key, collapsed) SetCollapsed(key, collapsed) end,
		["title"] = LocMessages:GetSettingsTitle()
	})

	locset:HookScript("OnHide", function()
		if profileDialog then profileDialog:Hide() end
	end)

	locset:SuspendLayout()
	locset:AddSearch()
	locset:AddDiscordFooter("https://discord.gg/erdUqggk2P")
	AddCategory("LOCTYPES", nil, 1, nil, "Interface\\Icons\\Spell_Frost_Stun", "LID_NAV_FEATURES")
	for _, loctype in ipairs(LOCTypes) do
		AddCheckbox(string.lower(loctype), true)
	end

	AddCategory("VISIBILITY", nil, 1, nil, "Interface\\Icons\\Spell_Shadow_DetectLesserInvisibility", "LID_NAV_FILTERS")
	AddCheckbox("showinarenas", true)
	AddCheckbox("showinbgs", false)
	AddCheckbox("showinraids", false)
	AddCheckbox("showoutsideofinstance", false)
	if UnitGroupRolesAssigned and (LocMessages:GetWoWBuildNr() > 19999 or (LocMessages.IsForever and LocMessages:IsForever())) then
		AddCategory("ROLES", nil, 2)
		AddCheckbox("showashealer", true)
		AddCheckbox("showasdamager", true)
		AddCheckbox("showastank", true)
	end

	AddCategory("OUTPUT", nil, 1, nil, "Interface\\Icons\\INV_Misc_Horn_02", "LID_NAV_CHAT")
	AddCheckbox("printnothing", false)
	AddCheckbox("showlocchat", true)
	AddCheckbox("showlocemote", true)
	AddCheckbox("showdispelltype", true)
	local secretCB = AddCheckbox("showsecretfallback", true, function() locset:UpdateDependencies() end)
	local secretBox = AddEditbox("secretfallbacktext", "", nil, nil, 100, ADDED)
	locset:AddRequirement(secretBox, secretCB)
	locset:AddDependency(secretBox, function() return LocMessages:GetConfig("showsecretfallback", true) == true end)
	tinsert(settingRefreshers, function() locset:UpdateDependencies() end)
	AddCheckbox("showinenglishonly", false)
	local channelDD = locset:AddDropdown({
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
		["func"] = function(value) LocMessages:SetConfig("channelchat", value) end
	})

	tinsert(settingRefreshers, function() channelDD:SetValue(LocMessages:GetConfig("channelchat", "AUTO")) end)
	AddAffixes("prefix", DEFAULT_PREFIX, "LID_prefix")
	AddAffixes("suffix", "", "LID_suffix")
	AddCategory("PROFILES", nil, 1, nil, "Interface\\Icons\\INV_Misc_Book_09", "LID_NAV_PROFILES")
	AddDynamicDropdown({
		["label"] = "LID_PROFILEACTIVE",
		["search"] = "profiles active profile",
		["added"] = PROFILE_ADDED,
		["whatsNew"] = "LID_PROFILESWHATSNEW",
		["width"] = 220,
		["getText"] = function() return LocMessages:GetActiveProfileName() end,
		["getItems"] = function()
			local active = LocMessages:GetActiveProfileName()
			local items = {}
			for _, name in ipairs(LocMessages:GetProfileNames()) do
				tinsert(items, {
					["value"] = name,
					["label"] = name,
					["radio"] = true,
					["checked"] = name == active,
				})
			end

			return items
		end,
		["onSelect"] = function(name)
			if LocMessages:SelectProfile(name) then LocMessages:RefreshSettingsUI() end
		end,
	})

	AddProfileActions()
	AddDynamicDropdown({
		["label"] = "LID_PROFILEDEFAULT",
		["tooltip"] = "LID_PROFILEDEFAULTDESC",
		["search"] = "profiles default new character",
		["added"] = PROFILE_ADDED,
		["whatsNew"] = false,
		["width"] = 220,
		["getText"] = function()
			local def = LocMessages:GetDefaultProfileName()
			if def == nil then return LocMessages:Trans("LID_PROFILEPERCHAR") end
			return def
		end,
		["getItems"] = function()
			local def = LocMessages:GetDefaultProfileName()
			local items = {
				{
					["value"] = "",
					["label"] = LocMessages:Trans("LID_PROFILEPERCHAR"),
					["radio"] = true,
					["checked"] = def == nil,
				},
			}

			for _, name in ipairs(LocMessages:GetProfileNames()) do
				tinsert(items, {
					["value"] = name,
					["label"] = name,
					["radio"] = true,
					["checked"] = def == name,
				})
			end

			return items
		end,
		["onSelect"] = function(name)
			LocMessages:SetDefaultProfile(name ~= "" and name or nil)
			LocMessages:RefreshSettingsUI()
		end,
	})

	AddCategory("GENERAL", "LID_GENERAL", 1, nil, "Interface\\Icons\\Trade_Engineering", "LID_NAV_ADDON")
	locset:AddAddonGeneralSettings({
		["getDB"] = function()
			LOCTAB = LOCTAB or {}
			return LOCTAB
		end,
		["designAdded"] = UI_ADDED,
		["mmBtnName"] = "LocMessages",
		["mmBtnKey"] = "MMBTN",
		["mmBtnDefault"] = true,
		["getMMBtn"] = function() return LocMessages:GetConfig("MMBTN", true) end,
		["setMMBtn"] = function(value)
			LocMessages:SetConfig("MMBTN", value)
			if value then
				LocMessages:ShowMMBtn("LocMessages")
			else
				LocMessages:HideMMBtn("LocMessages")
			end
		end,
		["compAdded"] = UI_ADDED,
		["whatsNew"] = LocMessages.WhatsNew,
		["whatsNewAdded"] = ADDED
	})
	locset:UpdateDependencies()
	locset:ResumeLayout()
	LocMessages:AddSlash("loc", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locm", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locmsg", LocMessages.ToggleSettings)
	LocMessages:AddSlash("locmessages", LocMessages.ToggleSettings)
	C_Timer.After(2, function()
		if not InCombatLockdown() and LocMessages.WhatsNew then LocMessages.WhatsNew:ShowIfNew() end
	end)
end

function LocMessages:GetSettingsTitle()
	return format("|T%s:16:16:0:0|t LossOfControlMessages by |cff55d2ffD4KiR |T132115:16:16:0:0|t v%s", LocMessages:GetAddonIcon(), LocMessages:GetVersion())
end

function LocMessages:InitWhatsNew()
	if LocMessages.WhatsNew then return end
	LOCTABPC = LOCTABPC or {}
	LOCTABPC["WHATSNEW"] = LOCTABPC["WHATSNEW"] or {}
	LocMessages.WhatsNew = LocMessages:CreateUIWhatsNew({
		["name"] = "LossOfControlMessagesWhatsNew",
		["title"] = LocMessages:GetSettingsTitle(),
		["db"] = LOCTABPC["WHATSNEW"],
		["since"] = ADDED,
		["getSettings"] = function() return locset end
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
		LocMessages:InitProfiles()
		LocMessages:SetVersion()
		LocMessages:CreateMinimapButton({
			["name"] = "LocMessages",
			["icon"] = LocMessages:GetAddonIcon(),
			["dbtab"] = LOCTAB,
			["vTT"] = {{format("|T%s:16:16:0:0|t LossOfControlMessages", LocMessages:GetAddonIcon()),"v" .. LocMessages:GetVersion()}, {LocMessages:Trans("LID_LEFTCLICK"), LocMessages:Trans("LID_OPENSETTINGS")}, {LocMessages:Trans("LID_RIGHTCLICK"), LocMessages:Trans("LID_OPENSETTINGS")}, {LocMessages:Trans("LID_SHIFTRIGHTCLICK"), LocMessages:Trans("LID_HIDEMINIMAPBUTTON")}},
			["funcL"] = function() LocMessages:ToggleSettings() end,
			["funcR"] = function() LocMessages:ToggleSettings() end,
			["funcSR"] = function()
				LocMessages:SetConfig("MMBTN", false)
				LocMessages:MSG("Minimap Button is now hidden.")
				LocMessages:HideMMBtn("LocMessages")
				LocMessages:RefreshSettingsUI()
			end,
			["dbkey"] = "MMBTN",
			["addoncompEnabled"] = LOCTAB["ADDONCOMPARTMENT"] ~= false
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
