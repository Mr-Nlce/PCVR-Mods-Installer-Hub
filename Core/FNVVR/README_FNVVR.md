# Fallout: New Vegas VR

## About the Game

Fallout: New Vegas is an open-world role-playing game set in the Mojave. FNVVR Reborn by df4l replaces Direct3D 9 rendering with a stereo SteamVR/OpenVR path and adds tracked hands, interactions, melee, a wrist HUD and VR options. It is still a prerelease; some combat and interface features remain unfinished.

## FNVVR Reborn requirements and installation

You need the original PC game with `FalloutNV.exe` and `Data/FalloutNV.esm`, SteamVR, a connected headset and a Vulkan-capable GPU. The publisher primarily tested Linux/Proton with a Quest 2; Windows and the listed non-Steam stores need live confirmation. The Windows installer does not use the Proton-only `WINEDLLOVERRIDES` launch option.

1. Close the game. Choose [[Get Installer]] and follow the Enter prompts. The Hub checks the newest GitHub release **including prereleases**.
2. The Hub stages the publisher ZIP, checks `d3d9.dll`, the 32-bit `openvr_api.dll`, `fnvvr` actions/bindings and `dxvk.conf`, then installs them beside `FalloutNV.exe`. It backs up earlier same-name files. If an existing `dxvk.conf` uses a conflicting VR backend, review it before retrying. Existing `fnvvr/vr_options.ini` remains untouched.
3. Start SteamVR, connect the headset, then choose [[Start in VR]]. The Steam edition uses the Steam launch route; other installed copies use their detected executable.

FNVVR Reborn 0.19.1 fixes an eye-tracking crash observed on Steam Frame. Setup installs the complete `fnvvr` directory, including Steam Frame bindings, and updates the old launcher setting in `dxvk.conf`. Start SteamVR before launching the game. [FNVVR Reborn v0.19.1 notes](https://github.com/df4l/FNVVR/releases/tag/v0.19.1)

Version 0.10.0 expands physical object handling, remote grabbing, two-hand grips, body dragging and the chest inventory. These features remain work in progress; consult the publisher release notes before changing your bindings.

## FNVVR Reborn 1.1.0

This update adds optional consumables by hand and fixes physical reload for That Gun, the hunting revolver and Ranger Sequoia. SteamVR uses the bundled OpenVR backend; OpenXR is also available with Touch controllers by selecting `d3d9.vrBackend = openxr` in this mod's `dxvk.conf` and starting that runtime. On OpenXR, use a physical keyboard for character-name entry.

Consumable animations need the optional [Hit - B42 Inject Anim Pack - Season 1](https://www.nexusmods.com/newvegas/mods/80531). The publisher says only its **Meshes**, **Sound** and **Textures** content is needed; B42 Inject itself is not required. Without the optional pack, the normal quick-wheel use remains. This is not an automatic Hub dependency. Keep it associated with the intended mod/profile when also using MCassador.

For the optional interactions, use [[Right Grip]] to remove a bottle cap, then bring the item to the mouth, thigh/forearm or eyes as appropriate. Keep `bSmoothIronsightsCameraTransition`, `bScopeVisibilityDelay` and `bAlwaysShowWeaponAnimation` off in lStewieAl's Tweaks. [1.1.0 notes](https://github.com/df4l/FNVVR/releases/tag/v1.1.0).

## MCassador for Steam

1. Run the Steam edition once and close it. Choose **MCassador** in the Hub installer. The Hub downloads the official setup.
2. In the publisher window, choose **Alterar** and paste the temporary setup folder shown by the Hub. The left side lists the mod and required components. The right side contains optional additions and notices.
3. Click **Instalar**, let it finish, and close the publisher window. Use **MCassador** on the Hub tile to start the game. The Hub swaps in the selected profile before opening Steam. Close the game before choosing the other mod.
4. Connect the headset and run **Ajustes > VR > Calibrar** on the first start. The publisher tested Quest with Virtual Desktop. [MCassador releases](https://github.com/MCassador/FalloutNewVegas-VR/releases)

If the mod does not start, capture `FalloutNV_d3d9.log`, `nvse.log` and `fnvvr_crash.log` from the game folder before restarting. For a Vulkan device-lost error when using FSR, disable FSR in MCassador's copy of `dxvk.conf` and retry.

## FNVVR Reborn controls

Version 0.8.0 adds physical grenades, thrown weapons, heavy-weapon reloads and Touch finger sensing. The Hub replaces the publisher's action/binding files while preserving your VR options. After an update from 0.7.0, reload SteamVR's default bindings once; custom bindings need the two new hand-skeleton actions.

Arm grenades with your left hand, then throw with your right. Mines can be dropped while still; throwing knives, spears and axes need no arming. Heavy weapon ammunition boxes, cells and canisters reload like magazines; open the minigun box lock first. Push a new missile or mini-nuke into an empty launcher tube. Flamers and incinerators still reload with [[X]].

| Button | Action |
|---|---|
| [[Left Stick]] | Move. |
| [[Right Stick]] | Turn. |
| [[A]] | Interact with what the right hand points at. |
| [[X]] | Interact with what the left hand points at. |
| [[Right Grip]] near the left wrist | Toggle the Pip-Boy light. |
| [[Either Trigger]] while holding a melee weapon | Charge a power attack; the next hit consumes action points. |
| [[Left Grip]] near a weapon | Hold a rifle, pistol or two-handed melee weapon with both hands. |
| [[Left Trigger]] near a magazine, round or moving part | Grab it for manual reload. Take fresh ammunition from behind the left shoulder. |
| [[B]] or [[Esc]] | Close the new in-VR console terminal. |
| [[Right Stick]] in the console | Scroll terminal output. |
| [[Left Grip]] / [[Left Trigger]] near a grenade pin | Grab and pull the pin. |
| [[Left Trigger]] | Strike the lighter for a fuse; press near a grenade switch or mine light to arm it. |
| [[Right Trigger]] | Hold, swing and release to throw an armed grenade or thrown weapon; press to release a mine. |

Turn the back of your right hand toward your eyes to view health, compass, action points and ammunition. Melee hits follow the weapon's physical swing. The game's **Settings > VR** page stores choices in `fnvvr/vr_options.ini`; its Pip-Boy size option can enlarge the display. In v0.7.0, manual reload is on by default for supported weapons. Pull out the spent magazine or cell, take a new one from behind the left shoulder and insert it; rack an empty chamber when needed. Shotguns, lever guns and revolvers use their own physical reload actions. The new **Console** button in Settings opens an in-VR terminal with a laser-operated keyboard.

## Limits and troubleshooting

Some V.A.T.S. playback cameras, melee power attacks, unarmed balance and mod-added HUD elements remain unfinished. NVAC is not supported. v0.7.0 swaps the old [[Left Trigger]] and [[Left Grip]] binding roles and adds a magazine action. The Hub installs the new `fnvvr/actions.json` and Touch bindings while preserving your personal `fnvvr/vr_options.ini`; update any custom SteamVR bindings yourself. If VR does not start, confirm SteamVR, headset connection, a Vulkan GPU, that the 32-bit `openvr_api.dll` is beside `FalloutNV.exe`, and that `dxvk.conf` selects `d3d9.vrBackend = openvr`. The runtime writes `FalloutNV_d3d9.log` next to the game EXE. The publisher asks for about a minute of reproduction before collecting that log. Real Windows gameplay and headset output remain unverified by the Hub's isolated installer tests.

## Updates and removal

The Hub watches GitHub prereleases. It does not install an older archive if the current release cannot be obtained. [[Uninstall now]] removes unchanged files in the Hub ownership list and restores files that existed before setup. Saves, personal VR settings, later modified files and an existing `dxvk.conf` restored from backup remain. Close the game before updating or removing.

## Links

[Publisher](https://github.com/df4l/FNVVR) · [Releases](https://github.com/df4l/FNVVR/releases) · [FNVVR Reborn support Discord](https://discord.gg/RgRVQ98jwn) · [VR gameplay](https://youtu.be/8A6W_p2Yl64)

## Adaptive performance in FNVVR Reborn 0.21

The author added **Performance mode** under **Settings > VR** in 0.21.0. It defaults to off. When enabled, it adjusts scene detail to help maintain the headset's target rate and saves the result per headset and refresh rate. If it reports that a separate Occlusion Culling plugin is present, consult the publisher's guidance for using this mode with that plugin. [FNVVR Reborn 0.21.0](https://github.com/df4l/FNVVR/releases/tag/v0.21.0)

>>> The Mojave looks different from inside the wasteland.
