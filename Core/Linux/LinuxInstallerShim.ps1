# Linux only: loaded by Run-Installer.ps1 into the installer runspace when
# PowerShell runs on Linux. Windows never loads this file.
#
# Installers create desktop shortcuts with New-Object -ComObject WScript.Shell.
# COM does not exist on Linux, so this returns a small stand-in with the same
# CreateShortcut()/Save() surface. Save() writes a freedesktop .desktop file
# next to the requested .lnk path (usually the desktop) and into the
# application menu. It starts the target through the Hub's Proton launcher
# (pcvr-hub --proton-run), exactly like "Start in VR".

# Setup helpers can share an already running Wine prefix. They must not wait
# for that prefix to exit before the tool itself is allowed to start.
$env:PCVR_HUB_PROTON_PURPOSE='installer'

function global:ConvertTo-PcvrDesktopExecArg {
    param([string]$Value)
    # freedesktop Exec quoting: "..."; a literal backslash is \\\\ (string
    # escape, then quoting escape), " ` $ get one backslash, % becomes %%.
    '"' + (($Value.Replace('\', '\\\\') -replace '(["`$])', '\$1').Replace('%', '%%')) + '"'
}

function global:New-PcvrLinuxShortcut {
    param([string]$LinkPath)
    $shortcut = [pscustomobject]@{
        FullName = $LinkPath; TargetPath = ''; Arguments = ''; WorkingDirectory = ''
        IconLocation = ''; Description = ''; WindowStyle = 1; Hotkey = ''
    }
    $shortcut | Add-Member -MemberType ScriptMethod -Name Save -Value {
        $name = [IO.Path]::GetFileNameWithoutExtension($this.FullName)
        $target = ([string]$this.TargetPath).Replace('\', '/')
        $cwd = ([string]$this.WorkingDirectory).Replace('\', '/')
        if (-not $cwd -and $target) { $cwd = [IO.Path]::GetDirectoryName($target) }
        if ($target -match '(?i)\.(exe|bat|cmd)$') {
            if (-not $env:PCVR_HUB_EXE) { throw 'Desktop shortcut: the Hub did not provide its Proton launcher (PCVR_HUB_EXE).' }
            $exec = (ConvertTo-PcvrDesktopExecArg $env:PCVR_HUB_EXE) + ' --proton-run ' + (ConvertTo-PcvrDesktopExecArg $target) + ' ' + (ConvertTo-PcvrDesktopExecArg $cwd) + ' ' + (ConvertTo-PcvrDesktopExecArg ([string]$this.Arguments))
        } else {
            $exec = 'xdg-open ' + (ConvertTo-PcvrDesktopExecArg $target)
        }
        $icon = ([string]$this.IconLocation -replace ',\s*-?\d+$', '').Replace('\', '/')
        $lines = @('[Desktop Entry]', 'Type=Application', ('Name=' + $name), ('Exec=' + $exec), 'Terminal=false', 'Categories=Game;')
        if ($cwd) { $lines += ('Path=' + $cwd) }
        if ($this.Description) { $lines += ('Comment=' + ([string]$this.Description -replace '[\r\n]+', ' ')) }
        if ($icon -and [IO.File]::Exists($icon) -and $icon -match '(?i)\.(png|svg|xpm)$') { $lines += ('Icon=' + $icon) }
        $text = ($lines -join "`n") + "`n"
        $folder = [IO.Path]::GetDirectoryName(([string]$this.FullName).Replace('\', '/'))
        $file = $name -replace '[^\w .-]', '_'
        $apps = Join-Path ($(if ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { Join-Path $HOME '.local/share' })) 'applications'
        foreach ($dir in @($folder, $apps)) {
            if (-not $dir) { continue }
            [void][IO.Directory]::CreateDirectory($dir)
            $path = Join-Path $dir ('pcvr-' + $file + '.desktop')
            [IO.File]::WriteAllText($path, $text, [Text.UTF8Encoding]::new($false))
            try { [IO.File]::SetUnixFileMode($path, [IO.UnixFileMode]'UserRead,UserWrite,UserExecute,GroupRead,GroupExecute,OtherRead,OtherExecute') } catch { }
        }
    }
    $shortcut
}

function global:New-Object {
    [CmdletBinding(DefaultParameterSetName = 'Net')]
    param(
        [Parameter(ParameterSetName = 'Net', Mandatory = $true, Position = 0)][string]$TypeName,
        [Parameter(ParameterSetName = 'Net', Position = 1)][Alias('Args')][object[]]$ArgumentList,
        [Parameter(ParameterSetName = 'Com', Mandatory = $true)][string]$ComObject,
        [Parameter(ParameterSetName = 'Com')][switch]$Strict,
        [System.Collections.IDictionary]$Property
    )
    if ($PSCmdlet.ParameterSetName -eq 'Com' -and $ComObject -ieq 'WScript.Shell') {
        $shell = [pscustomobject]@{ Kind = 'PcvrLinuxShell' }
        $shell | Add-Member -MemberType ScriptMethod -Name CreateShortcut -Value { param($p) New-PcvrLinuxShortcut -LinkPath ([string]$p) }
        return $shell
    }
    Microsoft.PowerShell.Utility\New-Object @PSBoundParameters
}

# pwsh on Linux treats dot-files as hidden: Get-Item, Get-ChildItem and
# Remove-Item skip them unless -Force is given. The Hub keeps its markers in
# dot-files (.pcvrhub_version, .pcvr-manual-*, .pcvrhub_*_ownership.csv), so
# every installer would miss its own receipts. Windows never loads this file.
foreach ($cmdlet in @('Get-Item', 'Get-ChildItem', 'Remove-Item')) {
    $global:PSDefaultParameterValues["${cmdlet}:Force"] = $true
}

# 7-Zip: installers look for 7z.exe (Get-Command, Start-Process, &) with the
# Windows argument syntax. Linux ships the same program as 7zz (7-Zip) or
# 7z / 7za (p7zip). A tiny "7z.exe" script on PATH forwards to it, so every
# installer's 7-Zip path works unchanged. Without any of them Get-SevenZip
# names the package to install instead of downloading the Windows setup.
$pcvrSevenZip = $null
foreach ($pcvrName in @('7zz', '7z', '7za')) {
    $pcvrCmd = Get-Command $pcvrName -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pcvrCmd) { $pcvrSevenZip = $pcvrCmd.Source; break }
}
if ($pcvrSevenZip) {
    try {
        $pcvrBin = Join-Path $(if ($env:TEMP) { $env:TEMP } else { [IO.Path]::GetTempPath() }) 'pcvr-linux-bin'
        [void][IO.Directory]::CreateDirectory($pcvrBin)
        $pcvrWrapper = Join-Path $pcvrBin '7z.exe'
        # Installers pass Windows-quoted arguments ("path", -o"dest") through
        # Start-Process; on Linux those quotes would reach 7-Zip literally.
        $env:PCVR_LINUX_7ZIP = $pcvrSevenZip
        $pcvrScript = @'
#!/bin/sh
n=$#; i=0
while [ "$i" -lt "$n" ]; do
  a=$1; shift
  case "$a" in
    -*\"*) a=$(printf '%s' "$a" | tr -d '"');;
    \"*\") a=${a#\"}; a=${a%\"};;
  esac
  set -- "$@" "$a"
  i=$((i+1))
done
exec "$PCVR_LINUX_7ZIP" "$@"
'@
        [IO.File]::WriteAllText($pcvrWrapper, $pcvrScript.Replace("`r`n", "`n"))
        & chmod 755 $pcvrWrapper
        if ($LASTEXITCODE -eq 0 -and ($env:PATH -split [IO.Path]::PathSeparator) -notcontains $pcvrBin) {
            $env:PATH = $pcvrBin + [IO.Path]::PathSeparator + $env:PATH
        }
    } catch { }
}
Remove-Variable pcvrSevenZip, pcvrName, pcvrCmd, pcvrBin, pcvrWrapper, pcvrScript -ErrorAction SilentlyContinue

# Programs the installer starts (setup EXEs, cmd.exe /c x.bat, explorer, ...):
# the Hub's process shim routes them through Proton or xdg-open. The Hub
# writes it and passes its path in PCVR_LINUX_SHIM.
if ($env:PCVR_LINUX_SHIM -and (Test-Path -LiteralPath $env:PCVR_LINUX_SHIM)) { . $env:PCVR_LINUX_SHIM }
