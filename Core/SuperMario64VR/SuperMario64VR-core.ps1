# ============================================================
# Super Mario Coop VR Installer (sm64coopdx VR, by RaYRoD)
# ============================================================
# sm64coopdx VR brings Super Mario 64 into VR, built on the sm64coopdx
# PC port. Same exe runs VR (headset connected) or flat (no headset).
# This installer downloads the latest sm64coopdx VR release from GitHub
# and unpacks it to C:\Games\Super Mario Coop VR (or a folder you pick).
#
# The user supplies their own Super Mario 64 US .z64 ROM, placed as
# baserom.us.z64 in the game folder (or dropped onto the game window on
# first run). No game ROM is downloaded or shipped.
#
# Install layout:
#   <install_root>\Super Mario Coop VR\sm64coopdx.exe
#   <install_root>\Super Mario Coop VR\baserom.us.z64  (your ROM)
#   default install_root: C:\Games (fallback D:\Games, E:\Games)
# ============================================================

. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")
. (Join-Path $PSScriptRoot '..\Modules\RomStorage.ps1')

$Host.UI.RawUI.WindowTitle = "Super Mario Coop VR Installer"

# ---- console helpers (each installer defines its own) -------
function Write-Header {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host " Super Mario Coop VR Installer" -ForegroundColor Cyan
    Write-Host " sm64coopdx VR by RaYRoD | Super Mario 64 US ROM required" -ForegroundColor Gray
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host ""
}
function Write-Step { param($n,$t,$x) Write-Host ""; Write-Host "--- [$n/$t] $x ---" -ForegroundColor Cyan; Write-Host "" }
function Write-Info { param($x) Write-Host "  [..] $x" -ForegroundColor Gray }
function Write-Warn { param($x) Write-Host "  [!!] $x" -ForegroundColor Yellow }
function Write-Fail { param($x) Write-Host "  [XX] $x" -ForegroundColor Red }
function Write-OK   { param($x) Write-Host "  [OK] $x" -ForegroundColor Green }
function Pause-User { param($text = "Press Enter to continue...", $Color = "Yellow") Write-Host ""; Write-Host " >>> $text " -ForegroundColor Black -BackgroundColor Yellow; Read-Host }

$SCRIPT_DIR        = Split-Path -Parent $MyInvocation.MyCommand.Path
$INFO_URL          = "https://github.com/RaYRoD-TV/sm64coopdx-vr"
# Last-known-good asset, used only if the GitHub API cannot be reached.
# (The API path above always prefers the newest release.)
$GAME_FOLDER       = "Super Mario Coop VR"
$GAME_EXE          = "sm64coopdx.exe"
$DEFAULT_ROOTS     = @("C:\Games", "D:\Games", "E:\Games")

# Resolve the newest sm64coopdx*.zip asset via the GitHub API. Returns the
# browser_download_url, or $null on any failure (rate limit / offline /
# shape change) - the caller then falls back to the known URL + manual link.

Write-Header

Write-Host "  sm64coopdx VR brings Super Mario 64 into immersive VR, built on" -ForegroundColor Gray
Write-Host "  the sm64coopdx PC port. With a headset on, the game renders in" -ForegroundColor Gray
Write-Host "  VR and you can lean around and look into the world. With no" -ForegroundColor Gray
Write-Host "  headset it just runs as the normal flat game - same exe, it" -ForegroundColor Gray
Write-Host "  works out which one you want on its own. VR work by RaYRoD." -ForegroundColor Gray
Write-Host ""
Write-Host "  YOU MUST PROVIDE YOUR OWN GAME ROM:" -ForegroundColor White
Write-Host "    Super Mario 64 - US (NTSC) .z64 ROM that you own." -ForegroundColor Yellow
Write-Host "  Nothing from Nintendo is downloaded or included - only the" -ForegroundColor Gray
Write-Host "  sm64coopdx VR app is fetched (from the official GitHub releases)." -ForegroundColor Gray
Write-Host "  The game reads the ROM locally and it never leaves your PC." -ForegroundColor Gray
Write-Host ""
Write-Host "  Tested on Quest 3 and Pimax Dream Air, but it should run with" -ForegroundColor Gray
Write-Host "  any PCVR / OpenXR runtime." -ForegroundColor Gray
Pause-User "Press Enter to begin the installation or update..." | Out-Null

# ---- THE ONLY ROUTE: RaYRoD-TV's Multiverse VR Hub ------------
# On 2026-08-18 RaYRoD-TV wiped the releases from ALL six of his VR
# port repos. His README says it outright: "Nothing to download here
# anymore, no PC builds & no Quest builds. The hub is the one place
# it all lives now." A direct route via GitHub releases CANNOT work
# any more and has been removed - a choice between a dead route and a
# living one would be no choice at all.
# WHY WE DECIDE THE LOCATION: his hub installs the games itself, to
# a place we would not otherwise know - we would know neither whether
# the game is installed nor what "Start in VR" should open.
# The user picks the folder, and exactly that exe is launched.
Write-Host ""
Write-Host " ------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host " HOW THIS ONE IS INSTALLED" -ForegroundColor Cyan
Write-Host " ------------------------------------------------------------" -ForegroundColor DarkGray
Write-Host "  RaYRoD-TV ships all of his VR ports through one small app of" -ForegroundColor White
Write-Host "  his own, the Multiverse VR Hub. There are no separate" -ForegroundColor White
Write-Host "  downloads any more - his words: the hub is the one place it" -ForegroundColor White
Write-Host "  all lives now." -ForegroundColor White
Write-Host ""
Write-Host "  So this installer fetches that app, you pick where it goes," -ForegroundColor White
Write-Host "  and Start in VR opens it from then on." -ForegroundColor White
Write-Host ""
$mvrhExe = Install-MultiverseVRHub
if (-not $mvrhExe) { throw 'Multiverse VR Hub setup did not complete. Retry to download or supply the Windows executable.' }
    if ($mvrhExe) {
        # Start in VR points at HIS hub. We claim NOTHING about
        # which games live in there - we only bring the user back to the
        # place they started them from.
        try { Set-Content -LiteralPath (Join-Path $PSScriptRoot ".installed_path") -Value (Split-Path $mvrhExe -Parent) -Encoding UTF8 -Force } catch {}
        try { Set-Content -LiteralPath (Join-Path $PSScriptRoot ".launch_exe")     -Value $mvrhExe -Encoding UTF8 -Force } catch {}
        Write-Host ""
        Write-Host "  Open it, pick Super Mario 64 and hit Play - it fetches the" -ForegroundColor White
        Write-Host "  official port and applies the VR patch itself." -ForegroundColor White
        Write-Host "  Start in VR in this Hub will open that app from now on." -ForegroundColor Gray
        Write-Host ""
        [void](Request-PCVRPublisherRomStorage -GameId 'super-mario-64-vr' -GameRoot (Split-Path $mvrhExe -Parent))
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Multiverse VR Hub and select your game data...')
    try { Start-Process -FilePath $mvrhExe -WorkingDirectory (Split-Path $mvrhExe -Parent) } catch {}
    }
Write-Host ''
Write-Host '  Wahoo! Grab your cap and go bag every last star.' -ForegroundColor Magenta
Pause-User "Press Enter to exit."
    exit 0
