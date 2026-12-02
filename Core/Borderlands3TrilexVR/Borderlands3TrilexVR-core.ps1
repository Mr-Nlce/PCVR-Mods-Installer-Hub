param([string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\Modules\LateNovemberVRSetup.ps1')
Invoke-PCVRLateNovemberSetup -Id 'borderlands-3-trilex-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
