# Star Fox Enhanced PCVR

## About the Game

Star Fox is Nintendo's space combat game for the Super Nintendo Entertainment System. This independent native port by KandoWontU adds a PCVR/OpenXR development build with headset tracking and an optional standard gamepad. It is an alpha. You must supply your own supported, unmodified retail Star Fox or Starwing ROM; no game ROM, Nintendo assets or generated bundle are distributed by the Hub.

## Install and start

The Hub selects the Windows PCVR package from the [publisher's releases](https://github.com/kandowontu2/starfox-enhanced/releases). The reviewed release is **v0.0.8.8.3**. The ZIP includes the player, matching asset builder and launch scripts.

1. For an update, choose the folder containing your existing **LAUNCH-PCVR.bat**. The Hub can use the folder from a previous installation.
2. At the archive prompt, drop the Windows PCVR ZIP, use **Browse**, or paste its full path. Enter downloads the release for you.
3. At the ROM prompt, drop your own unmodified Star Fox or Starwing ROM file or paste its full path. If you have the ROM in an archive, extract it first. The builder creates a fresh **Starfox-Assets.BIN** for this player. Your original ROM stays where it was.

Connect and wake the headset before starting. Select an active OpenXR runtime and use a Vulkan-capable GPU; for Valve Index, start SteamVR and set it as the active OpenXR runtime. Hub Play runs the publisher's `LAUNCH-PCVR.bat`, which keeps missing-asset and runtime errors visible and writes `pcvr-log.txt` beside the launcher. The in-game start menu chooses Original or EX. The PCVR build launches the game, not a short runtime diagnostic.

The optional `Starfox-MSU1.PAK` may be placed beside the player or bundle for MSU-1 music. It is detected automatically; check `pcvr-log.txt` and the saved music setting if it stays silent. Saves, preferences and shader cache live in `vr-data` beside the executable unless you launch with the publisher's `--data-dir` option. Existing flat-game data is separate. Do not force-close the launcher while it is writing data; Ctrl+C requests a clean exit.

## Controls

The publisher documents an SDL-compatible Xbox, PlayStation or other standard gamepad. Head tracking still requires the OpenXR headset. Stick sensitivity can be changed in Options.

| Button | Action |
|---|---|
| [[Left Stick]] / [[D-pad]] | Steer. |
| [[A]] | Fire. |
| [[B]] | Bomb. |
| [[X]] | Boost. |
| [[Y]] | Brake. |
| [[Left Trigger]] / [[Right Trigger]] | Roll. |
| [[Start]] | Pause or open the menu. |
| [[Back]] | Change view. |

## Limits and troubleshooting

This is a PCVR development build. Physical Index tracking, controller comfort and sustained performance still need broader validation; successful extraction or asset generation is not proof of headset compatibility. If the builder rejects your ROM, verify that it is a supported, unmodified retail dump. If the headset does not start, verify the active OpenXR runtime, Vulkan GPU/driver and the `pcvr-log.txt` written by `LAUNCH-PCVR.bat`. The [publisher's project](https://github.com/kandowontu2/starfox-enhanced) carries current build notes.

The detail page has Uninstall guide and Uninstall now. The button removes unchanged Hub-owned player files and restores prior same-name files. Your original ROM is untouched; generated assets, saves, settings and optional music stay for review. Changed files are preserved.

>>> Good luck, Fox. Slippy promised to stay out of the way this time.
