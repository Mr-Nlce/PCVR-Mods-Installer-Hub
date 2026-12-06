. (Join-Path $PSScriptRoot 'PublisherVRSetup.ps1')

function Get-PCVRPublisherArchiveProfile([string]$Id) {
    $catalog = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'Catalog.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $profile = $catalog.games | Where-Object Id -eq $Id | Select-Object -First 1
    if(-not $profile){
        $profile=@($catalog.games|ForEach-Object {$_.InstallerProfiles}|Where-Object Id -eq $Id)|Select-Object -First 1
    }
    if (-not $profile.ArchiveAnchor) { throw "Unknown publisher archive installer: $Id" }
    return $profile
}

function Read-PCVRPublisherVersion {
    do {
        $tag = ([string](Read-Host 'Version shown on the official release page')).Trim()
    } until ((Test-IsTrackableInstalledVersion $tag) -or $tag -eq '')
    if (-not $tag) { throw 'No archive version supplied.' }
    return $tag
}

function Get-PCVRPublisherZip($Profile, [string]$Work) {
    $path = Join-Path $Work 'mod.zip'
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    if ($Profile.PublisherManualDownload -and -not $manual) {
        Write-Host '  Sign in to Nexus Mods and choose Manual download under Main files.'
        Write-Host '  Return here with the downloaded ZIP.'
        [void](Open-PCVRPageAfterEnter -Url $Profile.DownloadUrl -Message 'Press Enter to open Nexus Mods...')
        do {
            $typed = Read-Host 'Drop the downloaded ZIP here or paste its path (Q cancels)'
            if ($null -eq $typed -or $typed.Trim() -ieq 'Q') { throw 'Nexus download cancelled.' }
            $manual = ConvertTo-PCVRCanonicalUserPath $typed
        } until ($manual -and (Test-Path -LiteralPath $manual -PathType Leaf))
    }
    if ($manual) {
        [void](Set-PCVRRecoveryInput '')
        $tag = Read-PCVRPublisherVersion
        Copy-Item -LiteralPath $manual -Destination $path
        return @{Path=$path; Tag=$tag}
    }

    Write-Host '  Checking GitHub for the current VR package...' -ForegroundColor Cyan
    $release = Resolve-GitHubReleaseAsset -Repo $Profile.GithubRepo `
        -AssetPatterns $Profile.GithubReleaseAssetPatterns `
        -IncludePrerelease:([bool]$Profile.GithubPrerelease) -SkipReleasesWithoutMatchingAsset
    if (-not $release.Resolved) { throw 'The publisher release could not be resolved. Retry or supply the official ZIP.' }
    $result = Invoke-SafeDownload -Urls @($release.Url) -Destination $path -Label $Profile.Title `
        -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly `
        -DisableGitHubAssetReresolution
    if ([string]$result -notin @('True','ok','retry')) { throw 'The VR archive was not downloaded.' }
    $tag = if ([string]$result -eq 'retry') { Read-PCVRPublisherVersion } else { [string]$release.Tag }
    return @{Path=$path; Tag=$tag}
}

function Add-PCVRMoonSweepersDependencies([string]$Stage, [string]$Work, [string]$Game) {
    $patcher = 'BepInEx\patchers\MoonSweepers.ModEngine\MoonSweepers.ModEngine.dll'
    if (-not (Test-Path -LiteralPath (Join-Path $Game $patcher) -PathType Leaf)) {
        $url = 'https://www.nexusmods.com/moonsweepers/mods/9?tab=files'
        Write-Host ''
        Write-Host '  Download MoonSweepers BepInEx Patcher from Nexus Mods using Manual Download.'
        Write-Host '  A free Nexus account is required. Return here with the archive or its extracted DLL.'
        [void](Open-PCVRPageAfterEnter -Url $url -Message 'Press Enter to open the Nexus download page...')
        while ($true) {
            $inputPath = ([string](Read-Host 'Drop the patcher archive or DLL here, paste its path, or enter Q to stop')).Trim().Trim('"').Trim("'")
            if ($inputPath -ieq 'Q' -or -not $inputPath) { throw 'Moon Sweepers requires the Nexus patcher.' }
            if (-not (Test-Path -LiteralPath $inputPath -PathType Leaf)) {
                Write-Host '  File not found. Try the downloaded file again.' -ForegroundColor Yellow
                continue
            }
            if ([IO.Path]::GetFileName($inputPath) -ine 'MoonSweepers.ModEngine.dll') {
                $expanded = Join-Path $Work ('nexus-' + [guid]::NewGuid().ToString('N'))
                if ((Expand-ArchiveOrFallback -ArchivePath $inputPath -DestinationFolder $expanded -Label 'MoonSweepers BepInEx Patcher' -AllowSkip:$true) -ne 'ok') { continue }
                $dll = Get-ChildItem -LiteralPath $expanded -Recurse -File -Filter 'MoonSweepers.ModEngine.dll' | Select-Object -First 1
                if (-not $dll) {
                    Write-Host '  The archive does not contain MoonSweepers.ModEngine.dll.' -ForegroundColor Yellow
                    continue
                }
                $inputPath = $dll.FullName
            }
            $target = Join-Path $Stage $patcher
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
            Copy-Item -LiteralPath $inputPath -Destination $target
            break
        }
    }

    $loaderZip = Join-Path $Work 'bepinex.zip'
    $loaderUrl = 'https://builds.bepinex.dev/projects/bepinex_be/791/BepInEx-Unity.IL2CPP-win-x64-6.0.0-be.791%2Bb782da4.zip'
    $loaderResult = Invoke-SafeDownload -Urls @($loaderUrl) -Destination $loaderZip -Label 'BepInEx IL2CPP' `
        -ManualUrl 'https://builds.bepinex.dev/projects/bepinex_be' -AllowSkip:$false -FunctionalPayloadOnly
    if ([string]$loaderResult -notin @('True','ok','retry')) {
        throw 'The BepInEx loader could not be downloaded.'
    }
    $loader = Expand-PublisherVRArchive @{Path=$loaderZip} (Join-Path $Work 'bepinex')
    foreach ($name in @('BepInEx','dotnet','winhttp.dll','doorstop_config.ini','.doorstop_version')) {
        Copy-Item -LiteralPath (Join-Path $loader $name) -Destination $Stage -Recurse -Force
    }

    $uuvr = Resolve-GitHubReleaseAsset -Repo 'Raicuparta/uuvr' -AssetPatterns @('^uuvr-il2cpp-legacy\.zip$') -SkipReleasesWithoutMatchingAsset
    $uuvrZip = Join-Path $Work 'uuvr.zip'
    if (-not $uuvr.Resolved) { throw 'The current UUVR IL2CPP Legacy archive was not found.' }
    $uuvrResult = Invoke-SafeDownload -Urls @($uuvr.Url) -Destination $uuvrZip `
        -Label 'UUVR IL2CPP Legacy' -ManualUrl 'https://github.com/Raicuparta/uuvr/releases' `
        -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
    if ([string]$uuvrResult -notin @('True','ok','retry')) {
        throw 'UUVR IL2CPP Legacy could not be downloaded.'
    }
    $uuvrRoot = Expand-PublisherVRArchive @{Path=$uuvrZip} (Join-Path $Work 'uuvr')
    foreach ($component in @('plugins','patchers')) {
        $destination = Join-Path $Stage "BepInEx\$component\uuvr-il2cpp-legacy"
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $destination))
        Copy-Item -LiteralPath (Join-Path $uuvrRoot $component) -Destination $destination -Recurse
    }
}

function Get-PCVRPublisherInstallStage($Profile, $Archive, [string]$Work, [string]$Game) {
    $expanded = Expand-PublisherVRArchive $Archive (Join-Path $Work 'package')
    $package = Find-PublisherVRPayload $expanded $Profile.ArchiveAnchor
    if ($Profile.ArchiveVersionFile) {
        $notes = Join-Path $package $Profile.ArchiveVersionFile
        if (Test-Path -LiteralPath $notes -PathType Leaf) {
            $pattern = if ($Profile.ArchiveVersionPattern) { $Profile.ArchiveVersionPattern } else { '(?m)^Version[ \t]+(\d+(?:\.\d+)+)' }
            $version = [regex]::Match([IO.File]::ReadAllText($notes), $pattern)
            if ($version.Success) { $Archive.Tag = 'v' + $version.Groups[1].Value }
        }
        if (-not (Test-IsTrackableInstalledVersion $Archive.Tag)) { $Archive.Tag = Read-PCVRPublisherVersion }
    }
    if ($Profile.ArchiveLoaderUrl -and -not (Test-Path -LiteralPath (Join-Path $package 'BepInEx\core\BepInEx.Unity.IL2CPP.dll') -PathType Leaf)) {
        $loader = Join-Path $Work 'loader.zip'
        $status = Invoke-SafeDownload -Urls @($Profile.ArchiveLoaderUrl) -Destination $loader `
            -Label 'Publisher BepInEx 6 setup' -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly
        if ([string]$status -notin @('True','ok','retry')) { throw 'The publisher loader could not be downloaded.' }
        $loaderRoot = Find-PublisherVRPayload (Expand-PublisherVRArchive @{Path=$loader} (Join-Path $Work 'loader')) 'winhttp.dll'
        foreach ($name in @('winhttp.dll','doorstop_config.ini','.doorstop_version','dotnet','BepInEx\core')) {
            $target = Join-Path $package $name
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
            Copy-Item -LiteralPath (Join-Path $loaderRoot $name) -Destination $target -Recurse -Force
        }
    }
    if ($Profile.ArchiveDropIn) { return $package }
    switch ($Profile.Id) {
        'moon-sweepers-vr' {
            $mod = Join-Path $package 'files\mod'
            $stage = Join-Path $Work 'moon'
            [void][IO.Directory]::CreateDirectory($stage)
            Add-PCVRMoonSweepersDependencies $stage $Work $Game
            Copy-Item -LiteralPath (Join-Path $mod 'BepInEx') -Destination $stage -Recurse -Force
            $bindings = Join-Path $stage 'BepInEx\patchers\uuvr-il2cpp-legacy\CopyToGame\Data\StreamingAssets\SteamVR'
            [void][IO.Directory]::CreateDirectory($bindings)
            Copy-Item -LiteralPath (Join-Path $mod 'SteamVR\bindings_oculus_touch.json') -Destination $bindings -Force
            return $stage
        }
        'ori-blind-forest-vr' {
            $configPath = Join-Path $package 'BepInEx\config\BepInEx.cfg'
            $existingPath = Join-Path $Game 'BepInEx\config\BepInEx.cfg'
            $sourcePath = if (Test-Path -LiteralPath $existingPath -PathType Leaf) { $existingPath } else { $configPath }
            $config = [IO.File]::ReadAllText($sourcePath)
            # Ori needs the BepInEx chainloader to start on Unity's camera.
            $config = $config -replace '(?m)^Type = Application(?=\r?$)', 'Type = Camera'
            if ($config -notmatch '(?m)^Type = Camera[ \t]*\r?$') { throw 'OriVR requires BepInEx.dll to start on Camera. Check BepInEx.cfg before retrying.' }
            [IO.File]::WriteAllText($configPath, $config)
            return $package
        }
        'persona-5-royal-vr' { return $package }
        'nfsmw-2005-immersion-vr' { return $package }
        'nfsmw-2005-nexus-vr' { return $package }
        default {
            $stage = Join-Path $Work 'dedicated'
            [void][IO.Directory]::CreateDirectory($stage)
            Copy-Item -LiteralPath $package -Destination (Join-Path $stage $Profile.ArchiveSubfolder) -Recurse
            return $stage
        }
    }
}

function Confirm-PCVRPublisherGamePreparation {
    param($Profile, [string]$Folder, [string[]]$Steps, [scriptblock]$CanStartFlat,
          [scriptblock]$ReadInput)

    foreach ($step in $Steps) { Write-Host ('  ' + $step) -ForegroundColor Yellow }
    Write-Host ''
    try { if (-not $ReadInput) { $Host.UI.RawUI.FlushInputBuffer() } } catch {}
    while ($true) {
        Write-Host '>>> REQUIRED BEFORE INSTALLING VR' -ForegroundColor Black -BackgroundColor Yellow
        Write-Host '  [Y] I completed the steps, saved, and closed the game'
        Write-Host '  [N] Open the game on the monitor so I can do this now'
        Write-Host '  [Q] Close setup'
        $answer = if ($ReadInput) { & $ReadInput } else { Read-Host '  Type Y, N or Q and press Enter' }
        if ($null -eq $answer -or $answer.Trim() -ieq 'Q') { return $false }
        if ($answer.Trim() -ieq 'Y') {
            if (-not (Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($Profile.GameExe)) -ErrorAction SilentlyContinue)) {
                return $true
            }
            Write-Host '  Close the game after saving, then confirm again.' -ForegroundColor Yellow
        } elseif ($answer.Trim() -ieq 'N') {
            try {
                if (-not (& $CanStartFlat $Folder)) {
                    Write-Host '  This copy still has an active VR loader. Close setup, choose Switch to Flat on its Hub game page, then return to setup and choose N again.' -ForegroundColor Yellow
                    continue
                }
                $steam = Find-SteamGameFolder -AppId $Profile.SteamId -SteamFolderNames @($Profile.SteamFolder) -ProbeExe $Profile.GameExe -SkipRemembered
                if ($steam -and $steam.TrimEnd('\','/') -ieq $Folder.TrimEnd('\','/')) {
                    Start-Process ('steam://rungameid/' + $Profile.SteamId) -ErrorAction Stop
                } elseif ($Profile.Id -eq 'dragons-dogma-dark-arisen-vr') {
                    $launch = [Diagnostics.ProcessStartInfo]::new((Join-Path $Folder $Profile.GameExe))
                    $launch.WorkingDirectory = $Folder
                    $launch.UseShellExecute = $false
                    [void][Diagnostics.Process]::Start($launch)
                } else {
                    Write-Host '  Start the selected copy from your Steam library. Setup will wait for your confirmation.' -ForegroundColor Yellow
                }
                Write-Host '  Complete the steps on your monitor, save and close the game. Then return here and type Y followed by Enter.' -ForegroundColor Yellow
            } catch {
                Write-Host ('  Could not open the game. Launch this game copy manually, then return here. ' + $_.Exception.Message) -ForegroundColor Yellow
            }
        }
    }
}

function Invoke-PCVRPublisherArchiveSetup(
    [string]$Id, [string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed,
    [scriptblock]$AcquireArchive = ${function:Get-PCVRPublisherZip},
    [scriptblock]$PrepareStage = ${function:Get-PCVRPublisherInstallStage},
    [scriptblock]$BeforeInstall,
    [string]$Acquisition,
    [string[]]$RequiredModFiles,
    [hashtable]$ParkedModFiles = @{}
) {
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRPublisherArchiveProfile $Id
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
    $proof = @{
        Id=$Id; Title=$profile.Title; Folder=$profile.SteamFolder; Exe=$profile.GameExe
        App=$profile.SteamId; Base=$profile.BaseGameProofFiles
        GogNames=@($profile.FallbackPaths | Where-Object { $_ -like 'GOG:*' } | ForEach-Object { $_.Substring(4) })
    }
    $identity = if ($profile.ArchiveIdentity) { $profile.ArchiveIdentity } else { $Id }
    $versionSlot = if ($profile.ArchiveVersionSlot) { $profile.ArchiveVersionSlot } else { 'Primary' }
    $stamp = if ($versionSlot -eq 'Secondary') { '.pcvrhub_version_b' } else { '.pcvrhub_version' }
    $receipt = Join-Path $InstallerFolder $(if ($profile.ArchiveReceipt) { $profile.ArchiveReceipt } else { '.installed_path' })
    $ownership = ".pcvrhub_${identity}_ownership.csv"
    if (-not $GameDir -and $profile.ArchiveReceipt -and [IO.File]::Exists($receipt)) {
        $recorded = [IO.File]::ReadAllText($receipt).Trim()
        if (Test-PublisherVRGame $proof $recorded) { $GameDir = $recorded }
    }
    if ($profile.ArchiveGamePaths -and -not $GameDir) {
        $GameDir = Get-PCVRArchiveGameFolder $profile
    }
    $folder = Get-PublisherVRGame $proof $(if ($GameDir) { @{Game=$GameDir} })
    if (-not $Uninstall -and $profile.ConflictingVRFiles) {
        while (@($profile.ConflictingVRFiles | Where-Object { Test-Path -LiteralPath (Join-Path $folder $_) -PathType Leaf }).Count) {
            if ($profile.ArchiveConflictMessage) {
                Write-Host ('  ' + $profile.ArchiveConflictMessage) -ForegroundColor Yellow
            } else {
                Write-Host '  Another Most Wanted VR mod is already installed in this copy.' -ForegroundColor Yellow
                Write-Host '  Choose a separate clean Most Wanted (2005) game folder, or type Q to return.'
            }
            $answer = Read-Host 'Drop or paste the other game folder'
            if ($null -eq $answer -or $answer.Trim() -ieq 'Q') {
                if ($env:PCVR_HUB_INSTALL_RUN_ID -and $profile.InstallerChildId) {
                    $global:PCVRInstallerCancelled = $true
                    return
                }
                throw 'A separate game folder is needed for this VR mod.'
            }
            $candidate = ConvertTo-PCVRCanonicalUserPath $answer
            if (Test-PublisherVRGame $proof $candidate) { $folder = $candidate }
            else { Write-Host ('  That folder is missing the original ' + $profile.SteamFolder + ' game files.') -ForegroundColor Yellow }
        }
    }
    $processNames = @($profile.GameExe, $profile.LaunchExe) | Where-Object { $_ } |
        ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) } | Select-Object -Unique
    if (Get-Process -Name $processNames -ErrorAction SilentlyContinue) { throw 'Close the game and the VR launcher before continuing.' }
    if ($Uninstall) {
        if ($profile.ConflictingVRFiles -and -not (Test-Path -LiteralPath (Join-Path $folder $ownership) -PathType Leaf)) {
            throw 'This copy has no install record for the selected VR mod.'
        }
        if (-not $HubConfirmed) {
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove the Hub-installed VR files...')
        }
        [void](Uninstall-OwnedModPayload -GameRoot $folder -Identity $identity -ParkedAlternates $ParkedModFiles)
        foreach ($path in @((Join-Path $folder $stamp), $receipt)) {
            if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path -Force }
        }
        Write-Host '  [OK] Hub-installed VR files removed.' -ForegroundColor Green
        return
    }

    Write-Host ('  Installation folder: ' + $folder) -ForegroundColor Cyan
    if ($profile.Description) { Write-Host ('  ' + $profile.Description) }
    if ($Id -eq 'uncharted-kharvox-thief-vr' -and $profile.Notice) {
        Write-Host ('  ' + $profile.Notice) -ForegroundColor Yellow
    }
    foreach ($instruction in @($profile.ArchiveSetupInstructions | Where-Object { $_ })) {
        Write-Host ('  ' + $instruction) -ForegroundColor Yellow
    }
    Show-AntivirusNotice
    if ($Id -eq 'persona-5-royal-vr' -and (Test-Path -LiteralPath (Join-Path $folder 'dxgi.dll'))) {
        Write-Host '  Active ReShade conflicts with this VR mod. Disable ReShade before launching.' -ForegroundColor Yellow
    }
    if ($profile.PublisherManualDownload) {
        Write-Host '  The launcher requires the x86 Visual C++ v14 and June 2010 DirectX runtimes. The game page links both Microsoft downloads.'
    }
    if ($BeforeInstall) {
        if (-not (& $BeforeInstall $profile $folder)) {
            $global:PCVRInstallerCancelled = $true
            return
        }
    } elseif (-not $profile.PublisherManualDownload -or (Get-PCVRRecoveryInput -PathType Leaf)) {
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to prepare the VR package...')
    }

    $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-publisher-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    $snapshot = $null
    $paths = @()
    try {
        $archive = & $AcquireArchive $profile $work
        $stage = & $PrepareStage $profile $archive $work $folder
        [string[]]$required = if ($RequiredModFiles) {
            $RequiredModFiles
        } elseif ($versionSlot -eq 'Secondary') {
            @($profile.ModBProbeFile) + @($profile.ModBRequiredFileGroups | Where-Object { $_ -ne $stamp })
        } else { @($profile.VrInstallEvidence | Where-Object { $_ -notin @($ownership, $stamp) }) }
        if ($profile.VrInstallEvidenceSameChild) {
            $child = Get-ChildItem -LiteralPath $stage -Recurse -Directory | Where-Object {
                $directory = $_.FullName
                -not @($profile.VrInstallEvidenceSameChild | Where-Object {
                    -not (Test-Path -LiteralPath (Join-Path $directory $_) -PathType Leaf)
                }).Count
            } | Select-Object -First 1
            if (-not $child) { throw 'The publisher archive is missing its VR runtime files.' }
            $relative = $child.FullName.Substring($stage.Length + 1)
            $required += @($profile.VrInstallEvidenceSameChild | ForEach-Object { Join-Path $relative $_ })
        }
        foreach ($name in $required) {
            if (-not (Test-Path -LiteralPath (Join-Path $stage $name) -PathType Leaf) -and
                -not ($name -in $profile.ArchivePreserve -and (Test-Path -LiteralPath (Join-Path $folder $name) -PathType Leaf))) {
                throw "Required VR file is missing from the package: $name"
            }
        }
        if (-not (Test-InstallerTargetWritable -TargetPath $folder)) { throw "Setup cannot write to $folder" }
        if (-not $Acquisition) { $Acquisition = if ($profile.PublisherManualDownload) { 'Nexus' } else { 'GitHub' } }
        $contractId = if ($profile.ParentGameId) { [string]$profile.ParentGameId } else { $Id }
        $contract = New-PCVRInstallerContract -Id $contractId -GameName $profile.Title -Acquisition $acquisition `
            -RequiredInstalledFileGroups @($required + $ownership) -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
        $keep = @($profile.ArchivePreserve | Where-Object { $_ })
        $replace = @(Get-ChildItem -LiteralPath $stage -File -Recurse |
            ForEach-Object { $_.FullName.Substring($stage.Length + 1) })
        Write-Host '  Installing VR files. Larger packages can take a few seconds...' -ForegroundColor Cyan
        $snapshot = Save-PCVRPublisherZipSnapshot -GameRoot $folder -Stage $stage -Identity $identity `
            -SnapshotRoot (Join-Path $work 'rollback') -KeepExistingRelativePaths $keep -ExtraPaths @($ParkedModFiles.Values)
        if ($ParkedModFiles.Count -gt 0 -and [IO.File]::Exists((Join-Path $folder $ownership))) {
            foreach ($row in @(Import-Csv -LiteralPath (Join-Path $folder $ownership))) {
                if (-not $ParkedModFiles.ContainsKey([string]$row.RelativePath)) { continue }
                $live = Join-OwnedRelativePath $folder $row.RelativePath
                $parked = Join-OwnedRelativePath $folder $ParkedModFiles[$row.RelativePath]
                if (-not [IO.File]::Exists($live) -and [IO.File]::Exists($parked) -and
                    (Get-FileHash -LiteralPath $parked -Algorithm SHA256).Hash -eq $row.InstalledSha256) {
                    [IO.File]::Move($parked, $live)
                }
            }
        }
        $copy = {
            [void](Install-OwnedModPayload -SourceRoot $stage -GameRoot $folder -Identity $identity `
                -KeepExistingRelativePaths $keep -ReplaceChangedOwnedRelativePaths $replace `
                -FirstRelativePath $profile.ArchiveInstallFirst -ProgressLabel 'Installing VR files')
        }
        & $copy
        $paths = @($required | ForEach-Object { Join-Path $folder $_ })
        foreach ($path in $paths) {
            Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-copy'
        }
        if (@($paths | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) }).Count) {
            throw 'Required files are missing immediately after copying. Check the target path, write access and installer log.'
        }
        if (-not (Confirm-PlacedFilesSurvive -Paths $paths -GameDir $folder -Recopy $copy -NoClear)) {
            throw 'Required VR files are still missing.'
        }
        foreach ($path in $paths) {
            Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-survival'
        }
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $folder -Version $archive.Tag `
            -InstalledPathReceiptPaths @($receipt) -VersionSlot $versionSlot)
        $snapshot = $null
        Write-Host ''
        Write-Host ('  [OK] ' + $profile.Title + ' ' + $archive.Tag + ' installed.') -ForegroundColor Green
        Write-Host '  Start your VR runtime, then choose Start in VR in the Hub.'
        Write-Host ''
        Write-Host ('  ' + $profile.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } catch {
        if ($snapshot) {
            Restore-PCVRPublisherZipSnapshot -GameRoot $folder -Snapshot $snapshot
            foreach ($path in $paths) {
                Write-PCVRFileCheckResult -Path $path -Present (Test-Path -LiteralPath $path -PathType Leaf) -Phase 'after-rollback'
            }
        }
        throw
    } finally {
        $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd([char[]]'\/') + [IO.Path]::DirectorySeparatorChar
        if ($work.StartsWith($temp, [StringComparison]::OrdinalIgnoreCase)) {
            Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Get-PCVRArchiveGameFolder($Profile) {
    $proof = @{Id=$Profile.Id;Title=$Profile.Title;Folder=$Profile.SteamFolder;Exe=$Profile.GameExe;App=$Profile.SteamId;Base=$Profile.BaseGameProofFiles}
    $manual = Get-PCVRRecoveryInput
    if ($manual) {
        $candidate = Resolve-PCVRGameInstallRoot -GameId $Profile.Id -Path $manual
        if (-not $candidate) {
            $candidate = if (Test-Path -LiteralPath $manual -PathType Container) { $manual } else { [IO.Path]::GetDirectoryName($manual) }
        }
        if (Test-PublisherVRGame $proof $candidate) { [void](Set-PCVRRecoveryInput ''); return $candidate }
    }
    $saved = Get-PCVRRememberedGameFolder -GameId $Profile.Id -StateNames @('user_located','base_game_path','installed_path') -ProbeFiles $proof.Base
    if (Test-PublisherVRGame $proof $saved) { return $saved }
    foreach ($app in @($Profile.SteamId) + @($Profile.ArchiveSteamIds) | Where-Object { $_ }) {
        try {
            $steam = Find-SteamGameFolder -AppId $app -SteamFolderNames @($Profile.SteamFolder) -Subdir ([string]$Profile.OriginalGameSteamSubdir) -ProbeExe $proof.Exe -HubGameId $proof.Id
            if (Test-PublisherVRGame $proof $steam) { return $steam }
        } catch { Write-Verbose $_.Exception.Message }
    }
    if ([IO.Path]::DirectorySeparatorChar -eq '\') {
        foreach ($product in @($Profile.GogProductIds | Where-Object { $_ })) {
            foreach ($key in @("HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games\$product", "HKLM:\SOFTWARE\GOG.com\Games\$product")) {
                $gog = (Get-ItemProperty -LiteralPath $key -Name path -ErrorAction SilentlyContinue).path
                if (Test-PublisherVRGame $proof $gog) { return $gog }
            }
        }
    }
    foreach ($candidate in @($Profile.ArchiveGamePaths)) {
        $expanded = [Environment]::ExpandEnvironmentVariables($candidate)
        if ([IO.Path]::IsPathRooted($expanded) -and (Test-PublisherVRGame $proof $expanded)) { return $expanded }
    }
    return Get-PublisherVRGame $proof $null
}
