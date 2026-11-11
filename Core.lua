-- GamepadTotems: Core
-- Data layer over the game's multi-cast (Call) action slots, the combat queue,
-- events and the slash command. Loadouts live server-side in those action
-- slots, so nothing about them is saved here.

local ADDON, ns = ...

-- Addon compartment entry points (named in the TOC). Defined before the class
-- gate so a non-Shaman clicking the entry gets a message, not a Lua error.
function GamepadTotems_OnCompartmentClick(_, button, frame)
	if ns.off then return print("|cff0070ddGamepad Totems|r: Shaman only.") end
	ns.LauncherClick(frame, button)
end
function GamepadTotems_OnCompartmentEnter(_, frame)
	if not ns.off and frame then ns.LauncherTooltip(frame) end
end
function GamepadTotems_OnCompartmentLeave()
	GameTooltip:Hide()
end

local _, playerClass = UnitClass("player")
if playerClass ~= "SHAMAN" then
	ns.off = true
	return
end

-------------------------------------------------------------------------------
-- Constants (Blizzard's own globals, with fallbacks)
-------------------------------------------------------------------------------

ns.CALLS = TOTEM_MULTI_CAST_SUMMON_SPELLS or { 66842, 66843, 66844 }
ns.RECALL = (TOTEM_MULTI_CAST_RECALL_SPELLS and TOTEM_MULTI_CAST_RECALL_SPELLS[1]) or 36936
-- Display order Earth, Fire, Water, Air (totem slot ids 2, 1, 3, 4).
ns.ORDER = SHAMAN_TOTEM_PRIORITIES or { 2, 1, 3, 4 }
ns.PER_PAGE = NUM_MULTI_CAST_BUTTONS_PER_PAGE or 4
ns.FIRE, ns.EARTH, ns.WATER, ns.AIR = FIRE_TOTEM_SLOT or 1, EARTH_TOTEM_SLOT or 2, WATER_TOTEM_SLOT or 3, AIR_TOTEM_SLOT or 4

-- Where each element sits in the diamond (matches the D-pad in the editor).
ns.DIR = { [ns.EARTH] = "LEFT", [ns.FIRE] = "UP", [ns.AIR] = "RIGHT", [ns.WATER] = "DOWN" }
ns.ELEMENT_NAME = { [ns.FIRE] = "Fire", [ns.EARTH] = "Earth", [ns.WATER] = "Water", [ns.AIR] = "Air" }

local issecret = issecretvalue or function() return false end
ns.issecret = issecret

-------------------------------------------------------------------------------
-- Multi-cast data
-------------------------------------------------------------------------------

-- Absolute action slot of totem slot `slot` on Call page `page` (1..3),
-- the same math as SecureActionButtonMixin:CalculateAction for the native bar.
function ns.ActionID(page, slot)
	local bar = (C_ActionBar.GetMultiCastBarIndex and C_ActionBar.GetMultiCastBarIndex()) or 12
	return (bar - 1) * (NUM_ACTIONBAR_BUTTONS or 12) + (page - 1) * ns.PER_PAGE + slot
end

function ns.Knows(spellID)
	return spellID and C_SpellBook.IsSpellInSpellBook(spellID, Enum.SpellBookSpellBank.Player, false) or false
end

-- Totem spells the player can put in `slot`, or nil.
function ns.Options(slot)
	if not GetMultiCastTotemSpells then return nil end
	local list = { GetMultiCastTotemSpells(slot) }
	if #list > 0 then return list end
end

-- Totem slots that have spells, in display order.
function ns.ActiveSlots()
	local t = {}
	for _, slot in ipairs(ns.ORDER) do
		if ns.Options(slot) then t[#t + 1] = slot end
	end
	return t
end

-- Call pages the player knows.
function ns.KnownPages()
	local t = {}
	for page, spellID in ipairs(ns.CALLS) do
		if ns.Knows(spellID) then t[#t + 1] = page end
	end
	return t
end

-- Spell assigned to `slot` on `page`, or nil. Out of combat only.
function ns.Assigned(page, slot)
	local kind, id = GetActionInfo(ns.ActionID(page, slot))
	if issecret(kind) or issecret(id) then return nil end
	if kind == "spell" and id and id > 0 then return id end
end

function ns.Usable()
	return #ns.KnownPages() > 0 and #ns.ActiveSlots() > 0
end

-------------------------------------------------------------------------------
-- Saved state
-------------------------------------------------------------------------------

local function Defaults()
	GamepadTotemsDB = GamepadTotemsDB or {}
	local db = GamepadTotemsDB
	if db.locked == nil then db.locked = true end
	db.scale = db.scale or 1
	db.minimap = db.minimap or { angle = 200, hide = false }
	GamepadTotemsCharDB = GamepadTotemsCharDB or {}
	GamepadTotemsCharDB.page = GamepadTotemsCharDB.page or 1
	ns.db, ns.cdb = db, GamepadTotemsCharDB
end

-- The selected Call page; falls back to the first known one.
function ns.Page()
	local page = ns.cdb and ns.cdb.page or 1
	if ns.Knows(ns.CALLS[page]) then return page end
	return ns.KnownPages()[1] or 1
end

function ns.SetPage(page)
	if InCombatLockdown() then return end
	if not ns.Knows(ns.CALLS[page]) then return end
	ns.cdb.page = page
	ns.Refresh()
end

function ns.CyclePage(delta, from)
	local pages = ns.KnownPages()
	if #pages == 0 then return from end
	local cur = from or ns.Page()
	local idx = 1
	for i, p in ipairs(pages) do if p == cur then idx = i end end
	return pages[(idx - 1 + delta) % #pages + 1]
end

-------------------------------------------------------------------------------
-- Combat queue: anything touching secure frames waits for regen.
-------------------------------------------------------------------------------

local queue = {}
function ns.OutOfCombat(key, fn)
	if InCombatLockdown() then
		queue[key] = fn
	else
		fn()
	end
end

-------------------------------------------------------------------------------
-- Refresh (coalesced to one per frame)
-------------------------------------------------------------------------------

local pending = false
local function DoRefresh()
	pending = false
	if InCombatLockdown() then
		queue.refresh = DoRefresh
		return
	end
	if ns.Bar then ns.Bar:Refresh() end
	if ns.Editor and ns.Editor:IsShown() then ns.Editor:Refresh() end
end

function ns.Refresh()
	if pending then return end
	pending = true
	C_Timer.After(0, DoRefresh)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg1)
	if event == "PLAYER_LOGIN" then
		Defaults()
		if ns.Bar then ns.Bar:Init() end
		if ns.Minimap then ns.Minimap:Init() end
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("UPDATE_MULTI_CAST_ACTIONBAR")
		self:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
		self:RegisterEvent("SPELLS_CHANGED")
		self:RegisterEvent("PLAYER_TOTEM_UPDATE")
		self:RegisterEvent("SPELL_UPDATE_COOLDOWN")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		ns.Refresh()
	elseif event == "ACTIONBAR_SLOT_CHANGED" then
		-- Only the multi-cast slots matter.
		local first = ns.ActionID(1, 1)
		if arg1 == 0 or (arg1 and arg1 >= first and arg1 < first + 3 * ns.PER_PAGE) then
			ns.Refresh()
		end
	elseif event == "PLAYER_TOTEM_UPDATE" then
		if ns.Bar then ns.Bar:UpdateTotems() end
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		if ns.Bar then ns.Bar:UpdateCooldown() end
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- Still allowed here: lockdown starts after this event.
		if ns.Editor then ns.Editor:Hide() end
		if ns.Bar then ns.Bar:SetUnlocked(false) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		for key, fn in pairs(queue) do
			queue[key] = nil
			fn()
		end
	else
		ns.Refresh()
	end
end)

-------------------------------------------------------------------------------
-- Key binding labels (Bindings.xml)
-------------------------------------------------------------------------------

BINDING_HEADER_GAMEPADTOTEMS = "Gamepad Totems"
_G["BINDING_NAME_CLICK GPTotemsCall:LeftButton"] = "Cast selected Call"
_G["BINDING_NAME_CLICK GPTotemsToggle:LeftButton"] = "Open totem editor"
_G["BINDING_NAME_CLICK GPTotemsNextCall:LeftButton"] = "Next Call"
_G["BINDING_NAME_CLICK GPTotemsApply:LeftButton"] = "Confirm totem in editor ring"

-------------------------------------------------------------------------------
-- Slash command
-------------------------------------------------------------------------------

local function Print(msg)
	print("|cff0070ddGamepad Totems|r: " .. msg)
end
ns.Print = Print

-- Shared by the slash command and the minimap menu.
local function PlaceBar() ns.Bar:Place() end

function ns.SetLocked(locked)
	if InCombatLockdown() then return Print("not in combat.") end
	ns.db.locked = locked
	ns.Bar:SetUnlocked(not locked)
	Print(locked and "bar locked." or "bar unlocked: drag it, then lock it again.")
end

function ns.ResetBar()
	ns.db.point = nil
	ns.db.scale = 1
	ns.db.directBlocked = nil
	ns.OutOfCombat("place", PlaceBar)
	Print("position and scale reset.")
end

function ns.SetScale(n)
	ns.db.scale = math.min(2, math.max(0.5, n))
	ns.OutOfCombat("place", PlaceBar)
end

function ns.ToggleMinimapButton()
	ns.db.minimap.hide = not ns.db.minimap.hide
	if ns.Minimap then ns.Minimap:SetShown(not ns.db.minimap.hide) end
	Print(ns.db.minimap.hide and "minimap button hidden: /gpt minimap shows it again." or "minimap button shown.")
end

SLASH_GAMEPADTOTEMS1 = "/gpt"
SLASH_GAMEPADTOTEMS2 = "/gamepadtotems"
SlashCmdList.GAMEPADTOTEMS = function(msg)
	local cmd, arg = strsplit(" ", strtrim(msg or ""):lower(), 2)
	if cmd == "" or cmd == "edit" then
		ns.ToggleEditor()
	elseif cmd == "unlock" or cmd == "lock" then
		ns.SetLocked(cmd == "lock")
	elseif cmd == "reset" then
		ns.ResetBar()
	elseif cmd == "scale" and tonumber(arg) then
		ns.SetScale(tonumber(arg))
	elseif cmd == "call" and tonumber(arg) then
		ns.SetPage(tonumber(arg))
	elseif cmd == "macros" or cmd == "createmacros" then
		ns.CreateMacros()
	elseif cmd == "minimap" then
		ns.ToggleMinimapButton()
	else
		Print("/gpt - open the totem editor")
		Print("/gpt lock | unlock | reset | scale <0.5-2> | call <1-3> | macros | minimap")
		Print("Macros for LT / RT / LT+RT gamepad slots: /click GPTotemsCall  ·  /click GPTotemsToggle  ·  /click GPTotemsNextCall")
	end
end
