param([switch]$HubConfirmed)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'OwnedModFiles.ps1')
$game = Split-Path -Parent $PSScriptRoot
if (Get-Process -Name ULTRAKILL -ErrorAction SilentlyContinue) { throw 'Close ULTRAKILL before removing VRTRAKILL.' }
$identity = 'ultrakillcurrent'
$manifest = Join-Path $game ".pcvrhub_${identity}_ownership.csv"
if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) {
    throw 'No Hub-owned Current installation was found in this folder.'
}
if (-not $HubConfirmed -and (Read-Host "Remove Current VRTRAKILL from $game? Type Y to confirm") -ne 'Y') { return }

$managers = Join-Path $game 'ULTRAKILL_Data\globalgamemanagers'
$backup = "$managers.vrtrakill.bak"
$stamp = "$managers.vrtrakill.sha256"
if ((Test-Path -LiteralPath $backup -PathType Leaf) -and (Test-Path -LiteralPath $stamp -PathType Leaf) -and
    (Test-Path -LiteralPath $managers -PathType Leaf)) {
    $patched = ('' + (Get-Content -LiteralPath $stamp -TotalCount 1)).Trim()
    if ((Get-FileHash -LiteralPath $managers -Algorithm SHA256).Hash -eq $patched) {
        Copy-Item -LiteralPath $backup -Destination $managers -Force
        Remove-Item -LiteralPath $backup,$stamp -Force
    }
}

$rows = @(Import-Csv -LiteralPath $manifest)
$owned = @($rows.RelativePath)
$otherPlugin = foreach ($folder in @('BepInEx\plugins','BepInEx\patchers')) {
    Get-ChildItem -LiteralPath (Join-Path $game $folder) -Filter '*.dll' -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName.Substring($game.Length + 1).Replace('/','\') -notin $owned }
}
if ($otherPlugin) {
    # Leave the shared loader available for mods that still use it.
    $rows = @($rows | Where-Object {
        $_.HadOriginal -eq 'True' -or ($_.RelativePath -notlike 'BepInEx\core\*' -and
            $_.RelativePath -notin @('winhttp.dll','doorstop_config.ini','.doorstop_version','BepInEx\config\BepInEx.cfg'))
    })
    $rows | Export-Csv -LiteralPath "$manifest.new" -NoTypeInformation -Encoding UTF8
    Move-Item -LiteralPath "$manifest.new" -Destination $manifest -Force
}
$result = Uninstall-OwnedModPayload -GameRoot $game -Identity $identity
Remove-Item -LiteralPath (Join-Path $game '.pcvrhub_version') -Force -ErrorAction SilentlyContinue
Write-Host "VRTRAKILL removed. $($result.Restored) original files restored. $($result.Preserved) changed files kept."
