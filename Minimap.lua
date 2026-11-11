-- GamepadTotems: Minimap button
-- A round minimap button (and the addon compartment entry, via Core.lua) so
-- every slash command is also a click. Left-click edits loadouts, right-click
-- opens the options menu, drag moves it around the minimap edge.

local _, ns = ...
if ns.off then return end

local SIZE, DEFAULT_ANGLE = 31, 200
local SCALES = { 0.75, 0.9, 1, 1.15, 1.3, 1.5 }

local btn = CreateFrame("Button", "GPTotemsMinimapButton", Minimap)
ns.Minimap = btn
btn:SetSize(SIZE, SIZE)
btn:SetFrameStrata("MEDIUM")
btn:SetFrameLevel(Minimap:GetFrameLevel() + 8)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
btn:RegisterForDrag("LeftButton")
btn:Hide()

local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(20, 20)
bg:SetPoint("CENTER")
bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetPoint("CENTER")
icon:SetTexture(C_Spell.GetSpellTexture(ns.CALLS[1]))
local mask = btn:CreateMaskTexture()
mask:SetAllPoints(icon)
if not ns.Atlas(mask, "CircleMask") then
	mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end
icon:AddMaskTexture(mask)

local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

-------------------------------------------------------------------------------
-- Position on the minimap edge
-------------------------------------------------------------------------------

local function Place(angle)
	local rad = math.rad(angle)
	local x, y = math.cos(rad), math.sin(rad)
	local w = Minimap:GetWidth() / 2 + 5
	local h = Minimap:GetHeight() / 2 + 5
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	if shape == "SQUARE" then
		local dw, dh = math.sqrt(2) * w - 10, math.sqrt(2) * h - 10
		x = math.max(-w, math.min(x * dw, w))
		y = math.max(-h, math.min(y * dh, h))
	else
		x, y = x * w, y * h
	end
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local atan2 = math.atan2 or atan2
local function FollowCursor()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local s = Minimap:GetEffectiveScale()
	ns.db.minimap.angle = math.deg(atan2(py / s - my, px / s - mx)) % 360
	Place(ns.db.minimap.angle)
end

local dragged = false
btn:SetScript("OnDragStart", function(self)
	dragged = true
	GameTooltip:Hide()
	self:SetScript("OnUpdate", FollowCursor)
end)
btn:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
	-- The mouse-up that ends a drag also clicks; swallow that one.
	C_Timer.After(0, function() dragged = false end)
end)

function btn:Init()
	Place(ns.db.minimap.angle or DEFAULT_ANGLE)
	self:SetShown(not ns.db.minimap.hide)
end

-------------------------------------------------------------------------------
-- Menu: our own small popup. Blizzard's MenuUtil menu got tainted by addon
-- callbacks and its close path then tripped an "action blocked" error.
-------------------------------------------------------------------------------

local ROW_H, MENU_W = 20, 210
local menu = CreateFrame("Frame", "GPTotemsMenu", UIParent, "BackdropTemplate")
menu:SetFrameStrata("DIALOG")
menu:SetClampedToScreen(true)
menu:SetBackdrop({
	bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
menu:SetBackdropColor(0, 0, 0, 0.9)
menu:EnableMouse(true)
menu:Hide()
tinsert(UISpecialFrames, "GPTotemsMenu") -- Escape closes it

local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 12, -10)
title:SetText("Gamepad Totems")

local rows = {}
local function Row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, menu)
	r:SetSize(MENU_W - 16, ROW_H)
	r:SetPoint("TOPLEFT", 8, -28 - (i - 1) * ROW_H)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.check = r:CreateTexture(nil, "ARTWORK")
	r.check:SetSize(14, 14)
	r.check:SetPoint("LEFT", 2, 0)
	r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", 20, 0)
	r.text:SetJustifyH("LEFT")
	r:SetScript("OnClick", function(self, button)
		if not self.fn then return end
		local keepOpen = self.fn(button)
		if keepOpen then menu:Build() else menu:Hide() end
	end)
	rows[i] = r
	return r
end

-- Entries: { text, fn(button) -> keepOpen, checked, secure }
local function Entries()
	local t = {}
	t[#t + 1] = { "Edit totem loadouts", ns.ToggleEditor, nil, true }
	local page = ns.Page()
	for _, p in ipairs(ns.KnownPages()) do
		t[#t + 1] = { C_Spell.GetSpellName(ns.CALLS[p]) or ("Call " .. p),
			function() ns.SetPage(p) return true end, p == page, true }
	end
	t[#t + 1] = { "Create gamepad macros", ns.CreateMacros, nil, true }
	t[#t + 1] = { ns.db.locked and "Unlock bar (move it)" or "Lock bar",
		function() ns.SetLocked(not ns.db.locked) end, nil, true }
	t[#t + 1] = { ("Bar scale: %d%%  (click +, right-click -)"):format((ns.db.scale or 1) * 100 + 0.5),
		function(button)
			local cur, idx = ns.db.scale or 1, 3
			for i, s in ipairs(SCALES) do if math.abs(s - cur) < 0.001 then idx = i end end
			idx = math.max(1, math.min(#SCALES, idx + (button == "RightButton" and -1 or 1)))
			ns.SetScale(SCALES[idx])
			return true
		end }
	t[#t + 1] = { "Reset bar position", ns.ResetBar }
	t[#t + 1] = { "Hide minimap button", ns.ToggleMinimapButton }
	return t
end

function menu:Build()
	local combat = InCombatLockdown()
	local list = Entries()
	for i, e in ipairs(list) do
		local r = Row(i)
		local disabled = combat and e[4]
		r.text:SetText(e[1])
		r.text:SetTextColor(disabled and 0.5 or 1, disabled and 0.5 or 1, disabled and 0.5 or 1)
		r.check:SetShown(e[3] or false)
		r.fn = not disabled and e[2] or nil
		r:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	self:SetSize(MENU_W, 36 + #list * ROW_H)
end

function menu:Toggle(owner)
	if self:IsShown() and self.owner == owner then return self:Hide() end
	self:Build()
	self:ClearAllPoints()
	if owner ~= btn then
		-- Opened from the addon compartment: that dropdown's rows are pooled
		-- and vanish on click, so anchor at the cursor instead.
		self.owner = nil
		local cx, cy = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		self:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", cx / s, cy / s)
		return self:Show()
	end
	self.owner = owner
	local x = owner:GetCenter()
	if x and x > UIParent:GetWidth() / 2 then
		self:SetPoint("TOPRIGHT", owner, "BOTTOMLEFT", 0, 0)
	else
		self:SetPoint("TOPLEFT", owner, "BOTTOMRIGHT", 0, 0)
	end
	self:Show()
end

-- Click anywhere else closes it.
menu:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
menu:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
menu:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if self:IsShown() then self:Build() end -- grey out combat-locked rows
		return
	end
	if self:IsMouseOver() then return end
	if self.owner and self.owner:IsMouseOver() then return end -- owner click toggles
	self:Hide()
end)
menu:RegisterEvent("PLAYER_REGEN_DISABLED")

-------------------------------------------------------------------------------
-- Shared click / tooltip (also used by the addon compartment entry)
-------------------------------------------------------------------------------

function ns.LauncherClick(owner, button)
	if button == "RightButton" then
		menu:Toggle(owner or btn)
	else
		ns.ToggleEditor()
	end
end

function ns.LauncherTooltip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText("Gamepad Totems")
	GameTooltip:AddLine(C_Spell.GetSpellName(ns.CALLS[ns.Page()]) or "", 1, 1, 1)
	GameTooltip:AddLine("Left-click: edit loadouts", 0.6, 0.8, 1)
	GameTooltip:AddLine("Right-click: options", 0.6, 0.8, 1)
	if owner == btn then GameTooltip:AddLine("Drag: move", 0.6, 0.8, 1) end
	GameTooltip:Show()
end

btn:SetScript("OnClick", function(self, button)
	if dragged then return end
	ns.LauncherClick(self, button)
end)
btn:SetScript("OnEnter", ns.LauncherTooltip)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
