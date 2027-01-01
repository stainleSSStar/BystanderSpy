# BystanderSpy

## Shared prism window themes

Three matching window themes are available in all eight Bystander addons: **Pryzmat: Aurora**, **Pryzmat: Orbity**, **Pryzmat: Fala**. They use rounded multicolor frames, smooth glass panels and matching configuration menus, buttons, inputs and checkboxes.

Choose **Theme** in `/bspy options -> Theme`. The first three clicks after the classic theme select Aurora, Orbity and Fala. There are now 49 window themes; existing choices remain available. Each addon saves its own choice, so select the same name in each to match the suite. Restart the game after replacing the addon folder to load the new textures.

[Preview of all three window themes](docs/prism-windows.png). These previews are rendered from the addon outside the game. Existing gameplay tests and `python tests/test_prism_windows.py` validate the implementation; appearance in the real client still needs checking. `python tools/preview_prism_windows.py` refreshes the preview.

Spy-style list of nearby enemy players for **World of Warcraft 3.3.5a** (build 12340): name, class and exact or guessed level.

**[Download the latest release](https://github.com/stainleSSStar/BystanderSpy/releases/latest)** / [Usage](BystanderSpy/README.txt) / [Lua code](BystanderSpy)

![Nearby Enemies, options, player menu and red screen edges](docs/preview.png)

*Rendered outside the game from test data. The red glow is an approximation of the in-game effect.*

> **Status:** the addon passes its tests on a mock of the 3.3.5a API, but it has not been tried in the real client yet. Please report problems in [Issues](https://github.com/stainleSSStar/BystanderSpy/issues), ideally with the Lua error text (`/console scriptErrors 1`).

## Install

1. Close the game. Download the file ending in `-3.3.5a.zip` from **Assets** in the release.
2. Extract the `BystanderSpy` folder into `Interface/AddOns` in the game directory. When updating, replace the old folder.
3. Check that `Interface/AddOns/BystanderSpy/BystanderSpy.toc` exists. Do not rename the folder.
4. In game, type `/bspy test` to see sample players.

If you use **Code -> Download ZIP**, copy only the inner [BystanderSpy](BystanderSpy) folder into the game.

## Features

- **Nearby Enemies:** name, class and level from the combat log, targets, mouseover and nameplates.
- **Click to target**, plus a right click menu: Kill on Sight, ignore, report to group.
- **Alerts:** red screen edges and a sound for new enemies, on-screen warnings for stealth and Kill on Sight players.
- **More lists:** Last Hour, Kill on Sight, Ignored.

## Commands

| Command | Action |
| --- | --- |
| `/bspy` | Show or hide the window |
| `/bspy test` | Sample players |
| `/bspy clear` | Clear the nearby list |
| `/bspy kos Name` | Add or remove Kill on Sight |
| `/bspy ignore Name` | Add or remove from the ignore list |
| `/bspy options` | Options |
| `/bspy reset` | Reset window position |

## How the level is guessed

- `Data.lua` maps about 2,200 class spells and 1,700 item spells to the level they need. The highest one a player uses is the lower bound.
- If a higher rank exists, the player is probably below its level. That upper bound needs two different abilities, because one low rank may just be downranking.
- A level read from a target, mouseover or nameplate always wins over a guess.

`tools/build_data.py` regenerates `Data.lua` from Wrath client tables (wago.tools) and class trainer data (AzerothCore).

## Limits

- In combat the game blocks changes to click-to-target buttons, so the list order freezes. Players found during a fight become clickable after it.
- Only players in combat log, mouseover, target or nameplate range can be seen.
- New enemies are found from nameplates only when the game colours enemy nameplates by class.

## Changes in 1.2.0

- New window look: dark steel with a red edge, shared by all Bystander addons. Nothing else changed.
- The name in the AddOns list is red and gold.

## Tests

```
pip install lupa pillow numpy
python tests/run.py
python tools/preview.py
```

## Window themes

Options include **Theme**. Clicking cycles through 49 window themes: the classic steel-and-red look,
25 neon themes (Cyan, Pink, Lime, Violet, Amber, Ice, Magenta, Emerald, Turquoise, Lavender,
Sun, Flame and more) and 20 cyber themes (Matrix, Terminal, Glitch, Hologram, VHS, Laser, Chrome,
Neon Noir, Firewall, Darknet, Binary, Arcade, Synthesis, Netrunner, Quantum, Virus, Protocol,
Implant, Surveillance, Pixel). The theme changes window plates, frames, title bars, buttons,
check boxes and the chat prefix color; the choice is saved.
