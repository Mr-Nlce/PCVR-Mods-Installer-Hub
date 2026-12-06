# Kingdoms of Amalur: Re-Reckoning VR

## About this mod

Mark-mon's OpenXR mod renders each eye through the game's own renderer, adds head tracking and places the HUD and menus on separate panels. Play seated or standing with the game's normal controller inputs.

## Before you start

- Use the Steam release of **Re-Reckoning**. The publisher lists game build `cs:15032` for this release.
- Start the active OpenXR runtime. The game and headset need to use the same GPU. Optional foveated rendering requires compatible NVIDIA hardware.

## Start in VR

Choose **Start in VR** in the Hub. Steam launches `koa.exe` and the mod starts `AmalurVR_XrHost.exe` for the headset session.

## Switch between flat and VR

Close the game, choose **Switch to Flat**, then launch through Steam to restore the normal desktop resolution. To play in VR again, close the game and choose **Switch to VR** before starting it.

## Controls

| Button | Action |
|---|---|
| [[View]] + [[Right Stick Click]] | Recenter the view |
| [[View]] + [[Left Stick Click]] | Toggle fixed and head-following HUD |
| Hold [[Left Stick Click]] + [[Right Stick Click]], or press [[Insert]] | Open the VR settings menu |
| [[D-Pad]] or [[Left Stick]] | Navigate the menu and adjust settings |
| [[A]] | Toggle or apply the selected option |
| [[Y]] | Restore the value from startup |
| [[Left Bumper]] / [[Right Bumper]] | Change the settings page |
| [[B]] | Close the menu and save |
| [[F11]] | Save a diagnostic frame |

## Troubleshooting

- **The game renders in mono.** Check the Steam game build and `AmalurVR\amalurvr.log` for a signature mismatch. For headset and session problems, also check `AmalurVR\xrhost.log`.
- **Another mod uses the same loader.** The publisher supports installing its loader as `winmm.dll` instead. Use a separate copy or follow the publisher's chainloading instructions to keep both mods active.
- **Objects pop in at the sides.** This can happen when turning beyond the original game's view. The VR settings include the underlying game field of view.

https://github.com/mark-mon/KoA-ReReckoning-VR
