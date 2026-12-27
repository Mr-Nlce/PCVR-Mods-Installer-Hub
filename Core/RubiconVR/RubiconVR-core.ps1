param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\DecemberPublisherVRSetup.ps1')

# Coral Eyes lives in a folder of its own (VrInstallRoot) and puts nothing into the game's folder.
# Its launcher installs, updates and removes it. The Hub downloads the release, opens the launcher and
# records what it installed.

$id = 'armored-core-6-coral-eyes'

# FILES.txt is the release's list of files; its first line names the version. (The mod was called Rubicon Eyes until
# v0.1.2, and that line still says so, for the launchers of the first versions.)
function Get-CoralEyesTag([string]$Root) {
    $list = Join-Path $Root 'FILES.txt'
    if (-not [IO.File]::Exists($list)) { return }
    $found = [regex]::Match([IO.File]::ReadAllText($list), '\A\uFEFF?(?:Coral|Rubicon) Eyes v?([0-9][0-9A-Za-z.+-]*)')
    if ($found.Success) { return 'v' + $found.Groups[1].Value }
}

function Install-CoralEyes($Profile, [string]$Target, [string]$Work) {
    $before = Get-CoralEyesTag $Target
    $archive = Get-PCVRPublisherZip $Profile $Work
    $package = Find-PublisherVRPayload (Expand-PublisherVRArchive $archive (Join-Path $Work 'package')) $Profile.ArchiveAnchor
    $app = Join-Path $package $Profile.LaunchExe
    if (-not (Test-PublisherVrPe $app)) { throw 'Choose the official RubiconVR release ZIP.' }

    Write-Host '  IN THE CORAL EYES LAUNCHER' -ForegroundColor Cyan
    Write-Host '  1. Choose Install. If it asks for the game, pick the folder with armoredcore6.exe.' -ForegroundColor Yellow
    Write-Host '  2. It opens again from its own folder when it is done. Return here.' -ForegroundColor Yellow
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the Coral Eyes launcher...')
    Invoke-PCVRLateProgram -App $app -WorkingDirectory $package -LogDirectory $Work

    $now = Get-CoralEyesTag $Target
    if (-not $now -or ($now -eq $before -and $now -ne (Get-CoralEyesTag $package))) {
        Write-Host '  The launcher closed without installing this version.' -ForegroundColor Yellow
        return
    }
    return $now
}

function Uninstall-CoralEyes($Profile, [string]$Target, [string]$Work, [switch]$HubConfirmed) {
    $app = Join-Path $Target $Profile.LaunchExe
    $mod = Join-Path $Target $Profile.ModFile
    if ([IO.File]::Exists($mod)) {
        if (-not (Test-PublisherVrPe $app)) { throw 'The Coral Eyes launcher is missing. Install the mod again, then uninstall it.' }
        Write-Host '  The launcher opens on its System page. Choose Uninstall there.' -ForegroundColor Yellow
        if (-not $HubConfirmed) { [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the Coral Eyes launcher...') }
        # The launcher removes its folder only when nothing foreign is in it, so the Hub's stamp steps aside.
        $stamp = Join-Path $Target '.pcvrhub_version'
        $version = if ([IO.File]::Exists($stamp)) { [IO.File]::ReadAllBytes($stamp) }
        [IO.File]::Delete($stamp)
        try { Invoke-PCVRLateProgram -App $app -Arguments '--page System' -WorkingDirectory $Work -LogDirectory $Work }
        finally { if ($version -and [IO.File]::Exists($mod)) { [IO.File]::WriteAllBytes($stamp, $version) } }
        if ([IO.File]::Exists($mod)) { throw 'Coral Eyes is still installed. Choose Uninstall on the launcher''s System page.' }
    }
    foreach ($name in @('.installed_path','.installed_version')) { [IO.File]::Delete((Join-Path $PSScriptRoot $name)) }
    foreach ($name in @('installed_path','installed_version')) { Reset-PersistentGameStateValue -Game $Profile -Name $name }
    Write-Host '  [OK] Coral Eyes removed.' -ForegroundColor Green
}

$profile = Get-PCVRPublisherArchiveProfile $id
$target = [string]$profile.VrInstallRoot
if ($target.StartsWith('LOCALAPPDATA:')) {
    $target = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) $target.Substring('LOCALAPPDATA:'.Length)
}
while ($true) {
    $work = $null
    $report = $null
    try {
        Show-PCVRInstallerHeading -Title $profile.Title
        Write-Host ('  VR mod by ' + $profile.Author) -ForegroundColor Gray
        $names = @($profile.GameExe, $profile.LaunchExe) | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) }
        if (Get-Process -Name $names -ErrorAction SilentlyContinue) { throw 'Close the game and the Coral Eyes launcher before continuing.' }
        $work = New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
        if ($Uninstall) {
            Uninstall-CoralEyes $profile $target $work -HubConfirmed:$HubConfirmed
        } else {
            foreach ($instruction in @($profile.ArchiveSetupInstructions)) { Write-Host ('  ' + $instruction) }
            Show-AntivirusNotice -Compact
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to locate the Steam game...')
            $game = if ($GameDir) { Resolve-PCVRGameInstallRoot -GameId $id -Path $GameDir } else { Get-PCVRArchiveGameFolder $profile }
            if (-not (Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $game)) { throw 'Select the original Steam game folder or its game EXE.' }
            Write-Host ('  Game: ' + $game) -ForegroundColor Cyan
            Write-Host ('  The mod goes to: ' + $target) -ForegroundColor Cyan
            if (Test-PCVRUntestedInstaller -InstallerId $id) {
                $report = Start-PCVRInstallerTestReport -InstallerId $id -GameTitle $profile.Title -ModName $profile.Mod -InstallerFolder $PSScriptRoot
                Add-PCVRInstallerTestReportTarget -Session $report -Path $target -GameDir $game -Route 'Default'
            }
            $version = Install-CoralEyes $profile $target $work
            if (-not $version) {
                if ($report) { Show-PCVRInstallerTestReportResult -ReportPath (Complete-PCVRInstallerTestReport -Session $report -Outcome Cancelled) }
                $global:PCVRInstallerCancelled = $true
                return
            }
            $files = @($profile.ModFile) + @($profile.VrInstallEvidence)
            $retry = { throw 'Use Retry to open the launcher again.' }
            if (-not (Confirm-PlacedFilesSurvive -Paths @(Join-Path $target $profile.ModFile) -GameDir $target -Recopy $retry -NoClear)) {
                throw 'The VR runtime file disappeared after the installation.'
            }
            $contract = New-PCVRInstallerContract -Id $id -GameName $profile.Title -Acquisition External `
                -RequiredInstalledFileGroups $files -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
            [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $target -Version $version -Route Current `
                -InstalledPathReceiptPaths @((Join-Path $PSScriptRoot '.installed_path')) `
                -InstalledVersionReceiptPaths @((Join-Path $PSScriptRoot '.installed_version')))
            if ($report) { Show-PCVRInstallerTestReportResult -ReportPath (Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $version) }
            Write-Host ('  [OK] Coral Eyes ' + $version + ' installed. Use Start in VR in the Hub.') -ForegroundColor Green
        }
        Write-Host ''
        Write-Host ('  ' + $profile.Quip) -ForegroundColor Magenta
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
        return
    } catch {
        if ($report -and -not $report.Completed) {
            Show-PCVRInstallerTestReportResult -ReportPath (Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message)
        }
        if ($env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $id -InstallerFolder $PSScriptRoot -RecoveryPageUrl $profile.DownloadUrl)
        $GameDir = ''
    } finally {
        if ($work) { Remove-PCVRInstallerTempSession -Path $work }
    }
}
