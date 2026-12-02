. (Join-Path $PSScriptRoot 'InstallerFoundation.ps1')
. (Join-Path $PSScriptRoot '..\MassEffect1VR\MEVR-State.ps1')

function Read-MEVRChoice {
    Write-Host ' [1] MEVR by dnehring (Motion Controls)' -ForegroundColor White
    Write-Host ' [2] MELE-VR by dhalcyon (Gamepad)' -ForegroundColor White
    Write-Host ' [Q] Cancel' -ForegroundColor Gray
    do { $choice = (Read-Host 'Choose 1, 2 or Q').Trim() } until ($choice -in @('1','2','Q'))
    if ($choice -eq '1') { return 'motion' }
    if ($choice -eq '2') { return 'gamepad' }
}

function Invoke-MEVRMotionInstall {
    param([ValidateRange(1,3)][int]$TitleNumber,[string]$InstallerFolder)
    if ([IO.Path]::DirectorySeparatorChar -ne '\') { throw 'The MEVR publisher setup is currently supported by the Hub on Windows.' }
    $gameId = "mass-effect-$TitleNumber-le-vr"
    $exe = "Game\ME$TitleNumber\Binaries\Win64\MassEffect$TitleNumber.exe"
    Write-Host ' MEVR uses motion controllers and your active OpenXR runtime.'
    Write-Host " Start Mass Effect $TitleNumber once in flat mode before installing."
    if ($TitleNumber -ne 1) { Write-Host ' This title is an alpha (WIP).' -ForegroundColor Yellow }
    Show-AntivirusNotice -Compact

    Write-Step 1 4 'Locating Mass Effect Legendary Edition'
    $gameRoot = Get-HubLocatedGameFolder -GameId $gameId -ProbeFiles @($exe)
    if (-not (Test-PCVRGameInstallProof -GameId $gameId -Root $gameRoot)) {
        $gameRoot = Find-SteamGameFolder -AppId '1328670' -SteamFolderNames @('Mass Effect Legendary Edition') -EpicNames @('Mass Effect Legendary Edition')
    }
    if (-not (Test-PCVRGameInstallProof -GameId $gameId -Root $gameRoot)) {
        $rememberedPath = Join-Path $InstallerFolder '.installed_path'
        if ([IO.File]::Exists($rememberedPath)) { $gameRoot = [IO.File]::ReadAllText($rememberedPath).Trim() }
    }
    if (-not (Test-PCVRGameInstallProof -GameId $gameId -Root $gameRoot)) {
        $gameRoot = @(
            "$env:ProgramFiles\EA Games\Mass Effect Legendary Edition"
            ("${env:ProgramFiles(x86)}\Origin Games\Mass Effect Legendary Edition")
            'C:\Program Files\Epic Games\Mass Effect Legendary Edition'
            'D:\Games\Mass Effect Legendary Edition'
            'E:\Games\Mass Effect Legendary Edition'
        ) | Where-Object { Test-PCVRGameInstallProof -GameId $gameId -Root $_ } | Select-Object -First 1
    }
    while (-not (Test-PCVRGameInstallProof -GameId $gameId -Root $gameRoot)) {
        Write-Host " Drop or paste the Legendary Edition folder containing $exe."
        $gameRoot = (Read-Host 'Game folder (empty to cancel)').Trim().Trim('"')
        if (-not $gameRoot) { throw 'No game folder selected.' }
    }
    $gameRoot = [IO.Path]::GetFullPath($gameRoot).TrimEnd('\','/')
    Write-OK "Found: $gameRoot"

    $Steam = $gameRoot -match '(?i)[\\/]steamapps[\\/]common[\\/]'
    $releasePage = 'https://github.com/dnehring/MEVR/releases'
    $pattern = '(?i)^MEVR-[0-9]+(?:\.[0-9]+){2,3}\.zip$'
    $relativeWin64 = "Game\ME$TitleNumber\Binaries\Win64"
    $win64 = Join-Path $gameRoot $relativeWin64
    $asi = "LE${TitleNumber}MEVR.asi"
    $required = @(
        "$relativeWin64\ASI\$asi"
        "$relativeWin64\ASI\MEVR-install.json"
        "$relativeWin64\ASI\MEVR-Setup.exe"
        "$relativeWin64\ASI\menu\main.rml"
        "$relativeWin64\bink2w64.dll"
        "$relativeWin64\bink2w64_original.dll"
        'Game\Launcher\bink2w64.dll'
        'Game\Launcher\bink2w64_original.dll'
    )
    if ($TitleNumber -eq 1) { $required += 'Game\ME1\BioGame\CookedPCConsole\BIOG_MEVR_Cockpit.pcc' }
    $contract = New-PCVRInstallerContract -Id "mass-effect-$TitleNumber-le-vr" -GameName "Mass Effect $TitleNumber Legendary Edition" -Acquisition GitHub -Routes @('motion') -ReleasePageUrl $releasePage -RequiredInstalledFileGroups $required -AntivirusNotice
    if (Get-Process -Name "MassEffect$TitleNumber",MassEffectLauncher -ErrorAction SilentlyContinue) {
        throw 'Close Mass Effect and the Legendary Edition launcher before continuing.'
    }
    if (-not (Test-InstallerTargetWritable (Join-Path $win64 'bink2w64.dll'))) {
        throw 'The selected game folder is not writable. Run the Hub as administrator or make the folder writable, then retry.'
    }
    $scratch = Join-Path ([IO.Path]::GetTempPath()) ('PCVR-MEVR-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Path $scratch | Out-Null
        $archive = Join-Path $scratch 'MEVR.zip'
        $staging = Join-Path $scratch 'expanded'
        $zipProof = { param($candidate) (Test-ArchiveContains $candidate 'MEVR-Setup.exe') -and (Test-ArchiveContains $candidate $asi) }

        Write-Step 2 4 'Finding the latest Windows release'
        if (-not (Wait-PCVRExplicitEnter -Message 'Press Enter to check GitHub and download MEVR.')) { throw 'Cancelled.' }
        $release = Resolve-GitHubReleaseAsset -Repo 'dnehring/MEVR' -AssetPatterns @($pattern) -SkipReleasesWithoutMatchingAsset
        if ($release.Resolved -and $release.Url) {
            $downloaded = Invoke-DownloadOrFallback -Url $release.Url -Destination $archive -Label "MEVR $($release.Tag)" -ManualUrl $releasePage -Validator $zipProof -AllowSkip $false
        } else {
            $downloaded = Invoke-InstallerFallback -Action 'MEVR Windows download' -Url $releasePage -DestFile $archive -DestFolder $scratch -FileValidator $zipProof -RetryCheck { & $zipProof $archive } -AllowSkip $false
        }
        if (-not $downloaded -or -not (Test-Path -LiteralPath $archive -PathType Leaf)) { throw 'No usable MEVR Windows archive was supplied.' }
        if (-not (Expand-ArchiveOrFallback -ArchivePath $archive -DestinationFolder $staging -Label 'MEVR Windows release' -AllowSkip $false -QuietProgress)) {
            throw 'The MEVR Windows archive could not be extracted.'
        }
        $setup = @(Get-ChildItem -LiteralPath $staging -Filter 'MEVR-Setup.exe' -Recurse -File)
        if ($setup.Count -ne 1) { throw 'The archive must contain one MEVR-Setup.exe.' }
        $payload = Join-Path $setup[0].DirectoryName 'payload'
        $payloadFiles = @($asi,'bink2w64.dll','menu\main.rml')
        if ($TitleNumber -eq 1) { $payloadFiles += 'cockpit\BIOG_MEVR_Cockpit.pcc' }
        foreach ($file in $payloadFiles) {
            if (-not [IO.File]::Exists((Join-Path $payload $file))) { throw "MEVR package is missing payload\$file." }
        }

        Write-Step 3 4 'Running the publisher setup'
        Write-Host ' MEVR keeps your game settings. It parks active MELE-VR DLLs until MEVR is removed.'
        Write-Host ' The Hub keeps your graphics settings and leaves optional body and hair content off.'
        Write-Host ' The publisher setup verifies the supported Legendary Edition build before it writes game files.'
        if (-not (Wait-PCVRExplicitEnter -Message 'Press Enter to run MEVR Setup.')) { throw 'Cancelled.' }
        $out = Join-Path $scratch 'setup.txt'
        $source = if ($Steam) { 'Steam' } else { 'Folder' }
        $arguments = '--install --for LE{0} --game "{1}" --payload "{2}" --source {3} --no-settings --quality keep --no-bodies --out "{4}"' -f $TitleNumber,$gameRoot,$payload,$source,$out
        $runSetup = {
            $process = Start-Process -FilePath $setup[0].FullName -WorkingDirectory $setup[0].DirectoryName -ArgumentList $arguments -Wait -PassThru -WindowStyle Hidden
            if (Test-Path -LiteralPath $out -PathType Leaf) { Get-Content -LiteralPath $out | ForEach-Object { Write-Host " $_" } }
            if ($null -eq $process.ExitCode -or $process.ExitCode -ne 0) { throw "MEVR Setup did not finish successfully (exit $($process.ExitCode))." }
        }
        & $runSetup

        Write-Step 4 4 'Verifying the installation'
        $paths = @($required | ForEach-Object { Join-Path $gameRoot $_ })
        Write-Host ' Required files after publisher setup:'
        foreach ($path in $paths) { Write-Host " $([IO.File]::Exists($path)) $($path.Substring($gameRoot.Length + 1))" }
        if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $gameRoot -Recopy $runSetup -NoClear)) {
            throw 'The publisher setup did not leave all required MEVR files.'
        }
        $version = Get-MEVRInstalledVersion $gameRoot $TitleNumber
        if (-not $version) { throw 'MEVR did not leave a valid installation manifest and active ASI loaders. Run the MEVR installer again to repair it.' }
        Complete-PCVRInstallTransaction -Contract $contract -GameDir $gameRoot -Version $version -Route 'motion' -VersionSlot Secondary -GameVersionReceiptRelativePath "$relativeWin64\.pcvrhub_version_b" -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version_b')) | Out-Null
        Write-OK "MEVR $version installed. Start MEVR from the Hub with your OpenXR runtime running."
    } finally {
        if (Test-Path -LiteralPath $scratch) {
            $resolvedScratch = [IO.Path]::GetFullPath($scratch)
            $tempPrefix = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\PCVR-MEVR-'
            if ($resolvedScratch.StartsWith($tempPrefix,[StringComparison]::OrdinalIgnoreCase)) {
                Remove-Item -LiteralPath $resolvedScratch -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
    }

    Write-Host ''
    Write-Host " I'm Commander Shepard, and this is my favorite mod on the Citadel." -ForegroundColor Magenta
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to finish.')
}
