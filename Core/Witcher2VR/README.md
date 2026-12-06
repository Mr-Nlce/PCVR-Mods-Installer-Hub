# The Witcher 2: Assassins of Kings VR

## About this mod

W2VR adds OpenXR stereo, head and position tracking, a first-person mode and an in-headset settings panel. Use the panel's hotkey tab to rebind the default keys.

## Before you start

Use the Enhanced Edition on Steam or GOG with a gamepad or keyboard and mouse. Start your OpenXR runtime and choose Start in VR in the Hub. Set AllowDecals to Medium or Disabled in the Configurator before playing.

## Controls

| Button | Action |
| --- | --- |
| [[Insert]] | Toggle the VR panel |
| [[Left Stick Click]] + [[Right Stick Click]] | Hold to toggle the VR panel |
| [[Home]] | Recenter |
| [[End]] | Toggle first person |
| [[F7]] | Cycle HUD layouts |
| [[F8]] | Switch stereo, mono and flat modes |
| [[Delete]] | Take a screenshot |

## Troubleshooting

### Stuck at the medallion splash screen

The publisher documents a startup hang on some CPUs with 32 or more logical threads. Run W2VR_Launch.bat next to bin/witcher2.exe. The publisher launcher limits the game to 16 threads.

### Low FPS in fights

High decals and full stereo can add significant rendering cost. Use Medium or Disabled decals. Try Auto or Same-tick AER in the VR panel and lower render resolution.

### Steam or GOG opens the original launcher

The publisher's launcher skip is optional and available in the game bin folder. Use Play in the launcher, or run the supplied W2VR_SkipLauncher_Install.bat to enable the shortcut. Hold Shift while pressing Play to open the original launcher.

[Publisher and release information](https://github.com/BerZerker96/Witcher2-VR)

[Community support thread](https://discord.com/channels/747967102895390741/1572336954379600024)
