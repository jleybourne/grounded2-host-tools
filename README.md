# Grounded 2 Host Tools

An in-game host menu for Grounded 2, written as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod. It needs no `.pak`, so it doesn't replace any game files.

## Install

1. Install **UE4SS v4.0.0 or newer** into `Grounded2\Augusta\Binaries\Win64`. `dwmapi.dll` goes next to the game exe, and the `ue4ss` folder goes beside it.
2. Copy the `HostTools` folder into `Win64\ue4ss\Mods\`.
3. Add `HostTools : 1` to `Win64\ue4ss\Mods\mods.txt`, above the `Keybinds` line.
4. Keep the bundled `CheatManagerEnablerMod` enabled.

## Controls

The menu matches the PEAK and R.E.P.O. host menus: a dark window with tabs, section headings and switch toggles. The mouse works too: hover a row to select it and click to run it.

| Key | Action |
| --- | --- |
| F7 | Open / close (Esc also closes) |
| Q / E | Previous / next tab |
| Up / Down, Numpad 8 / 2 | Select |
| Left / Right, Numpad 4 / 6 | Change a value or flip a switch |
| Enter, Numpad 5 | Run |
| Backspace | Back |
| Page Up / Page Down | Scroll long lists |

While the menu is open the game gets none of your input and you can't be hurt. God mode stays on after closing only if you switched it on.

## Tabs

- **Players:** pick anyone in the game.
  - *Protect:* god mode, no hunger or thirst, infinite stamina, heal, revive.
  - *Give:* any item.
  - *Move:* teleport to them, bring them to you, freeze in place, launch into the air.
  - *Troll:* hurt, starve, clear inventory, kill, kick.
- **Me:** your own survival switches, plus fly, ghost, one-hit kills, full restore, tame the nearest creature and toggle the HUD.
- **Party:** teleport everyone to you, heal/revive/god everyone, recover backpacks, complete party quests, repair all items.
- **World:** set or lock the time, time speed, skip hours, kill spawned creatures, respawn resources, end raids, reveal the map.
- **Unlocks:** recipes, tech trees, research, perks, key items, POIs, science and upgrade points.
- **Items:** every item table the game has loaded (about 2,700 items), with a set quantity.

Most actions use the game's own `SurvivalCheatManager`, and per-player actions call the game's health and survival components directly. Either way they need host (server) authority. If you join someone else's game, those options are greyed out.
