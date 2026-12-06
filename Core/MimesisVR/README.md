# MIMESIS VR

## About this mod

MIMESIS VR adds tracked arms, gesture-based interactions, a wrist inventory and watch, and seated controls. Motion swings still use the game's attack timing.

## Before you start

Use the Windows Steam version. Start your OpenXR runtime and choose Start in VR in the Hub. The publisher tested game 0.4.2 on Quest 3 through Virtual Desktop.

## Controls

| Button | Action |
| --- | --- |
| [[F11]] | Toggle VR |
| [[Y]] | Hold to open the emote wheel |
| [[Left Stick]] | Move |
| [[Right Stick]] | Turn |

## Troubleshooting

### First start requests a restart or stays flat

The mod needs Direct3D 11 for VR and requests a restart after changing it. Connect OpenXR before launching. Follow the first-run restart prompt, then launch again. Use F11 to toggle VR. Check MelonLoader/Latest.log for mod loading and game-version warnings.

### Swings seem to miss or arrive late

Motion triggers the base game's attack cycle, including delayed hit registration. Wait for the ready vibration before swinging again. Tune Swing: hand speed in VR settings.

[Publisher and release information](https://thunderstore.io/c/mimesis/p/Palmmass/MIMESIS_VR/)
