# Gamepad Totems

A lightweight Shaman totem bar for Blizzard's native gamepad UI in **World of Warcraft: Forever**. You can edit your **Call of the Elements**, **Call of the Ancestors** and **Call of the Spirits** loadouts from a controller, which the built-in gamepad UI can't do.

## Features

- **Totem bar in the gamepad HUD style:**
  - The selected Call sits in the middle, with Earth, Fire, Air and Water arranged around it like the D-pad.
  - Active totem timers, and the Call's cooldown.
  - A switcher for the three Calls.
- **Controller-driven loadout editor:**
  - D-pad picks an element; **A** opens its totem ring and confirms a pick; **B** goes back or closes.
  - **LB/RB** switch which Call you're editing; **Y** creates the macros.
- **Next Call works in combat**, from a single macro, through a secure handler.
- **Minimap button and addon compartment entry:** left-click opens the editor, right-click opens an options menu, and you can drag the button around the minimap.
- No libraries, and no saved loadout data. Loadouts live in the game's own multi-cast action slots.

## Install

Copy the `GamepadTotems` folder into:

```
World of Warcraft/_forever_/Interface/AddOns/
```

## Gamepad setup

Unmodified ABXY can't be rebound in the gamepad UI, so put these macros on LT, RT or LT+RT slots. The editor's **Create macros** button, **Y** in the editor, or `/gpt macros` creates them for you:

| Macro | Does |
| --- | --- |
| `/click GPTotemsCall` | Cast the selected Call |
| `/click GPTotemsNextCall` | Switch to the next Call (works in combat) |
| `/click GPTotemsToggle` | Open or close the totem editor |

The same actions are also listed under **Key Bindings → AddOns → Gamepad Totems**.

## Slash commands

| Command | Does |
| --- | --- |
| `/gpt` | Open the totem editor |
| `/gpt lock`, `/gpt unlock` | Lock the bar, or unlock it to drag it |
| `/gpt reset` | Reset the bar's position and scale |
| `/gpt scale <0.5-2>` | Set the bar's scale |
| `/gpt call <1-3>` | Select a Call |
| `/gpt macros` | Create or update the gamepad macros |
| `/gpt minimap` | Show or hide the minimap button |

## BindForge

Gamepad Totems registers itself in the shared `BindForgeAdapters` table (see `Adapter.lua`), so the BindForge addon can back up and restore its settings (bar lock, scale, position, minimap button, selected Call), list its key binding actions and create its macros. It's optional: without BindForge installed, nothing reads it.

## Notes

- Editing loadouts is only possible out of combat, as with Blizzard's own totem bar.
- The addon targets WoW: Forever (`## Interface: 16001`). Other game versions aren't supported.

## License

[MIT](LICENSE)
