# Left 4 Dead 2 VR

## About the Game

Left 4 Dead 2 is Valve's cooperative zombie shooter. L4D2VR adds stereo VR,
tracked aiming and motion controls to the existing Steam game.

Mod: L4D2VR (auto-updates to latest)
Author: keyou91
More info: https://github.com/keyou91/l4d2vr

## What this installer does

1. Guides you through first launch and the publisher's VR settings guidance
2. Copies the required Steam launch parameters to your clipboard
3. Opens Steam game properties so you can paste them in
4. Queries the GitHub API for the latest L4D2VR release and installs it directly into your game folder. The author sometimes replaces the ZIP under an existing tag without a version bump, so re-running the installer will always pick up the newest build.
5. Explains the current publisher's in-game VR Config Menu

You can paste the game folder or drag `left4dead2.exe` into the path prompt.
Updates keep your VR settings, personal haptics configuration and the Hub's Flat mode.

## Alternative: Steam Workshop (auto-updates)

The mod is now also on the Steam Workshop, which keeps it updated
automatically whenever the author publishes a new version:
https://steamcommunity.com/sharedfiles/filedetails/?id=3724995607

Note this is not fully automatic - after subscribing you still do a
one-time manual step:
1. Subscribe, then launch the game once (Start in VR in the Hub works) and let the download finish
2. Find the file at `left4dead2\addons\workshop\3724995607.vpk` in your
   game folder
3. Rename its extension from `.vpk` to `.zip`, open it, and extract all
   contents into your game root directory

This installer instead pulls the same build straight from the author's
GitHub and unpacks it for you, so you don't have to do the rename/extract
by hand - but the Workshop is the better choice if you want hands-off
updates. Either way it's the same mod by the same author.

## Video Settings

Enable multicore rendering and anti-aliasing in the VR Config Menu in a level,
not in the game's video settings menu. Use the normal DirectX 9 game launch,
not Steam's Vulkan option or `-vulkan`. The bundled DXVK needs Vulkan 1.3 support
and a current graphics driver.

## Steam Launch Parameters

```
-insecure -heapsize 524288 -processheap -high -novid -windowed
```

## Controls

| Button | Action |
|---|---|
| [[Left Stick]] | Move. |
| [[Left Stick Click]] | Recenter. |
| [[Left Grip]] | Reload. |
| [[Left Trigger]] | Bash. |
| [[Left A]] | Unused by default. |
| [[Left B]] | Open menu. |
| [[Right Stick]] up/down | Switch between weapons and medpacks. |
| [[Right Stick]] left/right | Turn the camera. |
| [[Right Stick Click]] | Toggle flashlight. |
| [[Right Grip]] | Crouch. |
| [[Right Trigger]] | Fire or strike. |
| [[Right A]] | Jump. |
| [[Right B]] | Grab objects; open or close doors. |

## Turning VR off
Two ways, and they are not equivalent:

- Launch option `-nohmd` - the game starts flat and keeps DXVK. This is
  the author's preferred route and the better one for a quick flat session.
- Park `d3d9.dll` (the Hub's Flat/VR button does this). It also turns VR off,
  but that file is DXVK - parking it drops the Vulkan translation layer with
  it, along with its shader-stutter and frame-pacing work. The author says he
  would keep the file for that reason alone.

Either way, the mod hides the crosshair, so type `crosshair 1` in the console to
get it back.

## New in v0.7.9 - v0.8.1
- Manual throwing. Press the trigger to enter throwing mode with a throwable,
  cola bottle or map item; release to throw by your controller's swing. Use +
  trigger throws weapons and consumables too, without arming a throwable.
- Object pull. Aim at an item in range, and when its outline lights up, hold
  grip and pull back. Keep holding, or press grip again, to take it into your hand.
- First-person body and arm IK - VR players can see each other's body and hand
  movement. Arms are rendered by default and the SteamVR gloves are off; if you
  would rather not see the arms, enable the cropped native viewmodel arms.
- `vrconfig` in the console, or just [[F8]], opens the settings panel - you no
  longer have to go through the pause menu.
- Separate grab / reload input. With it on, grip only enters two-handed mode
  and reload grabbing goes on the trigger (which must be bound to Reload, Crouch,
  Jump or SecondaryAttack).
- DXVK async pipeline and shader compilation cut the stutter that shader
  compilation used to cause, plus a low-latency mode for input lag. Full ReShade
  support needs the add-on version of ReShade.
- A HUD that stays hidden if you want it, no longer triggered by an action.
- v0.8.1 fixes the first-person body not following the headset, arm IK distortion,
  and a reset-settings button that did nothing.

## Updates V.0.8.2 and V0.8.3

V.0.8.2 added optional frame generation, an aim line and
crosshair, and quicker cache reclamation. It fixes muzzle alignment, forward
ladder climbing, manual-reload interruption, and some shadow and water problems.
Two-handed grip works without enabling manual reload. VR hands, manual reload,
object pull and manual throwing are now on by default. The archive's internal
`manifest.json` calls that build 1.1.7. V0.8.3 fixes the problem introduced by
the latest game update and identifies itself internally as 1.1.8. The Hub
tracks the actual GitHub asset timestamp because a ZIP can be replaced under
the same tag.

If the game reports "Failed to create D3D device", update your graphics driver,
check Vulkan 1.3 support and remove forced `-w`, `-h`, fullscreen or refresh-rate
launch options. The publisher recommends trying windowed/default settings.

## Notes

- Start SteamVR before launching Left 4 Dead 2
- Aim controller Up/Down to show the HUD

## Framerate locked to half refresh?

If L4D2VR feels stuck at half your refresh rate (90Hz -> 45 FPS, 120Hz ->
60 FPS), your VR runtime or streaming app has probably enabled motion
smoothing / reprojection. Try turning it off:
- SteamVR / Index / Vive: Motion Smoothing
- Meta Quest Link / Air Link: ASW (Asynchronous SpaceWarp)
- Virtual Desktop: SSW (Synchronous Spacewarp)

The feature has a different name in each runtime, so check your own.

>>> No Mercy. Dead Center. Now in VR. Good luck, Survivor!
