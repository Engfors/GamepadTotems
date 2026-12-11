-- GamepadTotems: BindForge adapter
-- Declares this addon's settings, key binding actions and macros in the shared
-- BindForgeAdapters table, so the BindForge addon can export and import them.
-- Optional: if BindForge isn't installed, nothing reads this table.
--
-- Contract (version 1):
--   version   number   adapter format version
--   addon     string   addon folder name
--   bindings  { { action = "CLICK ...", label = "..." }, ... }
--   macros    { { name = "...", body = "/click ...", perCharacter = true }, ... }
--   export()            -> plain table of portable settings
--   import(t)           -> true, or false plus a reason; applied out of combat
--   createMacros()      -> creates or updates the macros above

local _, ns = ...
if ns.off then return end

local BINDINGS = {
	"CLICK GPTotemsCall:LeftButton",
	"CLICK GPTotemsToggle:LeftButton",
	"CLICK GPTotemsNextCall:LeftButton",
	"CLICK GPTotemsApply:LeftButton",
}

local function Bindings()
	local t = {}
	for i, action in ipairs(BINDINGS) do
		t[i] = { action = action, label = _G["BINDING_NAME_" .. action] or action }
	end
	return t
end

local function Macros()
	local t = {}
	for i, m in ipairs(ns.MACROS or {}) do
		t[i] = { name = m.name, body = m.body, perCharacter = true }
	end
	return t
end

local function Export()
	local db, cdb = ns.db or {}, ns.cdb or {}
	local out = {
		locked = db.locked ~= false,
		scale = db.scale or 1,
		minimap = { angle = db.minimap and db.minimap.angle, hide = db.minimap and db.minimap.hide or false },
		page = cdb.page or 1,
	}
	if type(db.point) == "table" then
		out.point = { db.point[1], db.point[2], db.point[3], db.point[4] }
	end
	return out
end

local POINTS = {
	TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true,
	RIGHT = true, BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local function ValidPoint(p)
	return type(p) == "table" and POINTS[p[1]] and POINTS[p[2]]
		and type(p[3]) == "number" and type(p[4]) == "number"
end

local function Import(t)
	if type(t) ~= "table" then return false, "settings must be a table" end
	if not ns.db or not ns.cdb then return false, "not loaded yet" end
	if InCombatLockdown() then return false, "in combat" end

	local db = ns.db
	if type(t.scale) == "number" then db.scale = math.min(2, math.max(0.5, t.scale)) end
	if t.point == false then
		db.point = nil
	elseif ValidPoint(t.point) then
		db.point = { t.point[1], t.point[2], t.point[3], t.point[4] }
	end
	if type(t.minimap) == "table" then
		if type(t.minimap.angle) == "number" then db.minimap.angle = t.minimap.angle % 360 end
		if type(t.minimap.hide) == "boolean" then db.minimap.hide = t.minimap.hide end
		if ns.Minimap and ns.Minimap.Init then ns.Minimap:Init() end
	end
	if type(t.locked) == "boolean" then
		db.locked = t.locked
		if ns.Bar then ns.Bar:SetUnlocked(not t.locked) end
	end
	if ns.Bar then ns.Bar:Place() end
	if type(t.page) == "number" then ns.SetPage(t.page) end
	ns.Refresh()
	return true
end

BindForgeAdapters = BindForgeAdapters or {}
BindForgeAdapters.GamepadTotems = {
	version = 1,
	addon = "GamepadTotems",
	bindings = Bindings(),
	macros = Macros(),
	export = Export,
	import = Import,
	createMacros = function() return ns.CreateMacros() end,
}
