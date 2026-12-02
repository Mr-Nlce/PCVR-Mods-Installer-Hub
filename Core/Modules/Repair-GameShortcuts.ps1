param([string]$Desktop = [Environment]::GetFolderPath('DesktopDirectory'))
if (-not [IO.Directory]::Exists($Desktop)) { return }
if ($env:PCVR_HUB_TEST_MODE -eq '1') {
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (-not [IO.Path]::GetFullPath($Desktop).StartsWith($temp,[StringComparison]::OrdinalIgnoreCase)) { return }
}
. (Join-Path $PSScriptRoot 'GameShortcut.ps1')
$definitions = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'GameShortcuts.json') -Raw | ConvertFrom-Json
$shell = New-Object -ComObject WScript.Shell
foreach ($definition in $definitions) {
    $path = Join-Path $Desktop ($definition.name + '.lnk')
    if (-not [IO.File]::Exists($path)) { continue }
    try {
        $link = $shell.CreateShortcut($path)
        $starter = Get-PCVRLegacyShortcutStarter -Shortcut $link -Name $definition.name
        if ($starter) {
            Set-PCVRGameShortcut -Path $path -Root $starter.Root -ScriptPath $starter.Path -OldScript $starter.Old -ScriptArguments $starter.Arguments
        }
    } catch {
        Write-Error -ErrorRecord $_ -ErrorAction Continue
    }
}
