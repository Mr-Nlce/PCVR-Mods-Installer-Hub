# ============================================================
#  S.T.A.L.K.E.R. Anomaly VR (AoE VR) - launcher bootstrap
# ============================================================
# The mod team ships its own launcher, AoeVrLauncher.exe, which downloads
# the base game + VR modpack from mod.db and SELF-UPDATES. The Hub just
# places that launcher into the Anomaly folder and starts it. The launcher
# is NEVER bundled (Discord-gated + self-updating); the user grabs it and
# drags it in. The Discord post is in RUSSIAN, so we identify the right
# download by POSITION (first link) + the ROCKET icon, never by label text.

. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")

$LAUNCHER_EXE       = "AoeVrLauncher.exe"
$DEFAULT_GAME_DIR   = "C:\games\Anomaly VR"
$DISCORD_INVITE_URL = "https://discord.gg/kGhd7GvJ5F"
$DISCORD_POST_URL   = "https://discord.com/channels/1495664880311734313/1502562334420504577/threads/1547680945929195672"

# ---- console helpers ----
function Write-Header {
    Clear-Host
    Write-Host "============================================================" -ForegroundColor Magenta
    Write-Host "  S.T.A.L.K.E.R. Anomaly VR Mod Installer" -ForegroundColor Cyan
    Write-Host "  Sets up the AoE VR launcher (downloads + auto-updates)" -ForegroundColor Gray
    Write-Host "  Base game: Anomaly 1.5.3 - the launcher fetches it for you" -ForegroundColor Gray
    Write-Host "============================================================" -ForegroundColor Magenta
}
function Write-Step { param([int]$Step,[int]$Total,[string]$Title)
    Write-Host ""; Write-Host "[$Step/$Total] $Title" -ForegroundColor Cyan
    Write-Host "----------------------------------------" -ForegroundColor DarkGray }
function Write-Do   { param($m) Write-Host "  >> $m" -ForegroundColor Yellow }   # a manual action
function Write-OK   { param($m) Write-Host "  [OK] $m" -ForegroundColor Green }
function Write-Info { param($m) Write-Host "     $m"  -ForegroundColor Gray }    # quiet aside
function Write-Warn { param($m) Write-Host "  [!] $m"  -ForegroundColor Yellow }
function Write-Fail { param($m) Write-Host "  [X] $m"  -ForegroundColor Red }
function Pause-User { param($text = "Press Enter to continue...") Write-Host ""; Write-Host "  >>> $text " -ForegroundColor Black -BackgroundColor Yellow; Read-Host }

function Test-LauncherExecutable([string]$Path) {
    try {
        $stream = [IO.File]::OpenRead($Path)
        try {
            if ($stream.Length -lt 128) { return $false }
            $reader = [IO.BinaryReader]::new($stream)
            try {
                if ($reader.ReadUInt16() -ne 0x5A4D) { return $false }
                $stream.Position = 0x3C
                $offset = [int64]$reader.ReadInt32()
                if ($offset -lt 64 -or $offset -gt ($stream.Length - 4)) { return $false }
                $stream.Position = $offset
                return ($reader.ReadUInt32() -eq 0x00004550)
            } finally { $reader.Dispose() }
        } finally { $stream.Dispose() }
    } catch { return $false }
}
function Get-ExeFromUser {
    $downloadDir = Get-PCVRDownloadsFolder
    $downloadCandidates = @()
    if (Test-Path -LiteralPath $downloadDir -PathType Container) {
        $downloadCandidates = @(Get-ChildItem -LiteralPath $downloadDir -Filter '*AoeVrLauncher*.exe' -File -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 3)
    }
    if ($downloadCandidates.Count) {
        Write-Info 'Launcher candidates found in Downloads (choose one explicitly):'
        for ($i = 0; $i -lt $downloadCandidates.Count; $i++) {
            Write-Host ("  [$($i + 1)] " + $downloadCandidates[$i].FullName) -ForegroundColor White
        }
    }
    while ($true) {
        $answer = Read-Host "  Launcher path, number or Q to quit"
        if ($null -eq $answer) { return $null }
        $r = $answer.Trim().Trim('"')
        if ($r -ieq 'Q') { return $null }
        if ($r -match '^[1-3]$' -and [int]$r -le $downloadCandidates.Count) {
            $r = $downloadCandidates[[int]$r - 1].FullName
        }
        if (-not $r) { continue }
        if (-not (Test-Path -LiteralPath $r -PathType Leaf)) { Write-Fail "Not found: $r"; continue }
        if ($r -notmatch '\.exe$') { Write-Fail "That's not an .exe (you may have grabbed the archive)."; continue }
        if (-not (Test-LauncherExecutable $r)) { Write-Fail 'The selected file is not a usable Windows executable. Choose the downloaded launcher or Q to quit.'; continue }
        if ([System.IO.Path]::GetFileName($r) -ne $LAUNCHER_EXE) {
            Write-Warn "The file is named $([System.IO.Path]::GetFileName($r)), not $LAUNCHER_EXE."
            Write-Info 'A publisher rename is possible. Confirm this exact file before copying it as the launcher.'
            $confirm = (Read-Host '  Use this executable anyway? [Y/N]').Trim().ToUpperInvariant()
            if ($confirm -notin @('Y','YES')) { continue }
        }
        return $r
    }
}

Write-Header
Show-AntivirusNotice

# -------------------------------------------------------
# STEP 1: pick the Anomaly folder
# -------------------------------------------------------
# Can we actually create/write here? (catches Program Files / UAC traps for
# a fresh install). For an existing install the caller accepts it before this.
function Test-WritablePath {
    param([string]$Path)
    try {
        $target = if (Test-Path $Path) { $Path } else { Split-Path -Parent $Path }
        if (-not $target) { return $false }
        if (-not (Test-Path $target)) { New-Item -ItemType Directory -Path $target -Force -ErrorAction Stop | Out-Null }
        $probe = Join-Path $target ".pcvrhub_write_probe"
        Set-Content -Path $probe -Value "ok" -ErrorAction Stop
        Remove-Item $probe -Force -ErrorAction SilentlyContinue
        return $true
    } catch { return $false }
}

Write-Step 1 4 "Choose where to install"
Write-Host "  This installs the Anomaly VR launcher. That launcher then" -ForegroundColor White
Write-Host "  downloads the game + the VR modpack for you and keeps them" -ForegroundColor White
Write-Host "  updated - you do not need anything beforehand." -ForegroundColor White
Write-Host "  Current public VR build: alpha 0.5.0. An existing launcher" -ForegroundColor Gray
Write-Host "  obtains that update itself; it does not need replacing." -ForegroundColor Gray
Write-Host ""
Write-Host "  Press ENTER for a fresh install at the recommended location:" -ForegroundColor Yellow
Write-Host "      $DEFAULT_GAME_DIR" -ForegroundColor Gray
Write-Host "  (Recommended. C:\games\ keeps the install away from any 'Program Files' UAC weirdness.)" -ForegroundColor DarkGray
Write-Host "  Or type a different folder to install into." -ForegroundColor Gray
Write-Host "  Or, if you ALREADY have S.T.A.L.K.E.R. Anomaly, drag that folder in." -ForegroundColor DarkGray

$gameDir = Get-PCVRRememberedGameFolder -ProbeFiles @('fsgame.ltx')
if ($gameDir) { Write-OK "Remembered Anomaly folder: $gameDir" }
while (-not $gameDir) {
    $inputPath = (Read-Host "  Folder [Enter = $DEFAULT_GAME_DIR]").Trim().Trim('"').TrimEnd('\')
    if (-not $inputPath) { $cand = $DEFAULT_GAME_DIR } else { $cand = $inputPath }

    if ((Test-Path $cand) -and (Test-Path -LiteralPath "$cand\fsgame.ltx")) {
        # Existing Anomaly install - use as-is.
        Write-OK "Existing Anomaly install found here."
        $gameDir = $cand
        break
    }
    if (Test-WritablePath -Path $cand) {
        if (Test-Path $cand) {
            Write-Warn "Folder exists but has no fsgame.ltx - using it for a fresh setup."
        } else {
            Write-Info "New folder - created once the launcher is placed."
        }
        $gameDir = $cand
    } else {
        Write-Fail "Cannot write to: $cand"
        Write-Info "Pick a spot outside Program Files (e.g. $DEFAULT_GAME_DIR), or run as admin."
    }
}

# Old-installation cleanup. A previous Hub install layered the VR mod via
# JSGME. Those leftover MODS\ folders + JSGME are what the new launcher's
# File Integrity check reports as "Problem (N mods)". Remove ONLY our known
# leftovers - the base game and vr_mods\ are never touched.
if (Test-Path $gameDir) {
    $leftovers = @()
    $modsDir = Join-Path $gameDir "MODS"
    if (Test-Path $modsDir) {
        $leftovers += Get-ChildItem $modsDir -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like "amomaly_aoe_vr*" -or $_.Name -eq "MCM" } |
            ForEach-Object { $_.FullName }
    }
    foreach ($f in @("JSGME.exe", "JSGME.ini")) {
        $p = Join-Path $gameDir $f
        if (Test-Path $p) { $leftovers += $p }
    }
    if ($leftovers.Count -gt 0) {
        Write-Host ""
        Write-Warn "Looks like an older Hub install (JSGME-based VR mod)."
        Write-Info "The launcher's File Integrity check flags these as 'Problem':"
        foreach ($l in $leftovers) { Write-Host "       - $($l.Substring($gameDir.Length).TrimStart('\','/'))" -ForegroundColor DarkGray }
        Write-Info "They are retained so the installer never removes local files automatically."
        Write-Host "       Back them up and remove them manually only if the launcher requires it." -ForegroundColor DarkGray
    }
}

# Re-run guard: launcher already here -> skip the download.
$launcherDest = Join-Path $gameDir $LAUNCHER_EXE
$skipDownload = (Test-Path -LiteralPath $launcherDest -PathType Leaf)
if ($skipDownload -and -not (Test-LauncherExecutable $launcherDest)) {
    Write-Fail "An existing $LAUNCHER_EXE is not a usable Windows executable."
    Write-Do 'Move that file aside or replace it with the publisher launcher, then run setup again.'
    Pause-User 'Press Enter to exit...'
    exit 1
}
if ($skipDownload) { Write-OK "$LAUNCHER_EXE already here - skipping download." }

# -------------------------------------------------------
# STEP 2: get the launcher (Discord-gated, RUSSIAN post)
# -------------------------------------------------------
Write-Step 2 4 "Get the launcher"
if (-not $skipDownload) {
    Write-Host "  The launcher is on the mod's Discord - you must JOIN the server." -ForegroundColor White
    Pause-User "Press Enter to open the invite..."
    try { Start-Process $DISCORD_INVITE_URL } catch { Write-Info $DISCORD_INVITE_URL }

    # Bring focus back to the console BEFORE showing the next instructions,
    # so they don't print in the background while the user is still joining.
    Pause-User "Joined the server? Press Enter for the next step..."
    Write-Host ""
    Write-Do  "In the post that opens: click the FIRST Google Drive link (after the ROCKET icon)."
    Write-Info "The second link is the manual archive - skip it."
    Pause-User "Press Enter to open the download post..."
    try { Start-Process $DISCORD_POST_URL } catch { Write-Info "$DISCORD_POST_URL (must be a server member)" }

    Write-Host ""
    Write-Do  "Once it's downloaded, return here. Downloads will be searched; you can also drag the EXE in."
    Pause-User 'Press Enter after the launcher download is complete...'
    $src = Get-ExeFromUser
    if (-not $src) { Write-Fail 'Setup cancelled before the launcher was copied.'; Pause-User 'Press Enter to exit...'; exit 1 }

    # Create the folder now - only once we actually have the launcher.
    if (-not (Test-Path $gameDir)) {
        try { New-Item -ItemType Directory -Path $gameDir -Force | Out-Null }
        catch { Write-Fail "Could not create: $gameDir"; Pause-User "Press Enter to exit"; return }
    }
    try {
        Copy-Item -LiteralPath $src -Destination $launcherDest -Force
        Write-OK "Launcher placed in: $gameDir"

        # NO ARCHIVE HERE - the user hands over the launcher itself, so
        # recovery just copies their file in again. The folder to exclude
        # is where the launcher lives, which is all this installer places.
        $avFilesOk = Confirm-PlacedFilesSurvive `
            -Paths @($launcherDest) `
            -GameDir $gameDir `
            -Recopy {
                if (Test-Path -LiteralPath $src) {
                    # Even without an archive, the second write starts on
                    # excluded ground. This mirrors the archive recovery
                    # path used by the other installers.
                    $stage = Join-Path $gameDir "_pcvrhub_restage"
                    try {
                        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
                        New-Item -ItemType Directory -Path $stage -Force | Out-Null
                        $localLauncher = Join-Path $stage $LAUNCHER_EXE
                        Copy-Item -LiteralPath $src -Destination $localLauncher -Force -ErrorAction Stop
                        Copy-Item -LiteralPath $localLauncher -Destination $launcherDest -Force -ErrorAction Stop
                    } catch { Write-Warn "Could not copy it in again: $($_.Exception.Message)" }
                    finally { if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue } }
                } else {
                    Write-Warn "Your copy of the launcher is gone too - download it again, the exclusion is set now."
                }
            }
        if (-not $avFilesOk) {
            Write-Fail "The launcher could not be restored after the antivirus check."
            Pause-User "Press Enter to exit, then run the installer again."
            return
        }
    } catch {
        Write-Fail "Could not copy it in."
        Write-Do  "Move it to $gameDir yourself."
        Pause-User "Done? Press Enter (or close to exit)"
        if (-not (Test-Path $launcherDest)) { return }
    }
}

# -------------------------------------------------------
# STEP 3: start the launcher
# -------------------------------------------------------
Write-Step 3 4 "Start the launcher"
Write-Do  "Pressing Enter launches it - accept the UAC / admin prompt that pops up."
Write-Host "  Once it opens (it's in Russian):" -ForegroundColor White
Write-Do  "Top-right: switch RU -> EN (skip if you read Russian)."
Write-Do  "Then click 'Update & Play'."
Pause-User "Press Enter to start the launcher..."
try {
    Start-Process -FilePath $launcherDest -WorkingDirectory $gameDir -Verb RunAs
    Write-OK "Launcher started."
} catch {
    Write-Warn "Couldn't start it (UAC declined?)."
    Write-Do  "Start it yourself: $launcherDest"
}

# -------------------------------------------------------
# STEP 4: desktop shortcut + marker
# -------------------------------------------------------
Write-Step 4 4 "Desktop shortcut"
if (Test-Path $launcherDest) {
    try {
        $sc = New-DesktopShortcut -LnkPath "$env:USERPROFILE\Desktop\Anomaly VR.lnk" -TargetPath $launcherDest -WorkingDir $gameDir -IconPath "$launcherDest,0"
        Write-OK "Desktop shortcut 'Anomaly VR' created."
    } catch { Write-Warn "Couldn't create the shortcut." }
} else {
    Write-Warn "Launcher not placed yet - skipping shortcut."
}
try { Set-Content -Path (Join-Path $PSScriptRoot ".installed_path") -Value $gameDir -Encoding UTF8 -Force } catch {}

# -------------------------------------------------------
# Done
# -------------------------------------------------------
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host "  Done. Updates run THROUGH the launcher - just hit Updates." -ForegroundColor Green
Write-Host "  The Hub's" -NoNewline -ForegroundColor Gray; Write-Host " Start in VR " -NoNewline -ForegroundColor Black -BackgroundColor Yellow; Write-Host "runs it too." -ForegroundColor Gray
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "  Stay out of the anomalies, stalker. The Zone notices." -ForegroundColor Magenta
Write-Host ""
Pause-User "Press Enter to exit"
