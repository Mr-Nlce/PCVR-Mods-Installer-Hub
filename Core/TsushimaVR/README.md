# Ghost of Tsushima DIRECTOR'S CUT VR

## About this mod

TsushimaVR is endynamoo's rolling alpha with tracked sword combat, physical archery, gadgets, riding and room-scale movement. Some combat animations and interactions are still being developed.

## Before you start

Use the Steam game, Meta Quest Touch controllers, an active OpenXR runtime and ViGEmBus. The launcher checks compatibility against the game version supported by its build. The current guide for the initial Hub integration lists game version `v1053.9.1110.1020`.

The launcher links to ViGEmBus when it is missing. Keep a backup of your saves for the rolling alpha. If you have R.E.A.L. VR, ReShade or another graphics hook installed, use a separate game copy for TsushimaVR.

https://github.com/nefarius/ViGEmBus/releases

## Start in VR

Choose **Start in VR** in the Hub to open the publisher launcher. Select the headset software and use **Play**. The first launch prepares graphics settings and the launcher offers to restore your original settings when playing flat.

## Updates

The publisher launcher checks GitHub when it opens. Use **Update** to install an offered release, or enable **Auto update** to follow the rolling alpha. An install requiring administrator approval uses the manual **Update** button.

## Controls

| Button | Action |
|---|---|
| [[Left Stick Click]] | Trigger Mushin with the left hand on the scabbard |
| [[A]] (hold) | Fast-forward a cutscene |
| [[B]] | Cancel cutscene fast-forward |

Clap your hands together in a prayer gesture to open the motion-control guide. Point with a finger to select.

## Troubleshooting

- **The game starts flat.** Verify the build, ViGEmBus and OpenXR checks under **Settings**, **System**. Open the game through the TsushimaVR launcher and use **Play**.
- **The last launch failed.** Hold [[Shift]] while opening `TsushimaVR.exe`, or use `TsushimaVR-safe-mode.bat`. The launcher offers a safe start or a flat start.
- **Jin's head or helmet blocks the view.** Collect `tsushimavr.log` and use **Copy report** in the launcher settings before reporting the issue to the author.

https://github.com/endynamoo/tsushimavr/releases
