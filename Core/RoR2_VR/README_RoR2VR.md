# Risk of Rain 2 VR

The installer keeps three independent routes. The detail-page tile splits **Current** and **1.4.1** when both are detected; the original DrBibop depot stays available as a separate legacy button.

## Option 1 — Current game version — Resurrected VRMod by Blowntobytes

### What the installer does

The Hub finds the normal Steam installation, asks Thunderstore for the current Resurrected VRMod release and reads its complete dependency chain. Each dependency uses its current publisher release at or above the manifest's required minimum. Current has no fixed Hub dependency versions and does not use the outdated September profile. Only the separate Depot routes stay pinned. If a dependency cannot be resolved, setup offers recovery and does not copy a partial package chain.

The complete selected loader, patchers, plugins and runtime data are copied to their loader-relative locations and checked before completion. Existing BepInEx configuration is preserved. Shared dependencies and unrelated mods remain separate from the VR mod.

Do not also load a separate r2modman profile containing DrBibop's original VRMod or a second Resurrected VRMod copy.

### Starting Current

Select the OpenXR runtime for the headset: VDXR for Virtual Desktop, Meta/Oculus for Quest Link, SteamVR OpenXR for Index or Vive, or WMR OpenXR for Windows Mixed Reality. Disable Steam Desktop Game Theatre for Risk of Rain 2.

Use [[Start Current]] in the split button, [[Start in VR]] when only this route exists, or launch normally through Steam. The first run places the native OpenXR files; if the headset stays black, close the game and try once more.

If `BepInEx\LogOutput.log` reports a missing `jumpWasClaimed` field, a missing Newtonsoft assembly, or obsolete dependency versions, run Current again to replace the old dependency set with the current publisher releases. RoR2BepInExPack and its companion data stay together in a package-isolated directory. Include the new `BepInEx\LogOutput.log` when reporting a runtime problem. VR Ready confirms the checked installed files and launch route, it does not establish headset or controller compatibility on every PC.

## Option 2 — Last confirmed working version — game 1.4.1 / Resurrected VRMod 1.0.3

### What the installer does

This is the update-round snapshot confirmed on 8 September 2026: Steam public build **21587608**, depot `632361` manifest `5715419509320521739`, game version **1.4.1**, and Resurrected VRMod **1.0.3**.

The game is copied to `C:\Games\Risk of Rain 2 1.4.1 VR` by default. The complete mod side is frozen: Resurrected VRMod 1.0.3, BepInExPack 5.4.2121, HookGenPatcher 1.2.9 and the compatible author-profile packages BepInEx GUI 3.0.3, FixPluginTypesSerialization 1.0.4, RoR2BepInExPack 1.43.0, SeekersPatcher 1.4.1 and MiscFixes 1.5.9. This route never follows Current auto-updates.

### Starting 1.4.1

Use [[1.4.1]] in the split button or the `Risk of Rain 2 1.4.1 VR` desktop shortcut. Do not use Steam Play for this copy; Steam opens the current retail installation.

## Option 3 — Original legacy depot — VRMod 2.9.2 by DrBibop

### What the installer does

This route preserves the earlier depot manifest `9058106608706845920` and DrBibop VRMod 2.9.2 with its original pinned dependencies. It installs to `C:\Games\Risk of Rain 2 VR` by default and is never advanced during normal update rounds.

### Starting Legacy

Use [[Start Legacy]] on the detail page or the `Risk of Rain 2 Legacy VR` desktop shortcut. SteamVR must be available. Do not use Steam Play, because it starts the current retail copy.

## Controls and settings

These are the publisher's default Quest/Touch bindings for Current. Use the in-game **BINDINGS** tab to change them. The original Legacy route keeps its own controller setup.

| Button | Action |
|---|---|
| [[Left Stick]] | Move |
| [[Right Stick]] | Turn |
| [[Right Trigger]] | Primary skill |
| [[Left Trigger]] | Secondary skill |
| [[Left Grip]] | Utility skill |
| [[Right Grip]] | Special skill |
| [[A]] | Interact, optionally jump when nothing is in reach |
| [[B]] | Jump |
| [[X]] | Use equipment |
| [[Y]] | Tap for pause, hold for scoreboard |
| [[Left Stick Click]] | Sprint |
| [[Right Stick Click]] | Ping and recenter |
| [[X]] + [[B]] | Use the carried key item |
| [[X]] + [[Right Stick Left]] / [[Right Stick Right]] | Previous or next element |
| [[X]] + [[A]] | Switch equipment set |

### Current menus and keyboard

Current supports hands and a laser in menus. Gaze selection is optional in the VR tab and hides the menu hands and laser while enabled.

| Button | Action |
|---|---|
| [[Laser Hand Trigger]] | Click, hold and drag sliders or scroll bars |
| [[Other Hand Trigger]] | Switch the laser hand |
| [[Laser Hand Stick]] | Scroll the list under the laser |
| [[Left Stick]] | Move the menu or keyboard selection |
| [[A]] | Confirm, select or type a key |
| [[B]] | Back, close the keyboard, or send chat |
| [[X]] | Ready or alternate confirm, backspace on the keyboard |
| [[Y]] | Pause or skip the intro, space on the keyboard |
| [[Left Trigger]] | Previous page or return to the survivor grid |
| [[Right Trigger]] | Next page or open expansions and artifacts |
| [[Left Grip]] / [[Right Grip]] | Previous or next settings tab |
| [[Left Stick Click]] | Open chat, send an open chat message |

On character select, [[A]] selects the survivor. Press [[A]] again on the highlighted Ready control to ready up. With Gaze selection, look at a control and press [[A]]. Select **DONE** on the keyboard to confirm the text box.

### Other controller layouts

The publisher describes these wand mappings as untested. Index trackpad directions, centre press and touch can be assigned in **BINDINGS**.

| Button | Action |
|---|---|
| [[Right Trackpad Lower Click]] | Interact or confirm |
| [[Right Trackpad Upper Click]] | Jump or back |
| [[Left Trackpad Upper Click]] | Equipment or ready |
| [[Left Trackpad Lower Click]] | Sprint |
| [[Right Menu]] | Ping |
| [[Left Menu]] | Pause, hold for scoreboard |
| [[Steam Frame Right A]] | Interact |
| [[Steam Frame Right Y]] | Jump |
| [[Steam Frame Left D-Pad Down]] | Equipment |
| [[Steam Frame Left D-Pad Up]] | Pause or scoreboard |
| [[Steam Frame Left View]] | Menu |

While controlling a drone after dying in multiplayer, [[Left Stick]] flies and strafes, [[Right Grip]] climbs and [[Left Grip]] descends. Left-handed mode mirrors the skill buttons. Restart the run after changing the dominant hand. Rebinding accepts individual buttons, combinations, taps, holds and stick flicks.

The VR tab contains Auto Sprint, dominant hand, turn mode, aim pitch, HUD, seated mode and optional performance settings. Current uses `BepInEx\config\VRMod.cfg`. The maintained fork keeps the old internal plugin ID for compatibility. Do not enable the obsolete Oculus mode option. PICO Connect users should start SteamVR before the game and recenter in SteamVR if the height is wrong.

## Removal

For Current, remove only Resurrected VRMod's seven inventoried DLLs: `VRMod.dll`, `VRAPI.dll`, `Unity.XR.OpenXR.dll`, `Unity.XR.CoreUtils.dll`, `Unity.XR.Management.dll`, `Unity.InputSystem.dll` and `VRPatcher.dll`, plus `BepInEx\.ts_versions\Blowntobytes-Resurrected_VRMod` and `.pcvrhub_ror2_runtime.json`. Keep shared BepInEx, dependencies, configuration, saves and unrelated mods. For either depot, verify the dedicated folder name first and remove only that separate copy plus its matching shortcut. Never delete the normal Steam folder merely to remove VR.

## More information

- Maintained mod: https://thunderstore.io/c/riskofrain2/p/Blowntobytes/Resurrected_VRMod/
- Maintained source: https://github.com/Blowntobytes/RoR2VRMod
- Original mod and credits: https://github.com/DrBibop/RoR2VRMod
- Flat2VR discussion and support: join https://discord.gg/flat2vr, then open https://discord.com/channels/747967102895390741/978017782505545778/978018236576702494

>>> Seek and destroy. It's raining again!
