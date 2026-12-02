param([string]$GameDir='')
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\MetroidPrime2Setup.ps1')
while($true){
    try { Invoke-MetroidPrime2Setup -InstallerFolder $PSScriptRoot -GameDir $GameDir; break }
    catch {
        $message='Metroid Prime 2 VR setup did not complete: '+$_.Exception.Message
        Write-Host $message -ForegroundColor Red
        if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
        [void](Invoke-PCVRUniversalRecovery -FailureMessage $message -GameId 'metroid-prime-2-vr' -InstallerFolder $PSScriptRoot -RecoveryPageUrl 'https://github.com/iChris4/MetroidPrime2PortVR/releases')
    }
}
