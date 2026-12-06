# Current is the registered Steam game. The older Fraud installer owns its separate depot.
$script:UltrakillMod = 'BepInEx\plugins\VRTRAKILL\VRTRAKILL.dll'
$script:UltrakillIdentity = 'ultrakillcurrent'
$script:UltrakillRelease = 'https://github.com/NathanKneT/VRTRAKILL/releases'
$script:UltrakillRequired = @(
    $script:UltrakillMod,
    'winhttp.dll',
    'doorstop_config.ini',
    'BepInEx\core\BepInEx.dll',
    'BepInEx\core\BepInEx.Preloader.dll',
    'BepInEx\patchers\VRPatcher.dll',
    'BepInEx\patchers\AssetsTools.NET.dll',
    'BepInEx\patchers\classdata.tpk',
    'BepInEx\plugins\VRTRAKILL\vrtrakillassetbundle',
    'ULTRAKILL_Data\Managed\Unity.XR.OpenVR.dll',
    'ULTRAKILL_Data\Plugins\x86_64\XRSDKOpenVR.dll',
    'ULTRAKILL_Data\Plugins\x86_64\openvr_api.dll',
    'ULTRAKILL_Data\StreamingAssets\SteamVR\actions.json',
    'ULTRAKILL_Data\UnitySubsystems\XRSDKOpenVR\UnitySubsystemsManifest.json'
)

function Test-UltrakillSteamRoot([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Container)) { return $false }
    $root = Get-Item -LiteralPath $Path
    $common = $root.Parent
    if (-not $common -or $common.Name -ne 'common' -or $common.Parent.Name -ne 'steamapps') { return $false }
    $manifest = Join-Path $common.Parent.FullName 'appmanifest_1229490.acf'
    if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { return $false }
    $acf = Get-Content -LiteralPath $manifest -Raw -ErrorAction SilentlyContinue
    $directory = [regex]::Match([string]$acf, '(?i)"installdir"\s*"([^"]+)"').Groups[1].Value
    return ($directory -eq $root.Name -and [string]$acf -match '(?i)"appid"\s*"1229490"')
}

function Find-UltrakillCurrentRoot {
    $candidates = @(
        (Get-PCVRRecoveryInput),
        (Get-HubLocatedGameFolder -GameId 'ultrakill-vr' -StateNames @('user_located','installed_path_current')),
        (Find-SteamGameFolder -AppId '1229490' -SteamFolderNames @('ULTRAKILL') -ProbeExe 'ULTRAKILL.exe' -HubGameId 'ultrakill-vr' -SkipRemembered)
    )
    while ($true) {
        foreach ($candidate in $candidates) {
            if (-not $candidate) { continue }
            $path = ConvertTo-PCVRCanonicalUserPath ([string]$candidate)
            if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) { $path = Split-Path -Parent $path }
            if ((Test-UltrakillSteamRoot $path) -and (Test-PCVRGameInstallProof -GameId 'ultrakill-vr' -Root $path) -and
                (Test-Path -LiteralPath (Join-Path $path 'ULTRAKILL_Data\globalgamemanagers') -PathType Leaf)) { return $path }
        }
        Write-Host '  Open Steam > ULTRAKILL > Manage > Browse local files.' -ForegroundColor Yellow
        $answer = ('' + (Read-Host '  Drop or paste the Steam game folder (Q to cancel)')).Trim()
        if (-not $answer -or $answer -eq 'Q') { return }
        $candidates = @($answer)
    }
}

function Install-UltrakillCurrent {
    $game = Find-UltrakillCurrentRoot
    if (-not $game) { return }
    if (Get-Process -Name ULTRAKILL -ErrorAction SilentlyContinue) { throw 'Close ULTRAKILL before installing VRTRAKILL.' }
    if (-not (Test-InstallerTargetWritable -TargetPath $game)) { throw "The Steam game folder is not writable: $game" }
    Write-Host "  Steam game folder: $game" -ForegroundColor Green
    Write-Host '  Setup downloads the current VRTRAKILL package and installs it here.' -ForegroundColor White
    Write-Host '  SteamVR is required. In Steam > Properties > Betas, use the public game branch.' -ForegroundColor White
    Show-AntivirusNotice -Compact
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download and install VRTRAKILL...')

    $contract = New-PCVRInstallerContract -Id 'ultrakill-vr' -GameName 'ULTRAKILL VR' -Acquisition GitHub -AntivirusNotice `
        -ReleasePageUrl $script:UltrakillRelease -RequiredInstalledFileGroups ($script:UltrakillRequired + ".pcvrhub_${script:UltrakillIdentity}_ownership.csv")
    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr_ultrakill_' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    $snapshot = $null
    try {
        Write-Step 1 3 'Downloading VRTRAKILL and BepInEx from GitHub'
        $release = Resolve-GitHubReleaseAsset -Repo 'NathanKneT/VRTRAKILL' `
            -AssetPatterns @('(?i)^VRTRAKILL-v?\d+(?:\.\d+)+(?:-[A-Za-z0-9.]+)?-full\.zip$')
        $archive = Join-Path $work 'VRTRAKILL-full.zip'
        $download = Invoke-SafeDownload -Urls @([string]$release.Url) -Destination $archive `
            -Label 'VRTRAKILL full release' -ManualUrl $script:UltrakillRelease -AllowSkip $false
        if (-not ($download -eq $true -or [string]$download -in @('manual','retry'))) { throw 'The VRTRAKILL archive was not downloaded.' }
        $extract = Join-Path $work 'extract'
        if ([string](Expand-ArchiveOrFallback -ArchivePath $archive -DestinationFolder $extract -Label 'VRTRAKILL full release' -AllowSkip $false) -notin @('ok','manual','retry')) {
            throw 'The VRTRAKILL archive could not be extracted.'
        }
        $payload = Get-ExtractedPayloadRoot -ExtractDir $extract -Markers @('BepInEx','ULTRAKILL_Data') -RelModFile $script:UltrakillMod
        foreach ($relative in $script:UltrakillRequired) {
            if (-not (Test-Path -LiteralPath (Join-Path $payload $relative) -PathType Leaf)) {
                throw "The full VRTRAKILL archive is missing $relative. Choose the publisher's full ZIP."
            }
        }
        $plugin = [Reflection.AssemblyName]::GetAssemblyName((Join-Path $payload $script:UltrakillMod))
        $version = $plugin.Version.ToString($(if ($plugin.Version.Revision -gt 0) { 4 } else { 3 }))
        $stage = Join-Path $work 'stage'
        [void][IO.Directory]::CreateDirectory($stage)
        $modData = Join-Path $stage 'ULTRAKILL_Data'
        [void][IO.Directory]::CreateDirectory($modData)
        foreach ($part in @('Managed','Plugins','StreamingAssets','UnitySubsystems')) {
            Copy-Item -LiteralPath (Join-Path $payload "ULTRAKILL_Data\$part") -Destination $modData -Recurse -Force
        }
        foreach ($part in @('BepInEx','winhttp.dll','doorstop_config.ini','.doorstop_version')) {
            Copy-Item -LiteralPath (Join-Path $payload $part) -Destination $stage -Recurse -Force
        }
        $tools = Join-Path $stage 'PCVR-Ultrakill'
        [void][IO.Directory]::CreateDirectory($tools)
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Remove-UltrakillCurrent.ps1'),(Join-Path $PSScriptRoot '..\Modules\OwnedModFiles.ps1') -Destination $tools
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'REMOVE_ULTRAKILL_CURRENT.cmd') -Destination $stage

        Write-Step 2 3 'Installing and checking the SteamVR files'
        $keep = @('BepInEx\config\BepInEx.cfg','BepInEx\plugins\VRTRAKILL\VRTRAKILL_Config.json')
        $snapshot = Save-PCVRPublisherZipSnapshot -GameRoot $game -Stage $stage -Identity $script:UltrakillIdentity `
            -SnapshotRoot (Join-Path $work 'rollback') -ExtraPaths @(".pcvrhub_${script:UltrakillIdentity}_ownership.csv.new") -KeepExistingRelativePaths $keep
        $owned = @(Get-ChildItem -LiteralPath $stage -File -Recurse | ForEach-Object {
            $_.FullName.Substring($stage.Length + 1).Replace('/','\')
        })
        [void](Install-OwnedModPayload -SourceRoot $stage -GameRoot $game -Identity $script:UltrakillIdentity `
            -KeepExistingRelativePaths $keep -ReplaceChangedOwnedRelativePaths $owned)
        $watch = @($script:UltrakillRequired | ForEach-Object { Join-Path $game $_ })
        foreach ($path in $watch) {
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required file missing immediately after copying: $path" }
        }
        Write-Host '  Required files copied. Checking they remain available...' -ForegroundColor Gray
        $recopy = {
            foreach ($relative in $script:UltrakillRequired) {
                $destination = Join-Path $game $relative
                if (-not (Test-Path -LiteralPath $destination -PathType Leaf)) {
                    Copy-Item -LiteralPath (Join-Path $stage $relative) -Destination $destination -Force
                }
            }
        }
        if (-not (Confirm-PlacedFilesSurvive -Paths $watch -GameDir $game -Recopy $recopy -NoClear)) {
            throw 'The required VRTRAKILL files did not survive installation.'
        }

        Write-Step 3 3 'Recording the Current installation'
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $version -Route Current `
            -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.installed_path_current')))
        $snapshot = $null
        Write-Host "  VRTRAKILL $version is ready. Start SteamVR, then use Start in VR." -ForegroundColor Green
        Write-Host ''
        Write-Host '  Blood is fuel. Now aim with both hands.' -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } catch {
        if ($snapshot) { Restore-PCVRPublisherZipSnapshot -GameRoot $game -Snapshot $snapshot }
        throw
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}
