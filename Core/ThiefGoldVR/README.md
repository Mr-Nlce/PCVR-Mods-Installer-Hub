# Thief Gold VR

Untested Installer — please send the generated installer test report after testing.

## About the Game

Garrett steals through dark streets, mansions and haunted ruins. Dark Project VR adds tracked hands, physical interactions and immersive stealth to the original Thief Gold.

## Before Installing

Use a clean Thief Gold install containing THIEF.EXE. Original game EXEs, saves, personal settings and fan missions are kept. Gold and Thief 2 have separate Hub entries and installation checks.

## Installation

Choose whether to prepare only this game or both installed Thief games. The Hub downloads the publisher-designated Latest Windows bundle. The separate fits and vrtextures uploads are additional data, not replacement VR-mod releases.

The Hub then opens Dark Project VR. In Main select Thief Gold, check its folder and press Play once. The publisher copies the runtime and configures NewDark for the selected game. For both games, repeat Play for the other game. Close the game and publisher launcher to let the Hub verify the actual installations.

A downloaded launcher alone is not VR Ready. Gold needs THIEF.EXE, ThiefVR.exe, the VR runtime files and matching configuration. If you installed only Thief 2, only that entry becomes VR Ready; the selected setup explains what remains to be done.

## Starting in VR

Start SteamVR, Virtual Desktop or Quest Link before Play. The publisher documents a crash with the 32-bit Oculus OpenXR runtime; use SteamVR OpenXR when affected. Low FPS can destabilise weapon physics.

In the publisher's Main page select Thief Gold before Play. The launcher also checks for shared item-fit updates at startup.

## Optional VRTextures

In the publisher launcher select Thief Gold, then Mods > Download > VRTextures for that game. Drag VRTextures-ThiefGold.zip onto the launcher window. The publisher installs it into the game's mods folder, enables it and manages mod order. The download is approximately 0.8 GB. Thief 2 has its own separate pack. Neither pack is required for VR.

[Official texture packs](https://github.com/jrubimf/DarkProjectVR/releases/tag/vrtextures)

## Item fits

The fits release contains item-to-hand placement data. The current bundle includes defaults for both games, and the publisher launcher checks for shared fit updates automatically. A fits-only upload is not a new VR runtime version. Personal hand and item adjustments are kept.

[Official item-fit data](https://github.com/jrubimf/DarkProjectVR/releases/tag/fits)

## Controls

| Button | Action |
| --- | --- |
| [[F4]] | Open the in-game VR options |
| [[Left Stick Click]] + [[Right Stick Click]] | Open the VR menu; ItemFIT adjusts held objects |

## Troubleshooting

**A Windows DLL is missing before the game opens** — The current publisher binaries import the 32-bit Visual C++ v14 runtime and legacy DirectX D3DX9. For MSVCP140.dll or VCRUNTIME140.dll errors, install Microsoft's [current x86 Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist). For d3dx9_43.dll errors, use Microsoft's [DirectX End-User Runtime](https://www.microsoft.com/en-us/download/details.aspx?id=35). Use the official installers rather than downloading individual DLLs.

**Oculus OpenXR crashes** — The publisher identifies a known crash in Oculus OpenXR 32-bit.

- Use SteamVR and select it as the active OpenXR runtime.
- Use a clean original game. In Main select Thief Gold, check its folder and press Play.

[Source / support](https://github.com/jrubimf/DarkProjectVR)

**Weapons swing on their own / unstable interactions** — The modder confirms that low FPS can destabilise the physics.

- Reduce VR resolution and graphics load and compare frame pacing.
- Use the launcher Options or the in-game F4 menu; report remaining physics problems with FPS and headset details.

[Source / support](https://discord.com/channels/747967102895390741/1532418665993998578)

**Only one game is VR Ready** — Select the other game in the publisher's Main page, check its folder and press Play once. Close the publisher and return to the Hub. A Gold installation does not prove a Thief 2 installation.

**Movement only goes left/right after using the Steam overlay** — A user reported this after changing focus or volume through the overlay. Restarting the game was their workaround. If it repeats on the current build, send the game's logs to the support thread.

[Reported overlay issue](https://discord.com/channels/747967102895390741/1532418665993998578)

## Uninstall Guide

Close both Thief games and the publisher launcher, then use Uninstall now for the intended game. The other game is kept. Original game EXEs, saves, changed settings, fan missions and optional textures are preserved. With a publisher-only installation without a Hub ownership record, removal is limited to this game's dedicated VR executable; shared files are retained.

## Links

- [Mod / publisher](https://github.com/jrubimf/DarkProjectVR)
- [Latest VR release](https://github.com/jrubimf/DarkProjectVR/releases/latest)
- [VR Gameplay](https://youtu.be/vIqK4w58XBM?t=196)
- [Flat2VR Modding invite](https://discord.gg/flat2vr)
- [Game discussion / support](https://discord.com/channels/747967102895390741/1532418665993998578)
- [Support the modder](https://ko-fi.com/rubimsworld/)
