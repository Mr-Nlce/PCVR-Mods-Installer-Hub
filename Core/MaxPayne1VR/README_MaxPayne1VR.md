# Max Payne 1 VR

## About the Game

Play Remedy's original noir shooter in VR with motion aiming, physical reloading and bullet-time shoot-dodges.

## Install and play

1. Install Max Payne 1.05 through Steam on Windows 10 or 11. Start it once in flatscreen and then close it.
2. Start the VR installer in the Hub. It uses the latest compatible GitHub release, including beta releases.
3. Choose the standard setup or add the optional 4K textures. Keep the three texture ZIPs together and zipped. Setup looks in Downloads and accepts another folder by drag-and-drop or path.
4. Run the publisher setup when prompted. Windows may ask for administrator rights for a protected game folder. The publisher applies its 4 GB game patch and acquires Steamless when needed. Setup points to Microsoft's DirectX End-User Runtime if the 32-bit runtime is missing.
5. Start SteamVR with your controllers connected, then use Start in VR in the Hub. The game opens through Steam. Find calibration, resolution, and texture options under Options > VR Settings.

## Current 1.0.1

VR Settings now groups **Display & HUD**, **Turning**, **Weapons & Grips** and **Controls**. Turning offers smooth or snap turning, selectable snap angles and turning with your body only. Separate chest and shoulder holster options disable their haptic feedback.

The publisher setup fixes an already-unpacked Steam executable that still contains the protection section. It also disables `MaxPayne.WidescreenFix.asi`, which caused an after-intro VR crash, and restores it on uninstall. Updating from 1.0.0 keeps existing 4K textures, settings and calibrations; the texture ZIPs do not need downloading again. [Publisher 1.0.1 notes](https://github.com/evilSheep/max-payne-1-vr/releases/tag/v1.0.1).

## Motion controls

| Button | Action |
|---|---|
| [[Left Stick]] | Move |
| [[Right Stick Left]] or [[Right Stick Right]] | Turn |
| [[Right Stick Up]] | Jump |
| [[Right Stick Down]] | Crouch |
| [[A]] or [[Cross]] | Start bullet time or shoot-dodge while moving |
| [[Left Trigger]] or [[Right Trigger]] | Fire with that hand |
| [[Left Grip]] or [[Right Grip]] | Grab, hold, or interact |
| [[Y]] or [[B]] / [[Triangle]] or [[Circle]] | Eject the magazine or reload with Automatic Reload |
| [[B]] or [[Circle]] | Skip a cutscene or leave a security camera view |
| [[X]] or [[Square]] | Tap to use a painkiller, double-tap to open the menu, or hold to quicksave or load after dying |
| [[Options]] or [[Menu]] | Open the game menu |

## Updates and removal

Run the Hub installer again to update. The publisher preserves your settings and existing weapon calibrations. If Steam verifies the base game, run the installer again to reapply the 4 GB patch.

To remove the mod, open the publisher's Install Max Payne VR.cmd from the extracted release ZIP and choose Uninstall. Choose No if you want to keep the VR settings and calibrations. The publisher restores the Steam executable and keeps your saves.

## Troubleshooting

- **Valve Index buttons or stick clicks are missing.** Close the game and exit SteamVR. Run `Fix Index Controls.cmd` from the extracted publisher package. The included `Restore Index Controls.cmd` reverses the change.
- **The headset stays black while the game runs on the monitor.** Version 1.0.0 fixed this for some game executables. Update through the Hub and attach `maxpaynevr.log` from the game folder if it persists.

[Max Payne VR 1.0.1 release notes](https://github.com/evilSheep/max-payne-1-vr/releases/tag/v1.0.1)

## Links

- [Max Payne VR releases](https://github.com/evilSheep/max-payne-1-vr/releases)
- [Publisher installation and removal guide](https://github.com/evilSheep/max-payne-1-vr/blob/main/INSTALLATION.md)
- [Publisher controls and calibration](https://github.com/evilSheep/max-payne-1-vr/blob/main/CONTROLS.md)
