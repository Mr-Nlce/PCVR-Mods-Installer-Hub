function Test-MEVRRouteFiles {
    param([string]$Win64,[ValidateRange(1,3)][int]$TitleNumber)
    return [IO.File]::Exists((Join-Path $Win64 'ASI\MEVR-install.json')) -or
        [IO.File]::Exists((Join-Path $Win64 "ASI\LE${TitleNumber}MEVR.asi"))
}

function Get-MEVRInstalledVersion {
    param([string]$GameRoot,[ValidateRange(1,3)][int]$TitleNumber=1)
    try {
        $relativeWin64 = "Game\ME$TitleNumber\Binaries\Win64"
        $win64 = Join-Path $GameRoot $relativeWin64
        $manifest = Get-Content -LiteralPath (Join-Path $win64 'ASI\MEVR-install.json') -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $manifestTitle = $manifest.PSObject.Properties['game']
        if ($manifestTitle) {
            if ($manifestTitle.Value -ne "LE$TitleNumber") { return }
        } elseif ($TitleNumber -ne 1) { return }
        $version = [string]$manifest.modVersion
        if ($version -notmatch '^v?[0-9]+(?:\.[0-9]+){2,3}$') { return }
        foreach ($relative in @($relativeWin64,'Game\Launcher')) {
            $bin = Join-Path $GameRoot $relative
            $proxy = Get-Item -LiteralPath (Join-Path $bin 'bink2w64.dll') -ErrorAction Stop
            if (-not [IO.File]::Exists((Join-Path $bin 'bink2w64_original.dll')) -or
                $proxy.VersionInfo.CompanyName -match 'RAD Game Tools' -or
                ($proxy.VersionInfo.ProductName -notmatch 'MEVR|LEBinkProxy' -and $proxy.VersionInfo.CompanyName -notmatch 'ME3Tweaks')) { return }
        }
        return $version.TrimStart('v')
    } catch { return }
}
