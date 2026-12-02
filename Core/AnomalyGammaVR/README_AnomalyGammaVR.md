# S.T.A.L.K.E.R. GAMMA VR (Anomaly Gamma)

## About the Game

GAMMA VR is a standalone, motion-controlled S.T.A.L.K.E.R. GAMMA build based on
Anomaly. No separate flat GAMMA installation is needed. The current package is
**v0.3.6** with **AOEVR 0.5.0**.

## What v0.3.6 changes

- Manual Reload Project v6 fixes the Skorpion vz. 61 and ASh-12.
- Updated wearable-device fixes address detector handling and backpack/helmet crashes. PDA Messages is v8.2.7 and Armor Swap Crash Guard is v1.2.
- Disables the problematic NPC-to-NPC trading functions and kinetic collision damage from level geometry.
- Volumetric Lights is disabled by default because it does not work in VR.

The previous v0.3.5 additions remain:

- PDA messages appear on the left-wrist Promin display instead of the game
  screen. Tap the display to switch between Health, Mini-map (upgrade required)
  and Messages. Use its Up/Down buttons to scroll messages.
- Introduced wearable-device crash guards and PDA messages; the current pack updates them to the versions listed above.
- Updates Z.H.O.P.A. to v2.3, WearableDevices to v0.8.10, GAMMA VR Inventory
  Actions and Fixes to v2.3, VR More Actions to v9 and the 0.8.10 VR fixes to v5.
- Refreshes default MCM settings; RAD and PSI bars are hidden by default with
  WearableDevices enabled.

The v0.3.4 features remain: physical reloading, throwable grenades, weapon
grips, the wearable HUD and stereo-rendering improvements.

## Choose the correct package

| Existing installation | File on the official download page | Installer route |
|---|---|---|
| New installation, update or repair | `STALKER GAMMA VR v0.3.6.7z` | Complete package |

The page also offers `STALKER GAMMA VR.torrent` for obtaining the complete package.
The release post mentions a small `UPDATE FROM v0.3.5 to v0.3.6.7z`, but that file is absent from the current download page. The Hub therefore uses the inspected complete package. Older v0.3.4-to-v0.3.5 update files cannot install v0.3.6.

The complete archive is about 35 GB and needs **at least 110 GB free** when
unpacked. A short destination without spaces, such as `C:\Games\GammaVR`, is
recommended. Let a torrent finish before selecting its archive in setup.

## What the Hub installer does

1. Finds a saved `Gamma VR` folder or asks for one and requests the full v0.3.6 pack.
2. Opens the Discord server invite, then the
   [official v0.3.6 download post](https://discord.com/channels/1495664880311734313/1511657141990199356/1556268979981389877)
   behind separate Enter prompts. After download, it searches Downloads or
   accepts a pasted file path and asks you to confirm the selected archive.
3. Checks archive readability, safe paths and the files needed for the chosen
   route. It extracts to a staging folder before changing the installation.
4. Installs the complete standalone folder using the established full-package route. An existing folder stays in the indicated recovery location, including its saves and personal settings. The new profile starts with the publisher's current defaults; keep that older folder until you have transferred any personal saves or settings you need. Its old `STALKERVR_GAMMA\appdata\shaders_cache` is not activated in the new build.
5. Records v0.3.6 only after the installed game, profile and updated mods have
   been verified. It refreshes the desktop shortcut and offers to start
   `GAMMA VR.bat` after an explicit prompt.

Run **`GAMMA VR.bat` at least once after installing or updating**. Its v0.3.6
script regenerates `ModOrganizer.ini` and starts the current Mod Organizer
profile. If you postpone the launch in setup, do it yourself before playing.
The Hub corrects the batch file's INI path handling so ampersands and Unicode in the destination do not corrupt the MO2 settings. It also makes the bundled game-plugin search treat square brackets in the folder name literally. Its selected profile and game command remain the publisher's.

The installer changes `language = rus` to `language = eng` in
`overwrite\gamedata\configs\localization.ltx` without adding a BOM. A black
headset for 10–15 seconds during startup or loading can be normal.

## Motion controls

| Button | Action |
|---|---|
| [[Trigger]] | Fire, interact and operate a manual-reload point |
| [[Grip]] | Hold a weapon foregrip, ladder or world item |
| [[Stick]] | Move and turn according to the active binding profile |
| [[A]] / [[X]] | Jump or crouch according to the active binding profile |
| [[B]] / [[Y]] | Reload or holster according to the active binding profile |
| [[Left Trigger]] held | Show full item stats in the inventory |
| [[Left Trigger]] double-click | Drop the selected item |
| [[X]] in inventory | Run Auto-Looter |
| [[Y]] held in inventory | Disassemble the selected item |
| [[Left wrist]] Promin tap | Switch Health, Mini-map and Messages displays |
| [[Promin Up]] / [[Promin Down]] | Scroll PDA messages on the wrist display |
| [[Body holster]] | Draw a grenade, then throw with your hand movement |

Bindings can differ between profiles and can be changed in MCM. The Promin
Mini-map requires its in-game upgrade.

## Support and updates

Use the [Anomaly VR Discord](https://discord.gg/kGhd7GvJ5F) and its
[v0.3.6 release post](https://discord.com/channels/1495664880311734313/1511657141990199356/1556268979981389877)
for the publisher's files and updates. The Hub checks this Discord release
manually; it does not infer a new release from a temporary file-host URL.

For a reproducible problem, include `appdata\engineLogs\xray.log` and
`engine_breadcrumbs.log`. Report problems from a clean build without unrelated
third-party mods.

## Credits

- GAMMA VR package and integration: GAMMA VR community team
- AOEVR 0.5.0 and its contributors
- Manual Reload Project v6 and improved unjam fix: killua._.107
- WearableDevices: Sulik, Jeremussy and Wiarubane; VR fixes by Marsy and NITROYUASH
- PDA Messages: realzelda414; Armor Swap Crash Guard: HEKPOTEXHAPb
- S.T.A.L.K.E.R. GAMMA and S.T.A.L.K.E.R. Anomaly teams
