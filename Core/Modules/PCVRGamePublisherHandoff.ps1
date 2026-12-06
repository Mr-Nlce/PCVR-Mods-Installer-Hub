. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')

function Invoke-PCVRPublisherPowerShell([string]$Script, [string[]]$Arguments) {
    $shell = (Get-Command powershell.exe -ErrorAction Stop).Source
    $ErrorActionPreference = 'Continue'
    & $shell -NoProfile -ExecutionPolicy Bypass -File $Script @Arguments 2>&1 |
        ForEach-Object { Write-Host ([string]$_) }
    return $LASTEXITCODE
}

function Invoke-PCVRGamePublisherHandoff([string]$Id, [string]$InstallerFolder, [string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed) {
    $ErrorActionPreference = 'Stop'
    $p = Get-PCVRPublisherArchiveProfile $Id
    if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $p.Title }
    $game = if ($GameDir) { [IO.Path]::GetFullPath($GameDir) } else { Get-PCVRArchiveGameFolder $p }
    if (-not (Test-PublisherVRGame @{Base=$p.BaseGameProofFiles} $game)) { throw 'Choose the folder containing the supported original game.' }
    if (Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($p.GameExe)) -ErrorAction SilentlyContinue) { throw 'Close the game before continuing.' }
    $receipt = Join-Path $InstallerFolder '.installed_path'
    $publisherDir = if ($p.ArchiveTargetSubfolder) { Join-Path $game $p.ArchiveTargetSubfolder } else { $game }
    if ($Uninstall) {
        $file = Join-Path $game $p.ArchiveRemoveScript
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw 'The publisher removal script is missing.' }
        if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open publisher removal...') }
        if ($Id -eq 'batman-arkham-knight-vr') {
            $exitCode = Invoke-PCVRPublisherPowerShell $file @('-GameDir',$publisherDir,'-Yes')
        } else {
            $exitCode = Invoke-PCVRPublisherPowerShell $file @('-Action','Uninstall')
        }
        if ($exitCode -ne 0 -or (Test-Path -LiteralPath (Join-Path $game $p.ModFile) -PathType Leaf)) {
            throw 'The publisher did not finish removing the VR mod.'
        }
        foreach ($path in @($receipt,(Join-Path $game '.pcvrhub_version'))) {
            if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path }
        }
        Write-Host '  [OK] Publisher uninstall completed.'
        return
    }
    Write-Host ('  Original game folder: '+$game)
    $vrFolder = if ($Id -eq 'bf2142-vr') { Join-Path $game 'BF2142VR' } else { $publisherDir }
    Write-Host ('  VR installation folder: '+$vrFolder) -ForegroundColor Cyan
    Write-Host '  Close the game first. If files disappear after setup, targeted antivirus recovery is available.'
    if ($Id -eq 'batman-arkham-knight-vr') {
        Write-Host '  Launch the Steam edition once to its main menu and quit before installing.'
    } else {
        Write-Host '  Have your own Battlefield 2142 v1.51 installation ready. Set up Reclamation/OpenSpy separately and verify that you can sign in.'
    }
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to check and download the official release...')
    $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
    try {
        if ($Id -eq 'batman-arkham-knight-vr') {
            $archive = Get-PCVRPublisherZip $p $work
            $stage = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $work 'package')) $p.ArchiveAnchor
            $version = $archive.Tag
            $run = {
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to run the Arkham Knight VR publisher setup...')
                Write-Host '  Running the publisher setup. Follow any prompts in the installer output.'
                $exitCode = Invoke-PCVRPublisherPowerShell (Join-Path $stage 'Install-AKVR.ps1') @('-GameDir',$publisherDir)
                if ($exitCode -ne 0) { throw "The publisher installer exited with code $exitCode." }
            }
        } else {
            $exe = Join-Path $work 'BF2142VRSetup.exe'
            $manual = Get-PCVRRecoveryInput -PathType Leaf
            if ($manual) { [void](Set-PCVRRecoveryInput ''); Copy-Item -LiteralPath $manual -Destination $exe }
            else {
                $asset = Resolve-GitHubReleaseAsset -Repo $p.GithubRepo -AssetPatterns $p.GithubReleaseAssetPatterns -IncludePrerelease -SkipReleasesWithoutMatchingAsset
                if (-not $asset.Resolved) { throw 'The official BF2142 VR launcher could not be resolved. Recovery can accept BF2142VRSetup.exe.' }
                $result = Invoke-SafeDownload -Urls @($asset.Url) -Destination $exe -Label 'BF2142 VR setup' -ManualUrl $p.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
                if ([string]$result -notin @('True','ok','retry')) { throw 'The publisher setup could not be downloaded.' }
            }
            $stream = [IO.File]::OpenRead($exe)
            try {
                if ($stream.ReadByte() -ne 77 -or $stream.ReadByte() -ne 90) { throw 'Select the Windows BF2142 VR setup executable.' }
            } finally { $stream.Dispose() }
            $run = {
                Write-Host '  Choose Install / Update. Allow the publisher UAC prompt if shown. Close setup when installation finishes.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Battlefield 2142 VR setup...')
                Write-Host '  Battlefield 2142 VR is preparing the local data. Follow the publisher progress window.'
                $process = Start-Process -FilePath $exe -ArgumentList ('--game "'+$game+'"') -WorkingDirectory $work -PassThru -Wait
                if ($process.ExitCode -ne 0) { throw "The publisher installer exited with code $($process.ExitCode)." }
            }
        }
        & $run
        $required = @($p.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' })
        Confirm-PCVRPublisherSetupFiles @($required | ForEach-Object { Join-Path $game $_ }) $game $run
        if ($Id -eq 'bf2142-vr') {
            $state = Get-Content -LiteralPath (Join-Path $game 'BF2142VR\install.json') -Raw | ConvertFrom-Json
            if ($state.status -ne 'installed') { throw 'Battlefield 2142 VR setup did not confirm installation.' }
            $version = [string]$state.version
        }
        $contract = New-PCVRInstallerContract -Id $Id -GameName $p.Title -Acquisition GitHub -RequiredInstalledFileGroups $required -ReleasePageUrl $p.DownloadUrl -AntivirusNotice
        [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $game -Version $version -InstalledPathReceiptPaths @($receipt))
        Write-Host '  [OK] Publisher setup completed. Use Start in VR in the Hub.'
        Write-Host ''
        Write-Host ('  '+$p.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
    } finally {
        Remove-PCVRInstallerTempSession -Path $work
    }
}
