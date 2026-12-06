# Call of Duty 2 VR

## About this mod

Play the single-player campaign with tracked hands, two-handed aiming, physical melee and a wrist view of your objectives. The launcher lets you tune handedness, holster positions, height and render scale.

## Before you start

Use the Steam campaign or your own DVD copy patched to 1.3. Start the headset and a 32-bit OpenXR runtime before launching. The publisher tested Quest 3 with Virtual Desktop. Meta Link and the SteamVR beta also provide a 32-bit runtime.

In the Hub, choose Publisher Setup or Manual ZIP. The first runs the publisher's Windows setup and may request administrator approval. The manual option uses its official ZIP. Both need write access to the selected game folder and preserve existing VR settings.

Choose Start in VR in the Hub and then PLAY in the Call of Duty 2 VR launcher.

## Manual installation outside the Hub

Open the publisher's release page and download the manual ZIP. Unpack `d3d9.dll`, `openxr_loader.dll`, `cod2_vr.ini`, `supporters.ini` and `Call of Duty 2 VR.exe` next to `CoD2SP_s.exe`. Keep your existing `cod2_vr.ini` when updating. Open `Call of Duty 2 VR.exe` and choose PLAY.

For a game folder protected by Windows, you can also open the official setup directly from the release page and select your game folder in its setup window.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move where you look |
| [[Right Stick]] | Snap turn or change stance |
| [[Left Stick Click]] | Recenter while standing, or hold to see objectives |
| [[Right Stick Click]] | Go prone |
| [[Gun-Hand Trigger]] | Fire |
| [[Free-Hand Grip]] | Steady the weapon when holding its handguard |
| [[A]] | Jump |
| [[B]] | Reload |
| [[X]] | Grenade |
| [[Y]] | Next weapon |
| [[Menu]] | Open the game menu |

## Troubleshooting

If you see two flat images or the headset view does not start, check the 32-bit OpenXR runtime. In the launcher, open ABOUT and use Problem starting in VR? to save a report.

If a DVD copy asks for a Steam licence, apply the official 1.3 patch to that installation and start its own single-player executable through the VR launcher. The publisher fixed support for the DVD executable in v1.0.6.

Players reported left-handed weapon offsets and an obstructed view in the second mission. For either problem, send the launcher report with the affected weapon or mission to the mod author.

## Links

https://github.com/lambda-gab/cod2-vr/releases
