# Observer Xray

[![Observer: System Redux](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1386900/fb133e0575782af06469d8e53ef0e6271153ecb6/header.jpg)](https://store.steampowered.com/app/1386900/)

A Windows cheat and debugging mod for **Observer: System Redux**. See pickups through walls, track collectibles, reach farther, and unlock doors.

## Install

1. [Download the current Windows installer](https://github.com/digimbyte/observer_xray/raw/refs/heads/master/dist/ObserverXraySetup.exe).
2. Close the game, run the installer, and select your **Observer System Redux** game folder.
3. Launch the game. Hold **F4 for two seconds**, release, then press **X** to enable X-ray.

UE4SS is included. Supports **Windows 10/11 x64, Steam build 7368691**. The installer checks compatibility and preserves saves and other mod entries. For a protected Steam folder, run the installer as administrator.

The installer above follows the current repository build; the older **v0.1.0** release does not include the latest changes. This is an unsigned preview. Some features still need in-game verification, and crashes remain under investigation.

## Controls and tooltips

Use these controls during gameplay with the game in focus. Either Shift key works for the shortcuts below.

### General controls

These controls work with cheats off.

| Control | Action and on-screen feedback |
| --- | --- |
| Hold **F4** for **2 seconds** | Toggle cheats. Release before toggling again. The upper-left HUD shows `CHEATS` or `CHEATS / X-RAY` while enabled. Turning cheats off also disables X-ray and noclip. |
| **F5** | Create a quicksave when the game allows saving. `Saved` shows the timestamp. If you see `Cannot quicksave here`, close the game menu or wait until saving is allowed. |
| **F9** | Save a player snapshot and request a screenshot including the HUD in `Diagnostics`. Look for `Debug snapshot saved`. |
| **F10** | Hot-reload changes to gameplay, noclip, teleport, minimap and phaser scripts and save diagnostics. Look for `Diagnostics saved`. Restart the game for native DLL or startup script changes. |
| **G** | Toggle the debug phaser. A cyan crosshair appears while it is active. Press **G** again to restore normal left-click actions. |
| **Left click** with the phaser active | Fire once at the crosshair. The cyan line shows the shot. **Removing a quest NPC can block progress.** Some scripted creatures are unaffected. |
| **M** | Toggle the minimap. Teal shows scanned floor, the triangle shows your facing direction, red boxes mark locked doors and green boxes mark unlocked doors. The map fills in as you move with it open. |

### Cheats enabled

Hold **F4** until you see `Cheats ON`. These controls work independently of X-ray.

| Control | Action and on-screen feedback |
| --- | --- |
| **X** | Toggle X-ray markers. The HUD changes between `CHEATS` and `CHEATS / X-RAY`. |
| **Backtick** (<kbd>&#96;</kbd>) | Open or close [Chunk Teleport](#chunk-teleport). Use the key without Shift. |
| Hold **/** for **1 second** | Toggle noclip without Shift. Release **/** before toggling again. Use normal movement keys to fly. Look up or down and move forward to climb or descend. Watch for `Noclip ON` or `Noclip OFF`. |
| **Shift + /** (**?**) | Restore ultraviolet, laser and night vision, refill sanity, clear the inside-memory state and stop camera shake, custom FOV and glitch effects. Aim at a memory or HFS corpse to reset its replay flags. Otherwise the active memory is used if available. The notice adds `memory replay reset` when successful. |
| Hold **Left mouse button** on a locked door for **8 seconds** | Turn the phaser off first. A yellow progress ring appears after **1 second**. Keep aiming at the same door until it unlocks. Releasing the button or changing targets cancels the attempt. |
| Hold **F12** for **10 seconds** | **Marks all pictures, RC cars and roses complete.** Close both the game and teleport menus first. If you see `Load a room containing a picture first`, enter a room with a picture, release **F12** and try again. Success displays `Pictures / RC cars / roses completed`. |

Cheats automatically extend pickup and grab reach to **2.2×**, display keypad codes in pink/red for **10 seconds** when you open a keypad, and keep Fire Sword active in its minigame. Turning cheats off restores normal reach.

### Chunk Teleport

Press **Backtick** with cheats enabled during normal gameplay. Select a row or enter its **Destination ID**. The **Chunk / State** column shows the chunk number and whether it is loaded, loading or unloaded. Use the destination ID for teleporting.

| Control | Action |
| --- | --- |
| **↑ / ←** or scroll up | Select the previous destination. |
| **↓ / →** or scroll down | Select the next destination. |
| **Page Up / Page Down** | Move one page up or down. |
| **Home / End** | Jump to the first or last destination. |
| **0–9** on the number row or numpad | Replace the selected ID by typing up to six digits. The underscore marks the input position. |
| **Backspace** | Delete the last digit. |
| **Enter** | Load the selected or typed destination and teleport. The menu closes on success and **noclip turns on**. Hold **/** for **1 second** to turn it off. |
| **Escape** or **Backtick** | Close the menu and cancel any pending teleport. |

Turning off noclip or cheats keeps the destination loaded so you can walk on its floor. If you have script changes to load, press **F10** before teleporting. Reloading the scripts resets the teleport menu and can unload the destination.

`Unknown destination ID` means the number does not match a listed destination. While `Loading` is displayed, you can still cancel. `Chunk load timed out` means the destination was unavailable after **30 seconds**.

### X-ray markers

| Icon | Meaning |
| --- | --- |
| Down arrow | Pickup or collectible, including collectible cards |
| Bright orange exclamation mark | Rose not yet completed or RC car not yet inspected |
| Green tick | Completed rose or inspected RC car |
| Computer monitor | Computer terminal, including already inspected computers |
| Eye | Inspectable or interactive object |
| Plug | Movable power connector |
| Speech bubble | Door with available dialogue |
| Square with triangle | Interaction trigger |

Markers refresh every **2 seconds** as rooms load and unload. Markers at the screen edge point toward off-screen targets. Most icons shift from yellow nearby to red farther away. The orange exclamation mark and green tick keep their completion colors. NPCs are not marked as collectibles.

### HUD messages

| Message | Meaning |
| --- | --- |
| `ObserverTools ready` | The mod has loaded. |
| `Cheats OFF` | Cheats are disabled. Hold **F4** for **2 seconds** to enable them. |
| `Phaser ON` / `Phaser OFF` | Left click switches between firing and normal interaction. |
| `Scanners / sanity restored` | Recovery ran. Only the longer message ending in `memory replay reset` confirms a replay reset. |
| `Teleported: … / noclip ON` | You arrived at the named destination with noclip enabled. |
| `Noclip unavailable: movement missing` | The current character lacks the movement controls needed for flight. |
| `Phaser unavailable: input bindings missing` | The game’s input bindings are unavailable. The phaser stayed off. |
| `Quicksave unavailable` | The message identifies an unsupported game build, missing save manager or missing current save. |
| `Quicksave failed: could not write save file` | The mod could not write the quicksave to disk. |
| `Chunk menu error`, `Phaser error`, `Collectibles failed` or `Snapshot failed` | Check the mod’s `Diagnostics` folder for the error or snapshot report. |

## Saves, troubleshooting, and removal

- **Load a quicksave:** close the game and run `Import-Quicksave.ps1` from `Tokio\Binaries\Win64\ue4ss\Mods\ObserverTools`. It copies the latest quicksave into an empty manual slot without overwriting existing saves. Select it in Load Game.
- **Report a problem:** [open an issue](https://github.com/digimbyte/observer_xray/issues) with the game build, what happened, and relevant files from the mod's `Diagnostics` folder. Review files for private paths and spoilers before sharing. Nothing uploads automatically.
- **Crash recovery:** the mod records fatal errors and applies a borderless workaround for recognized graphics failures. It cannot automatically repair unknown engine crashes or guarantee stability.
- **Uninstall:** remove **Observer Xray** through Windows Installed Apps. Saves, diagnostics, and the shared UE4SS loader remain.

## Build and contribute

Windows only. Linux and macOS ports are welcome as community contributions.

Install [MSYS2 UCRT64 GCC](https://www.msys2.org/) (`mingw-w64-ucrt-x86_64-gcc`), add its `bin` directory to `PATH`, clone this repository, and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Installer.ps1
```

This downloads checksum-verified UE4SS and a portable Inno Setup compiler, builds the native DLLs, and creates `dist/ObserverXraySetup.exe` and its checksum. No game assets are required. To build only the DLLs, run `Native/Build.ps1`.

Gameplay code is in **Scripts/**, native bridges in **Native/**, and installer code in **Installer/**. F10 reloads gameplay, phaser, chunk menu and minimap edits. Restart for native DLL or startup changes. Keep native build/signature guards intact and describe what you verified in pull requests.

## Credits and license

Mod source: [MIT license](LICENSE). Loader: [UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0), with its license bundled. Installer: [Inno Setup](https://jrsoftware.org/isinfo.php).

Observer artwork is linked from the game's official Steam listing and belongs to its respective rights holders. This is an unofficial community mod.
