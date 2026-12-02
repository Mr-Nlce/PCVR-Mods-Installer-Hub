# F.E.A.R. Extraction Point VR

## About the Game
Continue the paranormal combat of F.E.A.R. in F.E.A.R. Extraction Point.

## Important
Untested Hub installer. Your own compatible **Steam or GOG** game is required. This independent unofficial version is by **NeuroLoc**, based on TheFreeMike's earlier work with permission. TheFreeMike does not maintain, endorse or support this version. Contact NeuroLoc about this route.

## Installation
The Hub finds the selected game, accepts its folder or EXE and downloads the current stable 3-in-1 package. It opens NeuroLoc's original installer after confirmation. Choose Steam or GOG and the **collection folder** (the parent of FEARXP / FEARXP2 when those are nested). For only this game, clear the other two game checkboxes. You may explicitly choose several games; only the originating game is confirmed in this Hub run. Scan installed games afterward for the others.

Click **INSTALL SELECTED** and close the publisher window when installation finishes. Use **Start in VR** in the Hub, which opens this game's dedicated launcher: `F.E.A.R. Extraction Point VR.exe`. Select **VR** there. Separate clean game copies are recommended when using another F.E.A.R. VR mod; the old Hub F.E.A.R. entry remains separate.

## Runtime and compatibility
Connect an OpenXR headset. Steam Link requires SteamVR as active OpenXR runtime and starting the VR launcher from the Steam Link desktop. For Virtual Desktop select VDXR. The author tested all three campaigns on Quest 3; PICO 4 and other headset hardware are not confirmed. VR defaults to a 1280 x 960 window, configurable in its launcher.

The expansion launchers can prepare Large Address Aware executables. Original Steam F.E.A.R. is deliberately not auto-patched for LAA because the publisher reproduced a Steam launch error. The tested GOG original already has LAA. Do not manually force the Steam executable's LAA flag.

## Controls
VR Options > Controls > Button Layout supports rebinding. Restore This Layout applies current defaults to a previously customized profile. A custom flashlight binding disables the forehead gesture and haptic; flashlight reset restores them. Auto Pickup is the new-profile default, with Grip & Collect available.

| Button | Action |
| --- | --- |
| [[A]] | Slow motion |
| [[B]] | Reload |
| [[X]] | Tap to interact; hold 1 second for medkit |
| [[Right Stick Click]] | Weapon selection |
| [[Y]] | Select throwable; hold for backup menu |
| [[Off-hand Grip]] | Flashlight with hand at forehead; grab props, holsters and ladders |
| [[Menu]] | VR menu |
| [[Left Stick Click]] | Walk / run |

## Troubleshooting
- Desktop mode: select VR in this game's dedicated launcher, check headset and active OpenXR runtime.
- Publisher folder or compatibility warning: confirm the selected store and original game/collection folder. Extract the entire 3-in-1 bundle if using it manually. The archive includes mod files, not original game EXEs.
- Controllers: restore the default layout; bindings use the inputs available in the active OpenXR profile. Enable VR input diagnostics for a reproduction. `VR_Input_Diagnostics.log` is off by default and capped at 5 MiB.
- Close the game and launcher before repair, update or uninstall. If required files disappear, use the installer recovery options and include the affected path/log; disappearance alone does not prove antivirus quarantine.

## Updates and removal
Run setup again on the same folder to update. NeuroLoc's installer retains settings, profiles and the original recovery records. Use the Hub uninstall action, which opens `УДАЛИТЬ VR-МОД.exe`; confirm removal there. Keep `fearvr-installation.json` and the publisher backup folder until removal finishes. Saves and third-party plugins are preserved by the publisher's removal plan.

## Sources and support
[NeuroLoc mod and instructions](https://github.com/NeuroLoc/FEAR-VR-Mod-Extraction_Point-Perseus_Mandate) · [Releases](https://github.com/NeuroLoc/FEAR-VR-Mod-Extraction_Point-Perseus_Mandate/releases) · [Report an issue to NeuroLoc](https://github.com/NeuroLoc/FEAR-VR-Mod-Extraction_Point-Perseus_Mandate/issues) · [VR Gameplay](https://www.youtube.com/watch?v=UFFo9qezZYE)

[Support NeuroLoc on Boosty](https://boosty.to/neuroloc) · [YouTube](https://www.youtube.com/@NeiroZvukInGame) · [Telegram](https://t.me/NeiroZvukInGame)
Support is optional; the mod is free.
