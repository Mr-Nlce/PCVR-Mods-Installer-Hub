param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PublisherInteractiveVRSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRMostWanted2012Setup -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'nfsmw-2012-sqofer-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/sqofer/NFS-Most-Wanted-VR/releases')
    }
}
