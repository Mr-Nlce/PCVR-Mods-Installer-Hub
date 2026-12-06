param([string]$GameDir, [switch]$Uninstall, [switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Modules\DecemberCommunityVRSetup.ps1')
Invoke-CommunityVRSetup -Id 'ghostbusters-remastered-vr' -InstallerFolder $PSScriptRoot -GameDir $GameDir -Uninstall:$Uninstall -HubConfirmed:$HubConfirmed
