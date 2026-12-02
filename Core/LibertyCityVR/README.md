# Liberty City VR

Untested Installer — please send the generated installer test report after testing.

## About the Game

Explore GTA III’s Liberty City in native OpenXR VR with tracked weapons, full-body IK, physical driving and stereo cutscenes. Import your own PC game files or supported Xbox disc.

## Before Installing

Supply your own GTA III PC game files or supported original Xbox US 1.0 ISO. No game data is downloaded by the Hub. The PC and Xbox routes are alternatives; a ROM is not mandatory if you own the PC files.

## Installation

Select **Windows PCVR** in Liberty City VR Setup, choose your data source and Install. Use separate runtime, prepared-data and save directories. Prebuilt PCVR kits do not need Visual Studio, CMake, Ninja or Android SDK licenses. Setup may offer optional Upstate Liberty; it uses its own engine and saves.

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
