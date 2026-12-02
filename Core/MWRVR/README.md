# Call of Duty: Modern Warfare Remastered VR

## About the Game

Return to the modern military campaign with tracked hands, physical reloading and room-scale movement. This unofficial port by lesan0622 / Sian is based on Aeka0's Overlord. It covers **Modern Warfare Remastered**, not the original Call of Duty 4 or Modern Warfare 2 Remastered.

## Requirements

- Own the Windows game. **Steam is the publisher-tested edition**; Battle.net detection is mentioned by the publisher, but that executable is untested.
- Windows 10/11 64-bit, a PC VR headset and tracked controllers. Start SteamVR and connect the headset/controllers before launching.
- The publisher's launcher requires the [Microsoft Edge WebView2 Evergreen Runtime](https://developer.microsoft.com/en-us/microsoft-edge/webview2/). It is separate from the mod ZIP; Windows often already includes it.
- OpenXR is the default; OpenVR is available in the publisher launcher. DXVK is optional, unverified across several real runtimes/AMD hardware, and does not support OpenVR.
- This is an early beta. Known campaign blockers remain. VR performance varies by mission; the Hub's **HIGH** estimate is a starting point, not a measured hardware guarantee.

## Installation and Start in VR

1. Choose the installed game folder, or paste/drop `h1_sp64_ship.exe` from it.
2. The Hub downloads the current official binary ZIP and copies its complete layout beside the original game. Settings and saves are kept.
3. Choose **Start in VR** in the Hub. This opens `overlord.exe`; complete its first-use guide and choose **Singleplayer**. Keep Steam running and logged in.

The publisher also offers a standalone Setup EXE on the [release page](https://github.com/lesan0622/MWR-VR/releases). It installs the same payload; the source ZIP is for developers and is not an install package.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] / [[Right Stick]] | Move / turn; smooth or snap turning in settings. |
| [[Grip]] | Hold a weapon at its grip. A hold/toggle option is available in the launcher. |
| [[Trigger]] | Fire with the hand on the firing grip. |
| [[Trigger]] at waist | Draw ammunition with the free hand, insert it, then work the bolt/charging handle if needed. |
| [[Grip]] + [[Trigger]] at waist | Choose the other ammunition supply for supported grenade launchers. |
| [[Right Grip]] | Mount/dismount a mounted gun; swing it with your arms and fire with [[Trigger]]. |
| [[Left Trigger]] + [[Right Trigger]] | Hold for two seconds in the guide's T-pose calibration. |
| [[Ctrl]] + [[Shift]] + [[F8]] | Create the publisher diagnostic ZIP while the game has focus. |

Physical holstering requires entering a valid body slot before releasing the weapon. Beta 11 adds a small readiness vibration; weapons can otherwise fall to the floor.

## Troubleshooting

- **Campaign blockers:** [Act 3 rappel](https://github.com/lesan0622/MWR-VR/issues/12) currently has an unresolved report that can prevent progression. [Claymores/air strikes](https://github.com/lesan0622/MWR-VR/issues/10) and the [Heat minigun](https://github.com/lesan0622/MWR-VR/issues/11) also have open reports. No confirmed general fix is claimed.
- **Slow loading:** [issue 8](https://github.com/lesan0622/MWR-VR/issues/8) remains open. Beta 11 disables shader preloading for a reproduced loading/device-removal fault, but the reported 5–10 minute delay was not reproduced by the author.
- **Startup/rendering:** the README mentions MSI Afterburner as a possible startup conflict. Try closing it for comparison. Select the intended backend in the launcher; DXVK does not work with OpenVR.
- **Launcher does not open:** check that WebView2 Runtime is installed. Its loader is embedded, but the browser runtime itself is not included in the publisher package.
- **Hand/weapon size:** Calibration > First-person size scales hands, weapons and reload parts together. Restart after changing it.
- **Saves/settings:** Beta 11 uses `overlord-mwr/profile/players2`, seeded from the original profile on first use. Existing VR progress takes priority. Updates may affect saves; this is an unfinished beta.
- **Diagnostics:** focus the game and press [[Ctrl]] + [[Shift]] + [[F8]], or use the publisher's `vr_diagnose` console command. A ZIP is generated after about five seconds; crashes also produce reports in `minidumps`. Review personal details before sharing. Use the [mod thread](https://discord.com/channels/747967102895390741/1568620429411745832) or the publisher's issue tracker.

## Uninstall Guide

Choose **Uninstall now** in the Hub. It removes unchanged files recorded by this Hub installer. Original game files, user-created profiles, saves, personal configuration and changed files remain. A manual or publisher-Setup installation has no Hub ownership record; remove it according to the publisher instead.

[GitHub / current releases](https://github.com/lesan0622/MWR-VR/releases) · [Flat2VR Modding invite](https://discord.gg/flat2vr) · [Mod thread](https://discord.com/channels/747967102895390741/1568620429411745832) · [VR Gameplay](https://youtu.be/r5CT26_XvgQ?t=50)
