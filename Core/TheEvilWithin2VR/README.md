# The Evil Within 2 VR

## About the Game

Sebastian Castellanos enters a nightmare world to save his daughter. Talemann’s unfinished beta adds immersive VR and motion-controlled interactions.

## Before Installing

Install The Evil Within 2 from Steam. Its current default directory is `steamapps/common/TheEvilWithin2` (without spaces). This VR mod is an unfinished beta and is not guaranteed playable from start to finish.

## Installation

The Hub checks official numbered TEW2VR setups up to 1.5, skipping unavailable versions and HTML error responses. In the publisher wizard confirm the displayed game folder, choose OpenVR or OpenXR, then finish. The filename version identifies the release; the publisher EXE resource currently says 1.0 Beta.

## Starting in VR

Start the selected runtime and connect the headset, then use **Start in VR** through Steam. In OpenXR mode the publisher may rename `openvr_api.dll` to `.bak`; the missing OpenVR DLL is expected for this route.

## Controls

| Button | Action |
| --- | --- |
| [[Left Trigger]] + [[Right Trigger]] | Hold 2 seconds: pause menu |
| [[Left Trigger]] | Tap: flashlight |
| [[Left Trigger]] + [[Right Stick]] | D-pad |
| [[Y]] + [[Right Stick]] | Inventory wheel |
| [[Left Trigger]] + [[A]] | Grab bottle / throwable |
| [[Left Trigger]] + [[B]] | Take or put away syringe |
| [[Left Trigger]] + [[Y]] | Show / hide the mod menu |

## Troubleshooting

**Progression or interactions are unfinished** — The modder explicitly labels this an unfinished beta.

- Check the publisher’s issue list before replaying a broken section.
- Attach tew2vr/tew2vr.log from the selected game folder when reporting the problem.

[Source / support](https://talemann-vr.com/TEW2/info.html)

**OpenXR reports no headset** — The loaded mod could create a VirtualDesktopXR instance but xrGetSystem returned XR_ERROR_FORM_FACTOR_UNAVAILABLE during the local test.

- Connect the headset to the selected PC runtime before starting the game.
- For Virtual Desktop, connect to this PC and enter VR streaming, then restart the game.
- openvr_api.dll may be renamed to .bak in OpenXR mode; that alone does not mean the installation is broken.

[Source / support](https://talemann-vr.com/TEW2/instructions.html)

## Uninstall Guide

Use **Uninstall now**. The publisher restores its original-file changes; game saves and your VR settings are kept.

## Links

- [Mod / publisher](https://talemann-vr.com/TEW2/index.html)
- [Download / releases](https://talemann-vr.com/TEW2/index.html)
- [VR Gameplay](https://www.youtube.com/watch?v=L6FvUvQ1WGU)
- [Flat2VR Modding invite](https://discord.gg/flat2vr)
- [Game discussion / support](https://discord.com/channels/747967102895390741/1561039015162150942)
