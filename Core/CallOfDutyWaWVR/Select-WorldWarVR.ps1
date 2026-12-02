$ErrorActionPreference='Stop'
$choice=([string]$env:PCVR_HUB_INSTALLER_CHOICE).Trim().ToLowerInvariant()
if(-not $choice){
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  Call of Duty: World at War - choose your VR mod' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  1. World War VR - installed publisher application' -ForegroundColor Green
    Write-Host '  2. World War VR Portable - separate portable application' -ForegroundColor Cyan
    Write-Host '  Each choice installs or updates only that mod. Both can coexist.' -ForegroundColor Yellow
    while($choice -notin @('installed','portable')){
        $answer=Read-Host 'Choose 1 or 2 (Q cancels)'
        if($null -eq $answer -or $answer.Trim() -ieq 'q'){exit 1}
        switch($answer.Trim()){'1'{$choice='installed'}'2'{$choice='portable'}}
    }
}
switch($choice){
    'installed' { & (Join-Path $PSScriptRoot 'CallOfDutyWaWVR-core.ps1') }
    'portable' { & (Join-Path $PSScriptRoot '..\WorldWarVRPortable\WorldWarVRPortable-core.ps1') }
    default { throw 'Unknown World at War VR installer choice.' }
}
