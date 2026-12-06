# Cloudpunk VR Installer

## About this mod

1. **VRevival by NathanKneT** adds first-person walking, tracked hands, a wrist display and a physical HOVA cockpit. Start a new game to use first person from the opening.
2. **Cloudpunk VR by Astienth** is the gamepad option. It also supports keyboard and mouse.

With both mods installed, the Hub gives each its own start action. Use separate clean Cloudpunk folders because both mods share the same loader.

## What it installs
- BepInEx (IL2CPP) + CloudpunkVR plugin
- SteamVR bindings for Oculus Touch, Vive, Index, and WMR

## Requirements
- Cloudpunk owned on Steam
- SteamVR installed

## How to use
Click **Install Mod** on the game tile or detail page and follow the prompts.

## Controls

| Button | Action |
| --- | --- |
| [[F2]] | VRevival: Toggle clean frame for filming |
| [[F8]] | VRevival: Toggle steady spectator view |
| [[Start]] or [[Escape]] | Astienth: Recenter the VR view |

## Configuration
All settings in `BepInEx\config\`:

**CloudpunkVR.cfg**
- `maxVehicleCharactersDivider` — divide max NPCs/vehicles for better performance (value of 2 reduces load noticeably; may feel empty)
- `RainAndSheetsRenderer` — vertical rain effect, disable if hurting performance

**UnityVR_Bepinex_IL2CPP.cfg**
- `VRUI scale` — size of the VR UI (default 2)
- `Allow HDR` / `Allow MSAA` — visual quality toggles
- `disableTAA` — disable temporal anti-aliasing if causing issues

## Switch between flat and VR

**VRevival by NathanKneT.** After the first launch, close the game and use the Flat/VR switch on this page. It changes `StartInVR` in VRevival's own configuration. Clear any `--vr` or `--novr` Steam launch options if they override your selection.

**Cloudpunk VR by Astienth.** For flat play in the same folder, close the game and follow the publisher's two changes:

1. In the game root folder, rename `winhttp.dll` to anything else (e.g.
   `winhttp.dll.off`). `winhttp.dll` present = mod active; renamed = mod
   inactive.
2. In `Cloudpunk_Data`, there are two files: `globalgamemanagers` and
   `globalgamemanagers.bak`. The `.bak` is the game's original, unmodified
   file. Rename `globalgamemanagers` to `globalgamemanagers.vr`, then rename
   `globalgamemanagers.bak` to `globalgamemanagers` (drop the extension).
   Only one file may be named `globalgamemanagers` at a time.

To return to VR, reverse the renames.

## More info

- [VRevival](https://github.com/NathanKneT/CloudpunkVRevival)
- [Astienth's gamepad mod](https://github.com/Astienth/Cloudpunk-VR/releases)

## Troubleshooting

### VRevival is slow to start or the headset view stays blank

Start SteamVR before the game. With PS VR2, open the PlayStation VR2 App first. Give BepInEx a few minutes on first launch, then check `BepInEx/LogOutput.log` if the problem persists.

### Astienth's mod has no visible mouse cursor

Use a gamepad to navigate menus. Press [[Start]] to recenter. [Astienth's project](https://github.com/Astienth/Cloudpunk-VR)

## Support Astienth

If you want to show some support to Astienth, you can buy them a coffee:
- https://www.buymeacoffee.com/astienth4

>>> One delivery, one night, one neon city. Drive safe, Rania.
