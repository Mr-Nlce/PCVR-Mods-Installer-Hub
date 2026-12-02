$ErrorActionPreference='Stop'
$root=$PSScriptRoot
if(-not [IO.File]::Exists((Join-Path $root 'OakGame\Binaries\Win64\Borderlands3.exe'))){throw 'Locate the original Borderlands 3 game folder.'}
$storeFile=Join-Path $root 'pcvrhub-borderlands3-launch.json'
$store=if([IO.File]::Exists($storeFile)){([IO.File]::ReadAllText($storeFile)|ConvertFrom-Json).Store}else{''}
if($store -eq 'steam' -or (-not $store -and $root -match '(?i)[\\/]steamapps[\\/]common[\\/]')){
    [void](Start-Process 'steam://rungameid/397540' -ErrorAction Stop)
}else{
    # Epic's local manifest carries the actual store app identity; never guess it.
    $folder=Join-Path $env:ProgramData 'Epic\EpicGamesLauncher\Data\Manifests'
    $records=@(Get-ChildItem -LiteralPath $folder -Filter '*.item' -File -ErrorAction SilentlyContinue|ForEach-Object {
        try{$r=[IO.File]::ReadAllText($_.FullName)|ConvertFrom-Json;if($r.InstallLocation.TrimEnd('\','/') -ieq $root.TrimEnd('\','/')){$r}}catch{}
    })
    if($records.Count -ne 1 -or -not $records[0].AppName){throw 'Launch Borderlands 3 through the Epic Games Launcher. Its local game registration could not be resolved.'}
    $r=$records[0];$identity=if($r.CatalogNamespace -and $r.CatalogItemId){$r.CatalogNamespace+':'+$r.CatalogItemId+':'+$r.AppName}else{[string]$r.AppName}
    [void](Start-Process ('com.epicgames.launcher://apps/'+[uri]::EscapeDataString($identity)+'?action=launch&silent=true') -ErrorAction Stop)
}
