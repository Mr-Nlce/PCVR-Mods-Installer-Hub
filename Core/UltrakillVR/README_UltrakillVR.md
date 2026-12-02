# ULTRAKILL VR

## About the Game

ULTRAKILL is a fast arena shooter where close-range combat restores health. VRTRAKILL gives you hand aiming, physical punches, Whiplash and a wrist HUD. The current version also has comfort presets and a separate spectator view.

## Installation options

| Option | What the Hub installs |
| --- | --- |
| **1 · Current** | NathanKneT's VRTRAKILL and its bundled BepInEx in the game already installed through Steam. Use the public branch under **Properties → Betas**. This route follows the publisher's stable Full ZIP releases. |
| **2 · Fraud Depot** | Squaresweets' VRTRAKILL_FRAUD v2.0.0 and BepInEx 5.4.23.2 in a separate copy of the first Fraud hotfix. The setup guides you through Steam Console. |

Close ULTRAKILL before running setup. Both options require SteamVR for VR. Install updates to Current through **Option 1**. The Hub keeps the existing VRTRAKILL and BepInEx settings.

## First launch

- **Current.** Start SteamVR and connect the headset, then choose **Start in VR** for Current. This starts the regular Steam game. Starting without SteamVR uses the flat mode by default.
- **Fraud Depot.** Start SteamVR and use **Start in VR** for the depot copy. The usual Steam Play button opens the regular Steam installation.

## Current controls

Default right-handed layout on Quest Touch and Pico. SteamVR bindings and in-game prompts cover other controllers and left-handed layouts.

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Right Stick]] | Turn |
| [[A]] | Jump |
| [[Right Stick Click]] | Slide or slam |
| [[Left Stick Click]] | Dash |
| [[Right Trigger]] | Fire |
| [[Right Grip]] | Alternate fire |
| [[Left Trigger]] | Punch |
| [[Left Grip]] | Whiplash |
| [[X]] | Change fist |

## Fraud Depot controls

![Fraud Depot controller layout](ControllerLayout.jpg)

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Left Stick Click]] | Jump |
| [[X]] | Whiplash |
| [[Y]] | Dash |
| [[Left Trigger]] or [[Left Grip]] | Punch |
| [[Right Stick]] | Turn or navigate the weapon wheel |
| [[Right Stick Click]] | Slide |
| [[A]] | Last weapon, hold for wheel, double-press to pause |
| [[B]] | Change weapon variation |
| [[Right Trigger]] | Fire |
| [[Right Grip]] | Alternate fire |

## Remove Current VRTRAKILL

Use **Remove Current VRTRAKILL** on the Hub detail page. It removes Hub-owned VR files, restores replaced originals, and keeps changed files and settings. If the game still has the publisher's VR patch, the uninstaller restores the original `globalgamemanagers` from the patcher's backup. Files replaced by a Steam game update are preserved.

## Links

- [VRTRAKILL releases](https://github.com/NathanKneT/VRTRAKILL/releases)
- [VRTRAKILL controls and settings](https://github.com/NathanKneT/VRTRAKILL#controls)
- [VRTRAKILL_FRAUD depot release](https://github.com/Squaresweets/VRTRAKILL_FRAUD/releases/tag/v2.0.0)

## Current troubleshooting

VRTRAKILL uses **SteamVR / OpenVR**; changing the active OpenXR runtime does not fix this route. In Auto mode SteamVR must already be running when the game starts. The monitor banner explains a flat start, a missing headset or SteamVR being unavailable. Choose Always in the mod settings if you want its own SteamVR startup behavior; Never and the `--novr` launch option deliberately stay flat.

If controls still use an old layout, restore ULTRAKILL's Default bindings in SteamVR. Keep the game window focused if you enabled Windows key presses. For a bug report include `BepInEx/LogOutput.log` and `%USERPROFILE%/AppData/LocalLow/Hakita/ULTRAKILL/Player.log`. A game-build warning means the release was tested against a different build, not that the Hub verified gameplay compatibility. [Publisher troubleshooting](https://github.com/NathanKneT/VRTRAKILL#troubleshooting)


>>> Blood is fuel. Now aim with both hands.
