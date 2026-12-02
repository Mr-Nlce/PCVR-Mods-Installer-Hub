param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\NFSHotPursuitPublisherSetup.ps1')
while ($true) {
    try {
        Invoke-NFSHotPursuitPublisherSetup -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'nfs-hot-pursuit-remastered-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/sqofer/NFS-Hot-Pursuit-Remastered-VR/releases')
    }
}
