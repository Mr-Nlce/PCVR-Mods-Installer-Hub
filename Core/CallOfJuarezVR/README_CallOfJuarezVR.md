# Call of Juarez VR

## About this mod

Rubocopter's VR mod adds native stereo, tracked hands and physical interactions to the original 2006 western campaign. The publisher completed the campaign in v1.0.0 on PS VR2 with Sense controllers and SteamVR. This Hub installer supports the original **Steam D3D9 `CoJ.exe`**. The publisher offers an experimental GOG route separately.

## Before installing

Back up your saves, run the Steam D3D9 game flat once, and exit. This creates `Documents\call of juarez\out\Settings\Video.scr`, which the publisher needs. Start SteamVR and leave it running. Close the game before installing, updating, preparing a session or removing the mod. Unsigned VR files can trigger antivirus warnings; a missing file is only a symptom until an actual protection event is found.

The Hub downloads the **complete publisher ZIP** from GitHub, checks its layout and runs the publisher's Install/Update action. The Hub keeps the package for later session preparation and uninstall. Use the `CoJ.exe` D3D9 route for VR.

## Start in VR

**1. Use Start in VR in the Hub.** It runs the publisher's `PrepareSession` action and then starts the Steam D3D9 game. SteamVR must already be active. This preparation is required before every later play session. Avoid switching desktop focus during play; the original game can crash when it loses focus.

The publisher's `CoJ-VR.cmd` also offers resolution profiles, diagnostics, manual reload settings and recovery. Auto resolution uses SteamVR's recommended per-eye extent; you can select Preserve, percentages or Manual in the publisher menu. With an unsupported or unavailable headset extent, the selected game size is retained.

## Controls

The mod supports physical bow draw, two-handed long guns and virtual holsters. Version 1.0.0 adds manual handling profiles for more long guns, including the Winchester and Sawed-Off. Conventional reload remains selectable. Options > Game contains turn mode, cinematic mode and optional weapon guides.

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move. |
| [[Right Stick]] | Turn outside duels. |
| [[Left Grip]] | Interact. |
| [[Right Grip]] | Kick. |
| [[Left Trigger]] / [[Right Trigger]] | The game's left and right hand actions; aim and fire in the native duel. |
| [[Left Stick Click]] / [[Right Stick Click]] | Crouch / focus on Touch, Index and WMR; use the center pad click on Vive. |
| [[Reload]] | Open or close an eligible revolver for manual reload. |
| [[Free-hand Trigger]] | Hold a round at the hip, move it to the gun and release. |
| [[Right Trigger]] | Near the bowstring, press, draw back and release to fire while aiming the bow with the left hand. |
| [[Left Grip]] | Press near a supported rifle's fore-end to attach the support hand; release to detach. |
| [[Right Grip]] / [[Left Grip]] | Press freshly at the matching hip to toggle its pistol; above the matching shoulder, toggle the long weapon / bow. Release between gestures. |

Manual reload is experimental and retains ordinary handling for unsupported weapons. The publisher's guide has controller-specific details, including Sense and Vive mappings.

## Updating

Close the game before updating. The publisher preserves manual reload and explicit resolution settings when updating from prealpha.7.

## Troubleshooting

- **Setup is waiting for Video.scr.** Start the original Steam game in D3D9 mode, reach the main menu and close it. Then let setup check again.
- **Resolution did not change.** Start SteamVR with the headset connected before using Auto or a percentage profile. Choose Preserve to keep the current size.
- **Returning to flat play.** The mod patches the original D3D9 executable, game archives and display settings. Use the Hub's Uninstall Guide to restore the stock game before playing flat in the same folder.

## Support rubocopter

[Support the VR mod on Ko-fi](https://ko-fi.com/onitaku)

## Links

Publisher: https://github.com/rubocopter/call_of_juarez_vr

VR gameplay: https://www.youtube.com/watch?v=LPieKcmw3-k
