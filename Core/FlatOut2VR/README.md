# FlatOut 2 VR

## About this mod

Saikava's mod adds native stereo 3D, head tracking in race cameras and a floating HUD. Drive with a gamepad, wheel, keyboard or VR controllers.

## Install and play

1. Install FlatOut 2 from Steam or GOG. If the Hub asks for the location, drop the game folder or `FlatOut2.exe`. The current Steam release has `data.bfs` next to the executable. Older layouts can use `fo2a.bfs`.
2. Run setup. The current release puts DXVK in the scripts folder. If an older manual VR installation still has a root-level d3d9.dll, follow [the author's migration instructions](https://github.com/Saikava/flatout2-vr#install) before starting.
3. Start SteamVR and select **Start in VR**. In Steam choose **Play FlatOut 2**. In the game settings use a 16:9 resolution.
4. For Virtual Desktop set Runtime in scripts/FO2VR.ini to your virtualdesktop-openxr-32.json file. With Quest Link, use SteamVR. The native Meta runtime lacks the 32-bit support required by the game. The publisher INI also controls its LargeAddressAware patch.

## Controls

| Button | Action |
| --- | --- |
| [[F8]] | Recenter |
| [[F9]] | Toggle the race HUD |
| [[C]] | Cycle the race camera |
| [[Left Stick]] | Steer with VR controllers |
| [[Right Trigger]] | Accelerate |
| [[Left Trigger]] | Brake and reverse |
| [[Left Stick Click]] + [[Right Stick Click]] | Recenter |
| [[Left Menu Button]] | Pause a race with VR controllers |

## Troubleshooting

VR controllers were unresponsive in some stunt results screens before mod 1.6.2. Use the Hub to update. If a menu still ignores input, send `scripts/FO2VR.log` and identify the affected screen. [Author's fix](https://github.com/Saikava/flatout2-vr/issues/2#issuecomment-6394611768)
