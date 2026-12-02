# Black Mesa VR

## About the Game

Black Mesa reimagines the original Half-Life journey through the research
facility and Xen. This VR setup also supports the separate Blue Shift campaign
when that campaign is installed.

This installs the current stable Black Mesa VR release by
Hochgeschwindigkeitsrennfahrer into the Steam version of Black Mesa. It adds
true stereo rendering, OpenXR, roomscale and 6DOF motion controls. The setup
backs up replaced files, keeps your VR configuration during updates and adds
the required `exec bmvr` line without replacing the rest of `autoexec.cfg`.

The release auto-updates from the author's stable GitHub channel. The Hub does
not contain or redistribute the VR mod archive.

The author can replace the file behind a release label such as `bugfixes`.
The Hub therefore records the selected file's full UTC upload timestamp and
uses the same source when checking for updates. A normal install or update
establishes this precise tracking without resetting your settings. Older
opaque labels remain historical information; the Hub does not invent a file
timestamp for them. Recognized older Hub labels such as `multicore-2026-09-08`
and `bugfixes` offer Update so setup can establish the current file receipt.

Failed updates restore the preceding runtime, launch links and protected
originals. The existing ownership record remains compatible with removal.

## VR features

The current stable mod supports the default Steam branch, the complete
campaign and Blue Shift. It includes two-handed weapon grips, configurable
grab gestures and dynamic holsters, physical reloading and ladders,
physical crouching, a seated height offset, subtitles and Steam Frame controller
bindings. Physical weapon interactions and ladders are enabled by default and
can be adjusted separately in the VR settings panel.

Hold [[Y]] for about half a second, or select VR SETTINGS in the pause menu,
to open General, Hands & Weapons, Gestures, Controls,
Graphics and Debug. Most settings apply immediately and save to `VR\config.txt`.
The optional weapon-wheel settings gear is disabled by default.
The exact newest changes are available in the collapsible publisher changelog.

## Start Black Mesa

Close the game during installation. Afterwards use Start in VR in the Hub,
the Steam entry, or the Black Mesa VR desktop shortcut. All Hub launch
routes use Steam and include the required `-oldgameui` option. The newer menu
can appear upside-down and leave a black world after loading.

Use the default Steam branch, with Steam Input disabled. On Linux, use the
Windows game through Proton. The current mod uses OpenXR; legacy OpenVR files
are unused, and renaming `sourcevr.dll` is no longer part of installation.

If the game's Video menu still reports Direct3D 9, add `-enabledxvk` to
Black Mesa's Steam launch options. It is a fallback, not required for everyone.

## Start Black Mesa: Blue Shift

The same VR installation supports Black Mesa: Blue Shift. Install Blue Shift
from its [Steam Workshop page](https://steamcommunity.com/sharedfiles/filedetails/?id=2424633574)
so its `bshift` folder sits inside the Black Mesa folder, then run this setup
again. The detail page will show separate Black Mesa and Blue Shift
start buttons, and setup adds a Black Mesa Blue Shift VR desktop shortcut.
The Blue Shift route starts through Steam with `-game bshift`; Calhoun keeps
bare hands and receives the blue weapon-wheel and wrist-HUD theme.

## OpenXR runtime

- Quest with Virtual Desktop: select VDXR in Streamer Options. Selecting
  SteamVR there inverts the world.
- Quest with Meta Link: use the Oculus OpenXR runtime.
- Steam Link and native SteamVR headsets: make SteamVR the active OpenXR
  runtime before launch.

Use one OpenXR compositor. Leaving the Oculus runtime active while SteamVR is
also running can create a waiting room and a second compositor.

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move. |
| [[Right Stick]] | Snap or smooth turn. |
| [[Right Trigger]] | Attack. |
| [[Left Trigger]] | Use. |
| [[Left Grip]] | Hold a weapon with both hands; squeeze in a configured body zone for its gesture. |
| [[A]] | Reload; confirm in VR menus. |
| [[B]] | Alternate fire; go back in VR menus. |
| [[X]] | Previous weapon. |
| [[Y]] | Pause; hold for the VR settings panel. |
| [[Left Stick Click]] | Toggle sprint. |
| [[Right Stick Up]] | Jump. |
| [[Right Stick Down]] | Crouch; hold or toggle is configurable. |
| [[Right Stick Click]] | Tap to toggle bare hands; hold for the weapon menu. |
| [[Right Grip]] | Flashlight. |

In VR menus, point with a controller and use [[Right Trigger]]. [[A]] confirms
and [[B]] goes back.

## Settings and performance

VR rendering and input settings live in `VR\config.txt`; weapon offsets live
in `VR\viewmodel_offsets.txt`. Setup preserves both. The publisher no longer
ships `VR\config.txt`, and its absence before you change settings is normal.
Defaults are built into the mod. The VR panel writes only your changes, while
`VR\config.example.txt` documents file-only options and is never loaded itself.
On first launch, the mod migrates older settings while keeping your changes.
Render-scale changes need
a restart. If old Quest offsets pull weapons too far back, reset that weapon
with [[Numpad 0]].

Open and complex scenes can be demanding. Lower shadow and light quality first.
Foveated rendering falls back to fixed foveation without eye tracking. The author
recommends MSAA 2x when the GPU has headroom and keeping FXAA enabled alongside it.
The first launch after an update recompiles shaders and may hitch temporarily.

## Known issues and troubleshooting

- No `bmvr_log.txt` beside `bms.exe`: verify the mod's `d3d9.dll` is present in
  the game root, `bin` and `bin\thirdparty\dxvk-windows-x86`. Steam verification
  can restore the game's own loader there; run the Hub installer again afterwards.
- Start addons directly, using the dedicated Blue Shift button in the Hub.
  Switching addons from the game's newer menu can cause very slow menus or a crash.
- Subtitle size and height may use defaults while intro titles share the screen.
  Underwater hand rendering and climbing ladders fully underwater have limitations;
  use the stick or grab a ladder near the surface if physical climbing fails.
- For visual glitches, attach the new session's `bmvr_log.txt` and use
  Debug > Capture debug frame while the issue is visible.

## Flat / VR switching

Use the VR / Flat switch on this page for temporary flat play. It parks all
three required VR loaders together and can restore them without reinstalling.

