param([string]$GameDir='',[switch]$HubConfirmed,[switch]$NoPause)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\MetroidPrime2Setup.ps1')
Invoke-MetroidPrime2Uninstall -InstallerFolder $PSScriptRoot -GameDir $GameDir -HubConfirmed:$HubConfirmed
if(-not $NoPause -and -not $HubConfirmed){[void](Wait-PCVRExplicitEnter -Message 'Press Enter to close...')}
