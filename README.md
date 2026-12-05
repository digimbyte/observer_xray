# Observer Xray

[![Observer: System Redux](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1386900/fb133e0575782af06469d8e53ef0e6271153ecb6/header.jpg)](https://store.steampowered.com/app/1386900/)

A Windows cheat and debugging mod for **Observer: System Redux**. See pickups through walls, track collectibles, reach farther, and unlock doors.

## Install

1. [Download the current Windows installer](https://github.com/digimbyte/observer_xray/raw/refs/heads/master/dist/ObserverXraySetup.exe).
2. Close the game, run the installer, and select your **Observer System Redux** game folder.
3. Launch the game. Hold **F4 for two seconds**, release, then press **X** to enable X-ray.

UE4SS is included. Supports **Windows 10/11 x64, Steam build 7368691**. The installer checks compatibility and preserves saves and other mod entries. For a protected Steam folder, run the installer as administrator.

The installer above follows the current repository build; the older **v0.1.0** release does not include the latest changes. This is an unsigned preview. Some features still need in-game verification, and crashes remain under investigation.

## Controls

| Control | Action |
| --- | --- |
| Hold **F4** for 2 seconds | Toggle cheats; release before toggling again |
| Hold **F12** for 10 seconds | Mark all pictures, RC cars and roses completed while cheats are enabled; a picture catalog must be loaded |
| **X** | Toggle X-ray while cheats are enabled |
| **Backtick** | Open/close the chunk teleport menu while cheats are enabled |
| **~ (Shift + backtick)** | Toggle noclip; move in the camera direction using normal movement bindings |
| **Arrows / mouse wheel** in the chunk menu | Select a destination; Page Up/Down changes page |
| **Number keys**, then **Enter** in the chunk menu | Select a destination ID, load its chunk and teleport with noclip enabled |
| **Escape** in the chunk menu | Close and cancel a pending teleport |
| **? (Shift + /)** | Restore scanner access, clear the inside-memory state, and reset the targeted HFS corpse's memory replay flags or the active memory's played flags while cheats are enabled |
| **G** | Toggle the debug phaser |
| **Left click** with phaser active | Fire at an NPC |
| Hold the normal door interaction for **8 seconds** | Lockpick a locked door with cheats on and phaser off |
| **F5** | Create a quicksave where supported |
| **F9** | Save a screenshot and player snapshot |
| **F10** | Save diagnostics and reload gameplay changes |

Lockpicking shows a radial after **1 second**. Releasing the interaction or changing targets cancels the hold. Supported doors use the game's native unlock action.

## X-ray markers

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

Markers refresh every **2 seconds** as rooms load and unload. NPCs are not marked as collectibles.

With cheats enabled, pickup reach increases to **2.2×**, opened keypad codes appear in pink/red for **10 seconds**, and Fire Sword stays active in its minigame. Disabling cheats restores normal pickup ranges.

The phaser removes supported NPC actors. Scripted creatures may not be supported, and removing quest NPCs can block progress.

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

Gameplay code is in **Scripts/**, native bridges in **Native/**, and installer code in **Installer/**. F10 reloads gameplay/phaser/chunk-menu edits; restart for native DLL or startup changes. Keep native build/signature guards intact and describe what you verified in pull requests.

## Credits and license

Mod source: [MIT license](LICENSE). Loader: [UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0), with its license bundled. Installer: [Inno Setup](https://jrsoftware.org/isinfo.php).

Observer artwork is linked from the game's official Steam listing and belongs to its respective rights holders. This is an unofficial community mod.
