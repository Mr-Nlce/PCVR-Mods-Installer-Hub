# Dragon's Dogma 2 VR

| Installer option | What it adds |
| --- | --- |
| 1. DD2VR | First-person stereo, head aiming and an in-headset settings panel |
| 2. REFramework VR | praydog's original RE Engine VR support |

Use the corresponding **Start in VR** button to activate and start a prepared profile. Close the game before switching. Select **Flat** on the game's detail page for the next launch from the Hub.

---

# DD2VR by BerZerker96

## About this mod

BerZerker96's DD2VR adds OpenXR stereo, head tracking, first person, head aiming with a drawn weapon, a world-space HUD and an in-headset settings panel. Play with a gamepad or keyboard and mouse. The publisher targets the current Steam build with its expansion.

## Before you start

1. Start the regular game on your monitor. Create your Arisen and main pawn, save, and close the game before installing DD2VR.
2. The Hub prepares REFramework's base loader and the DD2VR files. When you select Start in VR for DD2VR, the Hub activates that profile. Your DD2VR settings are retained.
3. Disable other camera mods, ReShade and game-hooking overlays such as RTSS, Discord's overlay and OBS Game Capture.
4. Start your active OpenXR runtime before choosing Start in VR. Use windowed or borderless mode. Turn off game frame generation and headset motion smoothing. DLSS, FSR or XeSS upscaling can remain enabled.

## Controls

| Button | Action |
| --- | --- |
| [[Insert]] | Toggle the VR panel |
| [[Left Stick Click]] + [[Right Stick Click]] | Hold to toggle the VR panel |
| [[F9]] | Recenter the view |
| [[F8]] | Switch stereo mode |
| [[End]] | Toggle first person |
| [[F6]] | Toggle the flat screen |
| [[F7]] | Show or hide the game HUD |

## Troubleshooting

### The headset has no picture

Start the headset software and select its OpenXR runtime before launching. Open `DD2VR/dd2vr.log` and check its SETUP CHECK section for runtime or hook conflicts.

### Low frame rate

Try AER or Reconstruct in the VR panel. Reduce Render scale or enable Foveated rendering. A short pause can occur while switching stereo modes.

### HUD size or view looks wrong

Use full field of view in the headset software. Adjust HUD depth and size in the VR panel. The latest reviewed release improves HUD compatibility with canted, tall and wide displays.

### Reporting a problem

Under Advanced in the VR panel, mark the moment in the log and create a report folder.

[DD2VR guide and controls](https://github.com/BerZerker96/Dragons-Dogma-2-VR)

[DD2VR releases](https://github.com/BerZerker96/Dragons-Dogma-2-VR/releases)

---

# REFramework VR by praydog

Choose **REFramework VR** in the installer, then use **REF VR** on the game's Hub entry. Open the REFramework overlay to configure its VR settings.

https://github.com/praydog/REFramework-nightly/releases
