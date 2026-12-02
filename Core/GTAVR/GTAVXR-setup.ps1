$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../Modules/InstallerFoundation.ps1')
. (Join-Path $PSScriptRoot 'GTAVXR-state.ps1')

$repo = 'LVL-VR/GTAVXR'
$page = 'https://github.com/LVL-VR/GTAVXR/releases'
$assetPattern = '(?i)^GTAVXR(?:[-_.]?v?\d+(?:\.\d+)+)?\.exe$'
$baseFiles = @('GTA5.exe', 'x64a.rpf', 'common.rpf', 'update/update.rpf', 'update/update2.rpf')
$patchedGame = 'GTAVXR_SourceBaseline.exe'
$launchRelative = 'VRLaunch/GTAVXR/GTAVXR.exe'
$contract = New-PCVRInstallerContract -Id 'grand-theft-auto-v-vr' -GameName 'GTAVXR by LVL' -Acquisition GitHub `
    -ReleasePageUrl $page -AntivirusNotice -RequiredInstalledFileGroups ($baseFiles + @($patchedGame, $launchRelative))

if ($IsLinux) { throw 'GTAVXR requires 64-bit Windows. This option runs the Windows publisher Suite.' }

Write-Host ' Grand Theft Auto V Legacy - GTAVXR by LVL' -ForegroundColor Cyan
Write-Host ''
Write-Host ' Use GTA V Legacy 1.0.3889.0 and a 64-bit Windows PC. GTAVXR is for Story Mode.'
Write-Host ' The Suite installs the included VR files and manages updates, VR profiles and saves.'
Show-AntivirusNotice -Compact

while ($true) {
    $staged = $null
    try {
        if (Get-Process -Name 'GTA5','GTA5_BE','GTAVXR_SourceBaseline','GTAVXR' -ErrorAction SilentlyContinue) {
            throw 'Close GTA V and any open GTAVXR Suite before running setup.'
        }

        Write-Host ''
        Write-Host '--- [1/3] Getting the GTAVXR Suite ---' -ForegroundColor Cyan
        $setup = Get-PCVRRecoveryInput -PathType Leaf
        if (-not $setup -or [IO.Path]::GetExtension($setup) -ine '.exe') {
            $setup = $null
            Write-Host ' Setup downloads the latest stable Windows Suite from the official GTAVXR GitHub release.'
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to check for and download GTAVXR...')
            Write-Host ' Checking GitHub and downloading the Suite. Download progress appears when the transfer starts.'
            $release = Resolve-GitHubReleaseAsset -Repo $repo -AssetPatterns @($assetPattern) -SkipReleasesWithoutMatchingAsset
            if (-not $release.Url) { throw 'No GTAVXR Suite download was found. Retry or open GitHub and drop the official GTAVXR.exe.' }
            $work = Join-Path ([IO.Path]::GetTempPath()) ('pcvr-gtavxr-' + [guid]::NewGuid().ToString('N'))
            [void][IO.Directory]::CreateDirectory($work)
            $staged = Join-Path $work 'GTAVXR.exe'
            $downloaded = Invoke-SafeDownload -Urls @($release.Url) -Destination $staged -Label "GTAVXR $($release.Tag)" `
                -ManualUrl $page -FunctionalPayloadOnly -PlainProgress -AllowSkip:$false -DisableGitHubAssetReresolution
            if ($downloaded -ne $true) { throw 'Download incomplete. Retry or supply the official GTAVXR.exe.' }
            $setup = $staged
        }
        if (-not (Test-GTAVXRSuiteExecutable $setup)) { throw 'Select the official GTAVXR.exe Windows Suite from GitHub Releases.' }

        Write-Host ''
        Write-Host '--- [2/3] Installing with the GTAVXR Suite ---' -ForegroundColor Cyan
        Write-Host '  1. Approve the Windows administrator prompt (UAC) using your current Windows account.' -ForegroundColor Yellow
        Write-Host '  2. In the Suite choose your GTA V Legacy folder, the one containing GTA5.exe.'
        Write-Host '     You can put Suite data on another drive. For an update, use your existing Suite library.'
        Write-Host '  3. Click Install GTAVXR or Update GTAVXR. The Suite shows its progress.'
        Write-Host '  4. When setup is complete, close the administrator Suite to return here.'
        Write-Host '     Start GTAVXR in the Hub then opens it normally for play.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the GTAVXR Suite (UAC required)...')
        $publisher = Start-Process -FilePath $setup -WorkingDirectory (Split-Path -Parent $setup) -Verb RunAs -Wait -PassThru
        if ($publisher.ExitCode -ne 0 -or $null -eq $publisher.ExitCode) { throw "GTAVXR Suite exited with code $($publisher.ExitCode)." }

        Write-Host ''
        Write-Host '--- [3/3] Confirming the installed GTAVXR files ---' -ForegroundColor Cyan
        $version = ([Diagnostics.FileVersionInfo]::GetVersionInfo($setup).ProductVersion -replace '^(\d+\.\d+\.\d+)\.0$','$1')
        if ($version -notmatch '^\d+\.\d+\.\d+$') { $version = $null }
        $installed = Get-GTAVXRInstalledSuite -BaseFiles $baseFiles -PatchedGame $patchedGame -ExpectedVersion $version
        $target = Join-Path $installed.Game $launchRelative
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $target))
        if ($setup -ine $target) { Copy-Item -LiteralPath $setup -Destination $target -Force }

        $placed = @($installed.Paths) + @($target)
        foreach ($file in $placed) { Write-Verbose "After publisher setup: $file exists" -Verbose }
        if (-not (Confirm-PlacedFilesSurvive -GameDir $installed.Game -Paths $placed)) {
            throw 'GTAVXR files are missing after setup. Check the Suite library, game folder and permissions, then retry.'
        }
        foreach ($file in $placed) { Write-Verbose "After file observation: $file exists" -Verbose }
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $installed.Game -Version $installed.Version `
            -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.gtavxr_path')) `
            -AdditionalVersionReceiptPaths @((Join-Path $installed.Game '.pcvrhub_gtavxr_version')))
        [void](Save-HubRememberedGameFolder -GameId $contract.Id -Title $contract.GameName -GameDir $installed.Game -StateName 'mod_a_path' -ProbeFiles $baseFiles)

        Write-Host "  [OK] GTAVXR $($installed.Version) is installed in $($installed.Game)." -ForegroundColor Green
        Write-Host '  Use Start GTAVXR in the Hub to open the Suite normally.'
        Write-Host '  Settings > Headset > Change: choose your runtime. Select a Story Mode profile and click Play.'
        Write-Host ''
        Write-Host '  Los Santos looks different from the driver seat.' -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
        return
    } catch {
        $recovery = Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -InstallerFolder $PSScriptRoot -RecoveryPageUrl $page -GameId $contract.Id
        if ($recovery.Action -ne 'retry') { throw }
    } finally {
        if ($staged) {
            Remove-Item -LiteralPath $staged -Force -ErrorAction SilentlyContinue
            try { [IO.Directory]::Delete((Split-Path -Parent $staged)) } catch {}
        }
    }
}
