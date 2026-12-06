param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed,
      [ValidateSet('','dd2vr','reframework')][string]$Mod = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherArchiveSetup.ps1')
. (Join-Path $PSScriptRoot 'DD2VR-Profiles.ps1')

function Get-DD2VRArchive($Profile, [string]$Work) {
    Write-Host '  [1/2] Get Dragon''s Dogma 2 VR' -ForegroundColor Cyan
    $test = Get-PublisherVRTestContext
    if ($test) {
        return Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns $Profile.GithubReleaseAssetPatterns `
            -Label 'DD2VR' -Work $Work -Test $test -TestKey 'DD2VR' -FunctionalProbe 'dxgi.dll'
    }
    Get-PCVRPublisherZip $Profile $Work
}

function New-DD2VRStage($Profile, $Archive, [string]$Work, [string]$Game) {
    Write-Host '  [2/2] Prepare REFramework and DD2VR' -ForegroundColor Cyan
    $mod = Get-PCVRPublisherInstallStage $Profile $Archive $Work $Game
    $framework = Get-PublisherVRArchive -Repo 'praydog/REFramework-nightly' -Patterns @('(?i)^REFramework\.zip$') `
        -Label 'REFramework for Dragon''s Dogma 2' -Work $Work -Test (Get-PublisherVRTestContext) `
        -TestKey 'REFramework' -FunctionalProbe 'dinput8.dll' -IncludePrerelease
    $loaderRoot = Find-PublisherVRPayload (Expand-PublisherVRArchive $framework (Join-Path $Work 'reframework')) 'dinput8.dll'
    Copy-Item -LiteralPath (Join-Path $loaderRoot 'dinput8.dll') -Destination (Join-Path $mod 'dinput8.dll') -Force
    New-DD2VRProfileStage -Payload $mod -Work $Work -Mod dd2vr
}

if (-not $GameDir) {
    $fixture = Get-PublisherVRTestContext
    if ($fixture) { $GameDir = [string]$fixture.Game }
}

function Confirm-DD2VRPreparation($Profile, [string]$Folder) {
    Confirm-PCVRPublisherGamePreparation -Profile $Profile -Folder $Folder -Steps @(
        'Play on your monitor until you have created your Arisen and main pawn.'
        'Enter both names on the monitor. The character name entry does not work in VR.'
        'Save after creating both characters, then close the game.'
    ) -CanStartFlat {
        param($Root)
        Set-DD2VRActiveProfile -Game $Root -Mod flat
        $true
    }
}

function Get-DD2VRFrameworkArchive($Profile, [string]$Work) {
    Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns $Profile.GithubReleaseAssetPatterns -Label 'REFramework' -Work $Work -Test (Get-PublisherVRTestContext) -TestKey 'REFramework' -FunctionalProbe 'dinput8.dll' -IncludePrerelease
}

function New-DD2VRFrameworkStage($Profile, $Archive, [string]$Work, [string]$Game) {
    $runtime = Get-PublisherVRArchive -Repo $Profile.GithubRepo -Patterns @('(?i)^VR\.zip$') -Label 'REFramework VR support' -Work $Work -Test (Get-PublisherVRTestContext) -TestKey 'FrameworkVR' -FunctionalProbe 'openxr_loader.dll' -IncludePrerelease
    if ($Archive.Tag -ne $runtime.Tag) { throw 'The REFramework nightly changed during download. Retry both files together.' }
    $base = Find-PublisherVRPayload (Expand-PublisherVRArchive $Archive (Join-Path $Work 'reframework')) 'dinput8.dll'
    $payload = Find-PublisherVRPayload (Expand-PublisherVRArchive $runtime (Join-Path $Work 'runtime')) 'openxr_loader.dll'
    Copy-Item -LiteralPath (Join-Path $base 'dinput8.dll') -Destination $payload -Force
    New-DD2VRProfileStage -Payload $payload -Work $Work -Mod reframework
}

if (-not $Mod) {
    if ($Uninstall) { $Mod = 'dd2vr' }
    else {
        Show-PCVRInstallerHeading -Title 'Dragon''s Dogma 2 VR'
        Write-Host '  [1] DD2VR by BerZerker96 - first-person stereo and head aim'
        Write-Host '  [2] REFramework VR by praydog - original VR support'
        Write-Host '  Setup prepares your chosen mod. Use its Start in VR button to switch and play.'
        do { $choice = ([string](Read-Host 'Choose 1, 2 or Q [1]')).Trim() } until ($choice -in '', '1', '2', 'Q')
        if ($choice -eq 'Q') { $global:PCVRInstallerCancelled = $true; return }
        $Mod = if ($choice -eq '2') { 'reframework' } else { 'dd2vr' }
    }
}

$id = if ($Mod -eq 'dd2vr') { 'dragons-dogma-2-dd2vr' } else { 'dragon-s-dogma-2-vr' }
$required = @(Get-DD2VRRuntimeFiles $Mod | ForEach-Object { Join-Path (Get-DD2VRProfileRelativePath $Mod) $_ })
$setup = @{
    Id=$id; InstallerFolder=$PSScriptRoot; GameDir=$GameDir
    Uninstall=$Uninstall; HubConfirmed=$HubConfirmed; RequiredModFiles=$required
}
if ($Uninstall) {
    if (-not $GameDir) {
        $profile = Get-PCVRPublisherArchiveProfile $id
        $receipt = Join-Path $PSScriptRoot $profile.ArchiveReceipt
        if ([IO.File]::Exists($receipt)) { $GameDir = [IO.File]::ReadAllText($receipt).Trim() }
        if (-not $GameDir -or -not [IO.File]::Exists((Join-PathLexical $GameDir 'DD2.exe'))) {
            $GameDir = Get-PCVRArchiveGameFolder $profile
        }
        $setup.GameDir = $GameDir
    }
    if (-not $GameDir) { throw 'Locate your Dragon''s Dogma 2 game folder before removing the mod.' }
    if (-not $HubConfirmed) {
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to remove the selected VR profile...')
        $setup.HubConfirmed = $true
    }
    $activeRecord = Join-OwnedRelativePath $GameDir '.pcvrhub_dd2active_ownership.csv'
    $previousDD2Record = Join-OwnedRelativePath $GameDir '.pcvrhub_dragons-dogma-2-dd2vr_ownership.csv'
    $restoreFramework = $false
    if ([IO.File]::Exists($activeRecord)) {
        $activeFiles = (Import-Csv -LiteralPath $activeRecord).RelativePath
        $hook = if ($Mod -eq 'dd2vr') { 'dxgi.dll' } else { 'openxr_loader.dll' }
        # An older loose DD2VR install can own the same base loader as an
        # active managed REFramework profile. Unlink it while the old files
        # are restored, then reactivate it from its own prepared package.
        $restoreFramework = $Mod -eq 'dd2vr' -and [IO.File]::Exists($previousDD2Record) -and ($activeFiles -contains 'openxr_loader.dll')
        if ($activeFiles -contains $hook -or $restoreFramework) {
            Set-DD2VRActiveProfile -Game $GameDir -Mod flat
        }
    }
    try {
        Invoke-PCVRPublisherArchiveSetup @setup
        if ($Mod -eq 'dd2vr') {
            [void](Uninstall-OwnedModPayload -GameRoot $GameDir -Identity 'dragons-dogma-2-dd2vr' -ParkedAlternates @{'dxgi.dll'='dxgi.dll.pcvrhub_off'})
        }
    } finally {
        if ($restoreFramework) { Set-DD2VRActiveProfile -Game $GameDir -Mod reframework }
    }
} elseif ($Mod -eq 'dd2vr') {
    Invoke-PCVRPublisherArchiveSetup @setup -AcquireArchive (Get-Command Get-DD2VRArchive).ScriptBlock -BeforeInstall (Get-Command Confirm-DD2VRPreparation).ScriptBlock -PrepareStage (Get-Command New-DD2VRStage).ScriptBlock
} else {
    Invoke-PCVRPublisherArchiveSetup @setup -AcquireArchive (Get-Command Get-DD2VRFrameworkArchive).ScriptBlock -PrepareStage (Get-Command New-DD2VRFrameworkStage).ScriptBlock
}
