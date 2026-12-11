# Changelog

All notable changes to Gamepad Totems are listed here. Versions follow the git tags that the release workflow builds from.

## [Unreleased]

### Added
- Optional BindForge adapter (`BindForgeAdapters.GamepadTotems`): exports and imports the bar and minimap settings and the selected Call, and declares the four key binding actions and the gamepad macros.

## [1.0.1]

### Added
- Release packaging: `.pkgmeta`, a GitHub Actions workflow that builds the addon zip with the BigWigs packager on version tags, and this changelog.

### Changed
- The `.toc` version now comes from the git tag (`@project-version@`) when the packager builds a release.

## [1.0.0]

### Added
- Totem bar styled for the gamepad HUD, with Earth, Fire, Air and Water around the selected Call.
- Active totem timers and the Call's cooldown.
- Switcher for Call of the Elements, Call of the Ancestors and Call of the Spirits.
- Controller-driven loadout editor (D-pad, A, B, LB/RB, Y).
- Next Call that works in combat through a secure handler.
- Minimap button and addon compartment entry.
- Key bindings and `/gpt` slash commands.
