# Breath of the Wild VR

## About the Game

Crementif's BetterVR brings room-scale, stereo VR and motion controls to Breath of the Wild for Wii U. Draw the bow by hand, throw objects and use Magnesis to guide metal objects. BetterVR 1.0 includes a customized Cemu runtime that renders both eyes more efficiently. [BetterVR 1.0 release notes](https://github.com/Crementif/BotW-BetterVR/releases/tag/1.0.0)

## Requirements

- Your own Wii U copy of Breath of the Wild, with update **V208** in Cemu (**1.5.0** on the title screen), plus your own Wii U keys.
- A 64-bit Windows PC with a Vulkan-capable OpenXR runtime for this Hub installer. The publisher also offers standalone Linux AppImages. [Publisher requirements](https://github.com/Crementif/BotW-BetterVR#requirements)
- A working flat Cemu setup. Test the game once in Cemu before opening it in VR.

## Setup and updates

1. The Hub prepares Cemu and extracts the full BetterVR Windows ZIP. Keep the launcher and the BetterVR folder together beside Cemu.exe.
2. Add your game to Cemu, install V208 through **File > Install game title, update or DLC**, and confirm it reaches gameplay. If Cemu uses portable storage, place keys.txt in its portable folder.
3. Connect your headset and activate your OpenXR runtime. Choose **Start in VR**, then double-click Breath of the Wild in BetterVR's game list. The included graphics packs and FPS++ are enabled automatically.
4. Close Cemu and BetterVR before updating. Reopen the same install folder so BetterVR can find your saved game and paths. If a save is missing, check **Options > General settings > Custom MLC path** against your regular Cemu.

The first play session can stutter while BetterVR builds its shader cache. Choose a comfort preset in the BetterVR menu. If the headset is missing, wake it and check which OpenXR runtime is active. [Publisher installation and troubleshooting](https://github.com/Crementif/BotW-BetterVR#mod-installation)

## Controls

| Button | Action |
| --- | --- |
| [[Left Stick]] | Move |
| [[Right Stick]] | Turn |
| [[Left Stick Click]] | Toggle perspective during cutscenes |
| [[X]] (brief press) | Show the location of weapons and runes |
| [[X]] (hold on Touch) / [[A]] (hold on Index) | Open the BetterVR settings and controls menu |
| [[Right Trigger]] | Use a weapon, bow or rune |
| [[Grip]] | Grab an object or interact |
| [[A]] | Jump or open the paraglider |

![BetterVR controller layout and equip gestures](botw-controls.jpg)

## Credits
- Mod: **Crementif** (main dev) and team. MIT-licensed. https://github.com/Crementif/BotW-BetterVR
- Emulator: **Cemu** (cemu-project), MPL-2.0. https://github.com/cemu-project/Cemu

## Support Crementif

BetterVR is the result of thousands of hours of reverse-engineering across five years of development. If you enjoy it, consider sponsoring Crementif:
- https://github.com/sponsors/Crementif

## Key points from updates
- **Physical bow drawing:** hold the arrow near the string, press the trigger
  and pull back. Your hand and the arrow follow the draw animation, and the
  bow arc only appears while you are (close to) drawing.
- The mod warns you when **FPS++ is not enabled** - that combination crashed
  the game before. It also forces *accurate pipeline barriers* off for you,
  so that is one setting less to get right.
- Quality options in the *Graphics (For BetterVR)* pack work again:
  **Normal** keeps the game's own effects, **Low** drops god rays (~4% more
  FPS), **Very Low** drops shadows as well (~10%). Your FPS may not move at
  all - a headset halves it once you cannot hold the full refresh rate.
- Camera fixes: no more clipping when climbing overhangs or ceilings, and no
  unwanted rotation when climbing onto walls (cutscenes and dialogue aside).
- Model, hands and equipment no longer lag behind while riding or
  shield-surfing, and horse riding height follows the player-height option
  the right way round.
- First-person now hides Link's hair too, not just his face.
- Throwing works in third person, and you can drop your right-hand weapon.
- Pico Ultra and Pico Neo 3 controllers are supported.

>>> Climb anything, cook questionable meals, and chase the next shrine on the horizon.
