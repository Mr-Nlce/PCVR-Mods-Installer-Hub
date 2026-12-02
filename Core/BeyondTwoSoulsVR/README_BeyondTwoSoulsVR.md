# Beyond: Two Souls VR

## About the Game

Beyond: Two Souls follows Jodie Holmes and the entity Aiden through a cinematic story. adore11s's PC VR mod renders the game in stereo with head tracking. The normal game cameras remain available; first-person views and tracked hands are experimental. The author has tested first-person hands with young Jodie in the green shirt and adult Jodie in the red dress. Other outfits and scenes may look wrong.

## Requirements and installation

The 1.1.0 publisher notes list both Steam and Epic Games Store. The Hub's earlier game-launch verification covered Steam. Other PC executables may fall back to flat play if the mod cannot find a required game address. The Hub checks for the game EXE and `BigFile_PC.dat`, downloads the current stable publisher ZIP and installs its VR runtime. Keep the game closed during setup. Review an existing non-Hub `dinput8.dll` before continuing.

1. Start the flat game once. In its graphics options, set **Windowed**, turn **Motion blur off** and **Depth of field off**.
2. On this page choose [[Get Installer]]. Read the setup notice, then press Enter to locate the game and again to check the current stable GitHub release. If GitHub cannot be checked, setup shows any official ZIP already in Downloads for your confirmation. Otherwise press Enter to open the release page, download its current `B2S_VR_MOD_v*.zip`, then press Enter to search Downloads. You can also drag the ZIP onto the installer window. The version is shown before installation; when the online check fails, compare it with the publisher page before confirming.
3. After setup, start SteamVR or your active OpenXR runtime, connect the headset and choose [[Start in VR]]. With v1.0.0 and later the Hub starts the game through Steam for Steam installations or uses the detected non-Steam executable. VR activates automatically. Older installations use their publisher Play script.

The publisher's `b2svr.ini` remains yours on update. Its VR picture-size and turning settings can be changed there. The Hub does not copy the included source tree into the game.

## Controls

| Button | Action |
|---|---|
| [[B]] / [[Circle]] with the right hand next to your head | In 1.1.0, toggle first person for gameplay while walking or for cutscenes while a scene is playing. |
| [[Menu]] or all four face buttons together | Open the pause menu. |
| [[Trigger]] pointed at the VR panel | Change VR settings from the pause menu or the main menu's Options. |
| [[F1]] | Toggle first person during gameplay. |
| [[F3]] | Toggle first person in cutscenes. |
| [[F2]] | Recenter the VR view. |
| [[F9]] | Switch VR rendering off or on. |
| [[F10]] | Show Xbox button prompts. |
| [[F11]] | Show PlayStation button prompts. |

In 1.1.0, first person defaults to on while walking and off in cutscenes. Both choices are also in the VR settings panel. Some cutscene animations still look better with the original camera. [Publisher release notes](https://github.com/adore11s/Beyond-Two-Souls-VR-Mod/releases/tag/v1.1.0)

## Limits and troubleshooting

The publisher's later releases fix several Party-level rendering problems. If they occur on an older build, update first. Use [[F9]] to switch to flat view temporarily when needed. First person can show missing geometry or poor lighting around transitions. If VR stays flat, check SteamVR, the Windowed setting and `b2svr_logs/b2svr.log` in the game folder. The publisher launcher writes `B2S_VR_MOD/setup_log.txt`. Crash reports are in `b2svr_logs/crash_reports`. Headset image and controller function still require a real game session.

## Updates and removal

The Hub checks stable GitHub releases and records a version only after the required files are present. [[Uninstall now]] removes unchanged Hub-owned files and restores any earlier same-name files. It leaves saves, personal VR settings, logs and later modified files in place. Close the game first.

The Hub keeps the publisher's install and removal scripts when supplied. Use the Hub's uninstall action to apply its ownership manifest and restore backed-up files.

## Links

[Publisher and guide](https://github.com/adore11s/Beyond-Two-Souls-VR-Mod) · [Releases](https://github.com/adore11s/Beyond-Two-Souls-VR-Mod/releases) · Join [Flat2VR Modding](https://discord.gg/uAeQkYBM4n), then read the [Beyond: Two Souls thread](https://discord.com/channels/747967102895390741/1559649298579456132) · [VR gameplay](https://youtu.be/ypxBPi9P-JY?t=377)

>>> Two souls. One new point of view.
