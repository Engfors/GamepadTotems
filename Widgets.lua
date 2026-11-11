-- GamepadTotems: Widgets
-- Round icon buttons dressed in the gamepad action bar's own atlases, plus
-- controller glyph helpers. No shipped art.

local _, ns = ...
if ns.off then return end

local SWIPE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function Atlas(tex, atlas, useSize)
	if atlas and C_Texture.GetAtlasInfo(atlas) then
		tex:SetAtlas(atlas, useSize)
		return true
	end
	return false
end
ns.Atlas = Atlas

-- Round button in the gamepad HUD style: drop shadow, circular masked icon,
-- circle-slot border, hover / pressed / selected states and a round cooldown.
function ns.StyleRound(b, size)
	b:SetSize(size, size)

	local shadow = b:CreateTexture(nil, "BACKGROUND", nil, -1)
	shadow:SetPoint("TOPLEFT", -3, 3)
	shadow:SetPoint("BOTTOMRIGHT", 3, -3)
	Atlas(shadow, "gamepad-actionbar-circleslot-dropshadow")

	local mask = b:CreateMaskTexture()
	mask:SetPoint("TOPLEFT", 3, -3)
	mask:SetPoint("BOTTOMRIGHT", -3, 3)
	if not Atlas(mask, "CircleMask") then
		mask:SetTexture(SWIPE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	end

	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(mask)
	bg:SetColorTexture(0, 0, 0, 0.7)
	bg:AddMaskTexture(mask)

	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(mask)
	icon:AddMaskTexture(mask)

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetAllPoints()
	Atlas(border, "gamepad-actionbar-circleslot-border-normal")

	local selected = b:CreateTexture(nil, "OVERLAY", nil, 2)
	selected:SetAllPoints()
	if not Atlas(selected, "gamepad-actionbar-circleslot-border-selected") then
		selected:SetColorTexture(1, 0.82, 0, 0.35)
		selected:AddMaskTexture(mask)
	end
	selected:Hide()

	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	if not Atlas(hl, "gamepad-actionbar-circleslot-border-hover") then
		hl:SetColorTexture(1, 1, 1, 0.15)
		hl:AddMaskTexture(mask)
	end

	local pushed = b:CreateTexture(nil, "OVERLAY", nil, 1)
	pushed:SetAllPoints()
	if b.SetPushedTexture and Atlas(pushed, "gamepad-actionbar-circleslot-border-pressed") then
		b:SetPushedTexture(pushed)
		pushed:SetDrawLayer("OVERLAY", 1)
	else
		pushed:Hide()
	end

	local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	cd:SetAllPoints(mask)
	cd:SetSwipeTexture(SWIPE)
	cd:SetDrawEdge(false)
	if cd.SetUseCircularEdge then cd:SetUseCircularEdge(true) end

	b.icon, b.border, b.selected, b.cooldown = icon, border, selected, cd
	return b
end

-- Empty-slot art per element, from Blizzard's own totem bar texture.
local TOTEMBAR = "Interface\\Buttons\\UI-TotemBar"
local EMPTY = {
	[ns.EARTH] = { 66 / 128, 96 / 128, 3 / 256, 33 / 256 },
	[ns.FIRE]  = { 67 / 128, 97 / 128, 100 / 256, 130 / 256 },
	[ns.WATER] = { 39 / 128, 69 / 128, 209 / 256, 239 / 256 },
	[ns.AIR]   = { 66 / 128, 96 / 128, 36 / 256, 66 / 256 },
}

function ns.SetIcon(icon, spellID, slot)
	if spellID and spellID > 0 then
		icon:SetTexture(C_Spell.GetSpellTexture(spellID))
		icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	else
		icon:SetTexture(TOTEMBAR)
		local c = EMPTY[slot]
		if c then icon:SetTexCoord(c[1], c[2], c[3], c[4]) else icon:SetTexCoord(0, 1, 0, 1) end
	end
end

-- Inline controller glyph ("A", "B", "LB", "RB", "DPAD") using the gamepad
-- UI's own input icons; plain text when those are unavailable.
local GLYPH = {
	A = "GAMEPAD_FACE_DOWN", B = "GAMEPAD_FACE_RIGHT", Y = "GAMEPAD_FACE_UP",
	LB = "GAMEPAD_SHOULDER_LEFT", RB = "GAMEPAD_SHOULDER_RIGHT",
	DPAD = "GAMEPAD_DPAD_UP",
}
local glyphCache = {}

function ns.Glyph(key, size)
	size = size or 18
	local atlas = glyphCache[key]
	if atlas == nil then
		atlas = false
		local const = _G[GLYPH[key] or ""]
		local util = _G.InputIconTextureSetUtility
		if const and util and util.GetNormalActiveInputIconButtonTexture then
			local ok, a = pcall(util.GetNormalActiveInputIconButtonTexture, const)
			if ok and type(a) == "string" and C_Texture.GetAtlasInfo(a) then atlas = a end
		end
		glyphCache[key] = atlas
	end
	if atlas then
		return ("|A:%s:%d:%d|a"):format(atlas, size, size)
	end
	return "|cffffd100[" .. key .. "]|r"
end
