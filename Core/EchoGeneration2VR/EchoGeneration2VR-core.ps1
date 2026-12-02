param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed, [ValidateSet('','kingej','astienth')][string]$Mod='')
$ErrorActionPreference = 'Stop'

if (-not $Uninstall -and -not $Mod) {
    Write-Host ''
    Write-Host '  [1] King-EJ - OpenXR ZIP from GitHub'
    Write-Host '  [2] Astienth - manual Discord download'
    Write-Host '  Use a separate game copy if keeping both mods.'
    do {
        $answer = ('' + (Read-Host '  Choose 1, 2 or Q')).Trim()
        if ($answer -in @('','Q')) { return }
    } until ($answer -in @('1','2'))
    $Mod = if ($answer -eq '1') { 'kingej' } else { 'astienth' }
}
if ($Mod -eq 'astienth' -and -not $Uninstall) {
    & (Join-Path $PSScriptRoot 'InstallAstienthVR.ps1') -GameDir $GameDir
    return
}

. (Join-Path $PSScriptRoot '../Modules/PublisherArchiveSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPublisherArchiveSetup -Id 'echo-generation-2-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'echo-generation-2-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/King-EJ/Echo-Generation-2/releases')
    }
}
