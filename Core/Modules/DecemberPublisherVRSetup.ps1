. (Join-Path $PSScriptRoot 'LateNovemberVRSetup.ps1')

function Get-PCVRTsushimaBuild([string]$Root) {
    $manifest = Join-Path $Root 'TsushimaVR\manifest.txt'
    if ([IO.File]::Exists($manifest)) {
        $build = [regex]::Match([IO.File]::ReadAllText($manifest), '(?m)^tag:[ \t]*(v[0-9][a-zA-Z0-9.+-]*)[ \t]*\r?$')
        if ($build.Success) { return $build.Groups[1].Value }
    }
}

function Invoke-PCVRTsushimaLauncher($Profile, [string]$Root, [string]$Work) {
    $manifest = Join-Path $Root 'TsushimaVR\manifest.txt'
    $before = [IO.File]::GetLastWriteTimeUtc($manifest)
    $app = Join-Path $Root 'TsushimaVR.exe'
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    if ($manual -and [IO.Path]::GetExtension($manual) -ieq '.exe' -and [IO.Path]::GetFileName($manual) -ine $Profile.GameExe) {
        $app = $manual
        [void](Set-PCVRRecoveryInput '')
    } elseif (-not (Test-PublisherVrPe $app)) {
        $download = $Profile | Select-Object -Property *
        $download | Add-Member -NotePropertyName GithubRepo -NotePropertyValue 'endynamoo/tsushimavr' -Force
        $download | Add-Member -NotePropertyName GithubPrerelease -NotePropertyValue $true -Force
        $archive = Get-PCVRPublisherZip $download $Work
        $expanded = Expand-PublisherVRArchive $archive (Join-Path $Work 'package')
        $app = Join-Path (Find-PublisherVRPayload $expanded 'TsushimaVR.exe') 'TsushimaVR.exe'
    }
    if (-not (Test-PublisherVrPe $app)) { throw 'Choose the official TsushimaVR Windows launcher or release ZIP.' }

    Write-Host '  MANUAL STEPS IN TSUSHIMAVR' -ForegroundColor Cyan
    Write-Host ('  1. In Settings > System, check the selected Steam folder: ' + $Root) -ForegroundColor Yellow
    Write-Host '  2. Choose Install or Update and wait for the launcher to finish.' -ForegroundColor Yellow
    Write-Host '  3. Tick Auto update if you want new releases automatically, then close the launcher.' -ForegroundColor Yellow
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open TsushimaVR...')
    Invoke-PCVRLateProgram -App $app -WorkingDirectory ([IO.Path]::GetDirectoryName($app)) -LogDirectory $Work
    $version = Get-PCVRTsushimaBuild $Root
    if (-not $version -or [IO.File]::GetLastWriteTimeUtc($manifest) -eq $before) {
        Write-Host '  The launcher closed without recording a new installation or update in this folder.' -ForegroundColor Yellow
        return
    }
    return $version
}

function Invoke-PCVRGearsPublisher($Profile, [string]$Root, [string]$Work) {
    Write-Host '  Checking numbered Gears VR downloads, starting from the highest known version...' -ForegroundColor Cyan
    $app = Join-Path $Work 'GearsVR_Setup.exe'
    $manual = Get-PCVRRecoveryInput -PathType Leaf
    if ($manual -and [IO.Path]::GetExtension($manual) -ieq '.exe' -and [IO.Path]::GetFileName($manual) -ine [IO.Path]::GetFileName($Profile.GameExe)) {
        Copy-Item -LiteralPath $manual -Destination $app
        [void](Set-PCVRRecoveryInput '')
        $nameVersion = [regex]::Match([IO.Path]::GetFileName($manual), '(?i)^GearsVR_(\d+(?:\.\d+)+)_Setup\.exe$')
        $version = if ($nameVersion.Success) { $nameVersion.Groups[1].Value } else { Read-PCVRPublisherVersion }
    } else {
        $release = Resolve-PCVRGearsSetup
        $result = Invoke-SafeDownload -Urls @($release.Url) -Destination $app -Label "Gears VR $($release.Version)" `
            -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
        if ([string]$result -notin @('True','ok','retry')) { throw 'The Gears VR setup download did not complete.' }
        $version = if ([string]$result -eq 'retry') { Read-PCVRPublisherVersion } else { $release.Version }
    }
    if (-not (Test-PublisherVrPe $app)) { throw 'Choose the official Gears VR Windows setup EXE.' }
    $logs = Join-Path (Get-HubRuntimeRoot) 'Logs'
    [void][IO.Directory]::CreateDirectory($logs)
    $log = Join-Path $logs ('gearsvr-publisher-' + [guid]::NewGuid().ToString('N') + '.log')
    $personal = @{}
    foreach ($name in @('Binaries_x64\gearsvr\gearsvr_settings.ini','Binaries_x64\gearsvr\ofxr\ofxr_bridge.ini')) {
        $path = Join-Path $Root $name
        if ([IO.File]::Exists($path)) { $personal[$path] = [IO.File]::ReadAllBytes($path) }
    }

    Write-Host '  MANUAL STEPS IN GEARS VR SETUP' -ForegroundColor Cyan
    Write-Host ('  1. Confirm this Steam game folder: ' + $Root) -ForegroundColor Yellow
    Write-Host '  2. Finish the publisher wizard and close it. Windows may request administrator approval.' -ForegroundColor Yellow
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Gears VR Setup...')
    Write-Host '  Waiting for Gears VR Setup. Follow the publisher window to finish.' -ForegroundColor Cyan
    try {
        Invoke-PCVRLateProgram -App $app -Arguments ('/SP- /NORESTART /DIR="' + $Root + '" /LOG="' + $log + '"') `
            -WorkingDirectory $Work -LogDirectory $Work
    } finally {
        foreach ($path in $personal.Keys) {
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            [IO.File]::WriteAllBytes($path, $personal[$path])
        }
    }
    if (-not [IO.File]::Exists($log)) { throw 'Gears VR Setup did not write its installation log.' }
    $output = [IO.File]::ReadAllText($log)
    if ($output -notmatch 'Installation process succeeded\.' -or
        $output -notmatch [regex]::Escape((Join-Path $Root 'Binaries_x64\gearsvr.exe'))) {
        throw 'Gears VR Setup did not complete for the selected folder. Review the publisher log and retry.'
    }
    return $version
}

function Invoke-PCVRDecemberPublisherSetup {
    param([string]$Id,[string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
    $ErrorActionPreference = 'Stop'
    $profile = Get-PCVRPublisherArchiveProfile $Id
    $fixture = Get-PublisherVRTestContext
    if (-not $GameDir -and $fixture) { $GameDir = [string]$fixture.Game }
    while ($true) {
        $work = $null
        $report = $null
        try {
            Show-PCVRInstallerHeading -Title $profile.Title
            Write-Host ('  VR mod by ' + $profile.Author) -ForegroundColor Gray
            foreach ($instruction in @($profile.ArchiveSetupInstructions)) { Write-Host ('  ' + $instruction) }
            Show-AntivirusNotice -Compact
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to locate the Steam game...')
            $root = if ($GameDir) { Resolve-PCVRGameInstallRoot -GameId $Id -Path $GameDir } else { Get-PCVRArchiveGameFolder $profile }
            if (-not (Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $root)) { throw 'Select the original Steam game folder or its game EXE.' }
            Write-Host ('  Installation folder: ' + $root) -ForegroundColor Cyan
            $processes = @($profile.GameExe, $profile.LaunchExe) | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) }
            if (Get-Process -Name $processes -ErrorAction SilentlyContinue) { throw 'Close the game and its VR launcher before continuing.' }
            $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            $version = ''

            if ($Uninstall) {
                $script = Join-Path $root 'TsushimaVR-uninstall.ps1'
                if (-not [IO.File]::Exists($script)) { throw 'Open Settings > Help > Uninstall in the TsushimaVR launcher.' }
                if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the publisher uninstaller...') }
                $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
                Invoke-PCVRLateProgram -App $powershell -Arguments ('-NoProfile -ExecutionPolicy Bypass -File "' + $script + '"') `
                    -WorkingDirectory $root -LogDirectory $work
                if ([IO.File]::Exists((Join-Path $root 'tsushimavr.asi'))) { throw 'TsushimaVR is still installed. Complete the publisher uninstaller.' }
                foreach ($name in @('.installed_path','.installed_version')) { [IO.File]::Delete((Join-Path $InstallerFolder $name)) }
                [IO.File]::Delete((Join-Path $root '.pcvrhub_version'))
                foreach ($name in @('installed_path','installed_version')) { Reset-PersistentGameStateValue -Game $profile -Name $name }
                Write-Host '  [OK] TsushimaVR removed.' -ForegroundColor Green
            } else {
                if (Test-PCVRUntestedInstaller -InstallerId $Id) {
                    $report = Start-PCVRInstallerTestReport -InstallerId $Id -GameTitle $profile.Title -ModName $profile.Mod -InstallerFolder $InstallerFolder
                    Add-PCVRInstallerTestReportTarget -Session $report -Path $root -GameDir $root -Route 'Default'
                }
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to prepare the official publisher setup...')
                $version = if ($Id -eq 'gears-of-war-reloaded-vr') {
                    Invoke-PCVRGearsPublisher $profile $root $work
                } else {
                    Invoke-PCVRTsushimaLauncher $profile $root $work
                }
                if (-not $version) {
                    if ($report) {
                        $path = Complete-PCVRInstallerTestReport -Session $report -Outcome Cancelled
                        Show-PCVRInstallerTestReportResult -ReportPath $path
                    }
                    $global:PCVRInstallerCancelled = $true
                    return
                }
                $required = @($profile.ModFile) + @($profile.VrInstallEvidence)
                $paths = @($required | ForEach-Object { Join-Path $root $_ })
                foreach ($path in $paths) {
                    Write-PCVRFileCheckResult -Path $path -Present ([IO.File]::Exists($path)) -Phase 'after-publisher'
                }
                $marker = Join-Path $root $profile.ModFile
                if ([IO.File]::Exists($marker)) {
                    $retry = { throw 'Use Retry to open the publisher installer again.' }
                    if (-not (Confirm-PlacedFilesSurvive -Paths @($marker) -GameDir $root -Recopy $retry -NoClear)) {
                        throw 'The VR runtime file disappeared after the publisher setup.'
                    }
                }
                # The publisher owns files added by its launcher. The Hub records the result of this invocation.
                $contract = New-PCVRInstallerContract -Id $Id -GameName $profile.Title -Acquisition External `
                    -RequiredInstalledFileGroups @($profile.ModFile) -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -Route Default `
                    -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) `
                    -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version')))
                if ($report) {
                    $path = Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $version
                    Show-PCVRInstallerTestReportResult -ReportPath $path
                }
                Write-Host '  [OK] Publisher setup complete. Use Start in VR in the Hub.' -ForegroundColor Green
                if ($Id -eq 'gears-of-war-reloaded-vr') { Write-Host '  Press Enter on the first game splash screen to activate VR.' }
            }
            Write-Host ''
            Write-Host ('  ' + $profile.Quip) -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        } catch {
            if ($report -and -not $report.Completed) {
                $path = Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message
                Show-PCVRInstallerTestReportResult -ReportPath $path
            }
            if ($env:PCVR_HUB_TEST_MODE -eq '1') { throw }
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir = ''
        } finally {
            if ($work) { Remove-PCVRInstallerTempSession -Path $work }
        }
    }
}
