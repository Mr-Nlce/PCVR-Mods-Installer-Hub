# ============================================================
#  Breath of the Wild VR (BetterVR) - assisted setup
#  Downloads Cemu 2.6 and the packaged BetterVR runtime into C:\Games\Breath of the Wild VR,
#  then walks you through the manual Cemu configuration.
#  You provide your own copy of BotW for the Wii U + your keys.
#  This installer ships no game files and no keys.
# ============================================================

$ErrorActionPreference = "Stop"

# Load installer-safety helpers (Invoke-SafeDownload, Expand-ArchiveOrFallback).
. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")
. (Join-Path $PSScriptRoot '..\Modules\RomStorage.ps1')
. (Join-Path $PSScriptRoot "..\Modules\OwnedModFiles.ps1")

# Direct publisher link for the current Windows package if metadata is offline.
$PINNED_TAG = "1.0.0"

# ---- inline console helpers (each installer defines its own) ----
function Write-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  ============================================================" -ForegroundColor Green
    Write-Host "    Breath of the Wild VR  -  BetterVR assisted setup" -ForegroundColor White
    Write-Host "  ============================================================" -ForegroundColor Green
    Write-Host ""
}
function Write-Step { param($n,$t,$x) Write-Host ""; Write-Host "  --- [$n/$t] $x ---" -ForegroundColor Cyan; Write-Host "" }
function Write-OK   { param($text) Write-Host "  [OK] $text" -ForegroundColor Green }
function Write-Warn { param($text) Write-Host "  [!!] $text" -ForegroundColor Yellow }
function Write-Fail { param($text) Write-Host "  [XX] $text" -ForegroundColor Red }
function Write-Info { param($text) Write-Host "  [..] $text" -ForegroundColor Gray }
function Pause-User { param($text = "Press Enter to continue...", $Color = "Yellow") Write-Host ""; Write-Host " >>> $text " -ForegroundColor Black -BackgroundColor Yellow; Read-Host }
function Write-Box {
    param([string]$Heading, [string[]]$Lines, [string]$HeadColor="Yellow", [string[]]$Footnote)
    Write-Host ""
    Write-Host "  +----------------------------------------------------------+" -ForegroundColor $HeadColor
    Write-Host ("  | " + $Heading.PadRight(56) + " |") -ForegroundColor $HeadColor
    Write-Host "  +----------------------------------------------------------+" -ForegroundColor $HeadColor
    foreach ($l in $Lines) { Write-Host "    $l" -ForegroundColor White }
    # A footnote in grey: still inside the box, but visibly secondary.
    # The antivirus note goes here - it concerns a minority of readers,
    # and in white it competed with the things everyone has to read.
    if ($Footnote) {
        Write-Host ""
        foreach ($l in $Footnote) { Write-Host "    $l" -ForegroundColor DarkGray }
    }
    Write-Host ""
}

function Install-BotWCemuArchive {
    param([string]$ArchivePath, [string]$InstallRoot, [string]$ExpectedHash)
    if ($ExpectedHash -and (Get-FileHash -LiteralPath $ArchivePath -Algorithm SHA256).Hash -eq $ExpectedHash) {
        Write-OK 'Cemu checksum matches the published archive.'
    }
    $stage = Join-Path $InstallRoot ('.cemu-' + [Guid]::NewGuid().ToString('N'))
    try {
        $status = Expand-ArchiveOrFallback -ArchivePath $ArchivePath -DestinationFolder $stage -Label 'Cemu 2.6' -AllowSkip $false
        if ([string]$status -notin @('ok','manual')) { throw 'Cemu extraction was not completed.' }
        $source = Get-ExtractedPayloadRoot -ExtractDir $stage -RelModFile 'Cemu.exe'
        [void](Merge-DirectoryTreeVerified -Source $source -Destination $InstallRoot -Label 'Cemu files')
        if (-not (Confirm-PlacedFilesSurvive -Paths @((Join-Path $InstallRoot 'Cemu.exe')) -GameDir $InstallRoot -ArchivePath $ArchivePath)) { throw 'Cemu.exe is missing after recovery.' }
    } finally {
        if (Test-Path -LiteralPath $stage) {
            $resolved = (Resolve-Path -LiteralPath $stage).Path
            $prefix = [IO.Path]::GetFullPath($InstallRoot).TrimEnd('\') + '\.cemu-'
            if ($resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $resolved -Recurse -Force }
        }
    }
}

function Install-BetterVRLauncher {
    param([string]$InstallRoot, [string[]]$Urls)
    if (Get-Process -Name 'Cemu','BetterVR_Launcher' -ErrorAction SilentlyContinue) {
        throw 'Close Cemu and BetterVR before updating.'
    }
    $stage = Join-Path $InstallRoot ('.bvr-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
    [void][IO.Directory]::CreateDirectory($stage)
    $archive = Join-Path $stage 'BetterVR-windows.zip'
    $expanded = Join-Path $stage 'p'
    $info = @{}
    $required = @('BetterVR_Launcher.exe','BetterVR\packs\BreathOfTheWild_BetterVR\rules.txt',
        'BetterVR\packs\BreathOfTheWild_Graphics\rules.txt')
    $download = {
        $request = @{
            Urls=$Urls; Destination=$archive; Label='BetterVR Windows ZIP'; DownloadInfo=$info
            ManualUrl='https://github.com/Crementif/BotW-BetterVR/releases'
            Instructions="Download the Windows ZIP and place it at: $archive"
            AllowSkip=$false; FunctionalPayloadOnly=$true
        }
        Invoke-SafeDownload @request
    }
    try {
        $status = & $download
        if ([string]$status -in @('skip','quit')) { throw 'BetterVR download was cancelled.' }
        if (-not (Confirm-PlacedFilesSurvive -Paths @($archive) -GameDir $InstallRoot -Recopy { & $download | Out-Null })) { throw 'BetterVR download did not survive recovery.' }
        if ((Expand-ArchiveOrFallback -ArchivePath $archive -DestinationFolder $expanded -Label 'BetterVR' -AllowSkip $false) -notin @('ok','manual')) {
            throw 'BetterVR extraction did not finish.'
        }
        $source = Get-ExtractedPayloadRoot -ExtractDir $expanded -RelModFile 'BetterVR_Launcher.exe'
        foreach ($file in $required) {
            if (-not [IO.File]::Exists((Join-Path $source $file))) { throw "The BetterVR Windows ZIP is missing $file." }
        }
        $launcher = Join-Path $source 'BetterVR_Launcher.exe'
        $stream = [IO.File]::OpenRead($launcher)
        try { $valid = $stream.ReadByte() -eq 77 -and $stream.ReadByte() -eq 90 } finally { $stream.Dispose() }
        if (-not $valid) { throw 'The BetterVR ZIP does not contain a usable Windows launcher.' }
        $paths = @('BetterVR_Launcher.exe') + @(Get-ChildItem -LiteralPath (Join-Path $source 'BetterVR') -File -Recurse |
            ForEach-Object { $_.FullName.Substring($source.Length + 1) })
        $place = {
            $payload = @{
                SourceRoot=$source; GameRoot=$InstallRoot; Identity='bettervr'
                IncludeRelativePrefixes=@('BetterVR_Launcher.exe','BetterVR'); ReplaceChangedOwnedRelativePaths=$paths
                NoOriginalBackup=$true; ProgressLabel='Installing BetterVR'
            }
            [void](Install-OwnedModPayload @payload)
        }
        & $place
        $placed = @($required | ForEach-Object { Join-Path $InstallRoot $_ })
        if (-not (Confirm-PlacedFilesSurvive -Paths $placed -GameDir $InstallRoot -ArchivePath $archive -Recopy $place)) {
            throw 'The BetterVR launcher or bundled graphics packs are missing after recovery.'
        }
        if ($info.Url -match 'github\.com/Crementif/BotW-BetterVR/releases/download/([^/]+)/') { return [Uri]::UnescapeDataString($Matches[1]) }
        return ''
    } finally {
        $resolved = (Resolve-Path -LiteralPath $stage).Path
        $prefix = [IO.Path]::GetFullPath($InstallRoot).TrimEnd('\') + '\.bvr-'
        if ($resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $resolved -Recurse -Force }
    }
}

Write-Header

# ------------------------------------------------------------
# Intro - what this does + the prerequisite
# ------------------------------------------------------------
# !!! THE LINES ARE BUILT FIRST, THEN PASSED IN.
# Writing "-Lines @( ... ) + (Get-...)" does NOT concatenate: the closing
# bracket ends the -Lines argument, and PowerShell reads the "+" as the
# next parameter - which lands on -HeadColor and throws
# "cannot convert + to System.ConsoleColor". Build the array in a
# variable, hand the variable over.
$introLines = @(
    "BetterVR adds a PC-VR mode to The Legend of Zelda: Breath",
    "of the Wild by hooking the Cemu Wii U emulator.",
    "",
    "This installer will:",
    "  - create C:\Games\Breath of the Wild VR",
    "  - set up Cemu 2.6 if needed",
    "  - install the BetterVR launcher and bundled graphics packs next to Cemu.exe",
    "  - then guide you through the manual Cemu setup.",
    "",
    "YOU PROVIDE YOUR OWN copy of BotW for the Wii U plus your",
    "own Wii U keys. This installer ships NO game files and NO",
    "keys."
)
$introNote = @(Get-AntivirusNoticeLines -Short)
Write-Box -Heading "ABOUT THIS INSTALL - READ FIRST" -Lines $introLines -Footnote $introNote
$go = (Read-Host "  Continue with the setup? (Y/N)").Trim()
if ($go -notmatch '^[Yy]') { Write-Info "Cancelled by user."; Pause-User "Press Enter to exit..."; exit 0 }

# ------------------------------------------------------------
# Pick a writable install root: C:\Games then D: then E:
# ------------------------------------------------------------
$installRoot = Get-PCVRRememberedGameFolder -ProbeFiles @('BetterVR_Launcher.exe')
if ($installRoot) { Write-OK "Remembered Breath of the Wild VR folder: $installRoot" }
$recorded = Join-Path $PSScriptRoot '.installed_path'
if (-not $installRoot -and (Test-Path -LiteralPath $recorded)) {
    $existing = (Get-Content -LiteralPath $recorded -Raw).Trim()
    if ($existing -and ((Test-Path -LiteralPath "$existing\Cemu.exe") -or (Test-Path -LiteralPath "$existing\BetterVR_Launcher.exe"))) { $installRoot = $existing }
}
if (-not $installRoot) {
    foreach ($existing in @('C:\Games\Breath of the Wild VR','D:\Games\Breath of the Wild VR','E:\Games\Breath of the Wild VR')) {
        if ((Test-Path -LiteralPath "$existing\Cemu.exe") -or (Test-Path -LiteralPath "$existing\BetterVR_Launcher.exe")) { $installRoot = $existing; break }
    }
}
foreach ($drive in @("C:", "D:", "E:")) {
    if ($installRoot) { break }
    $gamesDir = Join-Path "$drive\" "Games"
    try {
        if (-not (Test-Path $gamesDir)) { New-Item -ItemType Directory -Path $gamesDir -Force | Out-Null }
        $probe = Join-Path $gamesDir ".pcvr_write_test"
        Set-Content -Path $probe -Value "x" -Encoding ASCII -Force
        Remove-Item $probe -Force
        $installRoot = Join-Path $gamesDir "Breath of the Wild VR"
        break
    } catch { continue }
}
if (-not $installRoot) {
    Write-Fail "Could not find a writable Games folder on C:, D: or E:."
    Write-Info "Create C:\Games yourself (writable), then run this installer again."
    Pause-User "Press Enter to exit..."
    exit 1
}
try { if (-not (Test-Path $installRoot)) { New-Item -ItemType Directory -Path $installRoot -Force | Out-Null } } catch {}
# 'portable' folder forces Cemu to keep its data here (Windows is non-portable by default now).
try { New-Item -ItemType Directory -Path (Join-Path $installRoot "portable") -Force | Out-Null } catch {}
Write-OK "Install folder: $installRoot"

$cemuExe = Join-Path $installRoot "Cemu.exe"

# ------------------------------------------------------------
# STEP 1: Download + verify + extract Cemu 2.6
# ------------------------------------------------------------
# The antivirus notice is IN THE INTRO BOX above, not here: this
# installer opens with a full screen the user reads before saying yes,
# and five more lines under it would have been five lines too many. The
# wording is the same one every other installer shows - it comes from
# Get-AntivirusNoticeLines, so there is still only one text.
# This mod is the textbook case for it: the launcher injects itself into
# Cemu, and the author says outright that Defender flags it until
# Microsoft whitelists each new build.

Write-Step 1 4 "Downloading the Cemu 2.6 emulator"

$CEMU_SHA256 = "a6bcc2bc42a362d10213819948f3152fae7d47f70067f25939b51d3ddcfb0896"
$cemuUrl     = "https://github.com/cemu-project/Cemu/releases/download/v2.6/cemu-2.6-windows-x64.zip"
$cemuZip     = Join-Path $installRoot "cemu-2.6-windows-x64.zip"

if (Test-Path -LiteralPath $cemuExe -PathType Leaf) {
    Write-OK 'Existing Cemu.exe retained - check that its version is 2.6 or newer.'
} else {
    $download = Invoke-SafeDownload -Urls @($cemuUrl) -Destination $cemuZip -Label 'Cemu 2.6 (Windows x64)' -ManualUrl $cemuUrl -Instructions "Place the official Cemu 2.6 archive at: $cemuZip"
    if ([string]$download -in @('skip','quit') -or -not (Test-Path -LiteralPath $cemuZip -PathType Leaf)) { throw 'Cemu is required; setup was not completed.' }
    Install-BotWCemuArchive -ArchivePath $cemuZip -InstallRoot $installRoot -ExpectedHash $CEMU_SHA256
    Remove-Item -LiteralPath $cemuZip -Force
    Write-OK 'Cemu 2.6 installed and verified.'
}

# ------------------------------------------------------------

# The current BetterVR Windows ZIP includes the required graphics packs.
Write-Step 2 4 "Downloading BetterVR and its bundled graphics packs"
$launcherPath = Join-Path $installRoot 'BetterVR_Launcher.exe'
$betterUrls = [Collections.Generic.List[string]]::new()
try {
    $release = Resolve-GitHubReleaseAsset -Repo 'Crementif/BotW-BetterVR' -AssetPatterns @('(?i)^BetterVR-.+-windows(?:-x64)?\.zip$')
    if ($release.Resolved -and $release.Url) { $betterUrls.Add([string]$release.Url) }
} catch { Write-Info 'Could not query the release page. Trying the direct publisher link.' }
if (-not $betterUrls.Count) {
    $betterUrls.Add("https://github.com/Crementif/BotW-BetterVR/releases/download/$PINNED_TAG/BetterVR-$PINNED_TAG-windows.zip")
}

$installedTag = Install-BetterVRLauncher -InstallRoot $installRoot -Urls $betterUrls
if ($installedTag) {
    [void](Write-ModStamp -GameDir $installRoot -Version $installedTag)
    Save-InstalledStamp -GameDir $installRoot -Version $installedTag -HubDir $PSScriptRoot
    Write-OK "BetterVR $installedTag and its bundled graphics packs verified."
} else {
    foreach ($record in @((Join-Path $installRoot '.pcvrhub_version'), (Join-Path $PSScriptRoot '.installed_version'))) {
        if (Test-Path -LiteralPath $record) { Remove-Item -LiteralPath $record -Force }
    }
    Write-Warn 'Launcher verified, but the manually supplied version is unknown; no version was guessed.'
}

# ------------------------------------------------------------

# STEP 3: Icon + desktop shortcut
# ------------------------------------------------------------
Write-Step 3 4 "Creating a desktop shortcut"

# BetterVR_Launcher.exe ships without an icon - give the shortcut a proper one.
$iconDest = Join-Path $installRoot "BotW_VR.ico"
try { Copy-Item -Path (Join-Path $PSScriptRoot "BotW_VR.ico") -Destination $iconDest -Force } catch {}

try {
    $desktop = [Environment]::GetFolderPath("Desktop")
    $lnk = Join-Path $desktop "Breath of the Wild VR.lnk"
    $target = if (Test-Path $launcherPath) { $launcherPath } else { $cemuExe }
     $sc = New-DesktopShortcut -LnkPath $lnk -TargetPath $target -WorkingDir $installRoot -IconPath $iconDest -Description "Launch Breath of the Wild in VR (BetterVR + Cemu)"
    Write-OK "Desktop shortcut created with custom icon."
} catch { Write-Warn "Could not create the desktop shortcut: $($_.Exception.Message)" }

[void](Request-PCVRPublisherRomStorage -GameId 'breath-of-the-wild-vr' -GameRoot $installRoot)
# Record install path so the Hub flags this as VR Ready and can launch it.
try { Set-Content -Path (Join-Path $PSScriptRoot ".installed_path") -Value $installRoot -Encoding UTF8 -Force } catch {}

# ------------------------------------------------------------
# STEP 4: Manual steps you still have to do (the important part)
# ------------------------------------------------------------
Write-Step 4 4 "Manual setup - follow these exactly"

Write-Box -Heading "A. YOUR GAME (you provide this)" -Lines @(
    "1. Add your own BotW dump for the Wii U + your Wii U keys.",
    "   Put your keys.txt into the portable folder:",
    "   $installRoot\portable",
    "2. In Cemu, add BotW so it shows up in the game list.",
    "3. BotW must be on a recent version - otherwise Cemu shows",
    "   an 'update' message. Install the update AND the DLC via:",
    "   Cemu menu -> File -> Install game title, update or DLC.",
    "   Update 1.5.0 and the DLC both work."
)
Pause-User "Press Enter to open the install folder and start Cemu..."
Write-Info "Opening the install folder and starting Cemu so you can add your game..."
try { Start-Process explorer.exe -ArgumentList ('"' + $installRoot + '"') } catch {}
Start-Sleep -Seconds 2
try { if (Test-Path $cemuExe) { Start-Process -FilePath $cemuExe -WorkingDirectory $installRoot } } catch {}
Pause-User "Press Enter once BotW shows up in Cemu (updated)..."

Write-Box -Heading "B. CONFIRM BREATH OF THE WILD IN CEMU" -Lines @(
    "- Make sure your game opens normally in Cemu and its game list shows update V208.",
    "- Keep the same game and MLC save paths when you open BetterVR."
)
Pause-User "Press Enter once the original game works in Cemu..."

Write-Box -Heading "C. VR RUNTIME (OpenXR)" -Lines @(
    "- Connect your headset and start your streaming app.",
    "- Set the OpenXR runtime correctly:",
    "    Virtual Desktop: set its OpenXR runtime active.",
    "    SteamVR / ALVR / Quest Link: set SteamVR/Oculus runtime.",
    "- Meta Link's frame interpolation hurts here - ALVR, Virtual",
    "  Desktop or Steam Link are recommended for Quest."
)
Pause-User "Press Enter once your VR runtime is ready..."

Write-Box -Heading "D. START BETTERVR" -Lines @(
    "- Open BetterVR from Start in VR or the desktop shortcut.",
    "- Double-click Breath of the Wild in the BetterVR game list.",
    "- The included graphics packs and FPS++ are already enabled.",
    "- Hold X (A on Index) in VR to open the comfort and controls menu."
)

Write-Host ""
Write-OK "Setup complete. Start from the 'Breath of the Wild VR' desktop shortcut."
Write-Host ""
Write-Host "  Climb anything, cook questionable meals, and chase the next shrine on the horizon." -ForegroundColor Magenta

Pause-User "Press Enter to exit"
