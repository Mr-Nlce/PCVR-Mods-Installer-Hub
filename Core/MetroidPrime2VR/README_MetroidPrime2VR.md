# Metroid Prime 2: Echoes VR

## About the Game

Explore the light and dark worlds of Aether as Samus Aran, recovering lost abilities, scanning alien technology and fighting the Ing. PrimedGun Echoes is an unofficial native OpenXR port built on Echoes Unbound and the PrimedGun VR controls. It is a separate game from Metroid Prime 1. This beta installer remains in **Untested Installers**; a successful runtime installation is not a gameplay test.

## Requirements

- Your own **Metroid Prime 2: Echoes** disc image. No game content is included or downloaded.
- **Recommended:** GameCube USA, G2ME01, revision 0. PAL G2MP01 and Wii Trilogy R3ME01/R3MP01 are experimental. Prime 1 and Remastered discs are incompatible.
- Windows x64, a Direct3D 12-capable GPU and an active OpenXR runtime. The publisher also supports Vulkan for SteamVR headsets such as PSVR2. Linux/Proton is untested by the Hub.
- ISO, NKit ISO, GCM, RVZ, WIA, GCZ, CISO and WBFS are supported by the publisher launcher. Extract a ZIP/7z first. A standalone .nkit extension is not offered by its file picker; NKit images ending in .iso are supported.

## Installation and first start

1. Run the Hub installer. It selects the latest **Windows-x64 ZIP**, including prereleases, and installs the complete runtime in a separate Echoes folder. It does not modify Prime 1.
2. With the runtime installed, **Install** in the Hub opens PrimedGun Echoes if a disc still needs to be selected. Choose **Select Game** and select your own supported Echoes disc image.
3. Connect your headset and make its OpenXR runtime active. In **Port Config**, keep **Enable VR** enabled. Choose **Save Settings**, then **Play**.
4. Refresh/scan in the Hub after selecting the image. Runtime files and the original game are checked separately before **VR Ready** is shown.

The default Hub destination is `%LOCALAPPDATA%\PCVR Games\Metroid Prime 2 VR`. A custom folder or the existing **PrimedGunEchoes.exe** can be supplied to the installer. The Hub remembers this location for updates. There is no Steam installation directory for this standalone port.

## Controls

Check the launcher's **Layout** tab for the complete bindings and remapping. These documented shortcuts are available:

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move; when the off-hand is near your head, change visors |
| [[Right Stick]] | Look / jump, according to the current layout |
| [[Y]] | Start / pause |
| [[X]] | Morph Ball |
| [[B]] | Select beam |
| [[A]] | Select / confirm |
| [[Left Grip]] | Map |
| [[Right Grip]] | Missiles |
| [[Left Trigger]] | Lock on |
| [[Right Trigger]] | Shoot |
| [[Right Stick Click]] | Set your height |
| [[Left Stick Click]] | Open or close the VR menu |
| [[F1]] | Open the full port options on PC |

Use **Calibration** to adjust the arm cannon. The controller image is a publisher reference; your current Layout tab remains authoritative after remapping.

## Updates, saves and textures

The Hub includes Windows prereleases when checking for updates. It replaces the runtime and keeps **user/**, including settings, memory cards, save states, logs and texture packs. Keep normal in-game saves as well as save states: native .mp2ss states can depend on disc and port version.

**Import PrimedGun Settings** imports VR settings, not Prime 1 progress or memory cards. Prime 1 saves do not work in Echoes. Dolphin/PrimeHack save states are incompatible; load one in the emulator and make a normal Echoes in-game save first. On Windows, stay at the title/file-select screen, then use **F1 > System > Memory card > Import file...** for an Echoes .gci. For complete .raw/.gcp cards or Trilogy save.bin, follow the publisher's [save guide](https://github.com/iChris4/MetroidPrime2PortVR#supported-discs-and-saves).

For your own **Echoes** HD pack, use **Port Config > Open Texture Pack Folder**. Copy extracted PNG/DDS files with their original names into **user/user_textures/**; named subfolders work. Enable **Use the texture pack** and restart, or use **F1 > Mods > Textures > Reload texture pack**. An archive copied without extraction is not installed. Use a pack matching your disc, and reduce texture resolution if memory usage becomes excessive. Cannon Textures is a separate appearance option.

## Troubleshooting

- **Flat start:** connect the headset, select its OpenXR runtime and enable VR before Play. For supported SteamVR headsets, compare the publisher's Vulkan backend. A Steam Frame/Frameport doubled-view report is unresolved; do not treat that route as confirmed Linux support.
- **Map swapping or HUD sliders:** current releases add a customizable Light/Dark map button under Customize Controller Layout > Menus, and working HUD position controls. Use the latest release and review your existing layout.
- **Screw Attack after turning:** [issue 4](https://github.com/iChris4/MetroidPrime2PortVR/issues/4) reports that recentering temporarily helped on Steam Frame. This is a community workaround.
- **Vault boost platforms:** [issue 3](https://github.com/iChris4/MetroidPrime2PortVR/issues/3) reports a morph-ball transition problem. The reporter jumped backwards off the platform, morphed in the air and rolled back. No general fix is confirmed.
- **Missing runtime files:** retry through the Hub installer and keep its log. Missing files alone do not prove an antivirus block.

The launcher's game output is **user/primedgun_last_run.log**. Include your disc ID/revision, mod version, runtime, headset and reproduction steps in a report. Seeker multi-lock, turrets and the Screw Attack camera still retain original pad behaviour; local multiplayer is unsupported in VR.

## Links and support

- [Publisher and current releases](https://github.com/iChris4/MetroidPrime2PortVR/releases)
- [Flat2VR Modding invite](https://discord.gg/flat2vr) · [Metroid Prime 1 & 2 thread](https://discord.com/channels/747967102895390741/1517960537307087100)
- [VR Gameplay](https://youtu.be/pziWH1OsewM)
- [Support Odrannnn's native port on Ko-fi](https://ko-fi.com/odrannnn) · [GitHub Sponsors](https://github.com/sponsors/Odrannnn), as listed in the publisher funding file.

## Uninstall

Close the game and launcher, then choose **Uninstall now** in the Hub. It removes unchanged runtime files it installed. Disc images, user data, edited files, unrelated local files and Prime 1 remain. Manual publisher installations without a Hub ownership record use the publisher's removal instructions.
