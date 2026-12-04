# Observer Xray

Windows x64 debugging and cheat mod for **Observer: System Redux**, using UE4SS. Includes X-ray markers, a debug phaser, keypad codes, quicksaves, and the Fire Sword minigame cheat.

## Install

1. Download **[ObserverXraySetup.exe](https://github.com/digimbyte/observer_xray/releases/latest/download/ObserverXraySetup.exe)** from Releases.
2. Close the game and run the installer. Select the **Observer System Redux** game folder if Steam detection does not find it.
3. Launch the game normally. Hold **F4 for at least two seconds**, release it, then press **X** to toggle X-ray.

The installer includes UE4SS 4.0.0 and works offline. It checks the game executable before installing and refuses conflicting loaders. Your game files and saves are not replaced. Existing UE4SS mod entries are retained; automatic Lua reload is disabled, engine-tick dispatch is selected, and the UObject array cache is disabled as required by this mod. Protected Steam libraries may require running the installer as administrator.

Supported: **Windows 10/11 x64, Steam build 7368691**, executable SHA-256 `111ef2dbd399e267c713fad398fd68b06ef1537155ca4ed6b8c07fe6fbdcfb49`. Other storefront builds are unverified and blocked by the installer. Linux, macOS, Wine, and Proton are not supported by this release; community ports are welcome.

This is an initial preview. The installer is unsigned. The native modules and installer compile; installation on a clean machine and the latest crash-recovery changes still need user verification.

## Controls

| Control | Action |
| --- | --- |
| Hold F4 for 2 seconds, then release | Toggle cheats once per hold |
| X | Toggle X-ray while cheats are enabled |
| G | Toggle the debug phaser while cheats are enabled |
| Left mouse button | Fire the active phaser |
| F5 | Create a quicksave where supported |
| F9 | Capture a screenshot and player-state snapshot |
| F10 | Write diagnostics and reload changed gameplay/phaser Lua |

X-ray distinguishes pickups/collectibles (down arrow), interactables (eye), movable power connectors (plug), and doors with playable dialogue (speech bubble). It also marks supported interaction triggers and objectives. NPCs are not classified as collectibles. Cheats reveal an opened keypad's code in pink/red for ten seconds and keep Fire Sword active within its minigame.

The phaser targets non-player NPCs using the game's damage/death behavior. Killing a quest NPC can prevent progress; a mod cannot guarantee the game's quest logic will recover.

Quicksaves are written separately from normal slots. With the game closed, run `Import-Quicksave.ps1` from the installed mod directory to copy the latest quicksave into an empty manual slot. It refuses ambiguous profiles and never overwrites an occupied slot. Load the imported slot from the game's Load Game menu.

## Recovery and removal

The mod switches exclusive fullscreen to borderless for the observed Alt-Tab/DXGI failure. It isolates Lua feature errors, filters inactive streamed levels, and checks native code signatures before patching. Recognized DXGI fatal exits queue the borderless recovery action for the next launch. Unknown engine failures are recorded, not automatically repaired; these safeguards do not guarantee crash-free play.

Local reports are in `Tokio\Binaries\Win64\ue4ss\Mods\ObserverTools\Diagnostics`; UE4SS also maintains its own log and crash dumps. Nothing is uploaded automatically. Review reports before sharing: screenshots, object names, and file paths can contain personal information or spoilers.

Uninstall **Observer Xray** through Windows Installed Apps or the mod's `Uninstall` folder. This removes the mod and its activation entry, preserving saves, diagnostics, and the shared UE4SS loader so other mods continue working. Borderless display settings remain as saved by the game.

## Build and contribute

Clone this repository on Windows. Install the [MSYS2 UCRT64 GCC toolchain](https://www.msys2.org/) (`mingw-w64-ucrt-x86_64-gcc`) and make its `bin` directory available on `PATH`. Then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Build-Installer.ps1
```

The build downloads the pinned UE4SS package and a portable Inno Setup compiler into the ignored `.build` directory, verifies their SHA-256 hashes, compiles the three native DLLs, and replaces `dist/ObserverXraySetup.exe` and its checksum. It does not install the mod or launch the game. No game installation or proprietary game assets are needed to build.

To rebuild only the native modules:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Native\Build.ps1
```

| Path | Purpose |
| --- | --- |
| `Scripts/main.lua` | Startup and hotkeys |
| `Scripts/gameplay.lua` | Markers, keypad codes, cheats, quicksaves, HUD |
| `Scripts/phaser.lua` | NPC targeting and phaser |
| `Scripts/safety.lua` | Feature isolation and display recovery |
| `Scripts/diagnostics.lua` | Local reports and snapshots |
| `Native/ObserverRender.c` | Native HUD bridge |
| `Native/ObserverRecovery.c` | Engine fatal-exit reports and known graphics recovery |
| `Native/ObserverFireSword.c` | Guarded minigame patches |
| `Installer/ObserverXray.iss` | Windows installer and uninstaller |
| `Installer/dependencies.json` | Pinned upstream downloads and checksums |

For Lua development, install the release and edit the files under `ue4ss/Mods/ObserverTools/Scripts`. F10 reloads gameplay/phaser changes; restart for startup, safety, diagnostics initialization, or native DLL changes. Close the game before replacing native DLLs. Native offsets are specific to the supported build: keep the build/signature guards intact when adding support for another version. Submit focused pull requests with the game build and what you verified.

## License and dependencies

Observer Xray is MIT licensed; see [LICENSE](LICENSE). UE4SS 4.0.0 is redistributed under its MIT license, which is included beside the loader. Upstream source and credits: [UE4SS-RE/RE-UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0). The installer is built using [Inno Setup](https://jrsoftware.org/isinfo.php). No Observer game executable, assets, saves, screenshots, or crash dumps are distributed in this repository or installer.
