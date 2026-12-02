# Skate Story VR Installer

## About the Game

Automated installer for SkateStory_VR v1.0.0 by Astienth - VR conversion of Skate Story, an awesome-looking stylized skate game.

This is a basic VR mod - it adds 3D vision but no motion controls. **OpenVR ONLY** - SteamVR must be installed.

## What it installs
- **SkateStoryVR mod** - VR rendering (loaded via custom Doorstop, not BepInEx)
- **winhttp.dll** at game root and a **`VRMod\`** folder with the mod DLLs

## Requirements
- Skate Story owned on Steam (App ID 1263240)
- **SteamVR** installed and running - this mod is **OpenVR ONLY**, OpenXR runtimes alone won't work
- A **gamepad** (the mod has no VR-controller support)
- Discord account - the mod is distributed through Astienth's posts on the FarmerTrueVR Discord server

## How to use
1. Click **Install Mod** on the game tile or detail page.
2. The installer opens the Discord invite, rules channel, and download post in your browser one at a time.
3. Join the server, click the AK-47 emoji under the rules post to confirm, then download `SkateStory_VR.zip`.
4. Drag the downloaded ZIP into the installer window.
5. The installer auto-locates Skate Story, copies the mod files in, and you're done.

## Controls
- **No VR-controller support** - use a gamepad.

| Button | Action |
|---|---|
| [[Left Stick Click]] + [[Right Stick Click]] | Recenter the view; repeat if the first attempt does not register |
| [[Start]] / [[Options]] double-tap | Toggle third-person and first-person view |

## Critical first-launch settings
- The in-game **"color bleeding"** option has been reported to cause memory usage issues. Turn it **OFF** if you run into problems.
- **Epilepsy warning**: there are slight flashes on each scene load and in a few areas.
- The mod uses **decoupled pitch**, so some camera angles can feel off compared to the flat game. Look around freely - you're in VR, that's the point.

## Configuration

After the first launch with the mod, a config file is created at `VRMod\VRMod.cfg`:
```
writeLogsEnabled = False
disableEffects   = DepthOfField
```

Available effects you can list (comma-separated) under `disableEffects`:
`VHSPro, AmbientOcclusion, AutoExposure, Bloom, ChromaticAberration, ColorGrading, ComputeBloom, DepthOfField, Grain, LensDistortion, MotionBlur, ScreenSpaceReflections, Vignette`

Also tune the in-game graphics options - those still apply on top of the mod.

## Reflections and optional camera variant

Reflections can appear doubled or misaligned between the eyes. The author acknowledged this VR rendering limitation; disabling the mod effects did not fix it for the reporting player. It is not by itself an installation failure.

The [publisher support thread](https://discord.com/channels/1001138422972432597/1454427736327065655) also has `SkateStory_NoDecoupledPitch.zip`, an optional manual variant posted on 20 June 2026. Its files belong in `VRMod`, as the author instructs. The normal Hub package keeps decoupled pitch; the optional variant makes vertical camera input rotate the world, which can be uncomfortable. A later Hub reinstall may replace that manually installed variant.

## More info
https://discord.gg/G8zZBTGuhP

## Support Astienth

If you want to show some support to Astienth, you can buy them a coffee:
- https://www.buymeacoffee.com/astienth4

>>> Heaven needs a half-pipe. You're the only one who can build it.
