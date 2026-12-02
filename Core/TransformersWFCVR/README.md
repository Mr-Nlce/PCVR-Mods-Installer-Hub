# Transformers: War for Cybertron VR

## About the Game

Fight through Cybertron as an Autobot or Decepticon, changing between robot and vehicle forms. liper76's OpenXR mod adds a first-person stereo view, tracked hands, two-handed aiming, physical interactions and a floating HUD.

## Requirements

- Your own Windows game, from an existing Steam library or retail installation. The Hub does not supply the game. Select the root containing Binaries/TWFC.exe.
- Windows 10/11 and a working **32-bit OpenXR runtime**. This is a 32-bit game, even on 64-bit Windows. The publisher has tested Virtual Desktop with Quest controllers; other hardware has open compatibility reports.
- Connect the headset and start its intended runtime before playing. Keep Steam open and logged in for a Steam copy.

The Hub's **Solid** power tier is an estimate for stereo UE3 rendering through dgVoodoo, not a measured minimum. Headset resolution and refresh rate affect performance.

## Install, update and remove

1. Launch this installer. It searches Steam libraries and common retail folders. You can also paste or drop the game root or Binaries/TWFC.exe.
2. Read the selected path and confirm with Enter. The Hub downloads the current official publisher setup and runs its supported installation command. Protected folders may require Windows administrator permission.
3. The publisher creates BinariesVR beside Binaries and copies the needed game EXE/DLLs into that VR folder. The original Binaries folder remains available for flat play. Existing twfcvr.ini settings are retained.
4. Use **Start in VR** in the Hub. It starts BinariesVR/TWFC.exe with BinariesVR as its working directory, matching the publisher's Launch VR.bat. Starting the original game through Steam normally starts flat play.

Run the installer again to update. **Uninstall now** invokes the publisher removal command for this game. The Hub retains twfcvr.ini; original game data and saves are kept. The publisher may remove its own desktop shortcut. A manually installed classic mode is separate and is not managed by this entry.

The Steam setup writes BinariesVR/steam_appid.txt. Its Steam DRM executable is kept intact; do not apply an LAA patch to that executable. The publisher's memory fixes handle the Steam build's smaller address space.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move; navigate settings vertically or change the selected value horizontally |
| [[Right Stick]] | Turn; up/down changes weapon; scroll the VR settings list |
| [[Left Stick Click]] | Transform between robot and vehicle |
| [[Right Stick Click]] | Secondary ability while held |
| [[Right Trigger]] | Fire; select a setting with the pointer |
| [[Left Trigger]] | Aim or weapon secondary action; vehicle boost |
| [[A]] | Jump; confirm a setting |
| [[B]] | Tap for the primary ability; hold briefly for the weapon wheel, point and release; hold in a vehicle to change its weapon |
| [[X]] | Reload or interact |
| [[Y]] | Throw a grenade; on the weapon setup page, return to settings |
| [[Left Grip]] | Support the front of the gun for two-handed aiming |
| [[Left Grip]] or [[Right Grip]] | A free hand can grab an item, use a control or take a grenade from the belt |
| [[Left Grip]] + [[Left Trigger]] | Hold a grenade from the belt, arm it with the trigger, then release the grip during a throwing motion |
| [[Left Menu]] | Tap to pause; hold about 1.5 seconds in gameplay for VR settings |
| [[Left Menu]] + [[A]] | Open VR settings while holding the menu button |
| [[Left Stick Click]] + [[Right Stick Click]] | Hold together about 0.8 seconds in gameplay as an alternative settings shortcut |
| [[F2]] | Open or close VR settings with the game focused |
| [[Esc]] | Pause; leave the settings menu |

Select a melee weapon in the weapon wheel, then swing the hand holding it into an enemy. Menus and movies use a virtual screen. Weapon alignment, grab zones, vehicle camera and language can be adjusted inside the headset. Settings are saved in BinariesVR/twfcvr.ini. See the publisher's full guide for the optional older input layout and detailed physical interactions.

## Troubleshooting

- **No image in the headset:** confirm that you launched the BinariesVR copy and that the intended 32-bit OpenXR runtime can see the connected headset. Read BinariesVR/twfcvr.log. [Hardware startup report](https://github.com/liper76/TWFC-VR/issues/2).
- **Runtime choice or startup failure:** the current mod tries available 32-bit runtimes automatically and records `runtime choice` in its log. Registry edits are no longer required. Run the game and Hub normally, without administrator mode: Windows' OpenXR loader can otherwise ignore the selected runtime. Setup alone may request elevation for a protected install folder.
- **Steam application-load error:** keep Steam running and logged in. Reinstall this entry so the publisher restores steam_appid.txt in BinariesVR. Do not move just the EXE away from the other VR files.
- **Memory errors or stutter after several minutes:** update to the current release. The publisher introduced Steam memory-budget fixes in [1.0.5](https://github.com/liper76/TWFC-VR/releases/tag/v1.0.5). Reduce VR resolution if memory pressure remains; Steam's 32-bit DRM build cannot use the ordinary LAA patch.
- **Forward movement slows near the stick's upper edge:** update the mod, then adjust **Stick full-speed threshold (outer)** in VR settings. This addresses a [reported controller issue fixed in 1.0.7](https://github.com/liper76/TWFC-VR/issues/6). Disconnect a conflicting physical or emulated gamepad while testing.
- **Missing files after setup:** check the selected folder, publisher output and the Hub installer log. Setup offers a targeted recovery path; a missing file by itself does not prove antivirus quarantine.

When asking for help, include the mod version, game edition, headset, connection method, runtime and BinariesVR/twfcvr.log. The modder asks for reproducible game/mod problems in the [GitHub issue tracker](https://github.com/liper76/TWFC-VR/issues). Use the Hub's **Provide feedback** action for this Untested installer and attach its generated test-result TXT.

## Links

[VR mod and current releases](https://github.com/liper76/TWFC-VR/releases) · [Publisher guide](https://github.com/liper76/TWFC-VR/blob/main/VR%20mod%20-%20instructions.txt) · [Flat2VR Modding invite](https://discord.gg/flat2vr) · [Game thread](https://discord.com/channels/747967102895390741/1566705943746453544) · [VR Gameplay](https://youtu.be/wZ-C8ut3Yxk?t=342)
