# Liberty City VR

## About this mod

Explore GTA III’s Liberty City in native OpenXR VR with tracked weapons, full-body IK, physical driving and stereo cutscenes. Import your own PC game files or supported Xbox disc.

## Before Installing

Supply your own GTA III PC game files or supported original Xbox US 1.0 ISO. No game data is downloaded by the Hub. The PC and Xbox routes are alternatives; a ROM is not mandatory if you own the PC files.

## Installation

1. Select **Windows PCVR**. **Install folder** defaults to `C:\LCVRBuild-PCVR`. On update, select the existing portable VR folder shown by the Hub. For a fresh install you can use the default or choose an empty folder on another drive.
2. Under **Your game files**, choose **PC copy** and select the original GTA III folder containing `data`, `models` and `audio`. If the Hub found it, paste its path into the folder picker's address bar with Ctrl+V. **Copy from an existing installation** is for moving an already-prepared Liberty City VR installation. The VR-only route can also import a supported original Xbox ISO.
3. Complete **Install** and close Setup. The Hub registers the actual folder shown by the publisher. The prebuilt Windows kit needs no compiler or Android SDK. Optional Upstate Liberty has separate saves.

### Optional Tri-Pack III

Tri-Pack III adds HD vehicles and weapons plus updated HUD, fonts, particles and Claude for the **PC Classic** assets. Select the Tri-Pack option to check for Python 3.11 or newer, then for the Tri-Pack III RAR in your Windows Downloads folder. If either is missing, the Hub asks for it separately. You can paste the archive path if it is stored elsewhere.

- [Python for Windows x64](https://www.python.org/ftp/python/3.15.2/python-3.15.2-amd64.exe)
- [Tri-Pack III manual download](https://libertycity.net/files/gta-3/38239-gta3-hd-vehicles-tri-pack-iii.html)

Tick **Install Tri-Pack III**. Under **Setup help**, select the downloaded **Tri-Pack III archive**. If Setup needs a Python path, open **Tool locations** and choose the `python.exe` path printed by the Hub under **Python 3 executable**. After installation, select **Asset Source: PC** to use the pack.

## Starting in VR

Start a working OpenXR runtime and use **Start in VR**. The Hub resolves the publisher’s direct/current/versioned app layout and passes the selected prepared-data and save directories. Vulkan and the x64 VC++ runtime may be required. Linux PCVR is experimental upstream; this Windows route has no verified Linux/Proton gameplay proof.

## Controls

Tracked weapons, steering and interactions are configurable in the publisher’s in-headset controls menu.

## Troubleshooting

**Setup asks for compilers or an Android SDK** — The source/Quest route differs from the prebuilt Windows PCVR kit.

- Use the Windows PCVR release kit and select Windows PCVR, not Quest 3.
- Keep the kit, prepared game data and save directories separate.
- Use Setup help and Check again; Windows needs Vulkan, OpenXR and possibly the x64 VC++ runtime.

[Source / support](https://github.com/kornacious/liberty-city-vr/blob/main/tools/setup/README.md)

## Uninstall Guide

Use **Uninstall now**. Only recorded VR program files are removed. Original game files, imported data, optional textures, settings and saves are kept.

## Links

- [Mod / publisher](https://github.com/kornacious/liberty-city-vr)
- [Download / releases](https://github.com/kornacious/liberty-city-vr/releases)
- [VR Gameplay](https://www.youtube.com/watch?v=R9THOYiyWZ4)
