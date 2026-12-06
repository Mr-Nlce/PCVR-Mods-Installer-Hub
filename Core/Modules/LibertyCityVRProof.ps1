function global:Get-PCVRLibertyRuntimeFiles([string]$App) {
    $files = @('libertyvr-game.exe','openxr_loader.dll')
    $portable = Join-Path $App '.portable-pcvr'
    if ([IO.File]::Exists($portable) -and [IO.File]::ReadAllText($portable).Trim() -ceq 'WindowsPcvr') {
        return $files + @('libertyvr-engine-classic.dll')
    }
    return $files + @('libertyvr-pcvr.exe','openxr-notices\LICENSE','openxr-notices\JsonCpp-LICENSE','IMGUI_LICENSE.txt','LIBRW_LICENSE.txt')
}

function global:Test-PCVRLibertyRuntime([string]$Root) {
    try{
        $file=Join-Path $Root 'pcvrhub-liberty-launch.json'
        if(-not [IO.File]::Exists($file) -or ([IO.FileInfo]::new($file)).Length -gt 32768){return $false}
        $c=[IO.File]::ReadAllText($file)|ConvertFrom-Json
        foreach($dir in @($c.App,$c.Data,$c.User,$c.Original)){if(-not [IO.Path]::IsPathRooted([string]$dir)){return $false}}
        foreach($relative in (Get-PCVRLibertyRuntimeFiles $c.App)){
            if(-not [IO.File]::Exists((Join-Path $c.App $relative))){return $false}
        }
        foreach($component in @('SDL3','avcodec','avformat','avutil','swresample','avdevice','avfilter','swscale')){if(-not @(Get-ChildItem -LiteralPath $c.App -File -Filter ($component+'*.dll')).Count){return $false}}
        foreach($relative in @('data\gta3.dat','models\gta3.img')){if(-not [IO.File]::Exists((Join-Path $c.Original $relative))){return $false}}
        return [IO.File]::Exists((Join-Path $c.Data '.libertyvr-pcvr-data'))
    }catch{return $false}
}
