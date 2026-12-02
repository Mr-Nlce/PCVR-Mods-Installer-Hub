# Thief II: The Metal Age VR

Untested Installer — please send the generated installer test report after testing.

## About the Game

Garrett faces the Mechanists in a city of machines and secrets. Dark Project VR brings tracked hands and physical stealth interactions to Thief II: The Metal Age.

## Before Installing

Use a clean original Thief 2 folder containing THIEF2.EXE. The original game EXE, saves, personal settings and fan missions are kept. Thief 2 and Gold have separate Hub entries and installation checks.

## Installation

Choose whether to prepare only this game or both installed Thief games. The Hub downloads the publisher-designated Latest Windows bundle. The separate fits and vrtextures uploads are additional data, not replacement VR-mod releases.

The Hub then opens Dark Project VR. In Main select Thief 2, check its folder and press Play once. The publisher copies the runtime and configures NewDark for the selected game. For both games, repeat Play for the other game. Close the game and publisher launcher to let the Hub verify the actual installations.

A downloaded launcher alone is not VR Ready. Thief 2 needs THIEF2.EXE, Thief2VR.exe, the VR runtime files and matching configuration. If you installed only Gold, only that entry becomes VR Ready; the selected setup explains what remains to be done.

## Starting in VR

Start SteamVR or Virtual Desktop first. Open Start in VR in the Hub, select Thief 2 in the publisher launcher and press Play. The publisher checks item-fit updates when its launcher starts.

## Optional VRTextures

In the publisher launcher select Thief 2, then Mods > Download > VRTextures for that game. Drag VRTextures-Thief2.zip onto the launcher window. The publisher installs it into the game's mods folder, enables it and manages mod order. The download is approximately 1.0 GB. Gold has its own separate pack. Neither pack is required for VR.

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

**Oculus OpenXR crashes** — The publisher documents a known problem with the 32-bit Oculus OpenXR runtime. Set SteamVR as the active OpenXR runtime, then try again.

[Publisher runtime guidance](https://github.com/jrubimf/DarkProjectVR)

**Only one game is VR Ready** — Open the publisher's Main page, select the other game and check its folder. Press Play once for that game. Close the publisher and return to the Hub. A Gold installation does not prove a Thief 2 installation.

**Weapons swing on their own or interactions are unstable** — The modder identifies low FPS as a possible cause. Reduce VR resolution and compare frame pacing; use the publisher Options menu to adjust settings.

[Modder discussion](https://discord.com/channels/747967102895390741/1532418665993998578)

**Black main menu in Thief 2** — Users reported a black menu on earlier builds, including after a clean install. No confirmed general fix was found in the inspected thread. Check the latest build and correct game folder first; if it persists, share the publisher/game logs in the linked discussion.

[Thief 2 black-menu report](https://discord.com/channels/747967102895390741/1532418665993998578/1575276098940440637)

**Movement only goes left/right after using the Steam overlay** — A user reported this after changing focus or volume through the overlay. Restarting the game was their workaround. If it repeats on the current build, send the game's logs to the support thread.

[Reported overlay issue](https://discord.com/channels/747967102895390741/1532418665993998578)

## Uninstall Guide

Close both Thief games and the publisher launcher, then use Uninstall now for the intended game. The other game is kept. Original game EXEs, saves, changed settings, fan missions and optional textures are preserved. With a publisher-only installation without a Hub ownership record, removal is limited to this game's dedicated VR executable; shared files are retained.

## Links

- [Mod / publisher](https://github.com/jrubimf/DarkProjectVR)
- [Latest VR release](https://github.com/jrubimf/DarkProjectVR/releases/latest)
- [Flat2VR Modding invite](https://discord.gg/flat2vr)
- [Game discussion / support](https://discord.com/channels/747967102895390741/1532418665993998578)
- [Support the modder](https://ko-fi.com/rubimsworld/)
