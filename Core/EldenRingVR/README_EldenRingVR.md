# Elden Ring VR — Motion Controls

Open **Install / update VR routes** for Current + Hotbite, Current + ERVR,
Depot 1.16.2 + Hotbite, or Depot 1.16.2 + ERVR. Installed and update labels apply
to each combination separately.

Before either mod:

1. Play **offline** with Easy Anti-Cheat disabled. Using either mod online risks a ban.
2. Select **SAVE SET · Current / Depot 1.16.2**. The Hub separates incompatible saves.
3. Use the matching Current/Depot + Hotbite/ERVR button, not Steam's Play button.

**Build compatibility differs by mod.** Hotbite still needs the pinned **Depot 1.16.2**
copy. ERVR supports Elden Ring 1.16.2, 1.17.1 and 1.17.2. Current downloads the
[latest stable ERVR release directly from GitHub](https://github.com/IlyaMez/EldenringVR/releases/latest);
no Nexus login is needed. The separate 1.16.2 Depot uses ERVR 0.8.0.

## Hotbite [WIP] — by Hotbite

Hotbite tracks your head and weapons through ModEngine, outside the game folder.
The author tested this early alpha only on Quest 3 with SteamVR.

[Hotbite on Nexus](https://www.nexusmods.com/eldenring/mods/10659?tab=description)

**Hotbite is currently unavailable for download**, with no announced return date.
Existing installations and previously downloaded official ZIPs still work.
For a new download, choose Ilya ERVR.

## Start Hotbite

1. Start SteamVR.
2. Select the correct save set above.
3. Click **Current + Hotbite** or **Depot 1.16.2 + Hotbite**.

## First setup: enable real 3D

Click **Hotbite 3D** in **VR MODE** if the view looks flat. New installs start in 3D;
reinstalling preserves existing tuning.

Or open **Hotbite config > Hotbite display / tuning**:

| Setting | View |
|---|---|
| `global.vr_mono = 0` | Stereo 3D |
| `global.vr_mono = 1` | Mono |

If stereo doubles or shimmers, lower the game's resolution/settings; mono is the fallback.

## Controls

| Button | Action |
|---|---|
| [[Left Stick]] / [[Left Stick Click]] | Move / crouch |
| [[Right Stick Left]] / [[Right Stick Right]] | Turn |
| [[A]] / [[B]] | Jump / roll; hold [[B]] to sprint |
| [[X]] / [[Y]] | Use item / interact; hold [[Y]] for the pouch |
| [[Left Trigger]] / [[Right Trigger]] | Ash of War / fire or cast |
| [[Left Grip]] near the other hand | Two-hand a weapon |
| [[Left Stick Click]] + [[Right Stick Click]] held | Open Hotbite's tuning panel |

## Useful fixes

**Controllers do nothing:** click **Hotbite config**, choose **Hotbite input mapping**,
and place `#` before `ERVR_PAD_SLOT`. Save, close Elden Ring and start Hotbite again.

**Motion blur:** turn it off in Elden Ring's video settings.

**Combat expectations:** heavy weapons deliberately follow more slowly; whips are
trigger-only, and some weapon types remain incomplete in this alpha.

## Install and remove

The Hub uninstaller's **Hotbite** option removes its separate portable folder.
The game, ERVR and saves remain untouched.

---

## ERVR — by Ilyamez

ERVR adds native OpenXR stereo, 6DoF tracking and physical melee.

[ERVR releases on GitHub](https://github.com/IlyaMez/EldenringVR/releases) ·
[Publisher guide](https://github.com/IlyaMez/EldenringVR/blob/main/docs/PLAYERS.md)

## Start ERVR

1. Activate the intended OpenXR runtime: Meta/Oculus for Link, VDXR for Virtual Desktop,
   or SteamVR for other supported headsets.
2. Select the correct save set above.
3. Click **Current + ERVR** or **Depot 1.16.2 + ERVR** for offline play.
   For runtime checks or Seamless Co-op, open **ERVR Launcher.exe** beside that copy's
   **eldenring.exe** and verify the game path.

## First setup: stereo view

Current ERVR defaults to single-frame stereo; the older Depot uses full stereo.
Both give real depth. Menus, loading screens and cutscenes use a floating screen.
If gameplay stays flat, check **Options > View** in the publisher launcher.
The Hub's **ERVR Full 3D** action selects full stereo for the chosen copy.

For manual control, click **ERVR config** and change the `StereoMode` entry in the
`[VR]` section:

| Setting | View |
|---|---|
| `StereoMode=replay` | Single-frame stereo in Current |
| `StereoMode=full` | Full stereo; also supported by the older Depot |
| `StereoMode=cinema` | Flat game on a head-locked screen |
| `StereoMode=off` | VR rendering disabled |

Leave unrelated `Mode` entries unchanged. Restart the game after changing stereo mode.

## Combat and controls

Quest Touch defaults; the publisher's Controls tab covers Index and Steam Frame.
Fast swings hit harder; raise a shield to block. Current ERVR requires a fresh grip
squeeze to two-hand; opening that grip releases it.

| Button | Action |
|---|---|
| [[Left Stick]] / [[Right Stick]] | Move / turn |
| [[A]] / [[B]] | Jump or confirm / dodge or back; hold [[B]] to sprint |
| [[Left Stick Click]] / [[Right Stick Click]] | Crouch / lock on |
| [[Left Stick Click]] held + [[Left Stick]] tilt | D-pad quick slots |
| [[Left Trigger]] | Guard; shield skill when the shield has one |
| [[Right Trigger]] | Hold weapon skill; cast with a staff, seal or bow |
| [[Left Grip]] tapped | Tap the skill |
| [[Left Grip]] or [[Right Grip]] at the other weapon's hilt | Two-hand; release to let go |
| [[Left Grip]] or [[Right Grip]] held still | Weapon wheel; release over a weapon |
| [[Left Grip]] or [[Right Grip]] at the belt | Take pouch item; [[X]] uses it |
| [[X]] / [[Y]] | Use item / interact |
| [[Left Menu]] | Menu; hold for the map |
| [[Left Stick Click]] + [[Right Stick Click]] | Alternative menu button |
| [[Left Trigger]] + [[Right Trigger]] held in a T-pose | Calibrate when asked; [[B]] skips |

## Performance and troubleshooting

- Both stereo modes draw two eyes. Lower **Resolution** in the publisher launcher
  if performance is poor. Single-frame stereo reduces CPU work compared with full stereo.
- Updating from an older ERVR may select single-frame stereo once. Choose **Full stereo**
  in **Options > View** if preferred. The Hub keeps your existing configuration files.
- If the wrong runtime opens, make the intended OpenXR runtime active before launching.
- If ERVR does not load, check the game path and active runtime in the publisher
  launcher. If required files are missing, the Hub installer lists them by name.

## Compatibility, install and remove

ERVR is a ReShade add-on. Luke Ross R.E.A.L. needs a separate game copy: their graphics
loaders conflict, so setup blocks that combination. Hotbite can remain installed.

To remove ERVR, choose it in the Hub uninstaller, then Current, Depot or both.
Original loaders return; the game, Hotbite and saves remain.

Optional support: [Ilya Mezerowsky on Ko-fi](https://ko-fi.com/ilyamezerowsky).

Elden Ring and all trademarks belong to their owners. These community mods are unofficial.
