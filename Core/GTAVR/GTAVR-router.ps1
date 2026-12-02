param(
    [Alias('InstallerChoice')]
    [ValidateSet('','gtavxr','current')]
    [string]$Mod = ''
)

$ErrorActionPreference = 'Stop'
$Host.UI.RawUI.WindowTitle = 'Grand Theft Auto V VR Installer'

function Write-MenuHeader {
    Clear-Host
    Write-Host '============================================================' -ForegroundColor Magenta
    Write-Host ' Grand Theft Auto V VR - Installer' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Magenta
    Write-Host ''
}

if (-not $Mod) {
    Write-MenuHeader
    Write-Host ' Choose the VR setup:' -ForegroundColor White
    Write-Host ''
    Write-Host '  [1] GTAVXR by LVL - motion controls, OpenXR and SteamVR' -ForegroundColor Green
    Write-Host '      GTA V Legacy 1.0.3889.0. Install and play from the GTAVXR Suite.' -ForegroundColor Gray
    Write-Host ''
    Write-Host '  [2] GTAVR by DeployAbi - motion controls' -ForegroundColor White
    Write-Host '      Uses the DeployAbi Setup and Play launcher.' -ForegroundColor Gray
    Write-Host ''
    for ($attempt = 1; $attempt -le 10; $attempt++) {
        $choice = ('' + (Read-Host " Enter 1 or 2 (attempt $attempt/10), or Q to quit")).Trim().ToLowerInvariant()
        if ($choice -eq '1') { $Mod = 'gtavxr'; break }
        if ($choice -eq '2') { $Mod = 'current'; break }
        if ($choice -in @('q','quit','exit')) { exit 0 }
        Write-Host '  Please enter 1, 2 or Q.' -ForegroundColor Yellow
    }
    if (-not $Mod) { throw 'No valid installer option was selected.' }
}

$target = if ($Mod -eq 'current') {
    Join-Path $PSScriptRoot 'GTAVR-current.ps1'
} else {
    Join-Path $PSScriptRoot 'GTAVXR-setup.ps1'
}
if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw "Installer component is missing: $target" }
& $target

