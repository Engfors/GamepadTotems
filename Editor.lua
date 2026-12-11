-- GamepadTotems: Editor
-- Gamepad-driven loadout editor for the three Call spells.
--   D-pad      pick an element (the diamond matches the bar)
--   A          open that element's totem ring / confirm a totem
--   B          back / close
--   LB / RB    switch which Call you are editing
-- Input is read with OnGamePadButtonDown, like Blizzard's own gamepad flyout,
-- so no face-button binding is needed (unmodified ABXY are reserved).
-- A sets the totem with SetMultiCastSpell. If the client ever blocks that
-- call for addons, the editor says so and falls back to GPTotemsApply, a
-- secure "multispell" button that tracks the highlighted totem: put
-- "/click GPTotemsApply" on a modified slot (e.g. LT+A). Out of combat only.

local ADDON_NAME, ns = ...
if ns.off then return end

local SLOT_SIZE, CENTER_SIZE, GAP = 42, 48, 54
local RING_SIZE, RING_RADIUS, MAX_OPTIONS = 40, 72, 8
local OFFSET = { UP = { 0, GAP }, DOWN = { 0, -GAP }, LEFT = { -GAP, 0 }, RIGHT = { GAP, 0 } }

local E = CreateFrame("Frame", "GPTotemsEditor", UIParent, "BackdropTemplate")
ns.Editor = E
E:SetSize(300, 380)
E:SetPoint("CENTER", 0, 80)
E:SetFrameStrata("DIALOG")
E:SetClampedToScreen(true)
E:EnableMouse(true)
E:Hide()
if BACKDROP_DARK_DIALOG_32_32 then
	E:SetBackdrop(BACKDROP_DARK_DIALOG_32_32)
else
	E:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
	E:SetBackdropColor(0, 0, 0, 0.85)
end

local close = CreateFrame("Button", nil, E, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -2, -2)

E.title = E:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
E.title:SetPoint("TOP", 0, -18)

-- Call tabs with LB / RB prompts on either side.
E.tabs = {}
for page = 1, #ns.CALLS do
	local t = ns.StyleRound(CreateFrame("Button", nil, E), 30)
	t:SetPoint("TOP", (page - (#ns.CALLS + 1) / 2) * 38, -42)
	ns.SetIcon(t.icon, ns.CALLS[page])
	t:SetScript("OnClick", function() E:SetPage(page) end)
	E.tabs[page] = t
end
E.lb = E:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
E.lb:SetPoint("RIGHT", E.tabs[1], "LEFT", -8, 0)
E.rb = E:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
E.rb:SetPoint("LEFT", E.tabs[#ns.CALLS], "RIGHT", 8, 0)

-- Center area shared by the diamond and the ring.
local area = CreateFrame("Frame", nil, E)
area:SetSize(2 * RING_RADIUS + RING_SIZE + 8, 2 * RING_RADIUS + RING_SIZE + 8)
area:SetPoint("CENTER", 0, -12)

E.label = E:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
E.label:SetPoint("TOP", area, "BOTTOM", 0, -2)
E.hints = E:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
E.hints:SetPoint("BOTTOM", 0, 14)
E.hints:SetWidth(270)

-------------------------------------------------------------------------------
-- Macros for gamepad slots (unmodified ABXY are reserved, so these go on
-- LT / RT / LT+RT slots). Per character; re-running updates them in place.
-------------------------------------------------------------------------------

local MACROS = {
	{ name = "GPT Call",      body = "/click GPTotemsCall",     spell = ns.CALLS[1] },
	{ name = "GPT Totem Edit", body = "/click GPTotemsToggle",  spell = ns.RECALL },
	{ name = "GPT Next Call", body = "/click GPTotemsNextCall", spell = ns.CALLS[2] },
	{ name = "GPT Apply",     body = "/click GPTotemsApply",    spell = ns.CALLS[3], onlyIfBlocked = true },
}
ns.MACROS = MACROS

function ns.CreateMacros()
	if InCombatLockdown() then return ns.Print("can't create macros in combat.") end
	local made, updated, full = 0, 0, {}
	local maxChar = MAX_CHARACTER_MACROS or 18
	for _, m in ipairs(MACROS) do
		if not m.onlyIfBlocked or ns.db.directBlocked then
			local icon = C_Spell.GetSpellTexture(m.spell) or 134400
			local index = GetMacroIndexByName(m.name)
			if index and index > 0 then
				EditMacro(index, m.name, icon, m.body)
				updated = updated + 1
			else
				local _, numChar = GetNumMacros()
				if numChar < maxChar and pcall(CreateMacro, m.name, icon, m.body, true) then
					made = made + 1
				else
					full[#full + 1] = m.name
				end
			end
		end
	end
	ns.Print(("macros: %d created, %d updated."):format(made, updated))
	if #full > 0 then
		ns.Print("no free character macro slots for: " .. table.concat(full, ", "))
	end
	ns.Print("bind them to LT / RT / LT+RT gamepad slots from the macro window (/macro).")
end

E.macroButton = CreateFrame("Button", nil, E, "UIPanelButtonTemplate")
E.macroButton:SetSize(150, 22)
E.macroButton:SetPoint("BOTTOM", 0, 40)
E.macroButton:SetText("Create macros")
E.macroButton:SetScript("OnClick", function() ns.CreateMacros() end)

-------------------------------------------------------------------------------
-- Diamond: the edited Call and its four totems
-------------------------------------------------------------------------------

local diamond = CreateFrame("Frame", nil, area)
diamond:SetAllPoints()

E.center = ns.StyleRound(CreateFrame("Frame", nil, diamond), CENTER_SIZE)
E.center:SetPoint("CENTER")

E.slots = {}
for _, slot in ipairs(ns.ORDER) do
	local b = ns.StyleRound(CreateFrame("Button", nil, diamond), SLOT_SIZE)
	local o = OFFSET[ns.DIR[slot]]
	b:SetPoint("CENTER", o[1], o[2])
	b:SetScript("OnClick", function()
		E.slot = slot
		E:OpenRing()
	end)
	b:SetScript("OnEnter", function()
		if E.slot ~= slot then E.slot = slot; E:Refresh() end
	end)
	E.slots[slot] = b
end

-------------------------------------------------------------------------------
-- Ring: the totems one element can use (+ "none"), like Blizzard's radial
-- flyout. Buttons are secure "multispell" buttons, so a mouse click works too.
-------------------------------------------------------------------------------

local ring = CreateFrame("Frame", nil, area)
ring:SetAllPoints()
ring:Hide()
local ringBase = ring:CreateTexture(nil, "BACKGROUND")
ringBase:SetPoint("CENTER")
if not ns.Atlas(ringBase, "gamepad-flyout-circular-base", true) then ringBase:Hide() end

E.ringCenter = ns.StyleRound(CreateFrame("Frame", nil, ring), CENTER_SIZE)
E.ringCenter:SetPoint("CENTER")

E.picks = {}
for i = 1, MAX_OPTIONS do
	local b = CreateFrame("Button", "GPTotemsPick" .. i, ring, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("useOnKeyDown", false)
	b:SetAttribute("type1", "multispell")
	ns.StyleRound(b, RING_SIZE)
	local angle = (i - 1) * (2 * math.pi / MAX_OPTIONS)
	b:SetPoint("CENTER", math.floor(RING_RADIUS * math.sin(angle) + 0.5), math.floor(RING_RADIUS * math.cos(angle) + 0.5))
	b:HookScript("OnEnter", function()
		if E.pick ~= i then E.pick = i; E:Refresh() end
	end)
	b:HookScript("PostClick", function(_, _, down)
		if not down then E:Applied() end
	end)
	b:Hide()
	E.picks[i] = b
end

-- Secure fallback for confirming with the gamepad (see header).
local apply = CreateFrame("Button", "GPTotemsApply", E, "SecureActionButtonTemplate")
apply:RegisterForClicks("AnyUp", "AnyDown")
apply:SetAttribute("useOnKeyDown", false)
apply:SetAttribute("type1", "multispell")
apply:HookScript("PostClick", function(_, _, down)
	if not down and E.mode == "ring" then E:Applied() end
end)

-- Set only when the client refuses SetMultiCastSpell from addon code.
local blockWatch = CreateFrame("Frame")
blockWatch:RegisterEvent("ADDON_ACTION_BLOCKED")
blockWatch:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockWatch:SetScript("OnEvent", function(_, _, addon, func)
	if addon == ADDON_NAME and tostring(func):find("SetMultiCastSpell") then
		ns.db.directBlocked = true
		ns.Print("this client blocks setting totems directly. Put the macro |cffffffff/click GPTotemsApply|r on a modified gamepad slot (e.g. LT+A) and use that to confirm in the totem ring.")
	end
end)

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------

local function SpellName(id)
	if not id or id == 0 then return NONE or "None" end
	return C_Spell.GetSpellName(id) or ("spell " .. id)
end

function E:SetPage(page)
	if page and ns.Knows(ns.CALLS[page]) then
		self.page = page
		if self.mode == "ring" then self:OpenRing() else self:Refresh() end
	end
end

function E:OpenRing()
	if InCombatLockdown() then return end
	local opts = ns.Options(self.slot)
	if not opts then return end
	self.opts = { 0 }
	for i = 1, math.min(#opts, MAX_OPTIONS - 1) do self.opts[#self.opts + 1] = opts[i] end
	local current = ns.Assigned(self.page, self.slot) or 0
	self.pick = 1
	for i, id in ipairs(self.opts) do if id == current then self.pick = i end end
	self.mode = "ring"
	self:Refresh()
end

function E:CloseRing()
	self.mode = "slots"
	GameTooltip:Hide()
	self:Refresh()
end

-- A totem was set (direct call or secure click).
function E:Applied()
	if self.mode == "ring" then self:CloseRing() end
	ns.Refresh()
end

function E:Apply()
	if InCombatLockdown() then return end
	if ns.db.directBlocked then
		ns.Print("confirm with your |cffffffff/click GPTotemsApply|r slot (e.g. LT+A), or click the totem.")
		return
	end
	SetMultiCastSpell(ns.ActionID(self.page, self.slot), self.opts[self.pick])
	-- A block shows up as an event in this same frame; only close on success.
	C_Timer.After(0, function()
		if not ns.db.directBlocked then self:Applied() end
	end)
end

function E:Open()
	if InCombatLockdown() then return ns.Print("can't edit totems in combat.") end
	if not ns.Usable() then return ns.Print("no Call spells or totems known yet.") end
	self.page = ns.Page()
	self.slot = ns.ActiveSlots()[1]
	self.mode = "slots"
	self:Show()
end

function ns.ToggleEditor()
	if E:IsShown() then E:Hide() else E:Open() end
end

function E:Refresh()
	if InCombatLockdown() then return end
	local page = self.page
	self.title:SetText(SpellName(ns.CALLS[page]))
	self.lb:SetText(ns.Glyph("LB"))
	self.rb:SetText(ns.Glyph("RB"))
	self.macroButton:SetText(ns.Glyph("Y", 14) .. " Create macros")

	for p, t in ipairs(self.tabs) do
		t:SetShown(ns.Knows(ns.CALLS[p]))
		t.selected:SetShown(p == page)
		t.icon:SetDesaturated(p ~= page)
	end

	local inRing = self.mode == "ring"
	diamond:SetShown(not inRing)
	ring:SetShown(inRing)

	if not inRing then
		ns.SetIcon(self.center.icon, ns.CALLS[page])
		local active = {}
		for _, slot in ipairs(ns.ActiveSlots()) do active[slot] = true end
		for slot, b in pairs(self.slots) do
			b:SetShown(active[slot] or false)
			ns.SetIcon(b.icon, ns.Assigned(page, slot), slot)
			b.selected:SetShown(slot == self.slot)
		end
		local id = ns.Assigned(page, self.slot)
		self.label:SetText(("%s: |cffffffff%s|r"):format(ns.ELEMENT_NAME[self.slot] or "", SpellName(id)))
		self.hints:SetText(("%s Element   %s Change   %s Close   %s%s Call"):format(
			ns.Glyph("DPAD"), ns.Glyph("A"), ns.Glyph("B"), ns.Glyph("LB"), ns.Glyph("RB")))
		self.macroButton:Show()
		return
	end

	-- Ring
	self.macroButton:Hide()
	local action = ns.ActionID(page, self.slot)
	ns.SetIcon(self.ringCenter.icon, ns.Assigned(page, self.slot), self.slot)
	for i, b in ipairs(self.picks) do
		local id = self.opts[i]
		if id then
			ns.SetIcon(b.icon, id, self.slot)
			b:SetAttribute("action", action)
			b:SetAttribute("spell", id)
			b.selected:SetShown(i == self.pick)
			b:Show()
		else
			b:Hide()
		end
	end

	local chosen = self.opts[self.pick]
	self.label:SetText(("%s: |cffffffff%s|r"):format(ns.ELEMENT_NAME[self.slot] or "", SpellName(chosen)))
	self.hints:SetText(("%s Select   %s Set   %s Back"):format(ns.Glyph("DPAD"), ns.Glyph("A"), ns.Glyph("B")))

	-- The secure fallback always points at the highlighted totem.
	apply:SetAttribute("action", action)
	apply:SetAttribute("spell", chosen)

	GameTooltip:SetOwner(self, "ANCHOR_NONE")
	GameTooltip:SetPoint("TOPLEFT", self, "TOPRIGHT", 4, 0)
	if chosen and chosen > 0 then
		GameTooltip:SetSpellByID(chosen)
	else
		GameTooltip:SetText(ns.ELEMENT_NAME[self.slot] .. ": no totem")
	end
	GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Input
-------------------------------------------------------------------------------

local INPUT = {
	PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
	PAD1 = "A", PAD2 = "B", PAD4 = "Y", PADBACK = "B", PADLSHOULDER = "LB", PADRSHOULDER = "RB",
	UP = "UP", DOWN = "DOWN", LEFT = "LEFT", RIGHT = "RIGHT",
	ENTER = "A", ESCAPE = "B", TAB = "RB",
}

-- Returns true when the press is consumed here.
function E:Handle(cmd)
	if cmd == "LB" or cmd == "RB" then
		self:SetPage(ns.CyclePage(cmd == "RB" and 1 or -1, self.page))
		return true
	end

	if self.mode == "ring" then
		if cmd == "A" then
			self:Apply()
		elseif cmd == "B" then
			self:CloseRing()
		else
			local n = #self.opts
			local step = (cmd == "RIGHT" or cmd == "DOWN") and 1 or -1
			self.pick = (self.pick - 1 + step) % n + 1
			self:Refresh()
		end
		return true
	end

	if cmd == "A" then
		self:OpenRing()
	elseif cmd == "Y" then
		ns.CreateMacros()
	elseif cmd == "B" then
		self:Hide()
	else
		for _, slot in ipairs(ns.ActiveSlots()) do
			if ns.DIR[slot] == cmd then
				self.slot = slot
				self:Refresh()
			end
		end
	end
	return true
end

-- LT / RT held: the press belongs to a gamepad slot (e.g. a GPTotemsApply
-- macro on LT+A), so let it through untouched.
local function ModifierHeld()
	local gm = _G.GamepadMode
	if gm and gm.IsLeftModifierDown and (gm.IsLeftModifierDown() or gm.IsRightModifierDown()) then
		return true
	end
	return false
end

local function OnDown(self, key)
	local cmd = INPUT[key]
	local consumed = false
	if cmd and not (key:find("^PAD") and ModifierHeld()) then
		consumed = self:Handle(cmd)
	end
	if not InCombatLockdown() then self:SetPropagateKeyboardInput(not consumed) end
	return not consumed
end

E:SetScript("OnGamePadButtonDown", OnDown)
E:SetScript("OnKeyDown", OnDown)

E:SetScript("OnShow", function(self)
	self:EnableGamePadButton(true)
	self:EnableKeyboard(true)
	self:Refresh()
end)

E:SetScript("OnHide", function(self)
	self:EnableGamePadButton(false)
	self:EnableKeyboard(false)
	self.mode = "slots"
	GameTooltip:Hide()
end)
