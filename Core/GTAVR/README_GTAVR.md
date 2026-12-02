# Grand Theft Auto V VR

<!-- hub:keep-order -->

## About the Game

Explore Los Santos and play the GTA V story with motion controllers. Both mods require GTA V Legacy.

## Option 1 - GTAVXR by LVL

**GTA V Legacy 1.0.3889.0, 64-bit Windows and Story Mode.** GTAVXR supports OpenXR and SteamVR. The Suite includes the VR payload and manages installation, updates and VR profiles.

1. Choose **GTAVXR** in the Hub. Press Enter to get the latest stable Suite from GitHub. If the download fails, the recovery menu can open GitHub and accept the official EXE by drag-and-drop.
2. Press Enter to open the Suite. Approve the Windows administrator prompt (UAC) with your current Windows account.
3. Choose the Legacy game folder containing GTA5.exe. You can put **Suite data** on another drive. For an update, select your existing Suite library to keep your profiles and saves.
4. Click **Install GTAVXR** or **Update GTAVXR**. Close the administrator Suite when it finishes so the Hub can confirm the installation.
5. Select **Start GTAVXR** in the Hub to open the Suite normally. In **Settings > Headset > Change**, choose your runtime or use **Automatic**. Connect the headset, select a Story Mode profile and click **Play**.

### GTAVXR controls

| Button | Action |
|---|---|
| [[Left Stick]] | Move on foot |
| [[Right Stick]] | Turn on foot |
| [[Left Menu]] | Open the VR menu on OpenXR and recenter from the menu |
| [[Left Stick Click]] + [[Right Stick Click]] or [[F9]] | Open or close the VR menu in SteamVR |
| [[F10]] | Toggle VR while the game window has focus |
| [[Y]] | Enter or exit a vehicle |
| [[Right Stick Click]] twice | Switch the driving camera |
| [[Grip]] over either shoulder | Hold for the weapon wheel or tap to draw or holster |
| [[Trigger]] on the weapon hand | Fire |
| [[B]] | Quick reload in Quick mode |

Version **1.0.5** adds Stereo Theatre for supported Story cutscenes; change it under **VR Menu > Settings > Camera > Cutscenes**. Center both sticks, press [[Left Stick Click]] + [[Right Stick Click]] within about 0.1 seconds, then release: this recenters outside SteamVR and toggles the VR menu on SteamVR. Separate clicks retain their normal actions. The Suite repairs incomplete runtime inventories through **Check files** or **Update GTAVXR**. [1.0.5 release notes](https://github.com/LVL-VR/GTAVXR/releases/tag/v1.0.5).

Use the publisher's controls guide for calibration, rebinding and realistic reloads.

## Option 2 - GTAVR by DeployAbi

This is the current-build route now published on [DeployAbi's GitHub releases](https://github.com/DeployAbi/GTAVR/releases).
The Hub follows the prerelease channel so its update indicator tracks the
same current test builds as the installer. The release adds Virtual Desktop support,
motion-controller support and POV support. The author also confirmed that
it works with the then-current Steam version and requires only the single
`GTAVR-Setup-and-Play.exe` download plus your installed game.

The mod is still experimental. Its own executable identifies the motion
gameplay as unverified work in progress, checks the installed GTA build
before activation and stays inert on an unsupported build instead of
injecting with unknown offsets.
The reviewed `v0.11.19-ffb-test` prerelease requires GTA V Legacy
`1.0.3889.0`; later GitHub releases may document another supported build.

### Requirements

- Grand Theft Auto V Legacy, Story Mode only. Steam, Epic and Rockstar
  locations are searched; any other valid location can be supplied.
- A working OpenXR runtime. Virtual Desktop users select VDXR in
  Virtual Desktop Streamer.
- In Rockstar Games Launcher, open Settings > General and set BattlEye OFF
  before Story Mode modding. BattlEye does not need to be installed or
  reinstalled for Story Mode. Never take this mod into GTA Online.
- On a first install, start the unmodded game into Story Mode once with
  BattlEye off. Reach the world, exit GTA, and only then install the mod.
- The publisher instructs users to run Setup as administrator so it can write
  to protected game folders. The Hub announces the UAC prompt before opening
  Setup; its normal Play button later opens the author launcher separately.

### What the Hub installer does

1. Shows the BattlEye-off and initial flat Story Mode steps. Confirm BattlEye
   is off in the Rockstar launcher before the Hub proceeds.
2. Finds the folder containing `GTA5.exe` and original game archive files.
3. Offers the latest official GitHub prerelease, an explicitly selected local
   `GTAVR-Setup-and-Play.exe`, and the official releases page. If a GitHub
   transfer fails, the manual download screen accepts a dragged or pasted EXE;
   Skip returns to the source choices. No Downloads file is picked silently.
4. Rejects HTML/login responses and requires a usable Windows executable;
   changed future builds are not blocked by historical filename, size,
   metadata or checksum values.
5. After a separate Enter confirmation, Windows asks for administrator
   approval before publisher Setup opens. You click Install / Update Everything
   and then Verify in that window. The Hub requires `gtavr_install_manifest.txt`,
   `version.dll`, `OVRInject.dll` and `GTAVRBridge.asi` before it records the
   release version and VR Ready.
6. Only after the publisher payload passes that check, the Hub keeps its
   launcher copy under `VRLaunch\DeployAbi\GTAVR-Setup-and-Play.exe` and
   prepares the Hub Play action. Installation does not switch the active VR
   mode; selecting a Hub Play button does that later.

The executable is not digitally signed. The current test prerelease's
publisher notes report mixed antivirus verdicts; a detection or missing file
needs its own evidence and diagnosis. The Hub never bundles or silently
substitutes it; it validates transport and the files actually installed rather
than rejecting future author builds against a historical fingerprint. The
author launcher contains the VR payload and obtains its own prerequisites.

### Playing and controls

Use **Play DeployAbi** on the game page. The Hub parks the older R.E.A.L.
hooks, enables DeployAbi and opens the same author launcher. Click Play
Story Mode there.

The publisher says VR engages roughly one minute after the Story Mode world
loads. A flat theater screen during that initial period is expected. If the
world is already running and the headset still waits beyond that period, do
not treat BattlEye installation as the fix. Check that the author's build line
says MATCH, run Verify in Setup with GTA closed, confirm BattlEye is still off,
and select a working OpenXR runtime. Save the launcher's build/Verify result,
the exact time since the world loaded, the headset/runtime name and
`%LOCALAPPDATA%\GTAVR\launcher.log` for diagnosis. The publisher has not
confirmed real-headset operation for this exact prerelease.

| Button | Action |
|---|---|
| [[Motion controllers]] | Gameplay movement, buttons and experimental controller aiming |
| [[Delete]], [[F10]] or [[Insert]] | Open or close the in-headset setup overlay |
| [[F11]] | Export the performance report |

The overlay contains the controller bindings, hand alignment, camera,
graphics and runtime settings. Keep both controllers in a comfortable neutral
pose when calibrating hands. The release offers gamepad movement with motion
buttons as a hybrid mode as well as motion-controller gameplay.

The author app stores its settings and logs in `%LOCALAPPDATA%\GTAVR`. This
is behavior of the external mod launcher, not a relocation of the portable
Hub's own data.

## Safe removal

- **GTAVXR:** Close GTA and open the Suite. Choose **Settings > GTAVXR in the game > Uninstall** to retain your VR saves and profiles. The next Hub scan clears the VR status once the Suite removes its game files. You can then delete the Hub launcher folder VRLaunch/GTAVXR if you no longer need it.
- **DeployAbi:** Open GTAVR-Setup-and-Play.exe in VRLaunch/DeployAbi and use the publisher's **Uninstall** action.
- Keep your GTA V Legacy game files and Rockstar saves. Use separate Legacy folders if you want to keep both VR setups available without combining their game files.

## Links

- [GTAVXR releases](https://github.com/LVL-VR/GTAVXR/releases/latest)
- [GTAVXR installation and recovery](https://github.com/LVL-VR/GTAVXR/blob/v1.0.2/docs/INSTALLATION.md)
- [GTAVXR controls](https://github.com/LVL-VR/GTAVXR/blob/v1.0.2/docs/VR_CONTROLS.md)
- [DeployAbi releases](https://github.com/DeployAbi/GTAVR/releases)

## GTAVXR Suite relaunch

The publisher recommends beginning your first VR session in Story Mode at **Franklin and Lamar** or later. With GTA V closed, use the Suite's update if a relaunch reports **Access is denied**. Version 1.0.5 fixes this for recently exited GTA processes. If the message persists, keep the latest Suite session log. [GTAVXR 1.0.5 notes](https://github.com/LVL-VR/GTAVXR/releases/tag/v1.0.5)
