# Metro Exodus VR

## About the Game

Leave Moscow aboard the Aurora and cross a post-apocalyptic Russia in a story-driven survival shooter.

## Requirements

- Metro Exodus **Standard Edition** for Steam, game build **1.0.0.7**. The Enhanced Edition uses a different build. The author lists the Epic and GOG versions as work in progress.
- An active OpenXR runtime such as SteamVR or Virtual Desktop with VDXR, plus VR controllers for physical interactions.
- The beta supports the main campaign. The Two Colonels and Sam's Story DLCs are outside its current scope.

## Install and play

1. Choose **Install VR** in the Hub. For a custom Steam library, select the folder that contains both `MetroExodus.exe` and `content.vfx`.
2. Start Steam and connect your headset to its OpenXR runtime. Choose **Start in VR** in the Hub to open `MetroExodusVR.exe`.
3. If the controller pointer is visible but cannot select anything, click the desktop game window once to give it focus.

Open **VR Hints** in the pause menu for instructions that match your bindings, including gas-mask, filter, medkit and backpack interactions. **Options → VR** contains settings for seated play, comfort, hands, weapons and rendering.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Right Stick Left]] / [[Right Stick Right]] | Turn |
| [[Grip]] / [[Left A]] / [[Left X]] | Interact |
| [[Right Trigger]] | Fire |
| [[Trigger]] / [[Left B]] / [[Left Y]] | Reload manually or with the shortcut |
| [[Right Stick Down]] | Crouch |
| [[Left Stick Up]] twice | Sprint |
| [[Menu]] / [[Right Stick Click]] | Pause |
| [[Menu]] (hold) | Recenter |

## Performance and updates

Start with one change at a time. In **Options → VR**, try upscaling with DLSS or FSR, then lower the headset render resolution or the game's quality preset if needed. The publisher documents additional options for foveated rendering and AER+.

The mod shares the flat game's saves. VR settings are stored separately in `user_vr.cfg` under `Saved Games\Metro Exodus`. The publisher launcher lets you choose automatic updates, notifications before updating, or manual updates through the Hub.

If the camera gets stuck too low or too high after a crouched takedown or backpack interaction, the publisher fixed that issue in **0.9.3**. [Publisher guide](https://github.com/RippeR37/MetroExodusVR#readme) · [Release notes](https://github.com/RippeR37/MetroExodusVR/releases/tag/v0.9.3)

## Support the Mod Author

- [Buy Me a Coffee](https://buymeacoffee.com/RippeR37)
- [Ko-fi](https://ko-fi.com/RippeR37)

## Reporting VR start or rendering problems

For Metro Exodus VR 0.9.3, use the Standard Steam edition. Epic support has been announced for a later beta.

If a problem occurs with Virtual Desktop's VDXR, try SteamVR as the OpenXR runtime to compare. Attach the affected run's `<date>-<time>-hook-<number>.log` from `versions/<mod version>/logs/` in the mod Discord's **beta-bug-reports** channel. Name the headset runtime and game edition. [Developer's support instructions](https://discord.com/channels/747967102895390741/1555645599767068672/1573837814603448562)

If you play with Steam Frame, start with the experimental default Steam Frame bindings included in 0.9.3 before applying per-game overrides. [0.9.3 release notes](https://github.com/RippeR37/MetroExodusVR/releases/tag/v0.9.3)

A [community Linux Steam guide](https://github.com/RippeR37/MetroExodusVR/issues/22) describes a reported Proton setup. Treat it as a community route when comparing behavior.
