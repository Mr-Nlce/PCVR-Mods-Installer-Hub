# Oblivion (2006) VR

## About the Game

The Elder Scrolls IV: Oblivion is the original 2006 open-world role-playing game set across Cyrodiil and the Daedric realms. OBVR adds native stereo OpenVR, head tracking and VR-native menus to the classic release.

## Requirements and support status

- Use the original **Oblivion 1.2.0.416**, not Oblivion Remastered.
- Steam is tested. GOG and retail builds with the final patch may work but are currently untested by the author.
- This is a **WIP** release. The public route uses a gamepad or keyboard and mouse. The publisher advertises a separate Full VR beta only on Discord; this is not the public release installed by this route.
- The installer obtains OBVR, xOBSE 22.13 or newer, 32-bit DXVK and SteamVR's 32-bit OpenVR runtime. MenuQue v16b must be downloaded manually from Nexus.
- Disable the Steam Overlay. Start SteamVR before using **Start in VR**.
- Oblivion Reloaded/ORC/E3 and Enhanced Camera are incompatible. ENB is untested.

## Controls

| Button | Action |
|---|---|
| [[Insert]] | Open OBVR settings |
| [[Delete]] | Recenter the view |

## Installation and removal

**Start in VR** starts SteamVR first and then launches `obse_loader.exe` for Steam, GOG and retail installations. OBVR uses OpenVR, so VDXR is not an alternative runtime for this mod. The route follows the current OBVR release directly and avoids sending the Steam build through the ordinary launcher/overlay path. Keep Steam Overlay disabled for Oblivion. **Uninstall now** removes the Hub-owned OBVR, xOBSE, DXVK and OpenVR files while preserving changed files and restoring prior collisions. MenuQue is left installed because other Oblivion mods may share it.

## Links

- [Project and instructions](https://github.com/Naragorn/OBVR)
- [Releases](https://github.com/Naragorn/OBVR/releases)
- [MenuQue v16b](https://www.nexusmods.com/oblivion/mods/32200?tab=files)
- [Gameplay video](https://youtu.be/EVMqGlEyoOg?si=HpI6yDWLaVqCuZT9)
- [Flat2VR discussion thread](https://discord.com/channels/747967102895390741/1547539304786436228)

## Troubleshooting

Run `Data/OBSE/Plugins/OBVR-doctor.bat` if present in your downloaded release. No `OBVR.log` after starting means the plugin did not load: use `obse_loader.exe`, check xOBSE 22.13 or newer, and enable OBVR if using MO2. The publisher self-check writes `Self-check:` lines into `OBVR.log` and may show a main-menu panel. Include `OBVR.log`, `OBVR.log.prev` and the doctor output in a bug report.

For Trifle, set `EnableFirstPersonShadow=0` in its INI if the body is invisible. The recenter key only works from the main menu onward. [Publisher requirements and troubleshooting](https://github.com/Naragorn/OBVR#installing)

