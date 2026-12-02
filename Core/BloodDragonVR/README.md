# Far Cry 3 Blood Dragon VR

Untested Installer — please send the generated installer test report after testing.

## About the Game

An over-the-top neon action shooter set in a retro-futuristic 2007. Tracked weapons, stereo rendering and an in-headset VR menu bring Rex Colt into VR.

## Before Installing

Use a fully updated Steam install and start it once in flat mode. Ubisoft Connect support is experimental and has not been confirmed by the modder. The installer includes current prereleases/betas.

## Installation

Publisher setup installs the current loader and assets, keeps existing INI settings and applies its recommended LAA fix. The Hub leaves Steam auto-updates unlocked and does not request a desktop shortcut. The publisher chooses dinput8.dll instead of version.dll if the Windows CPU compatibility fix requires it.

## Starting in VR

Start the 32-bit-capable OpenXR runtime, then use **Start in VR**. This starts `bin/fc3_blooddragon_d3d11.exe` directly as instructed by the modder. Disable overlays; NVIDIA users can try Threaded Optimization Off.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Right Stick]] | Turn / in-menu selection |

## Troubleshooting

**No headset image or startup crash** — This 32-bit mod requires a 32-bit-capable OpenXR runtime. Steam is the tested game edition.

- Start flat once, close it, and run setup again.
- For NVIDIA try Threaded Optimization Off; disable overlays.
- If using Pimax native 64-bit-only OpenXR, try SteamVR. Attach bin/fc3vr.log after quitting.

[Source / support](https://github.com/DrGonzaga/blood-dragon-vr#troubleshooting)

**Immediate crash on a CPU with 32+ threads** — Publisher v0.70 and newer work around a base-game CPU bug; a pre-existing Windows compatibility fix may prevent version.dll loading.

- Update the mod including beta releases. Publisher setup selects dinput8.dll when that compatibility fix is present.
- To isolate VR hooks temporarily, set Engine=0 under [bd] in bin/fc3vr.ini.

[Source / support](https://github.com/DrGonzaga/blood-dragon-vr#troubleshooting)

## Uninstall Guide

Use **Uninstall now**. The publisher restores its original-file changes; game saves and your VR settings are kept.

## Links

- [Mod / publisher](https://github.com/DrGonzaga/blood-dragon-vr)
- [Download / releases](https://github.com/DrGonzaga/blood-dragon-vr/releases)
- [VR Gameplay](https://youtu.be/vk4wy7hJmZY?t=552)
- [Flat2VR Modding invite](https://discord.gg/flat2vr)
- [Game discussion / support](https://discord.com/channels/747967102895390741/1574334598513557614)
