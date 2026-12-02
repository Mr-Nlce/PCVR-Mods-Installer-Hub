# ============================================================
# Legend of Zelda: Ocarina of Time VR Installer
# (Shipwright-VR by ShinyWindow, built on Ship of Harkinian)
# ============================================================
# Shipwright-VR adds OpenVR stereo rendering to Ship of Harkinian,
# the PC port of The Legend of Zelda: Ocarina of Time (N64, 1998).
# The 3D world renders in the headset with motion-controller input;
# menus/HUD stay on the flat window for now (alpha limitation).
#
# The user supplies their own legally acquired Ocarina of Time ROM.
# On first launch soh.exe extracts the copyrighted assets from that
# ROM into an .otr archive - nothing from Nintendo is downloaded or
# shipped, and the Hub never bundles the ROM either.
#
# Install layout:
#   <install_root>\Ocarina of Time VR\soh.exe
#   default install_root: C:\Games (fallback D:\Games, E:\Games, per-user PCVR Games)
#
# OpenVR mod -> the runtime is SteamVR. Rendering must stay on
# DirectX11 (the SoH default on Windows); OpenGL does not hook.
# ============================================================

. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")
. (Join-Path $PSScriptRoot '..\Modules\InstallerFoundation.ps1')
. (Join-Path $PSScriptRoot "ShipwrightAssetPack.ps1")

$Host.UI.RawUI.WindowTitle = "Ocarina of Time VR Installer"

# ---- console helpers (each installer defines its own) -------
function Write-Header {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host " Legend of Zelda: Ocarina of Time VR Installer" -ForegroundColor Cyan
    Write-Host " Shipwright-VR by ShinyWindow | your own N64 .z64 ROM required" -ForegroundColor Gray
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
$REPO              = "ShinyWindow/Shipwright-VR"
$WINDOWS_PACKAGE   = '(?i)^Ship[-_].*(?:win64|windows[-_]?x64).*\.zip$'
$RELEASES_PAGE     = "https://github.com/$REPO/releases"
$REVIEWED_WINDOWS_TAG = 'v1.4.1'
$REVIEWED_WINDOWS_FILE = 'Ship-9.2.3-win64-ship-1.4.1.zip'
$INFO_URL          = "https://github.com/$REPO"
$GAME_FOLDER       = "Ocarina of Time VR"
$GAME_EXE          = "soh.exe"
$DEFAULT_ROOTS     = @("C:\Games", "D:\Games", "E:\Games")
# Optional Djipi 3DS Experience pack (GameBanana mod 477979). File 1810733
# replaced the removed Final Pack file. Its complete payload now uses .otr;
# the former Final Pack used .o2r and remains supported as a manual legacy ZIP.
$DJIPI_URL         = "https://gamebanana.com/dl/1810733"
$DJIPI_PAGE        = "https://gamebanana.com/mods/477979"
$DJIPI_FILE        = "djipi_s_3ds_experience_tot_fix.zip"
$DJIPI_LEGACY_FILE = "djipi_s_3ds_experience_-_final_pack.zip"

# Keep the stable channel and walk back only when a published release
# has no Windows ZIP for this installer.
function Get-LatestShipwrightVR {
    $release = Resolve-GitHubReleaseAsset -Repo $REPO -AssetPatterns @($WINDOWS_PACKAGE) -SkipReleasesWithoutMatchingAsset
    if ($release.Resolved) {
        return @{ Url = [string]$release.Url; Tag = [string]$release.Tag }
    }
    return $null
}

function Get-ShipwrightDownloadedTag {
    param($Latest, [hashtable]$DownloadInfo)
    if ($Latest -and $DownloadInfo -and $DownloadInfo['Url'] -and
        [string]$DownloadInfo['Url'] -eq [string]$Latest.Url) {
        return [string]$Latest.Tag
    }
    return $null
}

function Test-ShipwrightWindowsArchive {
    param([string]$Path)
    Test-ZipPayloadAnchors -Path $Path -MinimumMatches 2 -AnchorPatterns @(
        '(?i)(?:^|\\)soh\.exe$',
        '(?i)(?:^|\\)soh\.(?:otr|o2r)$'
    )
}

function Read-ShipwrightManualTag {
    param([string]$SourcePath)
    if ($SourcePath) { Write-Info ('Selected Windows ZIP: ' + [IO.Path]::GetFileName($SourcePath)) }
    Write-Info 'Confirm the Shipwright-VR release tag shown on the download page before installing this Windows ZIP.'
    Write-Info 'Use the mod release tag, such as v1.4.1. The Ship of Harkinian base version is separate.'
    while ($true) {
        $answer = ('' + (Read-Host '  Shipwright-VR release tag (or Q to cancel)')).Trim()
        if ($answer -ieq 'Q' -or (!$answer -and [Console]::IsInputRedirected -and [Console]::In.Peek() -lt 0)) { return $null }
        if ($answer -match '^v?(\d+\.\d+\.\d+)$') { return ('v' + $Matches[1]) }
        Write-Warn 'Enter the exact stable release tag from the publisher page, or Q to cancel.'
    }
}

Write-Header

Write-Host "  The Legend of Zelda: Ocarina of Time (N64, 1998) - one of the" -ForegroundColor Gray
Write-Host "  most acclaimed games ever made - playable in the headset via" -ForegroundColor Gray
Write-Host "  Shipwright-VR, an OpenVR mod for the Ship of Harkinian PC port." -ForegroundColor Gray
Write-Host "  The 3D world renders in stereo with motion-controller input;" -ForegroundColor Gray
Write-Host "  menus and HUD stay on the flat game window for now (alpha)." -ForegroundColor Gray
Write-Host ""
Write-Host "  YOU MUST PROVIDE YOUR OWN GAME ROM:" -ForegroundColor White
Write-Host "    a Nintendo 64 Ocarina of Time dump you own, as a .z64 file" -ForegroundColor Yellow
Write-Host "    (32 MB). Master Quest works too." -ForegroundColor Yellow
Write-Host "  Nothing from Nintendo is downloaded or included - only the" -ForegroundColor Gray
Write-Host "  Shipwright-VR app is fetched (from the official GitHub releases)." -ForegroundColor Gray
Write-Host "  The game reads the ROM locally and it never leaves your PC." -ForegroundColor Gray
Pause-User "Press Enter to begin the installation or update..." | Out-Null

# ---- 1. pick a writable install root ------------------------
Write-Step 1 5 "Choosing an install or update location"

function Test-WritableRoot {
    param([string]$Root)
    if (-not $Root) { return $false }
    try {
        return Test-InstallerTargetWritable -TargetPath (Join-Path -Path $Root -ChildPath '.pcvrhub_probe_target' -ErrorAction Stop)
    } catch { return $false }
}

function Get-ShipwrightInstallLocation {
    param([string]$Remembered, [string]$ProfileRoot)
    if ($Remembered -and (Test-WritableRoot $Remembered)) {
        $parent = Split-Path -Parent $Remembered
        # The installation itself may be writable even if the parent is protected.
        $stage = if (Test-WritableRoot $parent) { $parent } else { $Remembered }
        return @{ GameRoot = $Remembered; StageParent = $stage }
    }
    if ($Remembered) {
        Write-Warn "The saved game folder is not writable: $Remembered"
        Write-Host "  Choose another root to install a separate copy. Your existing files will stay where they are." -ForegroundColor Gray
    }
    $defaults = @($DEFAULT_ROOTS)
    if ($ProfileRoot) { $defaults += $ProfileRoot }
    while ($true) {
        $chosen = (Read-Host '  Install root [Enter = try defaults, Q = cancel]').Trim().Trim('"')
        if ($chosen -eq 'Q') { return $null }
        $roots = if ($chosen) { @($chosen) } else { $defaults }
        foreach ($root in $roots) {
            if (-not (Test-WritableRoot $root)) { continue }
            $target = Join-Path $root $GAME_FOLDER
            if (Test-WritableRoot $target) { return @{ GameRoot = $target; StageParent = $root } }
        }
        if ($chosen) { Write-Fail "Cannot write to the game or staging folder under $chosen." }
        else { Write-Fail 'None of the default game locations is writable. Enter a folder you can write to, or press Q.' }
    }
}

Write-Host "  The '$GAME_FOLDER' folder is created inside the selected root." -ForegroundColor Gray
Write-Host "  Defaults: C:\Games, D:\Games, E:\Games, then your local PCVR Games folder." -ForegroundColor Gray
$rememberedGameRoot = Get-PCVRRememberedGameFolder -ProbeFiles @('soh.exe')
$profileGameRoot = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'PCVR Games' }
$location = Get-ShipwrightInstallLocation -Remembered $rememberedGameRoot -ProfileRoot $profileGameRoot
if (-not $location) {
    Pause-User 'Press Enter to exit.' | Out-Null
    if ($env:PCVR_HUB_INSTALL_RUN_ID) { exit 75 }
    exit 0
}
$installRoot = $location.StageParent
$gameRoot = $location.GameRoot
Write-OK "Game folder: $gameRoot"

# ---- 2. download the latest Shipwright-VR release ------------
$InstallMode = Read-UpdateOrInstall -GameFolder $gameRoot -ModFile $GAME_EXE
if ($InstallMode -eq 'cancel') {
    Pause-User 'Press Enter to exit.'
    if ($env:PCVR_HUB_INSTALL_RUN_ID) { exit 75 }
    exit 0
}
if ($InstallMode -eq "update") { Write-Info "Update mode - re-downloading the latest version and replacing the app files." }

Write-Step 2 5 "Downloading Shipwright-VR (latest release)"

$stageId = [Guid]::NewGuid().ToString('N')
$tmp = Join-Path $installRoot "_hub_shipwright_$stageId"
try {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Path $tmp -Force -ErrorAction Stop | Out-Null
} catch {
    Write-Fail "Could not create a temp folder under $installRoot : $_"
    Pause-User "Press Enter to exit..." | Out-Null
    exit 1
}
$zipDest = Join-Path $tmp "ShipwrightVR_latest.zip"

Write-Info "Checking GitHub for the latest stable Windows ZIP..."
$latest = Get-LatestShipwrightVR
if ($latest) {
    $windowsTag = $latest.Tag
    $windowsFile = [IO.Path]::GetFileName(([uri]$latest.Url).AbsolutePath)
    Write-OK "Latest stable Windows release: $windowsTag"
} else {
    $windowsTag = $REVIEWED_WINDOWS_TAG
    $windowsFile = $REVIEWED_WINDOWS_FILE
    Write-Warn "GitHub did not confirm the current Windows release. The manual link opens the last reviewed Windows release ($windowsTag)."
}
$windowsPage = "$RELEASES_PAGE/tag/$([uri]::EscapeDataString($windowsTag))"
$env:PCVR_HUB_RECOVERY_PAGE = $windowsPage
$downloadInfo = @{}
$manualInstructions = "On the release page, choose the Windows ZIP named $windowsFile. It contains soh.exe and soh.otr or soh.o2r. An Android APK cannot be used. Paste or drop the ZIP, then confirm its Shipwright-VR release tag."
if ($latest) {
    $downloadResult = Invoke-SafeDownload -Urls @([string]$latest.Url) -Destination $zipDest `
        -DownloadInfo $downloadInfo -AllowSkip $false -DisableGitHubAssetReresolution -FunctionalPayloadOnly `
        -Validator ${function:Test-ShipwrightWindowsArchive} `
        -Label "Shipwright-VR Windows release" `
        -ManualUrl $windowsPage `
        -Instructions $manualInstructions `
        -SkipMessage ""
} else {
    $downloadResult = Invoke-InstallerFallback -Action "download Shipwright-VR" `
        -Subject "a stable Shipwright-VR Windows release" -Url $windowsPage `
        -DestFile $zipDest -Instructions $manualInstructions -AllowSkip $false `
        -FileValidator { param([string]$Candidate) Test-DownloadedPayload -Path $Candidate -IntendedPath $zipDest -Validator ${function:Test-ShipwrightWindowsArchive} } `
        -RetryCheck { Test-DownloadedPayload -Path $zipDest -Validator ${function:Test-ShipwrightWindowsArchive} } `
        -RecoveryInfo $downloadInfo
}
if ([string]$downloadResult -eq 'quit') { exit 1 }

if (-not (Test-DownloadedPayload -Path $zipDest -Validator ${function:Test-ShipwrightWindowsArchive})) {
    throw 'The Windows ZIP is missing or incomplete. Select a ZIP containing soh.exe and soh.otr or soh.o2r.'
}
$relTag = Get-ShipwrightDownloadedTag -Latest $latest -DownloadInfo $downloadInfo
if (-not $relTag) {
    $relTag = Read-ShipwrightManualTag -SourcePath $downloadInfo['SourcePath']
    if (-not $relTag) {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Write-Info 'Setup cancelled before any game files were replaced.'
        Pause-User 'Press Enter to close setup...'
        if ($env:PCVR_HUB_INSTALL_RUN_ID) { exit 75 }
        exit 0
    }
    Write-Info "Manual Windows package confirmed as $relTag."
}
Write-OK "Shipwright-VR archive ready: $zipDest"

# ---- 3. extract into the game folder ------------------------
Write-Step 3 5 "Installing Shipwright-VR"

# Preserve the user's game data across a reinstall: the generated .otr
# archives (built from their ROM on first run), saves, mods and settings
# all live in the game folder.
if ($InstallMode -eq "update" -and (Test-Path -LiteralPath $gameRoot -PathType Container)) {
    Write-Info "Keeping your saves, settings and generated game archives."
}

# Payload-verified extract: current releases are FLAT (soh.exe in the
# zip root), but Get-ExtractedPayloadRoot also survives a future
# wrapper folder. Merge is per-file, so oot.otr / saves / mods and
# shipofharkinian.json in an existing install stay untouched.
$exRes = Expand-ArchiveToTarget -ArchivePath $zipDest -TargetDir $gameRoot `
            -RelModFile $GAME_EXE -Markers @("soh.exe","soh.otr","soh.o2r") `
            -Label "Shipwright-VR" `
            -SkipMessage "Skipped - the archive was not unpacked, so the game is not installed."
if ([string]$exRes -eq "quit") { try { Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue } catch {}; Pause-User "Press Enter to exit."; exit 1 }

if (-not (Test-Path -LiteralPath ([System.IO.Path]::Combine($gameRoot, $GAME_EXE)))) {
    Write-Fail "$GAME_EXE is missing after extraction - the package layout may have changed."
    Write-Info "Get it manually from:"
    Write-Info "  $RELEASES_PAGE"
    try { Remove-Item -LiteralPath $tmp -Recurse -Force -EA SilentlyContinue } catch {}
    Pause-User "Press Enter to exit."; exit 1
}
Write-OK "Shipwright-VR installed to: $gameRoot"
try { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue } catch {}

# ---- 4. your Ocarina of Time ROM ----------------------------
Write-Step 4 5 "Your Ocarina of Time ROM"

Write-Host "  Needed: a Nintendo 64 .z64 dump of Ocarina of Time or Master" -ForegroundColor White
Write-Host "  Quest, exactly 33,554,432 bytes (32 MB). Most regions and" -ForegroundColor White
Write-Host "  revisions work; this checker settles your exact file:" -ForegroundColor White
Write-Host "     https://ship.equipment/" -ForegroundColor Cyan
Write-Host ""
Write-Host " >>> Drag your ROM onto this window, then press Enter. " -ForegroundColor Black -BackgroundColor Yellow
Write-Host "     Enter on its own skips this - soh.exe then asks for the ROM" -ForegroundColor Gray
Write-Host "     on its first start." -ForegroundColor Gray
$romIn = (Read-Host "  ROM path (or Enter to skip)").Trim().Trim('"')
if ($romIn -and (Test-Path -LiteralPath $romIn -PathType Leaf)) {
    try {
        $rom = Get-Item -LiteralPath $romIn -ErrorAction Stop
        if ($rom.Extension -ine '.z64' -or $rom.Length -ne 33554432) {
            Write-Warn 'Choose a 32 MB .z64 ROM. You can select it when soh.exe starts.'
        } else {
            $romTarget = Join-Path $gameRoot $rom.Name
            if ([IO.File]::Exists($romTarget)) {
                Write-Info 'A ROM with this name already exists. The existing ROM was kept.'
            } else {
                [IO.File]::Copy($rom.FullName, $romTarget, $false)
                Write-OK "ROM copied next to soh.exe - it will be picked up on first launch."
            }
        }
    } catch {
        Write-Warn "Could not copy the ROM: $_"
        Write-Host "    Put it into this folder yourself, or pick it when soh.exe asks:" -ForegroundColor Gray
        Write-Host "    $gameRoot" -ForegroundColor Cyan
    }
} elseif ($romIn) {
    Write-Warn "That file was not found - soh.exe will ask for the ROM on first start."
} else {
    Write-Info "Skipped - soh.exe will ask for the ROM on its first start."
}

# ---- 5. shortcut + Hub markers ------------------------------
Write-Step 5 5 "Finishing up"

$exePath = Join-Path $gameRoot $GAME_EXE
$lnk = New-DesktopShortcut -TargetPath $exePath -ShortcutName "Ocarina of Time VR" `
         -WorkingDir $gameRoot -IconPath $exePath `
         -Description "The Legend of Zelda: Ocarina of Time in the headset (Shipwright-VR)"
if ($lnk) { Write-OK "Desktop shortcut created: Ocarina of Time VR" }
else      { Write-Warn "Could not create the desktop shortcut - use 'Start in VR' in the Hub." }

# ---- HD texture pack (optional) -----------------------------
# OoT Reloaded 4K (evilgames.eu): a ~4 GB .7z holding a single .o2r that
# Ship of Harkinian loads whatever sits in its mods\ folder by itself.
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host "  OPTIONAL: HD texture pack (OoT Reloaded 4K)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  4K textures for Ocarina of Time. Download and unpack take a" -ForegroundColor White
Write-Host "  while - about 4 GB, with a progress percentage." -ForegroundColor White
Write-Host ""
$existingHdPack = Get-ShipwrightInstalledHdPack -ModsDir (Join-Path $gameRoot 'mods')
$doHd = Read-ShipwrightOptionalPackChoice -Name 'OoT Reloaded 4K' -InstalledFiles @($existingHdPack)
if ($doHd) {
    $hdUrl  = "https://evilgames.eu/files/texture-packs/oot-reloaded-v11.0.0-soh-o2r-4k.7z"
    $hdName = "oot-reloaded-v11.0.0-soh-o2r-4k.7z"
    $hdTmp  = Join-Path $installRoot "_hub_shipwright_hd_$stageId"
    try { if (Test-Path -LiteralPath $hdTmp) { Remove-Item -LiteralPath $hdTmp -Recurse -Force -EA SilentlyContinue }; New-Item -ItemType Directory -Path $hdTmp -Force | Out-Null } catch {}
    $hd7z   = Join-Path $hdTmp $hdName

    # Before pulling ~4 GB, see if the user already has the exact file in
    # their Downloads folder and offer to reuse it.
    $usedLocal = $false
    $dlHit = Join-Path (Get-PCVRDownloadsFolder) $hdName
    if (Test-Path -LiteralPath $dlHit) {
        Write-Host ""
        Write-OK "Found '$hdName' already in your Downloads folder."
        $useDl = ""
        while ($useDl -notin @("y","Y","n","N")) { $useDl = (Read-Host "  Use that file instead of downloading ~4 GB again? (Y/N)").Trim() }
        if ($useDl -in @("y","Y")) {
            try { Copy-Item -LiteralPath $dlHit -Destination $hd7z -Force -ErrorAction Stop; $usedLocal = $true; Write-OK "Using the file from Downloads." }
            catch { Write-Warn "Could not use that file: $($_.Exception.Message)" }
        }
    }

    if (-not $usedLocal) {
        Write-Host ""
        Invoke-SafeDownload -Urls @($hdUrl) -Destination $hd7z `
            -Label "OoT Reloaded 4K (~4 GB)" `
            -ManualUrl $hdUrl `
            -Instructions "Download '$hdName' from the link that opened, save it as '$hd7z', then choose Retry." `
            -SkipMessage "Skipped the HD texture pack." | Out-Null
    }

    if (Test-Path -LiteralPath $hd7z) {
        $sevenZip = Get-SevenZip
        $modsDir  = Join-Path $gameRoot "mods"
        if ($sevenZip) {
            $hdOut = Join-Path $hdTmp "extract"
            $hdDone = $false
            while (-not $hdDone) {
                Write-Host ""
                $ok7z = Expand-7zWithProgress -SevenZip $sevenZip -Archive $hd7z -Dest $hdOut -Label "HD textures"
                $o2r = $null
                if ($ok7z) { $o2r = Get-ChildItem -LiteralPath $hdOut -Recurse -Filter "*.o2r" -File -EA SilentlyContinue | Select-Object -First 1 }
                if ($o2r) {
                    try {
                        if (-not (Test-Path -LiteralPath $modsDir)) { New-Item -ItemType Directory -Path $modsDir -Force | Out-Null }
                        Copy-Item -LiteralPath $o2r.FullName -Destination (Join-Path $modsDir $o2r.Name) -Force -ErrorAction Stop
                        Write-OK "HD textures installed: mods\$($o2r.Name)"
                        Write-Host ""
                        Write-Host "  Current builds pick anything in mods\ up by themselves -" -ForegroundColor Gray
                        Write-Host "  there is nothing to switch on. Press Tab during play to" -ForegroundColor Gray
                        Write-Host "  toggle the textures off and on." -ForegroundColor Gray
                    } catch { Write-Warn "Could not copy the .o2r into mods\: $($_.Exception.Message)" }
                    $hdDone = $true
                } else {
                    # Extraction failed (or produced no .o2r). Don't just skip
                    # and waste the ~4 GB download - let the user retry or
                    # finish it by hand.
                    Write-Host ""
                    Write-Warn "The HD texture pack could not be unpacked automatically."
                    Write-Host "  You don't have to lose the download. Choose:" -ForegroundColor White
                    Write-Host "   [R] Retry the extraction" -ForegroundColor White
                    Write-Host "   [O] Open the .7z and the game's mods folder, so you can" -ForegroundColor White
                    Write-Host "       unpack it yourself and drop the .o2r into mods\" -ForegroundColor White
                    Write-Host "   [S] Skip the HD textures (you can add them later)" -ForegroundColor White
                    $ch = (Read-Host "  R / O / S").Trim().ToUpper()
                    if ($ch -eq "R") { continue }
                    elseif ($ch -eq "O") {
                        try { if (-not (Test-Path -LiteralPath $modsDir)) { New-Item -ItemType Directory -Path $modsDir -Force | Out-Null } } catch {}
                        # Move the .7z out of the temp dir (which gets wiped
                        # below) into the game folder so it survives.
                        $persist = Join-Path $gameRoot $hdName
                        try { Move-Item -LiteralPath $hd7z -Destination $persist -Force -ErrorAction Stop } catch { $persist = $hd7z }
                        try { Start-Process explorer.exe "/select,`"$persist`"" } catch { try { Start-Process explorer.exe (Split-Path -Parent $persist) } catch {} }
                        try { Start-Process explorer.exe $modsDir } catch {}
                        Write-Host ""
                        Write-Host "  Archive: $persist" -ForegroundColor Cyan
                        Write-Host "  Unpack it (right-click > 7-Zip > Extract, or double-click)," -ForegroundColor Gray
                        Write-Host "  then copy the .o2r file into:" -ForegroundColor Gray
                        Write-Host "    $modsDir" -ForegroundColor Cyan
                        Write-Host ""
                        Read-Host "  Press Enter once you've placed the .o2r (or to continue without it)" | Out-Null
                        $placed = Get-ChildItem -LiteralPath $modsDir -Filter "*.o2r" -File -EA SilentlyContinue | Select-Object -First 1
                        if ($placed) {
                            Write-OK "Found HD textures: mods\$($placed.Name)"
                            Write-Host "  Loads by itself on the next start (Tab toggles the" -ForegroundColor Gray
                            Write-Host "  textures off and on during play)." -ForegroundColor Gray
                        } else {
                            Write-Info "No .o2r in mods yet - the archive is at $persist for later."
                        }
                        $hdDone = $true
                    }
                    else { Write-Info "Skipped the HD texture pack."; $hdDone = $true }
                }
            }
        } else {
            Write-Warn "7-Zip unavailable - skipped the HD texture pack."
        }
    } else {
        Write-Info "HD texture pack not downloaded - skipped."
    }
    try { Remove-Item -LiteralPath $hdTmp -Recurse -Force -EA SilentlyContinue } catch {}
}

# ---- Djipi's 3DS Experience (optional, 3D backgrounds) -------
# GameBanana mod 477979. Ocarina of Time draws Castle Town and many
# interiors with flat pre-rendered backdrops; in VR those sit in front
# of the player and block the view (the "feel your way to the exit"
# problem). This pack ships real 3D geometry for those scenes, so the
# 2D backdrops can be switched off and the rooms render properly.
# The current ZIP contains a flat .otr payload. The removed legacy Final Pack
# used nested folders and .o2r files. The installer identifies both layouts by
# their required numbered background payload, not by a broad filename guess.
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host "  OPTIONAL: Djipi's 3DS Experience (3D backgrounds)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  Castle Town and many interiors are flat backdrops that block" -ForegroundColor White
Write-Host "  your view in VR. This pack replaces them with real 3D geometry." -ForegroundColor White
Write-Host "  Browser download, about 625 MB. It can take a while." -ForegroundColor White
Write-Host ""
$existingDjipi = @(Get-ShipwrightInstalledDjipiBackgrounds -ModsDir (Join-Path $gameRoot 'mods'))
$doDjipi = Read-ShipwrightOptionalPackChoice -Name "Djipi's 3DS Experience" -InstalledFiles $existingDjipi

$djipiInstalled = ($existingDjipi.Count -eq 2)
$djipiMode      = ""
if ($doDjipi) {
    $djipiInstalled = $false

    # -- which look --------------------------------------------
    Write-Host ""
    # [2] IS THE RECOMMENDATION, INDEPENDENTLY OF THE HD PACK. The full
    # pack can cause crashes in cutscenes - demonstrated on a real
    # machine with Saria's mod from the pack: that one part turned off,
    # crash gone. So it is NOT the VR mod. The plain 3D backgrounds are
    # the part VR actually needs; the rest is looks.
    Write-Host "   [2] Only the 3D backgrounds - RECOMMENDED." -ForegroundColor Green
    Write-Host "       This is the part VR actually needs, and it pairs with" -ForegroundColor Gray
    Write-Host "       the HD textures." -ForegroundColor Gray
    Write-Host ""
    Write-Host "   [1] The whole 3DS look - can cause problems." -ForegroundColor Gray
    Write-Host "       Character and world replacements from the full pack" -ForegroundColor Gray
    Write-Host "       have been seen to CRASH CUTSCENES (traced to Saria's" -ForegroundColor Gray
    Write-Host "       model). Purely cosmetic, and not for use with the HD" -ForegroundColor Gray
    Write-Host "       textures." -ForegroundColor Gray
    if ($doHd -or $existingHdPack) {
        Write-Host "  You installed the HD pack - take [2]." -ForegroundColor Cyan
    }
    Write-Host ""
    $djipiPick = ""
    while ($djipiPick -notin @("1","2")) { $djipiPick = (Read-Host "  Your choice (Enter or 2 for the backgrounds, 1 for the full look)").Trim(); if ($djipiPick -eq "") { $djipiPick = "2" } }
    $djipiMode = if ($djipiPick -eq "1") { "full" } else { "bg" }
    if ($djipiMode -eq "full") {
        Write-Host ""
        Write-Warn "Full pack chosen - if a cutscene crashes, this is the first"
        Write-Host "   thing to remove. The backgrounds alone (choice 2) are the" -ForegroundColor White
        Write-Host "   part VR needs." -ForegroundColor White
    }

    # -- get the archive (browser download, then disk scan) -----
    # Accept browser duplicate suffixes such as " (1)", but only for the two
    # known publisher basenames. Functional payload validation below remains
    # the authority before a single file can be copied.
    $djPat = @("djipi_s_3ds_experience_tot_fix*.zip", "djipi_s_3ds_experience_-_final_pack*.zip")
    $djZip = Find-PredownloadedFile -Patterns $djPat -Label "the Djipi 3DS Experience pack"
    if (-not $djZip) {
        Write-Host ""
        Write-Host "  Enter starts '$DJIPI_FILE' in your browser." -ForegroundColor White
        Write-Host "  Leave it running until the browser says it is complete." -ForegroundColor White
        Write-Host "  If it does not start: $DJIPI_PAGE" -ForegroundColor Gray
        Pause-User "Press Enter to start the download in your browser..."
        try { Start-Process $DJIPI_URL } catch { Write-Warn "Open this yourself: $DJIPI_URL" }
        Pause-User "Press Enter once the download has finished..."
        $djZip = Find-PredownloadedFile -Patterns $djPat -Label "the Djipi 3DS Experience pack" -PageAlreadyOpen
    }
    while (-not $djZip) {
        Write-Host ""
        Write-Host "  Drag the downloaded ZIP into this window, or paste its full" -ForegroundColor Yellow
        Write-Host "  path, then press Enter (leave empty to skip this pack):" -ForegroundColor White
        $djIn = (Read-Host "  ZIP path").Trim().Trim('"').Trim("'")
        if (-not $djIn) { Write-Info "Skipped Djipi's 3DS Experience."; break }
        if (Test-Path -LiteralPath $djIn) {
            if ($djIn -match '(?i)\.zip$') { $djZip = $djIn; Write-OK "Archive located: $djZip" }
            else { Write-Warn "That is not a .zip file: $djIn" }
        } else { Write-Warn "File not found: $djIn" }
    }

    # -- unpack, prove the functional payload, then copy it ------
    if ($djZip) {
        $djTmp = Join-Path $installRoot "_hub_shipwright_djipi_$stageId"
        $djRetryZip = Join-Path $installRoot "_hub_shipwright_djipi_$stageId.zip"
        while ($djZip -and -not $djipiInstalled) {
            try {
                if (Test-Path -LiteralPath $djTmp) { Remove-Item -LiteralPath $djTmp -Recurse -Force -EA SilentlyContinue }
                New-Item -ItemType Directory -Path $djTmp -Force | Out-Null
            } catch {}
            $djOut = Join-Path $djTmp "extract"

            Write-Host ""
            Write-Info "Unpacking the pack - about 625 MB, this takes a moment..."
            $okDj = $false
            $sevenZipDj = Get-SevenZip
            if ($sevenZipDj) {
                $okDj = Expand-7zWithProgress -SevenZip $sevenZipDj -Archive $djZip -Dest $djOut -Label "Djipi 3DS Experience"
            }
            if (-not $okDj) {
                try { Expand-Archive -LiteralPath $djZip -DestinationPath $djOut -Force -ErrorAction Stop; $okDj = $true }
                catch { Write-Warn "Could not unpack the archive: $($_.Exception.Message)" }
            }

            $djPayload = if ($okDj) { Get-ShipwrightDjipiPayload -Root $djOut } else { $null }
            if (-not $djPayload -or -not $djPayload.IsComplete) {
                Write-Warn "This is not a complete compatible Djipi pack. Nothing was copied."
                Write-Host "  A usable package must contain both numbered background files:" -ForegroundColor Gray
                Write-Host "    Djipi's 3DE - 26 Background 3DS.otr (or .o2r)" -ForegroundColor Gray
                Write-Host "    Djipi's 3DE - 27 Background Textures.otr (or .o2r)" -ForegroundColor Gray
                $djRecovery = Invoke-InstallerFallback -Action "Djipi 3DS Experience package verification" `
                    -Subject "the complete Djipi 3DS Experience ZIP" `
                    -Url $DJIPI_PAGE `
                    -Instructions "Download the current complete ZIP from Files. A small patch or similarly named archive is not enough." `
                    -DestFile $djRetryZip `
                    -FileValidator { param($candidate) Test-DownloadedPayload -Path $candidate -IntendedPath "Djipi-3DS-Experience.zip" } `
                    -SkipMessage "Skipped Djipi's 3DS Experience; Shipwright-VR itself remains installed."
                if ($djRecovery -eq 'retry' -and (Test-Path -LiteralPath $djRetryZip -PathType Leaf)) {
                    $djZip = $djRetryZip
                    continue
                }
                break
            }

            $djPick = if ($djipiMode -eq "bg") {
                @($djPayload.BackgroundFiles)
            } else {
                @($djPayload.AllPayloadFiles)
            }
            $djModsDir = Join-Path $gameRoot "mods"
            try { if (-not (Test-Path -LiteralPath $djModsDir)) { New-Item -ItemType Directory -Path $djModsDir -Force | Out-Null } } catch {}
            $djCopied = 0
            foreach ($f in $djPick) {
                try {
                    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $djModsDir $f.Name) -Force -ErrorAction Stop
                    $djCopied++
                } catch { Write-Warn "Could not copy $($f.Name): $($_.Exception.Message)" }
            }
            if ($djCopied -eq $djPick.Count -and $djCopied -gt 0) {
                $djipiInstalled = $true
                Write-OK "$djCopied file(s) copied into mods\"
                if ($djipiMode -eq "bg") {
                    foreach ($f in $djPick) { Write-Host "    $($f.Name)" -ForegroundColor Gray }
                }
                if ($djPayload.SkilarFileCount -gt 0) {
                    Write-Info "Left out: Skilar's Art Plus Link ($($djPayload.SkilarFileCount) file(s))."
                }
                if ($djipiMode -eq "full" -and ($doHd -or $existingHdPack)) {
                    Write-Host ""
                    Write-Warn "You now have BOTH the 3DS look and the HD texture pack in mods\."
                    Write-Host "  They are two different art styles for the same surfaces. For" -ForegroundColor Gray
                    Write-Host "  the 3DS look, delete this file from the mods folder:" -ForegroundColor Gray
                    Write-Host "    OoT_Reloaded_v11.0.0_4K.o2r" -ForegroundColor Cyan
                }
            } else {
                Write-Warn "Only $djCopied of $($djPick.Count) required files could be copied."
                [void](Invoke-InstallerFallback -Action "copy the Djipi files into the mods folder" `
                    -SourceFolder $djOut -DestFolder $djModsDir `
                    -RetryCheck { @($djPick | Where-Object { -not (Test-Path -LiteralPath (Join-Path $djModsDir $_.Name) -PathType Leaf) }).Count -eq 0 } `
                    -SkipMessage "Djipi's optional asset pack remains incomplete; Shipwright-VR itself remains installed.")
                $djipiInstalled = (@($djPick | Where-Object { -not (Test-Path -LiteralPath (Join-Path $djModsDir $_.Name) -PathType Leaf) }).Count -eq 0)
                break
            }
        }
        try { Remove-Item -LiteralPath $djTmp -Recurse -Force -EA SilentlyContinue } catch {}
        try { Remove-Item -LiteralPath $djRetryZip -Force -EA SilentlyContinue } catch {}
    }
}

$contract = New-PCVRInstallerContract -Id 'legend-of-zelda-ocarina-of-time-vr' -GameName 'Shipwright-VR' `
    -Acquisition GitHub -AntivirusNotice -ReleasePageUrl $RELEASES_PAGE -RequiredInstalledFileGroups @('soh.exe','soh.otr|soh.o2r')
[void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $gameRoot -Version $relTag -Route Standalone `
    -InstalledPathReceiptPaths @(Join-Path $SCRIPT_DIR '.installed_path') `
    -InstalledVersionReceiptPaths @(Join-Path $SCRIPT_DIR '.installed_version'))
try { Write-PCVRAtomicText -Path (Join-Path $SCRIPT_DIR '.launch_exe') -Value $exePath }
catch { Write-Warn 'The optional launcher shortcut could not be refreshed. Open soh.exe from the installed folder if needed.' }

# -------------------------------------------------------------
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host " Setup complete!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  REQUIRED SETTINGS - without these the headset stays black or" -ForegroundColor Cyan
Write-Host "  the image is broken:" -ForegroundColor Cyan
Write-Host ""
Write-Host "   Graphics backend         " -NoNewline -ForegroundColor White; Write-Host " DirectX11 (default) " -ForegroundColor Black -BackgroundColor Yellow
Write-Host "   Window aspect ratio      " -NoNewline -ForegroundColor White; Write-Host " 4:3 " -ForegroundColor Black -BackgroundColor Yellow
Write-Host "   MSAA                     " -NoNewline -ForegroundColor White; Write-Host " Off " -ForegroundColor Black -BackgroundColor Yellow
Write-Host "   Internal Resolution      " -NoNewline -ForegroundColor White; Write-Host " 100% " -ForegroundColor Black -BackgroundColor Yellow
Write-Host ""
Write-Host "  Do NOT toggle 'Enable advanced settings' while playing, and" -ForegroundColor Gray
Write-Host "  do not switch to OpenGL." -ForegroundColor Gray
Write-Host ""
Write-Host "  IN-GAME MENU: click the game window on the desktop, press Esc." -ForegroundColor Cyan
Write-Host ""
Write-Host "  ENHANCEMENTS (Esc > VR mod settings > Enhancements, on the right):" -ForegroundColor Cyan
# NOTHING TO SWITCH ON FOR mods\ ANY MORE. Older guides (ours included)
# said to tick "Use Alternate Assets" - current Ship of Harkinian builds no
# longer offer that entry and load the mods folder on their own.
Write-Host "   - Tick 'Disable Black Bar Letterboxes' (bars in cutscenes)." -ForegroundColor Gray
Write-Host ""
# THE FOUR SETTINGS VR ACTUALLY NEEDS - gathered here so they do not have
# to be hunted across three menus. The 2D backdrops used to appear only
# in the Djipi branch further down; this is the place where all four
# stand together.
Write-Host "  +==========================================================+" -ForegroundColor Yellow
Write-Host "  |  THE SETTINGS THAT MATTER FOR VR                         |" -ForegroundColor Yellow
Write-Host "  +==========================================================+" -ForegroundColor Yellow
Write-Host "   Enhancements > Graphics > Mods" -ForegroundColor White
Write-Host "     " -NoNewline; Write-Host " Disable 2D Pre-Rendered Scenes " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host " ON" -ForegroundColor White
Write-Host "     " -NoNewline; Write-Host " Disable Fixed Camera " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host " ON" -ForegroundColor White
Write-Host "   VR Settings > Gameplay" -ForegroundColor White
Write-Host "     " -NoNewline; Write-Host " Hide Link's Body " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host " ON" -ForegroundColor White
Write-Host "   VR Settings > Physical Combat" -ForegroundColor White
Write-Host "     " -NoNewline; Write-Host " Physical Combat " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host " ON" -ForegroundColor White
Write-Host "   The menu layout differs between builds - go by the setting" -ForegroundColor DarkGray
Write-Host "   names, not the path." -ForegroundColor DarkGray
Write-Host ""
Write-Host "  START:" -NoNewline -ForegroundColor Cyan; Write-Host " Start in VR " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host "in the Hub, or the new desktop shortcut." -ForegroundColor Cyan
Write-Host "  The first start builds the game archive from your ROM." -ForegroundColor Gray
Write-Host ""
if ($djipiInstalled) {
    Write-Host "  3D BACKGROUNDS - one more toggle:" -ForegroundColor Cyan
    Write-Host "   Enhancements > Graphics   " -NoNewline -ForegroundColor White; Write-Host " TICK Disable 2D Pre-Rendered Scenes " -ForegroundColor Black -BackgroundColor Yellow
    Write-Host "   (in some builds: 'Disable 2D Pre-rendered Backgrounds')" -ForegroundColor Gray
    Write-Host "   Reads backwards, but it is right: the toggle switches the" -ForegroundColor Gray
    Write-Host "   FLAT backdrops off so the pack's 3D rooms can show. The" -ForegroundColor Gray
    Write-Host "   game says so itself - 'Enable this when using a mod that" -ForegroundColor Gray
    Write-Host "   implements 3D backdrops for these areas.'" -ForegroundColor Gray
    Write-Host "   It takes effect on the next scene change, so leave the area" -ForegroundColor Gray
    Write-Host "   and come back." -ForegroundColor Gray
    Write-Host ""
} else {
    Write-Host "  HEADS UP: rooms with pre-rendered backdrops render broken in" -ForegroundColor Yellow
    Write-Host "  VR. The optional Djipi pack above fixes exactly that." -ForegroundColor Yellow
    Write-Host ""
}
Write-Host "  Menu tips, HUD options and troubleshooting are" -ForegroundColor Gray
Write-Host "  on this game's page in the Hub." -ForegroundColor Gray
Write-Host ""
Write-Host ''
Write-Host '  The Hero of Time answers Hyrule''s call once more.' -ForegroundColor Magenta
Pause-User "Press Enter to exit."
