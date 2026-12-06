-- GamepadTotems: Bar
-- The HUD bar: the selected Call in the middle, the four element totems around
-- it in a D-pad diamond, and a three-Call switcher underneath. Every button
-- that casts is secure; attributes only change out of combat.

local _, ns = ...
if ns.off then return end

local SLOT_SIZE, CALL_SIZE, TAB_SIZE, GAP = 36, 44, 22, 42
local OFFSET = { UP = { 0, GAP }, DOWN = { 0, -GAP }, LEFT = { -GAP, 0 }, RIGHT = { GAP, 0 } }
local DEFAULT_POINT = { "BOTTOM", "BOTTOM", -430, 150 }
local VISIBILITY = "[petbattle][vehicleui][overridebar][possessbar] hide; show"

local Bar = CreateFrame("Frame", "GPTotemsBar", UIParent)
ns.Bar = Bar
local CLUSTER = GAP * 2 + SLOT_SIZE
Bar:SetSize(CLUSTER, CLUSTER + TAB_SIZE + 10)
Bar:SetFrameStrata("MEDIUM")
Bar:SetClampedToScreen(true)
Bar:SetMovable(true)
Bar:Hide()

local cluster = CreateFrame("Frame", nil, Bar)
cluster:SetSize(CLUSTER, CLUSTER)
cluster:SetPoint("TOP")

local function SecureButton(name, parent, size)
	local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("useOnKeyDown", false)
	return ns.StyleRound(b, size)
end

local function HideTooltip() GameTooltip:Hide() end

-------------------------------------------------------------------------------
-- Call button (GPTotemsCall: bind it or /click it from a gamepad slot)
-------------------------------------------------------------------------------

local call = SecureButton("GPTotemsCall", cluster, CALL_SIZE)
call:SetPoint("CENTER")
call:SetAttribute("type1", "spell")
call:HookScript("PostClick", function(_, button, down)
	if button == "RightButton" and not down then ns.ToggleEditor() end
end)
call:HookScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(ns.CALLS[ns.Page()])
	GameTooltip:AddLine("Right-click: edit loadouts", 0.6, 0.8, 1)
	GameTooltip:Show()
end)
call:HookScript("OnLeave", HideTooltip)
Bar.call = call

-------------------------------------------------------------------------------
-- Element slots: left-click casts the totem, right-click destroys it.
-------------------------------------------------------------------------------

Bar.slots = {}
for _, slot in ipairs(ns.ORDER) do
	local b = SecureButton("GPTotemsSlot" .. slot, cluster, SLOT_SIZE)
	local o = OFFSET[ns.DIR[slot]]
	b:SetPoint("CENTER", o[1], o[2])
	b.slot = slot
	b:SetAttribute("type2", "destroytotem")
	b:SetAttribute("totem-slot", slot)
	b:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.spellID then
			GameTooltip:SetSpellByID(self.spellID)
		else
			GameTooltip:SetText(ns.ELEMENT_NAME[slot] .. ": no totem")
		end
		GameTooltip:AddLine("Right-click: destroy totem", 0.6, 0.8, 1)
		GameTooltip:Show()
	end)
	b:HookScript("OnLeave", HideTooltip)
	Bar.slots[slot] = b
end

-------------------------------------------------------------------------------
-- Call switcher (Elements / Ancestors / Spirits)
-------------------------------------------------------------------------------

Bar.tabs = {}
for page = 1, #ns.CALLS do
	local t = ns.StyleRound(CreateFrame("Button", nil, Bar), TAB_SIZE)
	t:SetPoint("BOTTOM", (page - (#ns.CALLS + 1) / 2) * (TAB_SIZE + 6), 0)
	t:SetScript("OnClick", function() ns.SetPage(page) end)
	t:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(ns.CALLS[page])
		GameTooltip:Show()
	end)
	t:SetScript("OnLeave", HideTooltip)
	ns.SetIcon(t.icon, ns.CALLS[page])
	Bar.tabs[page] = t
end

-------------------------------------------------------------------------------
-- Macro / binding entry points
-------------------------------------------------------------------------------

CreateFrame("Button", "GPTotemsToggle", UIParent):SetScript("OnClick", function() ns.ToggleEditor() end)

-- Next Call works in combat: a secure snippet swaps the Call and totem
-- attributes from a table Bar:Refresh mirrors onto this frame out of combat
-- (known<p>, call<p>, s<slot>p<page>, page). Visuals follow via "page".
local switch = CreateFrame("Button", "GPTotemsNextCall", UIParent, "SecureHandlerClickTemplate")
switch:RegisterForClicks("AnyUp")
switch:SetAttribute("count", #ns.CALLS)
switch:SetFrameRef("call", call)
for slot, b in pairs(Bar.slots) do switch:SetFrameRef("slot" .. slot, b) end
switch:SetAttribute("_onclick", [[
	local count = self:GetAttribute("count")
	local cur = self:GetAttribute("page") or 1
	local nxt = cur
	for i = 1, count do
		nxt = nxt % count + 1
		if self:GetAttribute("known" .. nxt) then break end
	end
	if nxt == cur then return end
	self:GetFrameRef("call"):SetAttribute("spell", self:GetAttribute("call" .. nxt))
	for slot = 1, 4 do
		local b = self:GetFrameRef("slot" .. slot)
		if b then
			local id = self:GetAttribute("s" .. slot .. "p" .. nxt)
			b:SetAttribute("type1", id and "spell" or nil)
			b:SetAttribute("spell", id)
		end
	end
	self:SetAttribute("page", nxt)
]])
switch:HookScript("OnAttributeChanged", function(_, name, value)
	if name == "page" and value and ns.cdb then
		ns.cdb.page = value
		Bar:Visuals()
	end
end)
Bar.switch = switch

-------------------------------------------------------------------------------
-- Mover (shown while unlocked)
-------------------------------------------------------------------------------

local mover = CreateFrame("Frame", nil, Bar)
mover:SetAllPoints()
mover:SetFrameLevel(Bar:GetFrameLevel() + 20)
mover:EnableMouse(true)
mover:RegisterForDrag("LeftButton")
local mtex = mover:CreateTexture(nil, "OVERLAY")
mtex:SetAllPoints()
mtex:SetColorTexture(0, 0.44, 0.87, 0.35)
local mtext = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mtext:SetPoint("CENTER")
mtext:SetText("Gamepad Totems\ndrag, then /gpt lock")
mover:SetScript("OnDragStart", function() if not InCombatLockdown() then Bar:StartMoving() end end)
mover:SetScript("OnDragStop", function()
	Bar:StopMovingOrSizing()
	local p, _, rp, x, y = Bar:GetPoint()
	ns.db.point = { p, rp, x, y }
end)
mover:Hide()

function Bar:SetUnlocked(on)
	if not on then self:StopMovingOrSizing() end
	mover:SetShown(on)
	if on and not InCombatLockdown() then self:Show() end
end

-------------------------------------------------------------------------------
-- Layout and updates
-------------------------------------------------------------------------------

function Bar:Place()
	local p = ns.db.point or DEFAULT_POINT
	self:ClearAllPoints()
	self:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	self:SetScale(ns.db.scale or 1)
end

function Bar:Init()
	self:Place()
	self:SetUnlocked(not ns.db.locked)
end

local driven = false
function Bar:Refresh()
	if InCombatLockdown() then return ns.Refresh() end

	if not ns.Usable() then
		if driven then UnregisterStateDriver(self, "visibility"); driven = false end
		self:Hide()
		return
	end
	if not driven then RegisterStateDriver(self, "visibility", VISIBILITY); driven = true end

	local page = ns.Page()
	local active = {}
	for _, slot in ipairs(ns.ActiveSlots()) do active[slot] = true end

	-- Snapshot every Call's loadout: in Lua for the visuals, and as attributes
	-- on the switch so its secure snippet can change Call in combat.
	self.loadout = {}
	for p = 1, #ns.CALLS do
		local ids = {}
		switch:SetAttribute("known" .. p, ns.Knows(ns.CALLS[p]))
		switch:SetAttribute("call" .. p, ns.CALLS[p])
		for slot in pairs(self.slots) do
			ids[slot] = active[slot] and ns.Assigned(p, slot) or nil
			switch:SetAttribute("s" .. slot .. "p" .. p, ids[slot])
		end
		self.loadout[p] = ids
	end

	call:SetAttribute("spell", ns.CALLS[page])
	for slot, b in pairs(self.slots) do
		local id = self.loadout[page][slot]
		b:SetAttribute("type1", id and "spell" or nil)
		b:SetAttribute("spell", id)
		b:SetShown(active[slot] or false)
	end
	for p, t in ipairs(self.tabs) do
		t:SetShown(ns.Knows(ns.CALLS[p]))
	end
	switch:SetAttribute("page", page)

	self:Visuals()
	self:UpdateTotems()
end

-- Icons and tab highlight for the selected Call. Touches no secure
-- attributes, so it also runs in combat after the switch changes Call.
function Bar:Visuals()
	local page = ns.Page()
	ns.SetIcon(call.icon, ns.CALLS[page])
	local ids = self.loadout and self.loadout[page] or {}
	for slot, b in pairs(self.slots) do
		b.spellID = ids[slot]
		ns.SetIcon(b.icon, ids[slot], slot)
	end
	for p, t in ipairs(self.tabs) do
		t.selected:SetShown(p == page)
		t.icon:SetDesaturated(p ~= page)
		t:SetAlpha(p == page and 1 or 0.6)
	end
	self:UpdateCooldown()
end

-- Totem timers as round swipes with Blizzard's countdown numbers. Duration
-- objects keep working when Forever hides totem data in combat.
local function TotemCooldown(cd, slot)
	if GetTotemDuration and cd.SetCooldownFromDurationObject then
		if pcall(cd.SetCooldownFromDurationObject, cd, GetTotemDuration(slot)) then return end
	end
	local have, _, start, dur = GetTotemInfo(slot)
	if ns.issecret(have) or ns.issecret(start) or ns.issecret(dur) then return end
	if have and dur and dur > 0 then cd:SetCooldown(start, dur) else cd:Clear() end
end

function Bar:UpdateTotems()
	for slot, b in pairs(self.slots) do
		if b:IsShown() then TotemCooldown(b.cooldown, slot) end
	end
end

function Bar:UpdateCooldown()
	if not self:IsShown() then return end
	local id = ns.CALLS[ns.Page()]
	local cd = call.cooldown
	if C_Spell.GetSpellCooldownDuration and cd.SetCooldownFromDurationObject then
		if pcall(cd.SetCooldownFromDurationObject, cd, C_Spell.GetSpellCooldownDuration(id)) then return end
	end
	local info = C_Spell.GetSpellCooldown(id)
	if info and not ns.issecret(info.startTime) and not ns.issecret(info.duration) then
		CooldownFrame_Set(cd, info.startTime, info.duration, info.isEnabled)
	end
end
