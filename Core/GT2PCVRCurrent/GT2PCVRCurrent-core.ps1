param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\PCVRPortablePublisherSetup.ps1')
while ($true) {
    try {
        Invoke-PCVRPortablePublisherSetup -Id 'gran-turismo-2-pcvr-092' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
        break
    } catch {
        if ($Uninstall -or $env:PCVR_HUB_TEST_MODE -eq '1') { throw }
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId 'gran-turismo-2-pcvr-092' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/dubrovskiy-yevhen-stakelogic/gt-2-pc/releases')
    }
}
