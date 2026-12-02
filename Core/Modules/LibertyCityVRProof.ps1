function global:Test-PCVRLibertyRuntime([string]$Root) {
    try{
        $file=Join-Path $Root 'pcvrhub-liberty-launch.json'
        if(-not [IO.File]::Exists($file) -or ([IO.FileInfo]::new($file)).Length -gt 32768){return $false}
        $c=[IO.File]::ReadAllText($file)|ConvertFrom-Json
        foreach($dir in @($c.App,$c.Data,$c.User,$c.Original)){if(-not [IO.Path]::IsPathRooted([string]$dir)){return $false}}
        foreach($relative in @('libertyvr-game.exe','libertyvr-pcvr.exe','openxr_loader.dll','openxr-notices\LICENSE','openxr-notices\JsonCpp-LICENSE','IMGUI_LICENSE.txt','LIBRW_LICENSE.txt')){
            if(-not [IO.File]::Exists((Join-Path $c.App $relative))){return $false}
        }
        foreach($component in @('SDL3','avcodec','avformat','avutil','swresample','avdevice','avfilter','swscale')){if(-not @(Get-ChildItem -LiteralPath $c.App -File -Filter ($component+'*.dll')).Count){return $false}}
        foreach($relative in @('data\gta3.dat','models\gta3.img')){if(-not [IO.File]::Exists((Join-Path $c.Original $relative))){return $false}}
        return [IO.File]::Exists((Join-Path $c.Data '.libertyvr-pcvr-data'))
    }catch{return $false}
}
