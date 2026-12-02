# Time Crisis VR

## About the Game

Play the original arcade stages in a native Windows OpenXR port with a tracked pistol and physical cover. The publisher's Windows ZIP includes the arcade ROM data.

## Setup

1. Let the Hub download and install the Windows x64 package.
2. Connect your headset and select an OpenXR runtime with OpenGL support.
3. Choose Start in VR. After the arcade startup, insert credits and pull either trigger to start.

The Hub starts the same executable as the publisher's Play VR.cmd. Keep the complete installed package together, including its ROMs, models and OpenXR loader. SteamVR is an alternative when your usual OpenXR runtime does not support OpenGL 4.3; Play SteamVR.cmd in the game folder selects it for that launch only.

## Controls

| Button | Action |
| --- | --- |
| [[A]] | Insert credits with the default right-handed layout |
| [[X]] | Insert credits with the left-handed layout |
| [[Left Trigger]] or [[Right Trigger]] | Select that hand and fire |
| [[Left Grip]] or [[Right Grip]] | Hold to leave cover. Release both to hide and reload |
| [[Left Menu Button]] | Open the VR options |
| [[B]] or [[Y]] | Toggle the aiming laser with the right-handed or left-handed layout respectively |
| [[Right Stick Click]] or [[H]] | In options, switch the default gun hand |
| [[Right Stick Up]] or [[Right Stick Down]] | In options, adjust gun angle |
| [[Left Stick Click]] or [[Home]] | Reset gun angle; on the Graphics page, restore Default render resolution |
| [[Y]] or [[B]] | In options, change the cover mode with the right-handed or left-handed layout respectively |
| [[X]] or [[A]] or [[R]] | In options, recalibrate upright height and recenter; use the opposite hand's lower face button |
| [[Right Stick Left]] or [[Right Stick Right]] | In options, adjust world size; on the Graphics page, select render resolution |
| [[Left Stick Left]] or [[Left Stick Right]] | In options, adjust view distance |
| [[Left Stick Up]] or [[Left Stick Down]] or [[Tab]] | Change options page |
| [[Left Grip]] or [[F]] | In options, toggle texture filtering |
| [[Escape]] | Open or close the pause/options menu |
| [[Left Arrow]] or [[Right Arrow]] | In options, change world size; on the Graphics page, select render resolution |
| [[End]] | In options, restore 100% world size |
| [[Page Up]] or [[Page Down]] | In options, adjust view distance |

Physical ducking is optional. Calibrate while upright before using it. Quest Touch controls are the publisher's target; Index and Vive bindings are not confirmed by the publisher.

## Graphics and troubleshooting

- Low resolution: open options, choose Graphics and select a per-eye resolution. Fully close and restart the game to apply it. Higher settings need more GPU time and memory; they are not a performance recommendation.
- Incorrect scale or view distance: begin with 100% world size and 40 cm view distance, then adjust in options. The saved range is 25–400% and 0–100 cm.
- No headset or XR_ERROR_FORM_FACTOR_UNAVAILABLE: connect an actual PCVR session before launching. A USB/ADB connection alone does not provide one.
- OpenXR/OpenGL startup failure: use a runtime with OpenGL 4.3 support, and keep the game and runtime on the same GPU. Try Play SteamVR.cmd after installing SteamVR if necessary.
- Stage 2 chandelier/stairs crashes remain under investigation. The depth fixes in v0.9.5 do not claim to resolve them. Include the exact stage, mod version, headset and runtime in a report.
- Logs are timecris.log and timecris-previous.log in the game folder. Collect them immediately after the problem. Follow the publisher's [Stage 2 report guide](https://github.com/DR-89/time-crisis-vr/blob/v0.8.4/docs/STAGE2-REPORTS.md) when applicable; input recordings are separate files, not video or microphone recordings.

## Uninstall Guide

Close the game and use Uninstall now in the Hub. It removes the program files recorded by this installer and keeps your own saves and game data. Preserve quest-options.cfg and your EEPROM/input recordings if you remove the remaining dedicated folder manually.

[Publisher PCVR guide](https://github.com/DR-89/time-crisis-vr/blob/v0.9.5/docs/PCVR.md)
