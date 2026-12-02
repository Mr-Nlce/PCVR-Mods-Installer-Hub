# Ghost Recon Wildlands VR

**GRW-XR** by Firejumper93 is an experimental native OpenXR conversion for
Ghost Recon Wildlands. It uses the game's own D3D11 renderer for head-tracked
stereo, adds a true first-person camera and lets the weapon follow the right
controller. The game itself is not modified; the hook is a recoverable
`dxgi.dll` proxy beside `GRW.exe`.

## Current release and game compatibility

GRW-XR **v0.30.0** adds manual magazine reloads, weapons on body holsters and a support-hand grip. The current route downloads the newest compatible publisher release; its older direct fallback is v0.20.5. The separate Build 24821571 depot remains pinned to v0.11.1. The controls and limitations below describe current 0.30.0; an older fallback or Depot has its own release's controls. [0.30.0 notes](https://github.com/Firejumper93/GhostReconWildlandsVR/releases/tag/v0.30.0)

**Current 0.30.0: singleplayer only. Co-op is broken:** the view, body or weapon can attach to the other player. The HUD may be cut off or doubled; turn the game's crosshair off and aim with the sights. A new release is needed to address these limits.

If the game opens to a black screen and closes, disable the Ubisoft Connect in-game overlay. The publisher has reproduced a first-frame freeze with it. Disable the Steam overlay as well when troubleshooting; the mod's `install.bat` warns about these settings without changing them.

The installer therefore offers two independent routes:

- **Current:** the normal Steam or Ubisoft Connect installation plus the newest
  GRW-XR prerelease. The mod checks the executable it recognizes and stays flat on unsupported game builds.
- **Build 24821571:** a separate Steam depot copy of the last verified game
  build plus pinned GRW-XR v0.11.1. The normal Steam folder is not overwritten.
  This route contains the English or German base campaign; paid DLC depots are
  not part of the Hub download.

If Steam still has build 24821571 locally, setup can verify `GRW.exe` and clone
that complete installation into the separate route. Otherwise it guides you
through the pinned Steam Console downloads. The depot needs roughly 62.3 GiB
of downloads and about 77.3 GiB once assembled.

## Current capabilities and limits

- Fullscreen head-tracked side-by-side stereo with configurable
  field of view.
- True first person follows standing, crouching and prone; the local head is
  hidden in the current build.
- The weapon pose follows the right controller and supports a two-hand hold.
- Magnified scopes use a comfortable overlay and current shots pass through it
  correctly.
- Manual reload: tap [[B]] to eject a magazine, take a fresh one with [[Left Grip]] from the upper-left chest and seat it in the weapon. There is no charging-handle step yet.
- Shots follow the tracked weapon's muzzle. Raise a scope to the right eye for magnification; aiming is still being tuned.
- Wide-angle edges, vehicles and some body presentation remain experimental.

## Singleplayer and version limits

Use current 0.30.0 in singleplayer. Do not enter PvP or public matchmaking with the proxy installed. Older releases permitted private co-op experimentally; that does not make current 0.30.0 co-op safe or functional.

## Before launching

- Put the headset on and make the intended OpenXR runtime active before the game
  reaches its first rendered frame.
- Disable Asynchronous Spacewarp and FSR while establishing a stable baseline.
- Leave the game windowed; the mod prevents exclusive fullscreen because that
  path can black-screen a lower-resolution desktop.
- Turn motion blur off. Start with conservative supersampling and SMAA.

For the pinned route, start **Ghost Recon Wildlands VR 24821571** from the
desktop shortcut or `Start Ghost Recon Wildlands VR Depot.bat`. Steam and
Ubisoft Connect must both be running and signed in. The launcher supplies the
normal Steam-mode argument while keeping the historical files outside Steam's
automatically updated game folder. Because Wildlands authenticates online, a
future Ubisoft backend change can still make an old client unusable even when
its local files remain intact.

## Useful controls

| Button | Action |
|---|---|
| [[B]] tap | Eject the weapon magazine |
| [[Left Grip]] at upper-left chest | Take a fresh magazine; push it into the magazine well |
| [[Left Grip]] at the handguard | Hold the weapon with the support hand until released |
| [[Grip]] at either shoulder / right hip | Draw a main weapon / pistol |
| [[Grip]] outside the left thigh | Take a grenade |
| [[X]] hold | Interact |
| [[Left Menu]] hold about one second | Recenter and reset standing height |
| [[Left Stick Click]] | Sprint |
| [[Right Grip]] + [[A]] | Change shoulder |
| [[Right Grip]] + [[B]] | Use binoculars |
| [[Right Grip]] + [[X]] | Toggle night vision |
| [[F1]] | Open or close the controller-driven settings panel |
| [[F2]] | Toggle first person and recenter |
| [[Home]] | Recenter the view |
| [[Numpad .]] | Toggle 1:1 head aim |
| [[Numpad /]] / [[Numpad *]] | Make the world larger / smaller |
| [[Insert]] | Cycle the live-tuning setting |
| [[Page Up]] / [[Page Down]] | Raise / lower that setting |
| [[Delete]] | Reset that setting |
| [[End]] | Start the guided test run |

[[Numpad 0]] through [[Numpad 9]] load complete preset files from
`GRWVR\presets`; an accidental press can therefore change several settings at
once. The live configuration is `GRWVR\grwxr.cfg`.

## Logs and troubleshooting

Never use TAA: choose SMAA or Off. Below roughly 70 FPS, runtime reprojection can make the body and weapon jitter; lower render resolution or graphics quality. The first seconds after loading can look doubled while the second-eye camera starts. Recenter if the aircraft entry camera sits wrong.


Run `GRWVR\Collect-Logs.bat` and include its ZIP in a report. A log ending in
`no headset available` means the runtime had no awake headset when VR was
created. A `camera: 0 matches` result usually means a new game executable needs
a matching mod update. If the game hangs even with the Hub's Flat / VR switch
set to Flat, investigate Ubisoft Connect rather than the VR proxy.

## Updates and removal

The Current installer obtains the newest GitHub prerelease. The Build 24821571
route always uses GRW-XR v0.11.1 and never resolves a newer mod into that pinned
game copy. Both preserve an existing `grwxr.cfg`, record their own path and
install version, and keep file ownership recoverable. The Flat / VR switch
parks only the proxy.

**Uninstall now** asks which route to change when both coexist. It removes only
unchanged Hub-owned files and restores any previous proxy without touching
saves or unrelated files. Removing GRW-XR from the depot does not delete its
large historical game-data copy; delete that dedicated folder manually only
when you no longer want it.

## Credits

- GRW-XR: https://github.com/Firejumper93/GhostReconWildlandsVR
- Built with OpenXR and work derived from the credited open-source VR projects.
- Ghost Recon Wildlands belongs to Ubisoft; this community project is not
  affiliated with or supported by Ubisoft.

*Sync up, Ghosts - Bolivia in stereo.*
