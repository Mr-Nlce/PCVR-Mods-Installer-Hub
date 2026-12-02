# Cyberpunk 2077 VR

CyberpunkVRPort by dariulone adds real stereo, head tracking, motion-controlled hands and a full-body avatar. Current and Depot are separate installations with their own Start in VR buttons.

## About the Game
Become V, a mercenary in Night City. Follow the story, explore the city and build your own combination of weapons, cyberware and questionable life choices.

## Important
Current requires game 2.5. Depot uses game 2.31 with CyberpunkVRPort 0.1.8 and fixed framework versions. A mod made for one does not work on the other.

The first VR launch merges a graphics, controls, HUD and comfort preset into the game's UserSettings.json after making a dated backup. Language, audio, difficulty and saves are preserved. Keep your GPU driver up to date for game 2.5. Start with a modest headset resolution and Low graphics; leave DEBUG off during normal play.

## What you need
- Your own PC copy of Cyberpunk 2077. Current supports Steam, GOG and Epic paths; the separate Depot download needs Steam ownership.
- An active OpenXR runtime, or the port's supported SteamVR runtime, before starting the game.
- Current 0.2.7 is self-contained: its own XInput loader replaces the older port's RED4ext requirement. CET, REDscript, ArchiveXL, TweakXL, Codeware and Input Loader are not required by this port. Keep frameworks needed by your other mods. The Depot retains its exact pinned framework set, including Input Loader 0.2.3.
- Other add-ons are outside the Current setup. The self-contained port leaves those frameworks and add-ons in place; check each add-on's compatibility with game 2.5 and the new port. Compatibility with the old VR engine does not establish compatibility with the rewritten one.
- Depot requires More Occluders Scripted v0.3 from Nexus. Its old script uses a field removed in game 2.5. Current does not install it. If another framework reports a script compilation error, inspect that framework's first error and update or disable the identified incompatible add-on through its own manager.
- Enough free space for a second game copy if using Depot: about 62 GB, plus about 23 GB for Phantom Liberty and extra space for any additional voice language. Steam retains a download-cache copy as well, so allow roughly twice that space until the cache is removed.

## Install and start
1. Before a first mod installation, run the unmodified game to its main menu once, then close it. This creates the game's personal settings file. Choose Install or Update in the Hub.
2. Choose Current, Last checked version (0.2.7), or the separate Depot 2.31. Current resolves the latest stable mod. Last checked uses the fixed 0.2.7 publisher download for game 2.5 in the same normal game folder, replacing the active VR mod while keeping personal settings. Depot stays separate. The installer checks the selected game's actual executable version.
3. For Current, if you previously selected 2_31_old: open Game versions & betas in Steam Properties and choose the public default version at the very top. Wait for Steam to finish, then let the installer check the version again.
4. For Depot, choose a separate folder. The installer shows the pinned Steam Console commands before opening the console on Enter. It checks existing complete copies first. Phantom Liberty and other voice languages are optional pinned downloads.
5. Finish the guided mod downloads. Current obtains the latest stable self-contained VR port. Its loader also needs the original game's bin/x64/cyberpunk2077_addresses.json; use your store's file verification if that file is missing. Depot keeps its mod, all six frameworks and Input Loader fixed.
6. Current 0.2.7 starts in VR from the first launch. The publisher merges the VR preset before the game reads its settings and migrates older port settings. Follow a migration prompt if one appears; a routine extra restart is no longer required.
7. Use Start in VR in the Hub for the copy you want. Alternatively, use Cyberpunk 2077 VR or Cyberpunk 2077 VR 2.31 on your Desktop. In the mod's configuration window, choose your headset and resolution, then continue into the game.

Allow time for the publisher's VR configuration window to appear. The Hub starts this copy directly, so REDlauncher does not need to appear.

## Saves between versions
Before Current changes the mod files, the installer makes a one-time verified copy of existing saves, including .bak files. It remains in PCVRHub-Cyberpunk-SaveProfiles/Backups. A backup does not prove that its saves are compatible with 2.31.

2.5 saves must not be assumed compatible with 2.31. The Hub launchers keep separate Current and Depot save profiles. On the first switch, your existing complete save folder, including backups, is preserved as Current and Depot starts with an empty profile. Switching back restores the other profile without overwriting an already parked set.

Before switching, disable Steam Cloud and the game's cross-platform cloud saves for both copies, as the launcher explains. Always use the matching Hub button or Desktop shortcut for switching. Starting a game executable directly bypasses this protection. Your parked saves remain under Saved Games/CD Projekt Red/PCVRHub-Cyberpunk-SaveProfiles. Keep your own backup before manually importing an older compatible save.

## Current 0.2.7
The port keeps its self-contained runtime in `cyberpunkvrport/`, now started by `bin/x64/XINPUT9_1_0.dll`. The setup inspects the downloaded package before selecting its loader and requirements, then copies its complete contents. Older RED4ext packages retain their separate runtime contract. Keep the publisher folder together when updating.

The bundled DXC shader compilers are `cyberpunkvrport/dxc/dxcompiler.dll` and `dxil.dll`. The port also uses its archive, input bindings, TweakDB name data, shaders and baked grip data. Repair replaces these publisher files while retaining personal INI grip calibration and existing VR settings. A complete installation needs these runtime files together, not just the main DLL.

Leave an earlier `bin/x64/powrprof.dll` in place. Another mod's XInput wrapper, such as x360ce, cannot occupy `bin/x64/XINPUT9_1_0.dll` alongside this loader. The installer explains that replacement before copying. It keeps older port settings available for the publisher's first-start migration; it does not claim that the migration ran until the game actually runs.

Under Proton or Wine, add `WINEDLLOVERRIDES="xinput9_1_0=n,b" %command%` to Steam launch options. If RED4ext and CET are also installed for your other mods, their combined override is `WINEDLLOVERRIDES="winmm,version,xinput9_1_0=n,b" %command%`.

The engine includes physical hands, hand climbing, vehicle steering and optional frame generation/upscalers. Begin at conservative resolution and graphics settings. The optional DLSS 5 Neural Rendering feature needs an RTX GPU and NVIDIA driver 616.64 or newer, plus its runtime. These are requirements for that feature, not for every VR user. Check the [publisher's current notes](https://github.com/dariulone/cyberpunk-vr-port/releases/tag/0.2.7) for add-on compatibility and known problems.

Turn off the game's own Frame Generation, Dynamic Resolution Scaling, VSync, maximum-FPS limit, HDR and Reflex/XeLL/Anti-Lag. Also turn off lens flare, chromatic aberration, film grain, motion blur, depth of field and vignette. DLSS, DLAA, FSR and XeSS upscaling remain usable. The port has its own optional frame-generation settings.

## Controls
The table describes Current 0.2.7 with right-handed defaults. Mirror options and optional stick-click sprint can be selected in the VR settings. Depot retains the 0.1.8 mappings shown in its F10 settings.

| Button | Action |
|---|---|
| [[Left Stick]] | Move |
| [[Left Stick Fully Forward]] hold 0.2 seconds / [[Left Stick Click]] in click-sprint mode | Sprint; click mode continues until the stick is released |
| [[Right Stick Left]] / [[Right Stick Right]] | Snap or smooth turn |
| [[Right Stick Up]] | Dash |
| [[Right Stick Down]] | Crouch |
| [[Right Stick Click]] | Rack the weapon / release its slide |
| [[Right Trigger]] / [[Left Trigger]] | Fire / aim; left trigger also blocks in melee |
| [[Right Grip]] / [[Left Grip]] at a holster | Draw or put away that hand's weapon; grip can also modify melee |
| [[Left Grip]] | Grab a magazine |
| [[Left Stick Click]] with your left hand at your left ear | Open the scanner; click again to close |
| [[Grip]] at the magazine | Grab, pull out, carry or insert a magazine |
| [[Right Grip]] + [[Right Stick Click]] held 0.5 seconds | Aim a combat gadget; release to use |
| [[Left Stick Click]] + [[Right Stick Click]] hold 0.5 seconds | Open or close the VR menu |
| [[Left Stick Click]] + [[Left Grip]] hold 0.5 seconds | Activate iconic cyberware |
| [[A]] | Jump; confirm vehicle dialogue |
| [[B]] | With a weapon, drop its magazine. With empty hands, draw or put away arm cyberware |
| [[X]] | Interact / normal reload |
| [[Y]] tap | Next weapon |
| [[Y]] hold | Weapon switch / wheel |
| [[Menu]] | Pause |
| [[Left Stick Up]] / [[Left Stick Down]] fully, scanner open | Page the quickhack list |
| [[X]], scanner open | Apply quickhack |
| [[Right Trigger]], scanner open | Tag target |
| [[Right Stick Click]], scanner open | Change tab |
| [[Left Trigger]] + [[Right Stick]], scanner open | Zoom |
| [[Left Thumbrest]] held + [[Right Stick Direction]] fully | Touch-controller D-pad chord |
| [[Left Stick Click]] held + [[Right Stick Direction]] fully | D-pad chord on other controllers; PSVR2 uses touching [[Triangle]] |
| [[Left Trigger]] + [[Right Grip]], then release [[Right Grip]] while throwing | Throw a throwable melee weapon |
| [[Swing a Melee Weapon]] | Motion melee |
| [[Squat]] | Physical crouch |

### Driving
| Button | Action |
|---|---|
| [[Grip]] at the steering wheel | Grab wheel; steer by the angle between your hands |
| [[Touch Wheel Centre]] | Horn |
| [[Right Trigger]] / [[Left Trigger]] | Throttle / brake; with a weapon out, right trigger fires |
| [[Left Stick Forward]] / [[Left Stick Back]], weapon out | Throttle / brake |
| [[Left Stick Click]] held 1 second | Autodrive |
| [[X]] hold | Leave vehicle |
| [[A]] | Confirm a dialogue choice |

## The F10 overlay
| Button | Action |
|---|---|
| [[F7]] | Recenter headset |
| [[F8]] | Switch the flat menu panel size |
| [[F10]] / [[Insert]] | Open settings overlay |
| [[Home]] / [[Scroll Lock]] when CET uses Home | Open port tool windows |
| [[Trigger]] pointing at a VR menu item | Select |
| [[Grip]] on a panel | Drag panel |

Configure world scale, comfort, turning, HUD panels, driving, avatar and frame generation here. Current keeps its configuration in cyberpunkvrport/config/; older RED4ext Current releases used red4ext/plugins/cyberpunkvrport/config/. Depot uses bin\x64\vrport.ini. Start conservatively; resolution and ray tracing can be very demanding.

## VR files
The VR mod folder and start app will appear here as links once the VR mod installation is present. If the Hub does not find your game, you can choose Locate Game to select its game executable or start app.

Current keeps the native plugin under cyberpunkvrport/; older Current packages used red4ext/plugins/cyberpunkvrport; Depot keeps it under red4ext/plugins/CyberpunkVR_Stereo. Each game copy has its own PCVR-Cyberpunk/Start-CyberpunkVR.ps1. The Hub uses that copy's start app. It calls PCVR-Cyberpunk/Start-CyberpunkVR.ps1 without extra arguments; the script finds the game folder containing PCVR-Cyberpunk. The game executable is bin/x64/Cyberpunk2077.exe and runs with bin/x64 as its working directory.

The separate Depot defaults to C:/Games/Cyberpunk 2077 VR 2.31; you can choose another folder. It contains steam_appid.txt for app 1091500 in its root and bin/x64, and never receives Current mod/framework updates.

## Help
If the game will not start, check the actual game version and selected route first. Current needs 2.5; Depot needs 2.31. An old CyberpunkVR_Hands DLL or another dxgi.dll VR proxy can conflict with the port. The installer preserves disabled files outside active plugin paths.

The Current mod log is `cyberpunkvrport/log/cyberpunkvrport.log`. Older RED4ext-based Current releases used `red4ext/plugins/cyberpunkvrport/log/cyberpunkvrport.log`; the Depot uses `bin/x64/cyberpunkvrport.log`. Include the game version, exact port version, runtime and first relevant error with a report.

If 0.2.7 remains flat, check its native DLL, `bin/x64/XINPUT9_1_0.dll`, rendering payload and original game address library. Its startup trace is `cyberpunkvrport/log/loader-trace.txt`, with loader errors in `cyberpunkvrport/log/loader.txt`. Verify the base game if its address library is missing, then rerun the matching Current installer. Under Proton, also check the XInput DLL override. Repeatedly restarting does not replace a missing or conflicting loader.

A REDscript compilation dialog can come from older port files or another installed mod. Read the first error under `r6/logs` and identify the mod owning the named file. The self-contained port does not require RED4ext; adding unrelated frameworks does not repair its own loader. Check add-on compatibility separately. Missing files alone do not prove antivirus quarantine; use the installer's recheck and recovery choices.

## Uninstall Guide
For temporary flat play, use the Hub Flat / VR switch. It parks only the selected native plugin (cyberpunkvrport.dll for Current, CyberpunkVR_Stereo.dll for Depot); the port's scripts remain idle without that native plugin.

For removal, choose Uninstall Now for the selected game copy. The owned-file uninstaller removes unchanged Hub-installed VR files and restores original backed-up files. User-modified files, shared frameworks, saves and the other game copy remain. Save profiles and their launcher are retained so you can return to your other profile. The publisher's UNINSTALL.bat is an alternative with its own removal rules; read its confirmation before using it.

If you uninstall the native port before its first-start migration, the Hub also disables any surviving older DLL of this same port. Its bytes and settings remain available, but it cannot silently reactivate as the new port is removed.

Uninstall first restores the Current save profile if Depot saves are active. The matching Desktop shortcut is removed; both parked save profiles and their safety backup remain available.

## Donations
- [Support CyberpunkVRPort author dariulone on Boosty](https://boosty.to/dariulone)
- [Support dariulone on DonationAlerts](https://dalink.to/dariulone)
- [Support the Cyber Engine Tweaks framework developers on Patreon](https://www.patreon.com/tiltedphoques)

## Links
- [Mod source and documentation](https://github.com/dariulone/cyberpunk-vr-port)
- [Current releases](https://github.com/dariulone/cyberpunk-vr-port/releases)
- [RED4ext releases](https://github.com/wopss/RED4ext/releases)
- [Pinned Depot mod 0.1.8](https://github.com/dariulone/cyberpunk-vr-port/releases/tag/0.1.8)
- [Input Loader source and releases](https://github.com/jackhumbert/cyberpunk2077-input-loader)
- [More Occluders - Scripted v0.3 for Depot 2.31 only](https://www.nexusmods.com/cyberpunk2077/mods/33136)
- [Mod Settings - current game-2.5 releases](https://github.com/jackhumbert/mod_settings/releases)

>>> Wake up, samurai. Night City won't burn itself down.
