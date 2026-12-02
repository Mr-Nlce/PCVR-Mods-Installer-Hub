# PCVR Mods Hub on Linux - test build

**This is a test build.** Nothing in it has been tested on a real Linux PC, real Steam/Proton
or a VR headset yet - only in a simulated setup. Installs and VR starts can fail.
Your reports decide what becomes the real Linux release: please report what works AND what does not.
Report: the Hub's "Report on GitHub" button (bottom bar), or
https://github.com/Mr-Nlce/PCVR-Mods-Installer-Hub/issues/new?template=bug-report.yml

Thank you for testing. On Windows nothing changes; this is the Linux build.

## You need
- 64-bit Linux with glibc 2.31 or newer: Ubuntu 20.04, Debian 11, Fedora 32, SteamOS 3 or newer.
- Steam for Linux with Proton (Steam > Settings > Compatibility). Heroic works for GOG/Epic games.
- PowerShell 7 (`pwsh`) for the mod installers:
  https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-linux
- Optional: `zenity` or `kdialog` (file pickers), `vulkaninfo` (GPU rating).
- A VR runtime that works with Proton games (for example SteamVR, or WiVRn/Monado).

## Start
1. Unpack PCVR-Mods-Hub.zip anywhere in your home folder (the same ZIP as for Windows).
2. Run the regular `Start PCVR Mods Hub.bat` through Wine, or launch `Core/Utils/pcvr-hub.exe` through Wine or Proton.
   The launcher opens the native Linux Hub beside it. For a direct native launch, run `Core/Utils/pcvr-hub`.
   If your ZIP extractor discarded executable permissions, run `chmod +x Core/Utils/pcvr-hub` first.
3. Click "Scan installed games".

## Install a VR mod
0. VR mods need the WINDOWS version of the game. If the game also has a native Linux version,
   force Proton first: Steam > right-click the game > Properties > Compatibility > "Force the use
   of a specific Steam Play compatibility tool". The Hub stops with this hint if it finds the Linux version.
1. Start the game ONCE from Steam and close it. Proton then creates the game's Windows folders.
2. Options & help > enable "Allow installers not yet tested on Linux".
3. Press Install on the game. The installer runs inside the Hub.

## Play
- "Start in VR" starts Steam games through Steam (Proton) and other VR launchers through Proton.
- The Hub marks the mod's DLLs (version.dll, winhttp.dll, dxgi.dll ...) as "native" in the game's
  Proton prefix, so the mod also loads when you press Play in Steam.

## Please report
- Game, mod, distribution, desktop (X11/Wayland), GPU, VR runtime.
- What worked and what did not, with a screenshot of the Hub message.
- Logs: `~/.local/share/PCVR Mods Installer Hub/Logs` and
  `~/.local/share/PCVR Mods Installer Hub/Runtime/GameModules`.

## Known limits of this test build
- Use Settings > Hub > Check for Hub updates, then review and apply the release.
  The Linux Hub downloads, installs and restarts natively; PowerShell and Wine
  are not needed for Hub updates. The first build with this updater must still
  be installed manually if your old Hub only links to GitHub.
- Installers are written for Windows. Programs they start (setup EXEs, .bat files) run through Proton.
  Steps that need Windows-only tools can stop with a message.
- Windows driver and runtime setups are skipped with a note: ViGEmBus (virtual gamepad driver),
  Visual C++ and DirectX redistributables. Proton covers the runtimes; mod features that need
  ViGEm may not work.
