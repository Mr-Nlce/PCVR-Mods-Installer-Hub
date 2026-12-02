# Portal 2 VR

## About the Game

Portal 2 is a first-person puzzle game set inside Aperture Science. Its PC VR mods add tracked aiming and room-scale movement to the Steam game.

## Portal 2 VR Enriched

Select **Install / update Enriched** in the Hub. Enriched is a mod by oxenar7 for the Windows Steam game. It uses SteamVR, a Vulkan-capable graphics driver and the Microsoft Visual C++ x86 runtime.

Connect the headset and select **Enriched** in the Hub. In the publisher launcher, choose **Portal 2** on the **Games** page, check the Steam game path and select **Play in VR**. To remove Enriched, select **Restore original files** before removing the launcher folder `_vrmods/Portal2VR-Enriched` in the Portal 2 directory.

If only the portal interiors are visible, or **Play in VR** does nothing on German Windows, check whether the Enriched launcher is at least 1.1.2. The publisher fixed both symptoms in that release. For a persistent rendering problem, attach `bin/portal2vr.log` from the game folder.

| Button | Action |
|---|---|
| [[Q]] | Perform the final co-op gesture when prompted in Enriched 1.1.2. |

## Legacy Roomscale installations

Select **Roomscale** to launch an existing Spencer0187 Roomscale install. If Enriched is active in the same Steam copy, first choose **Restore original files** in the Enriched launcher. If Enriched has trouble in a previously modded Steam copy, follow the publisher's clean-install steps. New installations in the Hub use Enriched.

The settings below apply to Spencer0187 Roomscale only.

## Steam Launch Parameters

```
-insecure -window -novid +mat_motion_blur_percent_of_screen_max 0 +mat_queue_mode 0 +mat_vsync 0 +mat_antialias 0 +mat_grain_scale_override 0 +snd_surround_speakers 5
```

## First launch notes

- The installer builds the sound cache for you during setup. If you ever need to redo it (e.g. after a Portal 2 update), the cache **must be built with VR disabled**, because the mod stops Portal 2 from reaching the main menu:
  1. In `<Portal 2>\bin`, rename `openvr_api.dll` to `openvr_api.dll-` (add a dash at the end)
  2. Start Portal 2, wait for the **main menu**, then quit
  3. Double-click `Fix-Sound-issue-VR` in your Portal 2 folder (points at the mod's `UpdateSoundCache.cmd`)
  4. Rename `openvr_api.dll-` back to `openvr_api.dll`
- Start SteamVR before launching Portal 2, then choose **Roomscale** in the Hub.

| Button | Action |
|---|---|
| [[Left Stick Click]] | Recenter your height in legacy Roomscale. |

## Mod settings

- Edit `<Portal 2>\VR\config.txt` for mod settings
- If portal rotation makes you motion-sick, change:
  ```
  CameraUprightRecoverySpeed=0.04  ->  CameraUprightRecoverySpeed=100
  ```
- Play flat for a while without uninstalling: in `<Portal 2>\bin`, add a `-` to the end of `openvr_api.dll` to turn VR off; remove the `-` to turn it back on

## Additional Portal 2 mods

- [Portal4Dead: Portal 2 community mods](https://www.portal4dead.com/portal2#pj2009)
- These are optional, are not installed by the Hub, and may vary in VR compatibility

## Credits

- Portal2VR Mod by **Gistix**
- Roomscale / motion controls by **Spencer0187**
- Virtual Surround sound addon by **ThreeDeeJay**
- Replaced Portal Gun model by **SpiritedSpy**
- Camera pitch/roll adjustment by **vittorioromeo**
- `sp_a2_bts4` crash workaround fix by **pedesh**

>>> The cake is a lie. The VR is real.
