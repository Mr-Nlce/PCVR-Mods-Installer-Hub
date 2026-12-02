param([ValidateSet('','gameordie','gzdoomvr')][string]$Mod='')
. (Join-Path $PSScriptRoot '..\Modules\DoomVRGameOrDie.ps1')
if (Select-PCVRDoomVRPort -GameId 'doom-2-vr' -Mod $Mod) { return }

# ============================================================
# Doom 2 VR - GZDoomVR Installer
# ============================================================
# Thin wrapper. All real logic lives in the shared engine
# installer at QuestZDoomShared\QuestZDoomShared.ps1 - this
# script just calls Install-QuestZDoomGame with the per-game
# parameters.
# ============================================================


# Load installer-safety helpers (Invoke-SafeDownload,
# Invoke-InstallerFallback, Get-GameFolderInteractive).
# These replace hard "exit 1" aborts with manual fallback prompts.
. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")

$Host.UI.RawUI.WindowTitle = "Doom 2 VR Installer"

# Resolve sibling shared library. This script lives at:
# <Hub>\Core\Doom2VR\Doom2VR-core.ps1
# the shared lib lives at:
# <Hub>\Core\QuestZDoomShared\QuestZDoomShared.ps1
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$sharedLib = Join-Path (Split-Path $scriptDir -Parent) "QuestZDoomShared\QuestZDoomShared.ps1"

if (-not (Test-Path $sharedLib)) {
 Write-Host "ERROR: Shared library missing at $sharedLib" -ForegroundColor Red
 Write-Host "Reinstall the Hub - the QuestZDoomShared folder is required." -ForegroundColor Yellow
 Read-Host "Press Enter to exit"
 exit 1
}

. $sharedLib

Install-QuestZDoomGame `
 -GameTitle "Doom 2 VR" `
 -WadName "DOOM2.WAD" `
 -SteamFolders @("Doom 2", "DOOM II", "Ultimate Doom", "DOOM + DOOM II", "DOOM", "Doom") `
 -BatLabel "Start Doom 2 VR.bat" `
 -Flavor "Hell came to Earth. Send it back." -IconFile "Doom2_VR.ico"
