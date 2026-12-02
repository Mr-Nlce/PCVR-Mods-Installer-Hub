# Borderlands 3 VR

Untested Installer — please send the generated installer test report after testing.

## About the Game

Loot-driven cooperative shooting across Pandora and beyond. Trilex adds motion-controlled weapons, roomscale movement and VR HUD elements.

## Before Installing

Steam is tested by the publisher. The Epic route is a preview whose complete gameplay/co-op behavior is not yet verified. Set DirectX 11 in the flat game settings, restart it once, close it and remove DX12 launch options.

## Installation

This entry uses the publisher's current complete Steam/Epic installer, including its wrist HUD fixes and left-eye desktop preview. The Epic route still awaits publisher gameplay/headset confirmation.

Choose **Only Borderlands 3** or explicitly select other games too. In Trilex, select the correct Steam/Epic variant and the displayed original game root. Click Install selected and close Trilex when complete. The Hub checks the current game-specific committed publisher receipt, not merely whether the installer opened.

## Starting in VR

Start SteamVR, then use **Start in VR**. The Hub launches via the actual Steam/Epic registration. If the game stays in cinema view, use the publisher’s `-dx11 -emulatestereo` launch options.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick Click]] + [[Right Stick Click]] | Recenter |

## Troubleshooting

**Only cinema view / no proper VR** — The mod needs DirectX 11 and the correct Steam/Epic runtime variant.

- Set DX11 in the flat game, restart and close it.
- Remove DX12 launch options; the publisher suggests -dx11 -emulatestereo.
- Start SteamVR and launch through the matching store, not the EXE directly.

[Source / support](https://github.com/trilex07/TrilexModInstaller/blob/feature/installer-product/docs/BORDERLANDS3-VR.md)

**HUD disappears or vehicle controls / tracking fail** — The publisher fixed wrist HUD restoration, Outrunner controls and a lost-aim tracking fallback in the November 25 HUD package.

- Use Install / Repair to get the current Borderlands3 Steam/Epic HUD bundle.
- Press both stick clicks to recenter and report remaining problems with the store edition and headset.

The current package also shows the left eye in the desktop game window. To disable this preview, set DesktopMirrorLeftEye=0 under [Experimental] in Borderlands3VR.ini. This changes the monitor preview, not the headset's stereo rendering.

[Source / support](https://discord.com/channels/747967102895390741/1574935627818999929)

## Uninstall Guide

Use **Uninstall now**. The publisher restores its original-file changes; game saves and your VR settings are kept.

## Links

- [Mod / publisher](https://github.com/trilex07/TrilexModInstaller)
- [Download / releases](https://github.com/trilex07/TrilexModInstaller/releases)
- [VR Gameplay](https://www.youtube.com/watch?v=HRiLfJS3KFM)
- [Flat2VR Modding invite](https://discord.gg/flat2vr)
- [Game discussion / support](https://discord.com/channels/747967102895390741/1574935627818999929)
