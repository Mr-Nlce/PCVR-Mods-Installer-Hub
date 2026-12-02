# R.E.P.O. VR Installer

RepoXR by DaXcess is a fully fledged R.E.P.O. VR mod that adds full 6DoF
motion-controlled VR support. Powered by Unity's OpenXR plugin, so it works
with a wide range of headsets, controllers and runtimes (Oculus, Virtual
Desktop, SteamVR and more).

It's compatible with multiplayer — a lobby can mix flatscreen and VR
players. Running the mod without a headset still lets you see the arm
movements of VR semibots in the lobby, and it stays compatible with vanilla
clients (even if the host has no mods, though there's a small catch in that
case — having the host run the mod improves item physics).

## What it installs
- **BepInEx** — mod loader
- **FixPluginTypesSerialization** — required dependency
- **RepoXR** — VR mod with full motion controls

Current resolves RepoXR and its complete dependency graph directly from Thunderstore. It installs current package versions that meet the publisher's minimum requirements, including new transitive dependencies. The separate Depot route stays pinned to RepoXR 1.1.2 and its matching dependencies.

Running the installer again checks package versions and the installed runtime files. Your personal BepInEx settings are preserved. The serialization patcher's publisher cache is refreshed only for its matching Unity build. Manual offsets, explicit Unity overrides and caches for other engine builds are kept.

## Requirements
- R.E.P.O. owned on Steam
- An active OpenXR runtime, for example SteamVR, Oculus or Virtual Desktop
- The publisher lists RepoXR 1.2.3 for R.E.P.O. 0.4.4. Support for 0.5.0 is still tracked in [the author's issue](https://github.com/DaXcess/RepoXR/issues/49). Updating the loader or bypassing the checksum check does not add that missing game support. The separate RepoXR 1.1.2 Depot supports the older 0.3.x game.

## How to use
Click **Install Mod** on the game tile or detail page and follow the prompts.

## Controls

| Button | Action |
| --- | --- |
| [[Grip]] | Grab an item with your hand, or grab the map from your toolbelt or over your shoulder |
| [[Right Stick]] up/down | Pull or push the held item |
| [[Trigger]] | Take an item from an inventory slot |
| [[Left Stick Click]] | Open chat, hold to choose an expression |
| [[Grip]] near your head | Attach or detach the headlamp |

Rotate your hand to rotate a held item. Change your dominant hand and VR settings in the game's settings menu. Rebind inputs in Settings, Controls while VR is active.

## Tips
- Eye tracking is supported if your headset has it — enemies that react to gaze will use real eye position
- You can detach your arms from your body for more reach (configurable in settings)
- VR players show a **[VR]** tag in the lobby menu
- A warning appears if the host doesn't have the mod — item rotation may behave oddly in that case

## Known issues
- Other mods may not be VR-compatible — test individually
- Current RepoXR removed F8 hotswapping in 1.2.0. Restart the game to switch modes.

## More info
https://github.com/DaXcess/RepoXR

## Support DaXcess

If you want to show some support to DaXcess, you can buy them a coffee:
- https://ko-fi.com/daxcess

>>> Ready to extract valuables. In VR.
