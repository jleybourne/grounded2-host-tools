# Grounded 2 Host Tools

An in-game host menu for Grounded 2, written as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod. It needs no `.pak`, so it doesn't replace any game files.

## Install

1. Install **UE4SS v4.0.0 or newer** into `Grounded2\Augusta\Binaries\Win64`. `dwmapi.dll` goes next to the game exe, and the `ue4ss` folder goes beside it.
2. Copy the `HostTools` folder into `Win64\ue4ss\Mods\`.
3. Add `HostTools : 1` to `Win64\ue4ss\Mods\mods.txt`, above the `Keybinds` line.
4. Keep the bundled `CheatManagerEnablerMod` enabled.

## Controls

| Key | Action |
| --- | --- |
| F7 / Esc | Open / close the menu (while open the game gets no input, and you are invulnerable) |
| Up / Down, Numpad 8 / 2 | Select |
| Left / Right, Numpad 4 / 6 | Change a value, or jump 10 lines |
| Enter, Numpad 5 | Run |
| Backspace | Back |
| Page Up / Page Down | Scroll long lists |

## Features

- **Players:** god mode, no hunger/thirst, infinite stamina, heal, revive, give items, teleport to, bring to me, kill and kick, all per player.
- **Give items:** every item table the game has loaded (about 2,700 items), with a set quantity.
- **Party:** teleport everyone to you, heal/revive/god everyone, recover backpacks, complete party quests, repair all items.
- **World:** set or lock the time, time speed, skip hours, kill spawned creatures, respawn resources, end waves, reveal the map.
- **Unlocks:** recipes, tech trees, research, perks, key items, POIs, science and upgrade points.
- **Me:** fly, ghost, one-hit kills, full restore, tame nearest creature, toggle HUD.

Most actions use the game's own `SurvivalCheatManager`, and per-player actions call the game's health and survival components directly. Either way they need host (server) authority. If you join someone else's game, those options are greyed out.
