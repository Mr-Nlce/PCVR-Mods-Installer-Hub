# Dying Light VR

## About the Game

Climb roofs, cross Harran and fight through a city that gets more dangerous after sunset. Bymodify-ux's native OpenXR mod adds stereo VR, motion controls, roomscale movement, physical melee and manual reloads.

## Setup

1. Install the original **Dying Light** from Steam or Epic outside `Program Files`. The publisher lists Dying Light Enhanced Edition as its target.
2. In the Hub, select **Install VR** and confirm the game folder. When the official launcher opens, choose **Check for updates**, then **Install** or **Update**. Select **VR** if the launcher shows **Flatscreen**. Close it when the installation is complete.
3. Connect your headset and set the active OpenXR runtime. Choose **Start in VR** in the Hub, then **Launch in VR** in the official launcher. Follow the standing or seated arm calibration in-game.

The official launcher also manages VR Comfort, graphics and switching back to flatscreen. Mod release notes are available from the Hub's GitHub release panel.

Version 1.06 adds physical container opening and lets you carry loot in either hand. Move an item over your shoulder to put it in the backpack. Locked containers still use the game's lockpicking prompt. [Publisher release notes](https://github.com/bymodify-ux/Dying-Light-VR/releases/tag/v1.06)

## Current 1.08

Carry gas canisters, crates and bricks by holding either grip; release it to throw while keeping a weapon in the other hand. **Open chests and trunks by hand** must be enabled. The author confirmed gas canisters; crates and brick piles still need wider testing. The normal interact/fire buttons no longer pick up or throw these props.

This release also fixes glass-door drinks fridges, restores the quarantine-zone acceptance card when the HUD is hidden, and removes a wrist-HUD readback that could stall AMD GPUs. For persistent shaking after loading, use the publisher launcher's **Support > Collect logs** and include the generated ZIP; a recent user report is still under investigation. [1.08 notes](https://github.com/bymodify-ux/Dying-Light-VR/releases/tag/v1.08).

## Controls

Default Quest / Touch layout. Index uses [[Left A]] for [[X]], [[Left B]] for [[Y]] and [[Left Trackpad Press]] for [[Menu]].

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Left Stick Click]] | Toggle sprint |
| [[Left Trigger]] | Use the equipped utility item |
| [[Left Grip]] | Tackle while sprinting, use a holster or grip a two-handed weapon |
| [[X]] | Interact or loot. Hold for Survivor Sense; carryable canisters, crates and bricks use [[Grip]] |
| [[Y]] (hold) | Repair the weapon |
| [[Menu]] | Inventory or map. Hold to pause |
| [[Right Stick]] left or right | Turn |
| [[Right Stick Click]] | Kick |
| [[Right Trigger]] | Fire or use the equipped item |
| [[Left Grip]] or [[Right Grip]] at a carryable prop | Hold to pick up; release with a hand swing to throw |
| [[Right Grip]] | Use a holster |
| [[A]] | Jump or climb |
| [[B]] | Crouch or slide. Hold to refit your hands |
| [[Meta / Oculus Button]] (hold) | Recenter |
| [[Left Stick Click]] + [[Right Stick Click]] (hold two seconds) | Open the VR mod menu |

Swing weapons by hand and reload with your left hand. Retrieve ammo at the left hip, healing at the left chest and the flashlight near your head. Change bindings or holster positions in the mod menu.

## Linux and Proton

If the official launcher is in **VR** mode but the game opens on the monitor only, first verify that SteamVR is ready. A community test with native Steam, GE-Proton10-34 and mod 1.02 found that Wine could load its built-in XInput library ahead of the mod proxy. The report documents an `xinput1_3` override scoped to `DyingLightGame.exe`. [Proton test and workaround](https://github.com/bymodify-ux/Dying-Light-VR/issues/9)

## AFW and controller troubleshooting

If an eye briefly smears or foliage looks unusually grainy during head turns, check the installed version. Version 1.065 contains fixes in the AFW and DLSS/DLAA paths. If you still see it, send the mod log with your AFW and upscaler setting. The author requested logs from affected configurations to confirm the fixes. [1.065 notes](https://github.com/bymodify-ux/Dying-Light-VR/releases/tag/v1.065)

For Steam Frame, a [community report](https://github.com/bymodify-ux/Dying-Light-VR/issues/5) found that the recommended controller mapping corrected the buttons on one setup. If it persists, include your store edition, mod version and chosen binding.
