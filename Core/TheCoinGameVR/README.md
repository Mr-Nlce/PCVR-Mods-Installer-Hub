# The Coin Game VR

## About this mod

Pick up arcade tickets, roll Skee-Ball, throw basketballs, aim in Laser Tag and steer vehicles with tracked hands. Some machines still use their original head aim or charge controls.

## Before you start

Use the Windows Steam version with MelonLoader 0.7.3 and Microsoft Visual C++ v14 x64. Start your OpenXR runtime and choose Start in VR in the Hub. The publisher tested single-player on game 1.0.11 with Quest 3, Virtual Desktop and VDXR.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Walk or steer |
| [[Right Stick]] | Turn |
| [[Left Stick Click]] + [[Right Stick Click]] | Toggle VR settings |
| [[Right Trigger]] | Interact, select or accelerate |
| [[Right Grip]] | Grab items and tickets |
| [[Left Grip]] | Open the watch |
| [[Left Trigger]] | Run or brake |
| [[A]] | Confirm, jump or use handbrake |
| [[B]] | Cancel or exit a cabinet |
| [[Y]] | Pause |
| [[F9]] | Recenter |

## Troubleshooting

### The game starts flat

The publisher requires MelonLoader 0.7.3 and an active OpenXR runtime. Check MelonLoader/Latest.log and make sure only one TheCoinGameVR.dll is present in Mods. On the tested Virtual Desktop setup select VDXR. The log reports DLL version 0.0.89 for the v1.2.3 package.

### Controllers do not respond

The standard package was validated on Quest 3. Other controller bindings are available in a publisher preview. Check the publisher's controller notes and report the headset, runtime and affected action.

[Publisher and release information](https://github.com/BamaSuperman/The-Coin-Game-VR-Motion-Controls)

[Community support thread](https://discord.com/channels/747967102895390741/1575709958878793909)
