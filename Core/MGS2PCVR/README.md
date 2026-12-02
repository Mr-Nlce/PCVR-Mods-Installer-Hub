# Metal Gear Solid 2 VR

[Flat2VR Modding invite](https://discord.gg/flat2vr) · [MGS2 VR thread](https://discord.com/channels/747967102895390741/1554182970724716584) · [VR Gameplay](https://youtu.be/FrlokX3310A?t=3)

## About the Game
Snake infiltrates a tanker before Raiden takes on Big Shell in a stealth action adventure.

## Important
Untested Hub installer. Requires your own Steam **Master Collection Version**, not the older Substance PC port. Launch it once without the mod first. OpenXR; the author supports PS VR2 and Quest 3 PC VR. **Tanker is the focus. Plant/Raiden does not yet support a complete VR playthrough.**

## Installation
The Hub locates MGS2 (you can paste/drop its folder or METAL GEAR SOLID2.exe), downloads the current stable MGS2-PCVR and MGSHDFix, and installs their files beside the game EXE. It then opens the MGSHDFix Config Tool after confirmation. Choose **Save and Exit**. That tool creates plugins/MGSHDFix.settings, which the dependency needs to load. The file is generated locally and is not expected in the download ZIP; updates and removal preserve it. For 4K set 3840 x 2160 there; in the Steam game launcher set Internal Resolution and Internal Upscaling to Default / Original. Launch through Steam using Start in VR.

MGSHDFix is required for the default Two Eye renderer. Its old d3d11.dll proxy must be removed; setup explains this before asking for confirmation. Calibration, favourites and existing settings are kept. To apply fresh defaults to an old dg_hook.on, rename that file before repair. AER remains available via Home > VR Rendering if stereo surfaces flicker.

Version 0.6.3 fixes Two Eye rendering remaining on WAITING with SteamVR and NVIDIA. The author checked this at the desktop and in a simulator; SteamVR hardware confirmation is still requested. On Steam Frame, close the game and add `vr_fov_symmetric=1` to dg_hook.on if the view zooms when turning your head. A user confirmed that setting fixes the zoom in Mono and Stereo. Try Two Eye with MGSHDFix; distorted AER stereo in the right eye remains open. Use Home > View > MONO if stereo remains distorted. The 0.6.2 and 0.6.3 updates replace dg_hook.asi; existing settings, calibration and favourites remain usable.

## Controls
Quest default right-handed layout; PS VR2 mappings can differ through SteamVR.

| Button | Action |
| --- | --- |
| [[Left stick]] | Move; up/down on ladders when engaged |
| [[Right stick]] | Turn; camera zoom when using the photo camera |
| [[Right A]] | Switch VR / Third Person during gameplay |
| [[Right B]] | Posture / crouch action |
| [[Left X]] | Interact: doors, handles and contextual actions; hold where the interaction requires it |
| [[Hold left Y]] | Recenter your view |
| [[Left Menu]] | Start / pause |
| [[Right trigger]] | Weapon action; pistols follow their aim / fire / release behavior |
| [[Left trigger]] | Melee / contextual choke action |
| [[Left grip]] | Contextual grab / hold |
| [[Right grip, with the right hand near the right ear]] | Codec; move the hand into position before pressing the grip |
| [[Right Trigger]] + [[B]] | Unarmed: save both wrist alignments; armed: calibrate weapon aim |
| [[Right stick click]] | Weapon selection radial |
| [[Left stick click]] | Item selection radial |
| [[Left hand on the front of a rifle, or under a pistol grip]] | Two-handed grip; move the hands apart to let go |
| [[Left hand to the magazine well of an empty weapon]] | Reload; a blue magazine hint marks the spot on rifles, pistol magazines go in from below |
| [[Left hand on the M9 slide, pull back]] | Work the slide |
| [[Raise the PSG-1 scope to your eye]] | Look through the scope; hold right / left grip to zoom in / out |
| [[Raise the Scope or Camera to your eye (Raiden / Snake)]] | Look through it; right grip zooms in, left grip zooms out; with the Camera, the right trigger takes a photo |
| [[Hold right grip with the Nikita or Stinger]] | Weapon sight; release to return |
| [[Left grip, with the left hand near the left ear]] | Thermal goggles on/off (experimental, when owned) |
| [[Swing the right hand with the HF blade (VR)]] | Slash (across / up / down) or stab (thrust forward); no button needed |
| [[Left hand on the HF blade + hold left grip]] | Block |
| [[Point at a menu entry, then right trigger]] | Select it (OPTIONS, main menu, LOAD) |

Radials: center the stick, release triggers, hold the relevant stick click and point the same stick at an entry. Confirm with that controller's trigger or release the stick click. The opposite trigger cancels. Return to center and release controls before reopening.

## Troubleshooting
- No image: connect PC VR, select the correct OpenXR runtime and check that dg_hook.asi, dg_hook.on, dg_present.on and dg_xr.on are beside METAL GEAR SOLID2.exe. The .on files must not end in .txt.
- Controller input stops: close the SteamVR dashboard/overlays. Check logs/dg_hook.log for `xr: input focus lost` and controller profile entries.
- Cameras, hanging and first-person lockers: switch to Third Person with [[A]], then return to VR afterward.
- VR stops after an hour: check dg_hook.on for `seconds=0`.
- Plant support and new manual reload interactions remain incomplete. Do not expect a full campaign in VR.

## Updates and removal
The installer resolves current stable releases. Existing settings, dg_hand_calibration.bin and dg_favorites.dat are preserved. Use the Hub's uninstall action to remove its installed payload; saved games and modified user settings remain. Shared loaders used by another mod should be retained; use separate game copies for conflicting injectors.

## Sources and support
[MGS2-PCVR](https://github.com/Shiffo0/MGS2-PCVR) · [Releases](https://github.com/Shiffo0/MGS2-PCVR/releases) · [Report an issue](https://github.com/Shiffo0/MGS2-PCVR/issues) · [MGSHDFix](https://github.com/ShizCalev/MGSHDFix)

Unofficial fan mod by Shiffo0, not endorsed by Konami. No author donation page was linked in the checked mod README/release.
