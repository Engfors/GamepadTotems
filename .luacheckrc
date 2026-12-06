-- luacheck config for Gamepad Totems (WoW: Forever, Lua 5.1)
std = "lua51"
max_line_length = false
exclude_files = { ".luacheckrc", ".github/**" }

-- Globals this addon defines.
globals = {
	"GamepadTotemsDB",
	"GamepadTotemsCharDB",
	"BindForgeAdapters",
	"GamepadTotems_OnCompartmentClick",
	"GamepadTotems_OnCompartmentEnter",
	"GamepadTotems_OnCompartmentLeave",
	"BINDING_HEADER_GAMEPADTOTEMS",
	"SLASH_GAMEPADTOTEMS1",
	"SLASH_GAMEPADTOTEMS2",
	"SlashCmdList",
	"UISpecialFrames",
}

-- WoW API and FrameXML globals this addon reads.
read_globals = {
	-- Lua extensions in the WoW client
	"atan2", "strsplit", "strtrim", "tinsert",

	-- Namespaces
	"C_ActionBar", "C_Spell", "C_SpellBook", "C_Texture", "C_Timer", "Enum",

	-- Functions
	"CooldownFrame_Set", "CreateFrame", "CreateMacro", "EditMacro",
	"GetActionInfo", "GetCursorPosition", "GetMacroIndexByName", "GetMinimapShape",
	"GetMultiCastTotemSpells", "GetNumMacros", "GetTotemDuration", "GetTotemInfo",
	"InCombatLockdown", "RegisterStateDriver", "SetMultiCastSpell", "UnitClass",
	"UnregisterStateDriver", "issecretvalue",

	-- Frames
	"GameTooltip", "Minimap", "UIParent",

	-- Constants
	"AIR_TOTEM_SLOT", "EARTH_TOTEM_SLOT", "FIRE_TOTEM_SLOT", "WATER_TOTEM_SLOT",
	"BACKDROP_DARK_DIALOG_32_32", "MAX_CHARACTER_MACROS", "NONE",
	"NUM_ACTIONBAR_BUTTONS", "NUM_MULTI_CAST_BUTTONS_PER_PAGE",
	"SHAMAN_TOTEM_PRIORITIES", "TOTEM_MULTI_CAST_RECALL_SPELLS",
	"TOTEM_MULTI_CAST_SUMMON_SPELLS",
}
