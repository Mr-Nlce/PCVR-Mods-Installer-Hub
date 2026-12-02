# ============================================================
# Left 4 Dead 2 - L4D2VR Mod Installer
# ============================================================


# Load installer-safety helpers (Invoke-SafeDownload,
# Invoke-InstallerFallback, Get-GameFolderInteractive).
# These replace hard "exit 1" aborts with manual fallback prompts.
. (Join-Path $PSScriptRoot "..\Modules\InstallerSafety.ps1")
. (Join-Path $PSScriptRoot "..\Modules\InstallerFoundation.ps1")

$Host.UI.RawUI.WindowTitle = "Left 4 Dead 2 VR Mod Installer"
$ErrorActionPreference = "Stop"

$GAME_NAME = "Left 4 Dead 2"
$GAME_EXE = "left4dead2.exe"

# L4D2VR is now hosted under keyou91 (was liu547161153). The author
# sometimes updates the ZIP under the same release tag without bumping
# the version, so we always fetch the latest asset via GitHub API
# rather than pinning a static download URL.
$GITHUB_RELEASES_URL = "https://github.com/keyou91/l4d2vr/releases"
$L4D2VR_ASSET_NAME = "L4D2VR.zip"
$l4d2FixtureMode = $env:PCVR_HUB_TEST_MODE -eq '1'
if ($l4d2FixtureMode) {
 if (-not $env:PCVR_L4D2_TEST_ROOT) { throw 'L4D2 testing requires an isolated Steam fixture.' }
 $l4d2FixtureRoot = [IO.Path]::GetFullPath($env:PCVR_L4D2_TEST_ROOT)
 $tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([char[]]'\/') + [IO.Path]::DirectorySeparatorChar
 if (-not $l4d2FixtureRoot.StartsWith($tempRoot,[StringComparison]::OrdinalIgnoreCase) -or
     -not (Test-Path -LiteralPath (Join-Path $l4d2FixtureRoot 'l4d2-fixture.txt') -PathType Leaf)) {
  throw 'L4D2 test fixture must stay in an isolated temporary folder.'
 }
}

$LAUNCH_PARAMS = "-insecure -heapsize 524288 -processheap -high -novid -windowed"

# -------------------------------------------------------
# Helpers
# -------------------------------------------------------
function Write-Header {
 try { Clear-Host } catch { }
 Write-Host "============================================================" -ForegroundColor Magenta
 Write-Host " Left 4 Dead 2 - VR Mod Installer" -ForegroundColor Cyan
 Write-Host " L4D2VR by keyou91" -ForegroundColor Gray
 Write-Host "============================================================" -ForegroundColor Magenta
 Write-Host ""
}

function Write-Step {
 param($num, $total, $text)
 Write-Host ""
 Write-Host "--- [$num/$total] $text ---" -ForegroundColor Cyan
 Write-Host ""
}

function Write-OK { param($text) Write-Host " [OK] $text" -ForegroundColor Green }
function Write-Warn { param($text) Write-Host " [!!] $text" -ForegroundColor Yellow }
function Write-Fail { param($text) Write-Host " [XX] $text" -ForegroundColor Red }
function Write-Info { param($text) Write-Host " $text" -ForegroundColor Gray }

function Test-L4D2VRArchive([string]$Path) {
 if (-not $Path -or -not (Test-DownloadedPayload -Path $Path -IntendedPath 'L4D2VR.zip')) { return $false }
 try {
  Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop
  $archive = [IO.Compression.ZipFile]::OpenRead($Path)
  try {
   $names = New-Object 'Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
   $roots = @()
   foreach ($entry in $archive.Entries) {
    $name = $entry.FullName.Replace('/', '\')
    if ($name.StartsWith('\') -or $name -match '(^|\\)\.\.(\\|$)|^[A-Za-z]:') { return $false }
    [void]$names.Add($name)
    if ($name -match '(?i)(^|\\)openvr_api\.dll$') { $roots += $name.Substring(0,$name.Length-'openvr_api.dll'.Length) }
   }
   foreach($root in $roots){if($names.Contains($root+'d3d9.dll')){return $true}}
   return $false
  } finally { $archive.Dispose() }
 } catch { return $false }
}

function Find-L4D2VRManualArchive([string]$Destination) {
 $folder = Get-PCVRDownloadsFolder
 if (-not $folder -or -not (Test-Path -LiteralPath $folder -PathType Container)) { return $false }
 foreach ($candidate in @(Get-ChildItem -LiteralPath $folder -Filter 'L4D2VR*.zip' -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc -Descending)) {
  if (-not (Test-L4D2VRArchive $candidate.FullName)) { continue }
  Write-Host "  Found in your registered Downloads folder: $($candidate.FullName)" -ForegroundColor Cyan
  $choice = ([string](Read-Host '  Use this archive? [Y/N]')).Trim()
  if ($choice -notin @('Y','y')) { continue }
  Copy-Item -LiteralPath $candidate.FullName -Destination $Destination -Force -ErrorAction Stop
  return [bool](Test-L4D2VRArchive $Destination)
 }
 return $false
}

if ($env:PCVR_L4D2_LIBRARY_ONLY -eq '1') { return }

function Pause-User { param($text = "Press Enter to continue...", $Color = "Yellow") [void](Wait-PCVRExplicitEnter -Message $text) }

function Get-SteamPath {
 if ($PSVersionTable.PSEdition -eq 'Core' -and $IsLinux -and $env:PCVR_STEAM_ROOT -and (Test-Path -LiteralPath $env:PCVR_STEAM_ROOT)) { return $env:PCVR_STEAM_ROOT } # Linux Hub only
 if ($l4d2FixtureMode) { return (Join-Path $l4d2FixtureRoot 'Steam') }
 foreach ($reg in @("HKLM:\SOFTWARE\WOW6432Node\Valve\Steam","HKLM:\SOFTWARE\Valve\Steam","HKCU:\SOFTWARE\Valve\Steam")) {
 try {
 $p = (Get-ItemProperty -Path $reg -ErrorAction Stop).InstallPath
 if ($p -and (Test-Path $p)) { return $p }
 } catch {}
 }
 return $null
}

function Get-SteamLibraries {
 param($steamPath)
 $libraries = @($steamPath)
 $vdfPath = Join-Path $steamPath "steamapps\libraryfolders.vdf"
 if (Test-Path $vdfPath) {
 $content = Get-Content $vdfPath -Raw
 $found = [regex]::Matches($content, '"path"\s+"([^"]+)"')
 foreach ($m in $found) {
 $lib = $m.Groups[1].Value -replace '\\\\', '\'
 if (Test-Path $lib) { $libraries += $lib }
 }
 }
 return $libraries
}

function Find-GamePath {
 param($libraries)
 foreach ($lib in $libraries) {
 $candidate = Join-Path $lib "steamapps\common\$GAME_NAME"; if (-not (Test-PCVRGameInstallProof -GameId 'left-4-dead-2-vr' -Root $candidate)) { continue }; 
 if (Test-Path $candidate) { return $candidate }
 }
 return $null
}

# -------------------------------------------------------
# Start mode: Full Install vs Update Only
# -------------------------------------------------------
# L4D2VR releases sometimes ship a new ZIP under the same git tag,
# so users who already configured Steam launch options + in-game
# video settings just need to refresh the mod files. The full
# installer would force them through every step again. Update mode
# skips Steps 2-3 (video settings, launch params) and only redoes
# Step 1 (find game) + Step 4 (download + extract latest ZIP) plus
# the optional Config Tool prompt at the end.
Write-Header
Show-AntivirusNotice -Compact
Write-Host " Choose what to do:" -ForegroundColor White
Write-Host ""
Write-Host " [1] Full Install - first time, or to redo everything" -ForegroundColor White
Write-Host " (video settings + launch params + mod files)" -ForegroundColor Gray
Write-Host " [2] Update Mod - refresh the L4D2VR mod ZIP only" -ForegroundColor White
Write-Host " (use this when a new release ships)" -ForegroundColor Gray
Write-Host ""

$modeChoice = ""
while ($modeChoice -notin @("1","2")) {
 $modeChoice = (Read-Host " Your choice (1/2)").Trim()
}

$updateOnly = ($modeChoice -eq "2")
if ($updateOnly) {
 $totalSteps = 2
 Write-Host ""
 Write-OK "Update mode selected - mod files will be refreshed."
} else {
 $totalSteps = 4
}

# -------------------------------------------------------
# STEP 1: Locate Left 4 Dead 2
# -------------------------------------------------------
Pause-User "Press Enter to start..."
Write-Step 1 $totalSteps "Locating Left 4 Dead 2"

# --- Try detection library (safe: falls through to legacy lookup on failure) ---
$gamePath = $null
try {
 $__utilsPath = Join-Path $PSScriptRoot "..\Utils\GameDetection.ps1"
 if (Test-Path $__utilsPath) {
 . $__utilsPath
 $gamePath = Try-FindSteamGame -Folder $GAME_NAME -Title "Left 4 Dead 2"
 }
} catch {}
# --- End detection library attempt ---

$steamPath = Get-SteamPath

if (-not $steamPath) {
 Write-Warn "Could not find Steam installation in registry."
 Write-Host " Please enter your Steam installation path manually:" -ForegroundColor White
 Write-Host " Example: C:\Program Files (x86)\Steam" -ForegroundColor Gray
 while (-not $steamPath) {
 $rawInput = (Read-Host " Steam path").Trim().Trim('"')
 if (Test-Path $rawInput) {
 $steamPath = $rawInput
 Write-OK "Steam path set: $steamPath"
 } else {
 Write-Fail "Path not found: $rawInput"
 }
 }
}

$libraries = if ($l4d2FixtureMode) { @($steamPath) } else { Get-SteamLibraries $steamPath }
if(-not $gamePath){$gamePath = Find-GamePath $libraries}
if ($l4d2FixtureMode -and (-not $gamePath -or $gamePath -ne (Join-Path $l4d2FixtureRoot 'Steam\steamapps\common\Left 4 Dead 2'))) {
 throw 'L4D2 fixture game not found in its isolated Steam library.'
}
if (-not $gamePath) { $gamePath = Find-SteamGameFolder -AppId "550" -SteamFolderNames @("Left 4 Dead 2") -HubGameId 'left-4-dead-2-vr' }

if (-not $gamePath) {
 Write-Warn "Left 4 Dead 2 not found in Steam libraries automatically."
 $gamePath=Get-GameFolderInteractive -GameName $GAME_NAME -ProbeFile $GAME_EXE -HubGameId 'left-4-dead-2-vr' -ManualUrl 'https://store.steampowered.com/app/550/'
} else {
 Write-OK "Left 4 Dead 2 found: $gamePath"
}
if($gamePath -in @('skip','quit',$null) -or -not(Test-Path -LiteralPath $gamePath -PathType Container) -or -not(Test-PCVRGameInstallProof -GameId 'left-4-dead-2-vr' -Root $gamePath)){
 throw 'The original Left 4 Dead 2 game folder was not selected. No mod files were copied.'
}
$gamePath=[IO.Path]::GetFullPath($gamePath)

# -------------------------------------------------------
# STEP 2: In-game video settings (full install only)
# -------------------------------------------------------
if (-not $updateOnly) {
 Write-Step 2 $totalSteps "Video Settings"

 Write-Host " Start the normal game once to finish its initial setup, then close it." -ForegroundColor White
 Write-Host ""
 Write-Host " Configure multicore rendering and anti-aliasing in the VR Config Menu," -ForegroundColor Yellow
 Write-Host " not in the game's video settings. The menu is available in a level after installation." -ForegroundColor Yellow
 Write-Host ""
 Write-Info 'Use the normal DirectX 9 launch option, not Steam Vulkan or -vulkan.'
 Write-Host ""

 Pause-User "Press Enter to launch Left 4 Dead 2 for its initial setup..."
 Start-Process "steam://rungameid/550"

 Write-Host ""
 Write-Host " Left 4 Dead 2 is launching." -ForegroundColor White
 Write-Host " Finish the game's initial setup, then close the game before continuing." -ForegroundColor Gray
 Write-Host ""

 Pause-User "Press Enter once you have applied the video settings and closed the game..."

 # -------------------------------------------------------
 # STEP 3: Steam launch parameters
 # -------------------------------------------------------
 Write-Step 3 $totalSteps "Steam Launch Parameters"

 try { Set-Clipboard -Value $LAUNCH_PARAMS -DeferManualFallback } catch {}

 Write-Host ""
 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host " ACTION REQUIRED - Steam Launch Parameters" -ForegroundColor Yellow
 Write-Host " ============================================================" -ForegroundColor Yellow
 Write-Host ""
 Write-Host " [OK] Launch parameter copied to clipboard." -ForegroundColor Yellow
 Write-Host ""
 Write-Host " Press Enter to open Steam Launch Options..." -ForegroundColor Yellow
 Write-Host " Then paste (Ctrl+V) and close Properties." -ForegroundColor Yellow
 Write-Host ""
 Pause-User "Press Enter to open Steam game properties..."
 Start-Process "steam://gameproperties/550"
 Show-PCVRClipboardManualFallback -Text $LAUNCH_PARAMS
 Pause-User "Press Enter once you have pasted the launch parameters and closed Steam properties..."
}

# -------------------------------------------------------
# STEP 4 (full) / STEP 2 (update): Download and install L4D2VR
# -------------------------------------------------------
if ($updateOnly) {
 Write-Step 2 $totalSteps "Updating L4D2VR (latest release)"
} else {
 Write-Step 4 $totalSteps "Installing L4D2VR (latest release)"
}

# Resolve the stable release that actually carries the PC package.
$tempDir = Join-Path $env:TEMP "L4D2VRInstaller_$([System.IO.Path]::GetRandomFileName())"
New-Item -ItemType Directory -Path $tempDir | Out-Null
$vrZip = Join-Path $tempDir 'L4D2VR.zip'
$vrExtract = Join-Path $tempDir 'L4D2VR'
$tagName = $null
$assetStamp = $null
$verifiedAssetStamp = $null
$l4d2vrUrl = $null
Write-Info 'Checking the current GitHub release; this can take a few seconds.'
try {
 if ($l4d2FixtureMode) { throw 'API rate limit exceeded (isolated fixture)' }
 $pattern = '(?i)^' + [regex]::Escape($L4D2VR_ASSET_NAME) + '$'
 $release = Resolve-GitHubReleaseAsset -Repo 'keyou91/l4d2vr' -AssetPatterns @($pattern) -SkipReleasesWithoutMatchingAsset
 if ($release.Resolved) {
  $l4d2vrUrl = [string]$release.Url
  $tagName = [string]$release.Tag
  $assetStamp = Get-PCVRGitHubSelectedAssetTimestamp -Release $release
 }
 if (-not $l4d2vrUrl) { Write-Warn 'No compatible release was verified; trying the exact-name latest-download URL.' }
} catch {
 Write-Warn "GitHub release metadata is unavailable ($($_.Exception.Message)). Trying the exact-name latest-download URL."
}

$latestAssetUrl = 'https://github.com/keyou91/l4d2vr/releases/latest/download/L4D2VR.zip'
$downloaded = $false
try {
 foreach ($url in @($l4d2vrUrl,$latestAssetUrl) | Where-Object { $_ } | Select-Object -Unique) {
  Write-Info 'Downloading L4D2VR; this may take several minutes.'
  try {
   if ($l4d2FixtureMode) { throw 'Direct asset unavailable (isolated fixture)' }
   Invoke-PCVRWebRequest -Uri $url -OutFile $vrZip -UseBasicParsing -ErrorAction Stop -TimeoutSec 120
   if (-not (Test-L4D2VRArchive $vrZip)) { throw 'The response is not a usable L4D2VR ZIP.' }
   $downloaded = $true
   if ($l4d2vrUrl -and $url -eq $l4d2vrUrl -and $assetStamp) { $verifiedAssetStamp = $assetStamp }
   Write-OK 'Downloaded the L4D2VR ZIP.'
   break
  } catch { Write-Warn "Direct download failed: $($_.Exception.Message)" }
 }
 if (-not $downloaded) {
  $registeredDownloads = Get-PCVRDownloadsFolder
  Write-Warn 'Automatic download did not complete. The installer can search your registered Downloads folder or take a dropped file.'
  if ($registeredDownloads) { Write-Info "Registered Downloads folder: $registeredDownloads" }
  $retryCheck = {
   if (Test-L4D2VRArchive $vrZip) { return $true }
   return (Find-L4D2VRManualArchive -Destination $vrZip)
  }
  $fallbackPage = if ($l4d2FixtureMode) { '' } else { $GITHUB_RELEASES_URL }
  $fallback = Invoke-InstallerFallback -Action 'mod download' -Url $fallbackPage `
   -DestFile $vrZip -FileValidator { param($candidate) Test-L4D2VRArchive $candidate } `
   -RetryCheck $retryCheck -AllowSkip $false
  if ($fallback -ne 'retry' -or -not (Test-L4D2VRArchive $vrZip)) {
   throw 'No usable L4D2VR ZIP was selected.'
  }
 }

 Write-Info 'Extracting and copying the mod; this may take several minutes.'
 Expand-Archive -LiteralPath $vrZip -DestinationPath $vrExtract -Force -ErrorAction Stop
 $vrPayload = Get-ExtractedPayloadRoot -ExtractDir $vrExtract -RelModFile 'openvr_api.dll'
 $activeHook=Join-Path $gamePath 'd3d9.dll';$parkedHook=Join-Path $gamePath 'd3d9.dll.off'
 $wasFlat=-not [IO.File]::Exists($activeHook) -and [IO.File]::Exists($parkedHook)
 $copyPayload={
  [void](Merge-DirectoryTreeVerified -Source $vrPayload -Destination $gamePath -Label 'L4D2VR publisher files' -KeepExistingRelativePaths @('vr\config.txt','vr\haptics_config.txt'))
  foreach($path in @((Join-Path $gamePath 'openvr_api.dll'),$activeHook)){Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-publisher-copy-before-mode'}
  if($wasFlat){[void](Merge-PathItemVerified -Source $activeHook -Destination $parkedHook -Label 'Parked L4D2VR hook');Remove-Item -LiteralPath $activeHook -Force -ErrorAction Stop}
  foreach($path in @((Join-Path $gamePath 'openvr_api.dll'),$(if($wasFlat){$parkedHook}else{$activeHook}))){Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-mode-restored'}
 }.GetNewClosure()
 & $copyPayload
 $required=@((Join-Path $gamePath 'openvr_api.dll'),$(if($wasFlat){$parkedHook}else{$activeHook}))
 foreach($path in $required){Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'immediately-after-copy'}
 if(-not(Confirm-PlacedFilesSurvive -Paths $required -GameDir $gamePath -Recopy $copyPayload -NoClear)){
  throw 'Required L4D2VR libraries remain missing after copying. Check the selected folder, permissions and installer log.'
 }
 foreach($path in $required){Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'before-version-receipt'}
 if ($tagName) { Write-OK "L4D2VR $tagName downloaded and extracted!" }
 else { Write-OK 'L4D2VR downloaded and extracted!' }
} finally {
 if (Test-Path -LiteralPath $tempDir) { Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue }
}

# -------------------------------------------------------
# Current publisher in-game settings
# -------------------------------------------------------
Write-Host ""
Write-Host " Downloaded and extracted." -ForegroundColor Green
Write-Info 'This version uses the in-game VR Config Menu. Press F8 in a level, or open it from the pause menu, then Save.'

# Record install path for the post-install VR-Ready refresh (no full scan needed).
Set-Content -LiteralPath (Join-Path $PSScriptRoot ".installed_path") -Value $gamePath -Encoding UTF8 -Force -ErrorAction Stop
# Rolling-release source of truth: this repo can replace L4D2VR.zip under
# the same tag, so the Hub compares the asset's updated_at timestamp rather
# than tag_name. Record that exact timestamp beside the installed payload.
if ($verifiedAssetStamp) {
 Save-InstalledStamp -GameDir $gamePath -Version $verifiedAssetStamp -HubDir $PSScriptRoot
} else {
 # A direct latest redirect or user-selected ZIP has no proof of the API
 # asset's updated_at value. Keep the working mod, but do not claim that
 # the current online build was installed or retain an older false receipt.
 foreach ($receipt in @((Join-Path $gamePath '.pcvrhub_version'),(Join-Path $PSScriptRoot '.installed_version'))) {
  Remove-Item -LiteralPath $receipt -Force -ErrorAction SilentlyContinue
 }
 Write-Warn 'The mod files are installed, but this download has no verified release timestamp. The Hub cannot confirm the update version yet.'
}

# -------------------------------------------------------
# DONE
# -------------------------------------------------------
Write-Host ""
Write-Host "============================================================" -ForegroundColor Magenta
if ($updateOnly) {
 Write-Host " Update Complete" -ForegroundColor White
 Write-Host ""
 Write-Host " [OK] L4D2VR$(if ($tagName) { " $tagName" }) mod files refreshed" -ForegroundColor Green
 Write-Host " Video settings and launch parameters untouched" -ForegroundColor Gray
} else {
 Write-Host " Installation Complete" -ForegroundColor White
 Write-Host ""
 Write-Host " [OK] L4D2VR$(if ($tagName) { " $tagName" }) installed" -ForegroundColor Green
 Write-Host " Publisher video/VR settings and Steam launch options covered above" -ForegroundColor Gray
}
Write-Host "============================================================" -ForegroundColor Magenta
Write-Host ""
Write-Host "--- Before You Play ---" -ForegroundColor Cyan
Write-Host ""
Write-Host " - Launch SteamVR before the game to avoid it potentially" -ForegroundColor White
Write-Host "   starting sometimes out of focus." -ForegroundColor White
Write-Host " - Press LEFT STICK DOWN to recenter camera height." -ForegroundColor White
Write-Host " Aim controller UP or DOWN to show the HUD." -ForegroundColor Gray
Write-Host ""
Write-Host "--- Disable Theatre Mode ---" -ForegroundColor Cyan
Write-Host ""
Write-Host " In SteamVR Dashboard -> Settings:" -ForegroundColor White
Write-Host " Disable 'Present Non-VR Applications on Theater Screen Upon Launch'" -ForegroundColor Gray
Write-Host ""
Write-Host " No Mercy. Dead Center. Now in VR. Good luck, Survivor!" -ForegroundColor Magenta
Write-Host ""
Pause-User "Press Enter to close setup..."
