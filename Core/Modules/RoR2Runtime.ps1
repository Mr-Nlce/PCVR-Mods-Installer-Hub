# Current and frozen Depot records describe the actual selected packages.
# Missing old records retain the catalog contract; malformed/new incomplete
# records must never fall back to a smaller, apparently successful proof.
function global:Get-RoR2RecordedRuntimeFiles {
    param([string]$Root,[string]$Route='')
    $record=Join-Path $Root '.pcvrhub_ror2_runtime.json'
    if(-not [IO.File]::Exists($record)){return @()}
    try {
        $data=[IO.File]::ReadAllText($record)|ConvertFrom-Json
        if($data.schema -ne 1 -or $data.route -notin @('Current','Confirmed','Legacy') -or ($Route -and $data.route -ne $Route)){throw 'Wrong runtime route'}
        if($data.route -in @('Confirmed','Legacy')){
            $appid=Join-Path $Root 'steam_appid.txt'
            if(-not [IO.File]::Exists($appid) -or [IO.File]::ReadAllText($appid).Trim() -ne '632360'){throw 'Wrong Depot Steam identity'}
        }
        $mainKey=if($data.route -eq 'Legacy'){'DrBibop-VRMod'}else{'Blowntobytes-Resurrected_VRMod'}
        $versionPath=Join-Path $Root ('BepInEx\.ts_versions\'+$mainKey)
        if(-not [IO.File]::Exists($versionPath) -or [IO.File]::ReadAllText($versionPath).Trim() -cne [string]$data.version){throw 'Runtime and version receipt disagree'}
        $files=@($data.files)
        if(-not $files.Count -or $files -notcontains 'BepInEx\plugins\VRMod.dll' -or $files -notcontains 'winhttp.dll'){throw 'Incomplete runtime record'}
        foreach($raw in $files){
            $relative=([string]$raw).Replace('/','\')
            if(-not $relative -or $relative -match '[:\x00-\x1f]' -or @($relative -split '\\'|Where-Object {$_ -in @('','.','..')}).Count -or $relative -like 'BepInEx\config\*'){throw 'Invalid runtime path'}
        }
        return $files
    } catch {return @('.missing-ror2-runtime-evidence')}
}
