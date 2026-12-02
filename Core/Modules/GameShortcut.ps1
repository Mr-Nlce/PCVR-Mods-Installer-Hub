function Get-PCVRGameShortcutInvocation {
    param([Parameter(Mandatory)][string]$ScriptPath,[string]$ScriptArguments)
    $exe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
    $arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $ScriptPath + '"'
    if ($ScriptArguments) { $arguments += ' ' + $ScriptArguments }
    [pscustomobject]@{ FilePath = $exe; Arguments = $arguments }
}

function Test-PCVRGameShortcut {
    param($Shortcut,[string]$OldScript,$Invocation)
    $target = [string]$Shortcut.TargetPath
    $arguments = [string]$Shortcut.Arguments
    if ($target -ieq $Invocation.FilePath -and $arguments -eq $Invocation.Arguments) { return $true }
    # Recognize the exact former Hub command line for replacement or removal.
    return ($target -ieq (Join-Path ([Environment]::SystemDirectory) 'wscript.exe') -and
        $arguments -eq ('"' + $OldScript + '"'))
}

function Get-PCVRLegacyShortcutStarter {
    param($Shortcut,[string]$Name)
    $legacyHost = Join-Path ([Environment]::SystemDirectory) 'wscript.exe'
    if ($Shortcut.TargetPath -ine $legacyHost) { return }
    $match = [regex]::Match($Shortcut.Arguments,'^"([^"\r\n]+)"$')
    if (-not $match.Success) { return }
    $definition = (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'GameShortcuts.json') -Raw |
        ConvertFrom-Json) | Where-Object { $_.name -eq $Name }
    if (-not $definition) { return }
    $old = $match.Groups[1].Value
    $suffix = '\' + $definition.old.Replace('/','\')
    if (-not $old.EndsWith($suffix,[StringComparison]::OrdinalIgnoreCase)) { return }
    $root = $old.Substring(0,$old.Length-$suffix.Length)
    if ($root -notmatch '^[A-Za-z]:\\' -or [IO.Path]::GetFullPath($root) -ine $root -or $Shortcut.WorkingDirectory -ine $root) { return }
    $starter = Join-Path $root ($definition.script.Replace('/','\'))
    if ([IO.File]::Exists($starter)) {
        [pscustomobject]@{ Root = $root; Path = $starter; Old = $old; Arguments = $definition.args }
    }
}

function Set-PCVRGameShortcut {
    param([string]$Path,[string]$Root,[string]$Icon,[string]$ScriptPath,
        [string]$OldScript,[string]$ScriptArguments,[string]$Description,[switch]$Remove)
    if ($Remove -and -not [IO.File]::Exists($Path)) { return }
    $shell = New-Object -ComObject WScript.Shell
    $link = $shell.CreateShortcut($Path)
    $invocation = Get-PCVRGameShortcutInvocation $ScriptPath $ScriptArguments
    if ([IO.File]::Exists($Path) -and -not (Test-PCVRGameShortcut $link $OldScript $invocation)) {
        if ($Remove) { return }
        throw 'An unrelated desktop shortcut has the same name. Rename it before Retry. It was kept.'
    }
    if ($Remove) {
        [IO.File]::Delete($Path)
        return
    }
    $link.TargetPath = $invocation.FilePath
    $link.Arguments = $invocation.Arguments
    $link.WorkingDirectory = $Root
    if ($Icon) { $link.IconLocation = $Icon }
    if ($Description) { $link.Description = $Description }
    $link.Save()
    $saved = $shell.CreateShortcut($Path)
    if ($saved.TargetPath -ine $invocation.FilePath -or $saved.Arguments -cne $invocation.Arguments -or
        $saved.WorkingDirectory -ine $Root -or ($Icon -and $saved.IconLocation -ine $Icon)) {
        throw 'Desktop shortcut verification failed.'
    }
}
