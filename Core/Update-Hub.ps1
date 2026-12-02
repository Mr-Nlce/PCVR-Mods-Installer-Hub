# ============================================================
#  PCVR Mods Installer Hub - Auto Updater
#  Called silently by Start PCVR Mods Hub.bat after the GUI is visible.
#  Checks GitHub and writes an update marker for the live Hub banner.
# ============================================================

param(
    [switch]$Silent,
    [string]$ConfirmedVersion,
    [string]$ConfirmedDownloadUrl,
    [string]$LocalZip,
    [int]$HubOwnerPid,
    [switch]$NativeProgress,
    [int]$NativeWindowPid,
    [string]$NativeWindowPath,
    [ValidatePattern('^[0-9a-f]{32}$')][string]$NativeWorkId,
    [switch]$ClassicFallback,
    [switch]$DirectFallback,
    [switch]$NativeWindowCleanup
)

if ($NativeProgress -or $ClassicFallback) { [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false) }

$updaterStart = [Diagnostics.Stopwatch]::GetTimestamp()
$updaterStartUtc = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()

# -------------------------------------------------------
#  CONFIG - set your GitHub repo here
# -------------------------------------------------------
$GITHUB_USER    = "Mr-Nlce"
$GITHUB_REPO    = "PCVR-Mods-Installer-Hub"
$API_URL        = "https://api.github.com/repos/$GITHUB_USER/$GITHUB_REPO/releases/latest"

# A long-path native launch uses a verbatim script filename. PowerShell's
# filesystem provider needs ordinary drive/UNC names for Join-Path and
# Split-Path; the file IO helpers add the verbatim prefix where required.
$updaterCoreDir = $PSScriptRoot
if ($updaterCoreDir.StartsWith('\\?\UNC\',[StringComparison]::OrdinalIgnoreCase)) {
    $updaterCoreDir = '\\' + $updaterCoreDir.Substring(8)
} elseif ($updaterCoreDir.StartsWith('\\?\',[StringComparison]::OrdinalIgnoreCase)) {
    $updaterCoreDir = $updaterCoreDir.Substring(4)
}

if (-not $ConfirmedVersion -and -not (Get-Command Invoke-PCVRRestMethod -ErrorAction SilentlyContinue)) {
    $transport = Join-Path $updaterCoreDir 'Modules\GitHubTransport.ps1'
    if (Test-Path -LiteralPath $transport -PathType Leaf) { try { . $transport } catch {} }
}

$installCoreDir = $updaterCoreDir
$rootDir        = Split-Path -Parent $updaterCoreDir
$CURRENT_VERSION_FILE = Join-Path $installCoreDir "version.txt"
$localStateRoot = [Environment]::GetFolderPath('LocalApplicationData')
if ($env:PCVR_HUB_TEST_MODE -eq '1' -and $env:PCVR_HUB_TEST_LOCALAPPDATA) {
    $fixtureRoot = Split-Path -Parent ([IO.Path]::GetFullPath($env:PCVR_HUB_TEST_LOCALAPPDATA))
    if (-not (Test-Path -LiteralPath (Join-Path $fixtureRoot '.pcvr-rust-fixture') -PathType Leaf)) {
        throw 'The updater test must use an isolated state directory.'
    }
    $localStateRoot = $env:PCVR_HUB_TEST_LOCALAPPDATA
}
$updateRuntimeDir = if ($localStateRoot) { Join-Path $localStateRoot 'PCVR Mods Installer Hub\Update' } else { $null }
function ConvertTo-UpdateLongPath([string]$Path) {
    if ($Path.StartsWith('\\?\')) { return $Path }
    if ($Path.StartsWith('\\')) { return '\\?\UNC\' + $Path.Substring(2) }
    return '\\?\' + $Path
}

# These functions use only PowerShell and the installed .NET runtime. In
# particular the recovery path never compiles HubUpdateFiles.cs or invokes the
# native file writer that it is recovering from.
function Write-UpdateTempEvent([string]$Phase,[string]$Detail) {
    if ($NativeProgress -or $ClassicFallback) { [Console]::WriteLine("PCVR`t$Phase`t"+$Detail) }
}

function Get-UpdateTempParent {
    $parent=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
    if ($parent.Length -gt 70 -and $localStateRoot) {
        $local=[IO.Path]::GetFullPath($localStateRoot).TrimEnd('\','/')+[IO.Path]::DirectorySeparatorChar
        if ($local.Length -lt $parent.Length -and [IO.Directory]::Exists($local)) { $parent=$local }
    }
    return $parent
}

function Remove-OwnedUpdateTemp([string]$Directory,[string]$ParentDirectory,[string]$Id) {
    $resolved=[IO.Path]::GetFullPath($Directory).TrimEnd('\','/')
    $parent=[IO.Path]::GetDirectoryName($resolved).TrimEnd('\','/')
    if (-not $parent.Equals($ParentDirectory.TrimEnd('\','/'),[StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolved) -cne ('PCVRModsHub_update_'+$Id) -or
        $Id -cnotmatch '^[0-9a-f]{32}$') { return }
    $root=ConvertTo-UpdateLongPath $resolved
    if (-not [IO.Directory]::Exists($root)) { return }
    try {
        if ([IO.File]::GetAttributes($root) -band [IO.FileAttributes]::ReparsePoint) {
            Write-UpdateTempEvent 'temp-cleanup-pending' $resolved
            return
        }
    } catch { Write-UpdateTempEvent 'temp-cleanup-pending' $resolved; return }
    # Cleanup owns only this job's disposable staging. Never recurse through a
    # junction or symlink, and never delete the caller's selected ZIP or Hub.
    function Remove-UpdateTempTree([string]$Folder) {
        foreach($child in [IO.Directory]::EnumerateFileSystemEntries($Folder)) {
            try {
                $attributes=[IO.File]::GetAttributes($child)
                if ($attributes -band [IO.FileAttributes]::Directory) {
                    if ($attributes -band [IO.FileAttributes]::ReparsePoint) { [IO.Directory]::Delete($child,$false) }
                    else { Remove-UpdateTempTree $child }
                } else {
                    if (-not ($attributes -band [IO.FileAttributes]::ReparsePoint)) {
                        $cleared=$attributes -band (-bnot 7)
                        if ($cleared -eq 0) { $cleared=[IO.FileAttributes]::Normal }
                        if ($cleared -ne $attributes) { [IO.File]::SetAttributes($child,$cleared) }
                    }
                    [IO.File]::Delete($child)
                }
            } catch { if($cleanupErrors.Count -lt 10){$cleanupErrors.Add($_.Exception.Message)} }
        }
        try { [IO.Directory]::Delete($Folder,$false) }
        catch { if($cleanupErrors.Count -lt 10){$cleanupErrors.Add($_.Exception.Message)} }
    }
    $cleanupErrors=New-Object 'Collections.Generic.List[string]'
    for($attempt=0;$attempt -lt 3 -and [IO.Directory]::Exists($root);$attempt++) {
        try { Remove-UpdateTempTree $root }
        catch { if($cleanupErrors.Count -lt 10){$cleanupErrors.Add($_.Exception.Message)} }
        if([IO.Directory]::Exists($root)){Start-Sleep -Milliseconds 100}
    }
    if (-not [IO.Directory]::Exists($root)) {
        Write-UpdateTempEvent 'temp-cleanup' $resolved
    } else {
        Write-UpdateTempEvent 'temp-cleanup-pending' $resolved
        if($updateRuntimeDir) {
            try {
                [void][IO.Directory]::CreateDirectory($updateRuntimeDir)
                $detail=$resolved+[Environment]::NewLine+($cleanupErrors -join [Environment]::NewLine)
                [IO.File]::WriteAllText((Join-Path $updateRuntimeDir 'pending-temp-cleanup.txt'),$detail.Substring(0,[Math]::Min($detail.Length,16384)))
            } catch {}
        }
    }
}

function Resolve-UpdateDirectory([string]$Path) {
    if ($Path.StartsWith('\\?\UNC\',[StringComparison]::OrdinalIgnoreCase)) {$Path='\\'+$Path.Substring(8)}
    elseif ($Path.StartsWith('\\?\',[StringComparison]::OrdinalIgnoreCase)) {$Path=$Path.Substring(4)}
    $path = [IO.Path]::GetFullPath($Path)
    $suffix = New-Object 'Collections.Generic.List[string]'
    $current = $path
    while ($current) {
        $item = Get-Item -LiteralPath $current -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -and $item.Target) {
            $target = [string]@($item.Target)[0]
            if (-not [IO.Path]::IsPathRooted($target)) { $target = Join-Path $item.Parent.FullName $target }
            for ($i = $suffix.Count - 1; $i -ge 0; $i--) { $target = Join-Path $target $suffix[$i] }
            return [IO.Path]::GetFullPath($target)
        }
        $parent = [IO.Path]::GetDirectoryName($current.TrimEnd('\'))
        if (-not $parent -or $parent -eq $current) { break }
        $suffix.Add([IO.Path]::GetFileName($current))
        $current = $parent
    }
    return $path
}

function Test-UpdateCancellation {
    if ($script:updateCancelled -or ($script:updateWindowOwner -and $script:updateWindowOwner.HasExited)) {
        $script:updateCancelled = $true
        throw [OperationCanceledException]::new('Update stopped. Files already written stay in place. Run the update again to finish.')
    }
}

function Invoke-NativeUpdateFiles([string]$Mode, [string]$Source, [string]$Destination) {
    if ($ClassicFallback -or $env:PCVR_HUB_NATIVE_UPDATE_ENGINE -ne '2' -or -not $NativeWindowPath) { return $null }
    $process = $null
    try {
        $info = [Diagnostics.ProcessStartInfo]::new($NativeWindowPath)
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $info.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
        $info.StandardErrorEncoding = [Text.UTF8Encoding]::new($false)
        $arguments = @('--update-files', $Mode, $Source, $Destination) | ForEach-Object {
            '"' + ([regex]::Replace([regex]::Replace([string]$_, '(\\*)"', '$1$1\"'), '(\\+)$', '$1$1')) + '"'
        }
        if ($Mode -eq 'apply' -and $script:updateArchive) { $arguments += '"' + $script:updateArchive + '"' }
        $info.Arguments = $arguments -join ' '
        $process = [Diagnostics.Process]::Start($info)
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        while (-not $process.WaitForExit(50)) {
            Test-UpdateCancellation
            if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
        }
        if ($process.ExitCode -ne 0) { throw $stderr.Result }
        if ($Mode -eq 'apply') { return ($stdout.Result | ConvertFrom-Json -ErrorAction Stop) }
        return $true
    } catch {
        Test-UpdateCancellation
        Write-NativeUpdateEvent 'writer-fallback' 'The native file worker is unavailable. Continuing with PowerShell.'
        return $null
    } finally { if ($process) { if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }; $process.Dispose() } }
}

function Expand-UpdateArchive([string]$Archive, [string]$Destination) {
    if (Invoke-NativeUpdateFiles 'extract' $Archive $Destination) { return }
    [void][Reflection.Assembly]::Load('System.IO.Compression, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089')
    $root = ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($Destination))
    [void][IO.Directory]::CreateDirectory($root)
    try { $inputFile = [IO.File]::OpenRead((ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($Archive)))) }
    catch { $_.Exception.Data['PCVRUpdateArchiveFile'] = $true; throw }
    try {
        $zip = [IO.Compression.ZipArchive]::new($inputFile, [IO.Compression.ZipArchiveMode]::Read)
        try {
            foreach ($entry in $zip.Entries) {
                Test-UpdateCancellation
                $name = $entry.FullName.Replace('/', '\')
                $parts = $name.TrimEnd('\').Split('\')
                foreach ($part in $parts) {
                    if (-not $part -or $part -eq '.' -or $part -eq '..' -or $part.Contains(':')) { throw ('The update ZIP contains an invalid path: ' + $entry.FullName) }
                }
                $target = [IO.Path]::Combine($root, ($parts -join '\'))
                if ($name.EndsWith('\')) { [void][IO.Directory]::CreateDirectory($target); continue }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
                $input = $entry.Open()
                try {
                    $output = [IO.File]::Open($target, 'Create', 'Write', 'None')
                    try {
                        $copy = $input.CopyToAsync($output, 131072)
                        while (-not $copy.Wait(25)) {
                            Test-UpdateCancellation
                            if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
                        }
                        [void]$copy.GetAwaiter().GetResult()
                    } finally { $output.Dispose() }
                } finally { $input.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $inputFile.Dispose() }
}

function Get-UpdateCopyPlan([string]$Source, [string]$Destination) {
    $plan = New-Object 'Collections.Generic.List[object]'
    $skipDirectories = @('UserData','Logs','cache','CustomGames','Saves','SaveGames')
    $skipFiles = @('.shortcut_created','.update_available','.hub-settings.json','HubStateBackup.json','HubStateFallback.json','RustWindow.json','.vrv_source')
    function Add-UpdateCopyDirectory([string]$Relative) {
        $folder = if ($Relative) { [IO.Path]::Combine($Source, $Relative) } else { $Source }
        foreach ($file in [IO.Directory]::EnumerateFiles($folder)) {
            $name = [IO.Path]::GetFileName($file)
            if ($name -in $skipFiles -or $name.StartsWith('.installed_', 'OrdinalIgnoreCase') -or $name.StartsWith('.launch_exe', 'OrdinalIgnoreCase')) { continue }
            $path = if ($Relative) { [IO.Path]::Combine($Relative, $name) } else { $name }
            if ($path -ieq 'Core\version.txt') { continue }
            $plan.Add([pscustomobject]@{ Relative=$path; Source=$file; Target=[IO.Path]::Combine($Destination,$path) })
        }
        foreach ($directory in [IO.Directory]::EnumerateDirectories($folder)) {
            $name = [IO.Path]::GetFileName($directory)
            if ($name -notin $skipDirectories) {
                if (([IO.File]::GetAttributes($directory) -band [IO.FileAttributes]::ReparsePoint)) { throw 'The release contains a redirected path.' }
                Add-UpdateCopyDirectory $(if ($Relative) { [IO.Path]::Combine($Relative,$name) } else { $name })
            }
        }
    }
    if ($script:updateArchive) {
        [void][Reflection.Assembly]::Load('System.IO.Compression, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089')
        try { $stream = [IO.File]::OpenRead((ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($script:updateArchive)))) }
        catch { $_.Exception.Data['PCVRUpdateArchiveFile'] = $true; throw }
        try {
            $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Read)
            try {
                foreach ($entry in $zip.Entries) {
                    if ($entry.FullName.EndsWith('/')) { continue }
                    $parts = $entry.FullName.Replace('/', '\').Split('\')
                    if ($parts[0] -cne 'PCVR Mods Installer Hub' -or $parts.Count -lt 2) { throw 'The update ZIP has an unexpected root.' }
                    foreach ($part in $parts) { if (-not $part -or $part -in @('.','..') -or $part.Contains(':')) { throw 'The update ZIP has an invalid path.' } }
                    $relative = $parts[1..($parts.Count-1)] -join '\'
                    $name = $parts[-1]
                    if ($relative -ieq 'Core\version.txt' -or $name -in $skipFiles -or $name.StartsWith('.installed_', 'OrdinalIgnoreCase') -or $name.StartsWith('.launch_exe', 'OrdinalIgnoreCase')) { continue }
                    $skip = $false
                    foreach ($part in $parts[1..($parts.Count-2)]) { if ($part -in $skipDirectories) { $skip=$true } }
                    if ($skip) { continue }
                    $plan.Add([pscustomobject]@{ Relative=$relative; Source=[IO.Path]::Combine($Source,$relative); Target=[IO.Path]::Combine($Destination,$relative); ZipEntry=$entry.FullName })
                }
            } finally { $zip.Dispose() }
        } finally { $stream.Dispose() }
    } else { Add-UpdateCopyDirectory '' }
    return ,$plan
}

function Copy-UpdateProgramFile($Entry, [string]$Destination) {
    Test-UpdateCancellation
    $parent = [IO.Path]::GetDirectoryName($Entry.Target)
    # Existing Windows targets may be cloud placeholders or intentional directory
    # redirects. Open the selected program path normally and retain that layout;
    # ReparsePoint alone does not identify a link. UserData stays outside the plan.
    [void][IO.Directory]::CreateDirectory($parent)
    try {
        $attributes = [IO.File]::GetAttributes($Entry.Target)
        $overwriteAttributes = [IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System
        if ($attributes -band $overwriteAttributes) {
            $cleared=$attributes -band (-bnot $overwriteAttributes)
            if ($cleared -eq 0) { $cleared=[IO.FileAttributes]::Normal }
            [IO.File]::SetAttributes($Entry.Target,$cleared)
        }
    } catch [IO.FileNotFoundException] {} catch [IO.DirectoryNotFoundException] {}
    if (-not [IO.File]::Exists($Entry.Source) -and $script:updateArchive) {
        try { $archive = [IO.File]::OpenRead((ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($script:updateArchive)))) }
        catch { $_.Exception.Data['PCVRUpdateArchiveFile'] = $true; throw }
        try {
            $zip = [IO.Compression.ZipArchive]::new($archive, [IO.Compression.ZipArchiveMode]::Read)
            try {
                $name = if ($Entry.ZipEntry) { $Entry.ZipEntry } else { 'PCVR Mods Installer Hub/' + $Entry.Relative.Replace('\','/') }
                $entryInZip = $zip.GetEntry($name)
                if (-not $entryInZip) { throw ('The selected ZIP is missing ' + $Entry.Relative) }
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Entry.Source))
                $inputInZip = $entryInZip.Open()
                try {
                    $restored = [IO.File]::Create($Entry.Source)
                    try { $inputInZip.CopyTo($restored) } finally { $restored.Dispose() }
                } finally { $inputInZip.Dispose() }
                Write-NativeUpdateEvent 'source-restored' $Entry.Relative
            } finally { $zip.Dispose() }
        } finally { $archive.Dispose() }
    }
    $input = [IO.File]::Open($Entry.Source, 'Open', 'Read', 'Read')
    try {
        $output = [IO.File]::Open($Entry.Target, 'Create', 'Write', 'Read')
        try {
            $copy = $input.CopyToAsync($output,131072)
            while (-not $copy.Wait(25)) {
                            Test-UpdateCancellation
                if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
            }
            [void]$copy.GetAwaiter().GetResult()
        } finally { $output.Dispose() }
    } finally { $input.Dispose() }
}

function Get-UpdateFileHelp($Entry, [Exception]$Failure) {
    $kind = 'access'
    $help = 'Close other programs and Hub windows using this file. If access is still denied, check write permission in file Properties > Security.'
    if ($Entry.Source -and -not [IO.File]::Exists($Entry.Source)) {
        $kind='source-missing'
        $help='A required update file could not be restored from the selected ZIP: ' + $Entry.Relative + '. Check access to the ZIP and temporary folder, then retry. The update has not completed.'
    }
    for ($cause=$Failure; $cause; $cause=$cause.InnerException) {
        if ($cause.Data['PCVRKind'] -eq 'redirected') { $kind='redirected'; $help=$cause.Message; break }
        $code = $cause.HResult -band 65535
        if ($code -in @(32,33)) {
            $kind = 'in-use'
            $help = 'Close other programs and Hub windows using this file. The updater will continue automatically when the file is released.'
            break
        }
        if ($code -in @(112,39)) { $kind='disk-full'; $help='Free space on this drive. The updater will continue automatically.'; break }
        if ($code -in @(225,226)) { $kind='security'; $help='Windows blocked this file. Check Protection History for this file; the updater will retry automatically.'; break }
    }
    return [pscustomobject]@{path=$Entry.Target;relative=$Entry.Relative;kind=$kind;help=$help}
}

function Show-UpdateBlockedFile {
    if (-not $script:updateBlockedPath) { return }
    $path = $script:updateBlockedPath
    if ($path.StartsWith('\\?\UNC\')) { $path = '\\' + $path.Substring(8) }
    elseif ($path.StartsWith('\\?\')) { $path = $path.Substring(4) }
    $info = [Diagnostics.ProcessStartInfo]::new((Join-Path $env:WINDIR 'explorer.exe'))
    $info.UseShellExecute = $false
    if ([IO.File]::Exists((ConvertTo-UpdateLongPath $path)) -or [IO.Directory]::Exists((ConvertTo-UpdateLongPath $path))) {
        $info.Arguments = '/select,"' + $path + '"'
    } else {
        $folder = [IO.Path]::GetDirectoryName($path)
        while ($folder -and -not [IO.Directory]::Exists((ConvertTo-UpdateLongPath $folder))) { $folder=[IO.Path]::GetDirectoryName($folder) }
        if (-not $folder) { throw 'The file location is unavailable. Copy the path shown in the updater.' }
        $info.Arguments = '"' + $folder + '"'
    }
    $explorer = [Diagnostics.Process]::Start($info)
    if ($explorer) { $explorer.Dispose() }
}

function Set-UpdateFileHelp($Entry, [Exception]$Failure) {
    $help = Get-UpdateFileHelp $Entry $Failure
    $script:updateBlockedPath = $help.path
    Write-NativeUpdateEvent 'blocked-file' ($help | ConvertTo-Json -Compress)
    if ($fileHelpPanel) {
        $fileHelpPath.Text = $help.relative
        $fileHelpPath.ToolTip = $help.relative
        $fileHelpText.Text = $help.help
        $showFileButton.ToolTip = $help.path
        $fileHelpPanel.Visibility = 'Visible'
    }
}

function Install-UpdateFiles([string]$Source, [string]$Destination) {
    $source = ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($Source))
    $destination = ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($Destination))
    $plan = Get-UpdateCopyPlan $source $destination
    $pending = @($plan.ToArray())
    $version = [pscustomobject]@{ Relative='Core\version.txt'; Source=[IO.Path]::Combine($source,'Core\version.txt'); Target=[IO.Path]::Combine($destination,'Core\version.txt') }
    if (-not $ClassicFallback -and $env:PCVR_HUB_NATIVE_UPDATE_ENGINE -eq '2' -and $NativeWindowPath) {
        for ($attempt=1; $attempt -le 2; $attempt++) {
            Write-NativeUpdateEvent 'file-attempt' "Native overwrite attempt $attempt of 2"
            $native = Invoke-NativeUpdateFiles 'apply' $source $destination
            if (-not $native) { break }
            Test-UpdateCancellation
            foreach ($restored in $native.restored) { Write-NativeUpdateEvent 'source-restored' $restored }
            if ($native.complete) { return }
            $names = @($native.pending | ForEach-Object { $_.path.Replace('/','\') })
            $pending = @($plan.ToArray() | Where-Object { $_.Relative -in $names })
            if ('Core\version.txt' -in $names) { $pending += $version }
            if ($native.actionRequired) { break }
            if ($attempt -eq 1) { Start-Sleep -Milliseconds 150 }
        }
    }
    Write-NativeUpdateEvent 'writer-fallback' 'PowerShell is completing the update with its independent file writer.'
    $attempt = 0
    while ($pending.Count -gt 0 -or $attempt -eq 0) {
        Test-UpdateCancellation
        $attempt++
        $remaining = New-Object 'Collections.Generic.List[object]'
        $lastFailure = ''
        $lastException = $null
        $actionProblem = $null
        $actionEntry = $null
        foreach ($entry in $pending) {
            try { Copy-UpdateProgramFile $entry $destination }
            catch {
                Test-UpdateCancellation
                if (Test-UpdateArchiveFileError $_.Exception) { throw }
                $help = Get-UpdateFileHelp $entry $_.Exception
                if ($help.kind -in @('redirected','source-missing')) {
                    if (-not $actionProblem) {
                        $actionEntry=$entry
                        $actionProblem=[IO.IOException]::new($help.help,$_.Exception)
                        $actionProblem.Data['PCVRKind']=$help.kind
                    }
                }
                $remaining.Add($entry)
                if (-not $lastException) { $lastFailure = $_.Exception.Message; $lastException = $_.Exception }
            }
        }
        $pending = @($remaining.ToArray())
        if ($actionProblem) {
            Write-NativeUpdateEvent 'file-wait' ("Copied the available program files. {0} files still need attention; the update has not completed." -f $pending.Count)
            Set-UpdateFileHelp $actionEntry $actionProblem
            $summary=[IO.IOException]::new(($actionProblem.Message+(" Unblocked program files were copied; {0} files still need attention." -f $pending.Count)),$actionProblem)
            $summary.Data['PCVRKind']=$actionProblem.Data['PCVRKind']
            $actionProblem=$summary
            throw $actionProblem
        }
        if ($pending.Count -eq 0) {
            try { Copy-UpdateProgramFile $version $destination; return }
            catch { if (Test-UpdateArchiveFileError $_.Exception) { throw }; $pending = @($version); $lastFailure = $_.Exception.Message; $lastException = $_.Exception }
        }
        $names = @($pending | Select-Object -First 3 | ForEach-Object { $_.Relative }) -join ', '
        $text = if ($attempt -lt 3) { "PowerShell overwrite attempt $($attempt+1) of 3: $names" } else { "Waiting to replace $names. The update is still running and will retry automatically." }
        Write-NativeUpdateEvent 'file-wait' $text
        if ($progLabel) { $progLabel.Text = $text }
        if ($attempt -ge 3) { Set-UpdateFileHelp $pending[0] $lastException }
        if ($updateRuntimeDir) {
            try {
                $status = ((@($pending | ForEach-Object { $_.Relative }) -join [Environment]::NewLine)+[Environment]::NewLine+$lastFailure)
                [IO.File]::WriteAllText((Join-Path $updateRuntimeDir 'pending-files.txt'), $status.Substring(0,[Math]::Min(65536,$status.Length)))
            } catch {}
        }
        $delay = if ($attempt -lt 3) { 150 } else { 1000 }
        $until = [DateTime]::UtcNow.AddMilliseconds($delay)
        while ([DateTime]::UtcNow -lt $until) {
            Test-UpdateCancellation
            if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
            Start-Sleep -Milliseconds 50
        }
    }
}

function Get-NativeUpdateWindowCopy {
    if ($NativeWindowPid -le 0 -or -not $NativeWindowPath) { return }
    $helper = Get-Item -LiteralPath $NativeWindowPath -ErrorAction SilentlyContinue
    if (-not $helper -or $helper.PSIsContainer) { return }
    $folder = $helper.Directory
    if ($helper.Name -cne 'pcvr-hub.exe' -or $folder.Name -cnotmatch '^pcvr-hub-update-ui-\d+-\d+$' -or
        $folder.Parent.FullName.TrimEnd('\') -notin @([IO.Path]::GetTempPath().TrimEnd('\'), $localStateRoot) -or
        ($helper.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
        ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return }
    $helper
}

function Remove-NativeUpdateWindowCopy {
    try {
        $helper = Get-NativeUpdateWindowCopy
        if (-not $helper) { return }
        $window = Get-Process -Id $NativeWindowPid -ErrorAction SilentlyContinue
        if ($window) {
            try {
                if (-not $window.HasExited -and $window.Path -ine $helper.FullName) { return }
                $window.WaitForExit()
            } finally { $window.Dispose() }
        }
        [IO.File]::Delete($helper.FullName)
        if ([IO.Directory]::Exists($helper.DirectoryName)) { [IO.Directory]::Delete($helper.DirectoryName) }
    } catch { }
}

if ($NativeWindowCleanup) {
    # Several failed attempts can belong to the same visible native window.
    # Retain their staging while that window is open, clean each owned job once
    # it closes, and never sweep unrelated jobs in TEMP.
    $window=Get-Process -Id $NativeWindowPid -ErrorAction SilentlyContinue
    if ($window) {
        try {
            if (-not $window.HasExited) {
                $windowPath=$null
                try { $windowPath=$window.Path } catch { if(-not $window.HasExited){exit 2} }
                if (-not $window.HasExited) {
                    if (-not $NativeWindowPath -or $windowPath -ine [IO.Path]::GetFullPath($NativeWindowPath)) { exit 2 }
                    $window.WaitForExit()
                }
            }
        } finally { $window.Dispose() }
    }
    if ($NativeWorkId) {
        $parent=Get-UpdateTempParent
        Remove-OwnedUpdateTemp (Join-Path $parent ('PCVRModsHub_update_'+$NativeWorkId)) $parent $NativeWorkId
    }
    Remove-NativeUpdateWindowCopy
    exit 0
}

$headlessTest = $fixtureRoot -and $env:PCVR_HUB_TEST_UPDATE_HEADLESS -eq '1' -and
    [IO.Path]::GetFullPath($rootDir).StartsWith(
        ([IO.Path]::GetFullPath($fixtureRoot).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar),
        [StringComparison]::OrdinalIgnoreCase)
$updateInfoFile = if ($updateRuntimeDir) { Join-Path $updateRuntimeDir 'update_available.json' } else { Join-Path $installCoreDir '.update_available' }
$performanceModule = Join-Path $updaterCoreDir 'Modules\HubPerformance.ps1'
if (Test-Path -LiteralPath $performanceModule -PathType Leaf) {
    try {
        . $performanceModule
        $performanceLog = New-PCVRPerformanceLog -LocalRoot $localStateRoot -Process update
    } catch { $performanceLog = $null }
}

function Write-UpdatePerformance([string]$Phase, [string]$Event, [long]$Since) {
    if ($performanceLog) {
        Write-PCVRPerformance -Log $performanceLog -Area $Phase -Event $Event -ElapsedMs (Get-PCVRPerformanceMs $Since)
    }
}

Write-UpdatePerformance 'hub_update' 'process_started' $updaterStart

# -------------------------------------------------------
#  Read current local version
# -------------------------------------------------------
$currentVersion = "0.0.0"
if (Test-Path -LiteralPath $CURRENT_VERSION_FILE) {
    try { $currentVersion = [IO.File]::ReadAllText($CURRENT_VERSION_FILE).Trim() } catch {}
}

# -------------------------------------------------------
#  Helper: compare semantic versions
# -------------------------------------------------------
function Compare-SemVer {
    param([string]$a, [string]$b)
    # Returns  1 if $b > $a, 0 if equal, -1 if $a > $b
    $pa = $a.TrimStart("v") -split "\." | ForEach-Object { [int]$_ }
    $pb = $b.TrimStart("v") -split "\." | ForEach-Object { [int]$_ }
    $len = [Math]::Max($pa.Count, $pb.Count)
    for ($i = 0; $i -lt $len; $i++) {
        $va = if ($i -lt $pa.Count) { $pa[$i] } else { 0 }
        $vb = if ($i -lt $pb.Count) { $pb[$i] } else { 0 }
        if ($vb -gt $va) { return 1 }
        if ($va -gt $vb) { return -1 }
    }
    return 0
}

# -------------------------------------------------------
#  Check GitHub for latest release
# -------------------------------------------------------
$confirmed = -not [string]::IsNullOrWhiteSpace($ConfirmedVersion)
if ($confirmed) {
    if ($Silent -or $ConfirmedVersion -notmatch '^v?\d+(?:\.\d+){1,3}$' -or (Compare-SemVer $currentVersion $ConfirmedVersion) -lt 0) {
        $requestError = 'The update must name a newer Hub release.'
    }
    $latestVersion = $ConfirmedVersion
    $releaseUrl = "https://github.com/$GITHUB_USER/$GITHUB_REPO/releases/tag/$latestVersion"
    $downloadUrl = $ConfirmedDownloadUrl
    if ($LocalZip) {
        if ($downloadUrl -or -not (Test-Path -LiteralPath $LocalZip -PathType Leaf)) {
            $requestError = 'Select one existing Hub release ZIP.'
        }
    } elseif ($downloadUrl -notmatch '^https://github\.com/Mr-Nlce/PCVR-Mods-Installer-Hub/releases/download/([^/?#]+)/([^/?#]+)$' -or
              [uri]::UnescapeDataString($Matches[1]) -cne $latestVersion -or
              [uri]::UnescapeDataString($Matches[2]) -notmatch '^PCVR[-_ .]*Mods[^/\\?#]*Hub[^/\\?#]*\.zip$') {
        $requestError = 'The update download does not match the selected official release.'
    }
    if (-not $requestError -and -not $LocalZip -and $fixtureRoot -and
        $env:PCVR_HUB_TEST_UPDATE_DOWNLOAD -match '^http://127\.0\.0\.1:\d+/PCVR-Mods-Hub\.zip$') {
        $downloadUrl = $env:PCVR_HUB_TEST_UPDATE_DOWNLOAD
    }
} else {
$releaseCheckStart = [Diagnostics.Stopwatch]::GetTimestamp()
try {
    # TLS 1.2 for older Win10/PS 5.1
    [System.Net.ServicePointManager]::SecurityProtocol = `
        [System.Net.ServicePointManager]::SecurityProtocol -bor `
        [System.Net.SecurityProtocolType]::Tls12

    $request = @{Uri=$API_URL;Headers=@{'User-Agent'='PCVR-Mods-Hub-Updater'};TimeoutSec=8;ErrorAction='Stop'}
    $response = if (Get-Command Invoke-PCVRRestMethod -ErrorAction SilentlyContinue) {
        Invoke-PCVRRestMethod @request
    } else { Invoke-RestMethod @request }

    $latestVersion  = $response.tag_name          # e.g. "v0.1.1"
    $releaseNotes   = $response.body
    $releaseUrl     = $response.html_url

    $zipAsset    = $response.assets | Where-Object { $_.name -like "*.zip" } | Select-Object -First 1
    $downloadUrl = if ($zipAsset) { $zipAsset.browser_download_url } else { $null }
    Write-UpdatePerformance 'hub_update_release_check' 'completed' $releaseCheckStart
}
catch {
    Write-UpdatePerformance 'hub_update_release_check' 'failed' $releaseCheckStart
    if (-not $Silent) {
        Write-Host "[Updater] Could not reach GitHub: $($_.Exception.Message)" -ForegroundColor DarkGray
    }
    exit 0
}

# -------------------------------------------------------
#  Compare versions
# -------------------------------------------------------
$cmp = Compare-SemVer $currentVersion $latestVersion
if ($cmp -le 0) {
    if (-not $Silent) {
        Write-Host "[Updater] Already up to date ($currentVersion)." -ForegroundColor DarkGray
    }
    # Clean up stale update marker
    $stale = $updateInfoFile
    if (Test-Path $stale) { Remove-Item $stale -Force -ErrorAction SilentlyContinue }
    exit 0
}

# -------------------------------------------------------
#  Update available - write info file for the GUI to read
# -------------------------------------------------------
if ($updateRuntimeDir -and -not (Test-Path -LiteralPath $updateRuntimeDir)) {
    New-Item -ItemType Directory -Path $updateRuntimeDir -Force -ErrorAction SilentlyContinue | Out-Null
}
@{
    LatestVersion  = $latestVersion
    CurrentVersion = $currentVersion
    ReleaseUrl     = $releaseUrl
    DownloadUrl    = $downloadUrl
    ReleaseNotes   = [string]$releaseNotes
} | ConvertTo-Json | Set-Content $updateInfoFile -Encoding UTF8

if ($Silent) {
    # GUI will pick up the info file and show the banner
    exit 0
}
}

# -------------------------------------------------------
#  Interactive mode: show WPF dialog
#  PowerShell reads the script before execution, so the updater can replace
#  this source file in place without launching a second temp-script process.
# -------------------------------------------------------
if (-not $NativeProgress) {
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
}

if (-not $confirmed) {
$dialogXaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="PCVR Mods Hub - Update Available"
    Width="460" Height="320"
    WindowStartupLocation="CenterScreen"
    ResizeMode="NoResize"
    Background="#0d0d0f">
    <Grid Margin="28">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="0,0,0,6">
            <TextBlock Text="Update Available " FontSize="17" FontWeight="Bold"
                       Foreground="White" FontFamily="Segoe UI"/>
            <Border Background="#1e3a1e" CornerRadius="4" Padding="7,2" VerticalAlignment="Center">
                <TextBlock x:Name="NewVersionLabel" FontSize="12" Foreground="#66cc66"
                           FontFamily="Segoe UI"/>
            </Border>
        </StackPanel>

        <TextBlock Grid.Row="1" x:Name="CurrentVersionLabel"
                   FontSize="11" Foreground="#555568" FontFamily="Segoe UI"
                   Margin="0,0,0,14"/>

        <Border Grid.Row="2" Background="#16161a" CornerRadius="6" Padding="12">
            <ScrollViewer VerticalScrollBarVisibility="Auto">
                <TextBlock x:Name="NotesLabel" FontSize="11" Foreground="#aaaaaa"
                           FontFamily="Segoe UI" TextWrapping="Wrap"/>
            </ScrollViewer>
        </Border>

        <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,14,0,0">
            <Border x:Name="SkipBtn" Background="#16161a" CornerRadius="6"
                    Padding="18,8" Margin="0,0,10,0" Cursor="Hand">
                <TextBlock Text="Skip" FontSize="12" Foreground="#777788"
                           FontFamily="Segoe UI"/>
            </Border>
            <Border x:Name="UpdateBtn" Background="#1e3a1e" CornerRadius="6"
                    Padding="18,8" Cursor="Hand">
                <TextBlock Text="Download &amp; Update" FontSize="12"
                           Foreground="#66cc66" FontWeight="SemiBold"
                           FontFamily="Segoe UI"/>
            </Border>
        </StackPanel>
    </Grid>
</Window>
"@

$reader  = [System.Xml.XmlReader]::Create([System.IO.StringReader]$dialogXaml)
$dlgWin  = [Windows.Markup.XamlReader]::Load($reader)

# Draw the same VR goggles icon used by the main Hub window, so the
# title bar and taskbar show our brand glyph instead of the default
# PowerShell icon. The .ico file looks too small at title-bar size;
# this programmatic 32x32 bitmap stays crisp and recognisable.
try {
    $iconSize = 32
    $iconCanvas = New-Object System.Windows.Controls.Canvas
    $iconCanvas.Width  = $iconSize
    $iconCanvas.Height = $iconSize
    $iconCanvas.Background = [System.Windows.Media.Brushes]::Transparent

    $goggles = New-Object System.Windows.Shapes.Path
    $goggles.Stroke = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#dd6600")
    $goggles.StrokeThickness = 2.8
    $goggles.Fill = [System.Windows.Media.Brushes]::Transparent
    $geom = [System.Windows.Media.Geometry]::Parse("M5,3 H27 Q30,3 30,6 V11 Q30,14 27,14 H21 Q19,14 18,12.5 L17,11 Q16,10 15,11 L14,12.5 Q13,14 11,14 H5 Q2,14 2,11 V6 Q2,3 5,3 Z")
    $goggles.Data = $geom
    [System.Windows.Controls.Canvas]::SetTop($goggles, 7)
    $iconCanvas.Children.Add($goggles) | Out-Null

    $eyeColor = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#dd6600")
    $eyeL = New-Object System.Windows.Shapes.Ellipse
    $eyeL.Width = 4; $eyeL.Height = 4; $eyeL.Fill = $eyeColor
    [System.Windows.Controls.Canvas]::SetLeft($eyeL, 7);  [System.Windows.Controls.Canvas]::SetTop($eyeL, 14)
    $iconCanvas.Children.Add($eyeL) | Out-Null

    $eyeR = New-Object System.Windows.Shapes.Ellipse
    $eyeR.Width = 4; $eyeR.Height = 4; $eyeR.Fill = $eyeColor
    [System.Windows.Controls.Canvas]::SetLeft($eyeR, 21); [System.Windows.Controls.Canvas]::SetTop($eyeR, 14)
    $iconCanvas.Children.Add($eyeR) | Out-Null

    $iconCanvas.Measure([System.Windows.Size]::new($iconSize, $iconSize))
    $iconCanvas.Arrange([System.Windows.Rect]::new(0, 0, $iconSize, $iconSize))

    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap (
        $iconSize, $iconSize, 96, 96,
        [System.Windows.Media.PixelFormats]::Pbgra32
    )
    $rtb.Render($iconCanvas)
    $dlgWin.Icon = $rtb
} catch { }

$dlgWin.FindName("NewVersionLabel").Text     = $latestVersion
$dlgWin.FindName("CurrentVersionLabel").Text = "You have $currentVersion installed"
$dlgWin.FindName("NotesLabel").Text = if ([string]::IsNullOrWhiteSpace($releaseNotes)) { "No release notes provided." } else { $releaseNotes }

$script:doUpdate = $false

$dlgWin.FindName("SkipBtn").Add_MouseLeftButtonUp({ $dlgWin.Close() })
$dlgWin.FindName("UpdateBtn").Add_MouseEnter({
    $dlgWin.FindName("UpdateBtn").Background =
        [System.Windows.Media.BrushConverter]::new().ConvertFromString("#265226")
})
$dlgWin.FindName("UpdateBtn").Add_MouseLeave({
    $dlgWin.FindName("UpdateBtn").Background =
        [System.Windows.Media.BrushConverter]::new().ConvertFromString("#1e3a1e")
})
$dlgWin.FindName("UpdateBtn").Add_MouseLeftButtonUp({
    $script:doUpdate = $true
    $dlgWin.Close()
})

$dlgWin.ShowDialog() | Out-Null

if (-not $script:doUpdate -or -not $downloadUrl) {
    exit 0
}
}

# -------------------------------------------------------
#  Perform the update
# -------------------------------------------------------
$tempParent = Get-UpdateTempParent
$workId      = if ($NativeWorkId) { $NativeWorkId } else { [guid]::NewGuid().ToString('N') }
$tempWork    = Join-Path $tempParent ('PCVRModsHub_update_' + $workId)
$tempZip     = Join-Path $tempWork 'release.zip'
$tempExtract = Join-Path $tempWork 'extracted'
$installDir  = $rootDir
# Marks the point of no return: once the new files are in place and the new
# version is written, the update has SUCCEEDED. Anything after that (relaunch)
# must never surface as "Update failed".
$updateDone  = $false
$managedAttemptFailed = $false
$script:updateArchiveUnavailable = $false

function Remove-UpdateTemp {
    if ($script:updateTempCreated) { Remove-OwnedUpdateTemp $tempWork $tempParent $workId }
}

function Invoke-UpdateWork([scriptblock]$Action, [object[]]$Arguments) {
    if ($NativeProgress -or $headlessTest) {
        & $Action @Arguments
        return
    }
    $worker = [PowerShell]::Create()
    try {
        [void]$worker.AddScript($Action.ToString())
        foreach ($argument in $Arguments) { [void]$worker.AddArgument($argument) }
        $running = $worker.BeginInvoke()
        while (-not $running.AsyncWaitHandle.WaitOne(50)) {
            Test-UpdateCancellation
            $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{})
        }
        $worker.EndInvoke($running)
    } finally { if ($running -and -not $running.IsCompleted) { $worker.Stop() }; $worker.Dispose() }
}

function Write-NativeUpdateEvent([string]$Phase, [string]$Detail = '') {
    if ($NativeProgress -or $ClassicFallback) {
        [Console]::WriteLine("PCVR`t$Phase`t" + ($Detail -replace '[\r\n]+', ' '))
    }
}

function Test-TransientUpdateDownloadError([Exception]$Failure) {
    for ($cause = $Failure; $cause; $cause = $cause.InnerException) {
        if ($cause -is [Net.WebException]) {
            if ($cause.Status -in @('Timeout','ConnectFailure','ConnectionClosed','ReceiveFailure','SendFailure','NameResolutionFailure')) {
                return $true
            }
            if ($cause.Response -is [Net.HttpWebResponse] -and [int]$cause.Response.StatusCode -in @(502,503,504)) {
                return $true
            }
        }
        if (($cause -is [Net.Sockets.SocketException] -and $cause.SocketErrorCode -in
                @('ConnectionReset','ConnectionAborted','NetworkReset','TimedOut','TryAgain')) -or
            $cause.Message -eq 'The Hub ZIP download ended before all bytes arrived.') {
            return $true
        }
    }
    return $false
}

function Get-UpdateFailure([Exception]$Failure) {
    for ($cause=$Failure; $cause; $cause=$cause.InnerException) {
        if ($cause.Data['PCVRKind'] -eq 'archive-unavailable') { return @{ Event='action-required'; Message=$cause.Message } }
        if ($cause.Data['PCVRKind'] -in @('redirected','source-missing')) { return @{ Event='action-required'; Message=$cause.Message } }
    }
    $message = $Failure.Message
    $replacementFailed = $false
    for ($cause = $Failure; $cause; $cause = $cause.InnerException) {
        if ($cause.Message -like 'Could not replace *') {
            $message = $cause.Message
            $replacementFailed = $true
        } elseif (-not $replacementFailed -and $cause -isnot [Management.Automation.RuntimeException] -and $message -eq $Failure.Message) {
            $message = $cause.Message
        }
    }
    $event = if (Test-TransientUpdateDownloadError $Failure) { 'retryable-error' } else { 'error' }
    for ($cause = $Failure; $cause; $cause = $cause.InnerException) {
        if ($cause.HResult -in @(-2147024671, -2147024670) -or
            ($cause -is [ComponentModel.Win32Exception] -and $cause.NativeErrorCode -in @(225,226))) {
            return @{ Event = 'error'; Message = 'Windows blocked a file in the update. Open Protection History to see the affected file.' }
        }
        if ($cause.HResult -in @(-2147024864, -2147024863) -or
            ($cause.HResult -eq -2147024891 -and $replacementFailed)) {
            $event = 'retryable-error'
            $message += ' Close any program using the file and check the folder permissions.'
        }
    }
    return @{ Event = $event; Message = $message }
}

function Set-UpdatePhase([string]$Phase, [string]$Text) {
    if ($progLabel) { $progLabel.Text = $Text }
    Write-NativeUpdateEvent $Phase
}

function Test-UpdateArchiveFileError([Exception]$Failure) {
    for ($cause=$Failure; $cause; $cause=$cause.InnerException) {
        if ($cause.Data['PCVRKind']) { return $false }
        if ($cause.Data['PCVRUpdateArchiveFile'] -or $cause -is [IO.InvalidDataException]) { return $true }
    }
    return $false
}

function Save-NativeRelease([string]$Url, [string]$Destination) {
    $ErrorActionPreference = 'Stop'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $request = [Net.HttpWebRequest]::Create($Url)
    $request.UserAgent = 'PCVR-Mods-Hub-Updater'
    $response = $null
    try {
        $responseTask = $request.GetResponseAsync()
        while (-not $responseTask.Wait(50)) {
            Test-UpdateCancellation
            if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
        }
        $response = $responseTask.GetAwaiter().GetResult()
        $inputStream = $response.GetResponseStream()
        try { $output = [IO.File]::Create((ConvertTo-UpdateLongPath ([IO.Path]::GetFullPath($Destination)))) }
        catch { $inputStream.Dispose(); $_.Exception.Data['PCVRUpdateArchiveFile'] = $true; throw }
        try {
            $buffer = New-Object byte[] 131072
            [long]$received = 0
            $clock = [Diagnostics.Stopwatch]::StartNew()
            Write-NativeUpdateEvent 'bytes' "0/$($response.ContentLength)"
            while ($true) {
                Test-UpdateCancellation
                $readTask = $inputStream.ReadAsync($buffer, 0, $buffer.Length)
                while (-not $readTask.Wait(50)) {
                    Test-UpdateCancellation
                    if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
                }
                $read = $readTask.GetAwaiter().GetResult()
                if ($read -eq 0) { break }
                try { $output.Write($buffer, 0, $read) }
                catch { $_.Exception.Data['PCVRUpdateArchiveFile'] = $true; throw }
                $received += $read
                if ($clock.ElapsedMilliseconds -ge 200) {
                    Write-NativeUpdateEvent 'bytes' "$received/$($response.ContentLength)"
                    $clock.Restart()
                }
            }
            if ($response.ContentLength -ge 0 -and $received -ne $response.ContentLength) {
                throw 'The Hub ZIP download ended before all bytes arrived.'
            }
            Write-NativeUpdateEvent 'bytes' "$received/$($response.ContentLength)"
        } finally { $output.Dispose(); $inputStream.Dispose() }
    } finally { $request.Abort(); if ($response) { $response.Dispose() } }
}

function Start-NativeUpdateWindowCleanup {
    try {
        $helper = Get-NativeUpdateWindowCopy
        if (-not $helper) { return }
        $command = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$PSCommandPath`" -NativeWindowCleanup -NativeWindowPid $NativeWindowPid -NativeWindowPath `"$($helper.FullName)`""
        if ($NativeWorkId) { $command += ' -NativeWorkId '+$NativeWorkId }
        $startup = [Diagnostics.ProcessStartInfo]::new((Join-Path $PSHOME 'powershell.exe'), $command)
        $startup.UseShellExecute = $false
        $startup.CreateNoWindow = $true
        # Give the cleanup its own pipes. The update worker's pipes must reach EOF before fallback.
        $startup.RedirectStandardInput = $true
        $startup.RedirectStandardOutput = $true
        $startup.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($startup)
        if ($process) {
            $process.StandardInput.Close()
            $process.Dispose()
        }
    } catch { }
}

function Test-HubOwner([Diagnostics.Process]$Process) {
    $ownerPath = $Process.Path
    if (-not $ownerPath) { return $false }
    $utils = [IO.Path]::GetFullPath((Join-Path $installCoreDir 'Utils'))
    $ownerPath = [IO.Path]::GetFullPath($ownerPath)
    $ownerDir = [IO.Path]::GetDirectoryName($ownerPath)
    $runtimeHost = $false
    $runtimeHash = ''
    if ($ownerDir -ine $utils) {
        try {
            if ((Resolve-UpdateDirectory $ownerDir) -ine (Resolve-UpdateDirectory $utils)) {
                if ([IO.Path]::GetFileName($ownerDir) -notmatch '^PCVRHub-Run-[a-f0-9-]+$') {return $false}
                $originPath = Join-Path $ownerDir 'pcvrhub-origin.json'
                $origin = [IO.File]::ReadAllText($originPath) | ConvertFrom-Json
                if ($origin.format -cne 'PCVR-HUB-RUNTIME-V1' -or -not $origin.core -or
                    (Resolve-UpdateDirectory ([string]$origin.core)) -ine (Resolve-UpdateDirectory $installCoreDir)) {return $false}
                $runtimeHash=[string]$origin.image_sha256
                if($runtimeHash -notmatch '^[a-fA-F0-9]{64}$'){return $false}
                $runtimeHost = $true
            }
        } catch { return $false }
    }

    $installedExe = Join-Path $utils 'pcvr-hub.exe'
    if (-not $runtimeHost -and [IO.Path]::GetFileName($ownerPath) -ieq 'pcvr-hub.exe') { return $true }
    if($runtimeHost){
        # Bind this running image to its own origin, not to the newest file in
        # Core: another Hub window may already be running a different build.
        $sha=[Security.Cryptography.SHA256]::Create()
        try{
            $image=[IO.File]::OpenRead((ConvertTo-UpdateLongPath $ownerPath))
            try{return [BitConverter]::ToString($sha.ComputeHash($image)).Replace('-','') -ieq $runtimeHash}
            finally{$image.Dispose()}
        }finally{$sha.Dispose()}
    }
    # The native window runs a copy of the executable that requested the update.
    $reference = if ($NativeWindowPath) { $NativeWindowPath } else { $installedExe }
    if (-not [IO.File]::Exists((ConvertTo-UpdateLongPath $reference))) { return $false }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $image = [IO.File]::OpenRead((ConvertTo-UpdateLongPath $ownerPath))
        try { $ownerHash = [Convert]::ToBase64String($sha.ComputeHash($image)) }
        finally { $image.Dispose() }
        $image = [IO.File]::OpenRead((ConvertTo-UpdateLongPath $reference))
        try { return $ownerHash -ceq [Convert]::ToBase64String($sha.ComputeHash($image)) }
        finally { $image.Dispose() }
    } finally { $sha.Dispose() }
}

function Close-UpdateHubProcess([Diagnostics.Process]$Process) {
    if ($Process.HasExited) { return }
    if (-not (Test-HubOwner $Process)) {
        $Process.Refresh()
        if ($Process.HasExited) { return }
        throw 'The update was opened from a different Hub installation.'
    }
    Set-UpdatePhase 'wait' 'Closing the Hub so its program files can be updated...'
    $requested = $false
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while (-not $Process.WaitForExit(50)) {
        Test-UpdateCancellation
        if (-not $requested) {
            $Process.Refresh()
            $requested = $Process.CloseMainWindow()
        }
        if ($clock.Elapsed.TotalSeconds -ge 5) {
            # Identity was checked on this process handle, not just its PID/name.
            try { $Process.Kill() } catch { $Process.Refresh(); if (-not $Process.HasExited) { throw } }
            if (-not $Process.WaitForExit(5000)) {
                throw 'Windows has not released this Hub process. Close this Hub window or Task Manager entry, then retry.'
            }
            break
        }
        if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
    }
}

function Close-OtherHubWindows {
    foreach ($process in (Get-Process | Where-Object {
        $_.Id -ne $HubOwnerPid -and $_.Id -ne $NativeWindowPid -and
        ($_.ProcessName -ieq 'pcvr-hub' -or $_.MainWindowTitle -ceq 'PCVR Mods Installer Hub')
    })) {
        try {
            if ($process.HasExited -or -not (Test-HubOwner $process)) { continue }
            Close-UpdateHubProcess $process
        } finally { $process.Dispose() }
    }
}

function Wait-HubLauncher([Diagnostics.ProcessStartInfo]$Startup) {
    $Startup.WorkingDirectory = $PSHOME
    $Startup.UseShellExecute = $false
    $Startup.CreateNoWindow = $true
    try {
        $process = [Diagnostics.Process]::Start($Startup)
        if (-not $process) { return 'failed' }
        try {
            $clock = [Diagnostics.Stopwatch]::StartNew()
            while (-not $process.WaitForExit(50)) {
            Test-UpdateCancellation
                if ($clock.Elapsed.TotalSeconds -ge 90) { return 'waiting' }
                if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
            }
            if ($process.ExitCode -eq 0) { return 'ready' }
            return 'failed'
        } finally { $process.Dispose() }
    } catch {
        Write-Verbose $_.Exception.Message
        return 'failed'
    }
}

function New-HubRuntimeHost([string]$Executable) {
    $name='PCVRHub-Run-'+[guid]::NewGuid().ToString('N')
    $bases=@([IO.Path]::GetTempPath())
    $local=if($env:PCVR_HUB_TEST_MODE -eq '1'){$env:PCVR_HUB_TEST_LOCALAPPDATA}else{$env:LOCALAPPDATA}
    if($local){$bases+=Join-Path $local 'Temp'}
    $directory=$null
    foreach($base in $bases){
        $candidate=Join-Path $base $name
        if((Join-Path $candidate 'pcvr-hub.exe').Length -lt 248){$directory=$candidate;break}
    }
    if(-not$directory){throw 'Windows temporary paths are too long to start the Hub. Choose a shorter TEMP location.'}
    $hostExecutable = Join-Path $directory 'pcvr-hub.exe'
    [void][IO.Directory]::CreateDirectory($directory)
    [IO.File]::Copy((ConvertTo-UpdateLongPath $Executable),$hostExecutable,$false)
    $sha=[Security.Cryptography.SHA256]::Create()
    try{
        $image=[IO.File]::OpenRead($hostExecutable)
        try{$imageHash=[BitConverter]::ToString($sha.ComputeHash($image)).Replace('-','').ToLowerInvariant()}
        finally{$image.Dispose()}
    }finally{$sha.Dispose()}
    $origin = @{format='PCVR-HUB-RUNTIME-V1';core=$installCoreDir;image_sha256=$imageHash} | ConvertTo-Json -Compress
    [IO.File]::WriteAllText((Join-Path $directory 'pcvrhub-origin.json'),$origin,[Text.UTF8Encoding]::new($false))
    return $hostExecutable
}

function Invoke-HubRelaunch {
    $batLauncher = Join-Path $rootDir 'Start PCVR Mods Hub.bat'
    if ($updateDone -and $performanceLog) {
        $env:PCVR_HUB_UPDATE_TRACE_ID = $performanceLog.Id
        $env:PCVR_HUB_UPDATE_STARTED_MS = [string]$updaterStartUtc
    }

    # The normal launcher exits after its native or PowerShell window is ready.
    if ([IO.File]::Exists((ConvertTo-UpdateLongPath $batLauncher))) {
        $cmd = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'
        $startup = [Diagnostics.ProcessStartInfo]::new($cmd, '/d /v:off /s /c ""%PCVR_HUB_RESTART_LAUNCHER%""')
        $startup.EnvironmentVariables['PCVR_HUB_RESTART_LAUNCHER'] = $batLauncher
        $result = Wait-HubLauncher $startup
        if ($result -ne 'failed') { return $result -eq 'ready' }
    }

    # Windows desktop components cannot reliably run from a deep image path.
    # Execute a temporary copy while keeping the original Core and ready signal.
    if ($batLauncher.Length -ge 248) {
        $nativeLauncher = Join-Path $installCoreDir 'Utils\pcvr-hub.exe'
        $nativePhysicalPath = ConvertTo-UpdateLongPath $nativeLauncher
        if ([IO.File]::Exists($nativePhysicalPath)) {
            $hostExecutable = New-HubRuntimeHost $nativeLauncher
            $startup = [Diagnostics.ProcessStartInfo]::new($hostExecutable, '--from-launcher')
            $startup.EnvironmentVariables['PCVR_HUB_CORE'] = $installCoreDir
            $result = Wait-HubLauncher $startup
            if ($result -ne 'failed') { return $result -eq 'ready' }
        }
    }

    $splash = Join-Path $installCoreDir 'Show-StartupSplash.ps1'
    $hubScript = Join-Path $installCoreDir 'VRModHub.ps1'
    if ((Test-Path -LiteralPath $splash -PathType Leaf) -and (Test-Path -LiteralPath $hubScript -PathType Leaf)) {
        $startup = [Diagnostics.ProcessStartInfo]::new(
            (Join-Path $PSHOME 'powershell.exe'),
            "-NoProfile -ExecutionPolicy Bypass -File `"$splash`" -HubScript `"$hubScript`"")
        return (Wait-HubLauncher $startup) -eq 'ready'
    }
    return $false
}

if ($NativeProgress -and $NativeWorkId) { Write-NativeUpdateEvent 'guarded' }
try {
    if ($NativeWindowPid -gt 0) {
        try { $script:updateWindowOwner=[Diagnostics.Process]::GetProcessById($NativeWindowPid) }
        catch { $script:updateCancelled=$true; Test-UpdateCancellation }
    }
    if (-not $NativeProgress -and -not $headlessTest) {
    # --- Progress dialog ---
    $progressXaml = @"
<Window
    xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
    xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
    Title="PCVR Mods Hub Update" Width="540" SizeToContent="Height" MinHeight="210" MaxHeight="620"
    WindowStartupLocation="CenterScreen" ResizeMode="NoResize"
    Background="#0d0d0f">
    <StackPanel Margin="28,20">
        <TextBlock x:Name="PowerShellHeading" Text="Updating PCVR Mods Hub"
                   FontSize="16" FontWeight="SemiBold" Foreground="White" Margin="0,0,0,8"/>
        <TextBlock x:Name="ProgressLabel" Text="Downloading update..."
                   FontSize="12" Foreground="White" FontFamily="Segoe UI"
                   TextWrapping="Wrap"
                   Margin="0,0,0,12"/>
        <ProgressBar x:Name="ProgressBar" Height="6" IsIndeterminate="True"
                     Background="#1e1e2a" Foreground="#66cc66"
                     BorderThickness="0"/>
        <Border x:Name="FileHelpPanel" Visibility="Collapsed" Margin="0,16,0,0" Padding="12"
                Background="#19191e" BorderBrush="#55505a" BorderThickness="1" CornerRadius="5">
            <StackPanel>
                <TextBlock Text="Help with this file" FontSize="13" FontWeight="SemiBold" Foreground="White"/>
                <TextBlock x:Name="FileHelpPath" FontFamily="Consolas" Foreground="White" TextTrimming="CharacterEllipsis" Margin="0,6,0,6"/>
                <TextBlock x:Name="FileHelpText" Foreground="White" TextWrapping="Wrap"/>
                <TextBlock Text="Read-only is cleared automatically when permitted. To check it manually: open file Properties and clear Read-only."
                           Foreground="#c9c9ce" TextWrapping="Wrap" Margin="0,6,0,0"/>
                <Button x:Name="ShowFileButton" Content="Show file in folder" HorizontalAlignment="Left" Margin="0,10,0,0"
                        Padding="12,7" Background="#29292f" Foreground="White" BorderBrush="#ffa64d" Cursor="Hand"/>
                <TextBlock x:Name="FileHelpError" Visibility="Collapsed" Foreground="#ffb28a" TextWrapping="Wrap" Margin="0,6,0,0"/>
            </StackPanel>
        </Border>
    </StackPanel>
</Window>
"@
    $pReader   = [System.Xml.XmlReader]::Create([System.IO.StringReader]$progressXaml)
    $progWin   = [Windows.Markup.XamlReader]::Load($pReader)
    # Same VR goggles icon as the dialog window.
    try {
        $iconSize2 = 32
        $iconCanvas2 = New-Object System.Windows.Controls.Canvas
        $iconCanvas2.Width  = $iconSize2
        $iconCanvas2.Height = $iconSize2
        $iconCanvas2.Background = [System.Windows.Media.Brushes]::Transparent

        $goggles2 = New-Object System.Windows.Shapes.Path
        $goggles2.Stroke = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#dd6600")
        $goggles2.StrokeThickness = 2.8
        $goggles2.Fill = [System.Windows.Media.Brushes]::Transparent
        $geom2 = [System.Windows.Media.Geometry]::Parse("M5,3 H27 Q30,3 30,6 V11 Q30,14 27,14 H21 Q19,14 18,12.5 L17,11 Q16,10 15,11 L14,12.5 Q13,14 11,14 H5 Q2,14 2,11 V6 Q2,3 5,3 Z")
        $goggles2.Data = $geom2
        [System.Windows.Controls.Canvas]::SetTop($goggles2, 7)
        $iconCanvas2.Children.Add($goggles2) | Out-Null

        $eyeColor2 = [System.Windows.Media.BrushConverter]::new().ConvertFromString("#dd6600")
        $eyeL2 = New-Object System.Windows.Shapes.Ellipse
        $eyeL2.Width = 4; $eyeL2.Height = 4; $eyeL2.Fill = $eyeColor2
        [System.Windows.Controls.Canvas]::SetLeft($eyeL2, 7);  [System.Windows.Controls.Canvas]::SetTop($eyeL2, 14)
        $iconCanvas2.Children.Add($eyeL2) | Out-Null

        $eyeR2 = New-Object System.Windows.Shapes.Ellipse
        $eyeR2.Width = 4; $eyeR2.Height = 4; $eyeR2.Fill = $eyeColor2
        [System.Windows.Controls.Canvas]::SetLeft($eyeR2, 21); [System.Windows.Controls.Canvas]::SetTop($eyeR2, 14)
        $iconCanvas2.Children.Add($eyeR2) | Out-Null

        $iconCanvas2.Measure([System.Windows.Size]::new($iconSize2, $iconSize2))
        $iconCanvas2.Arrange([System.Windows.Rect]::new(0, 0, $iconSize2, $iconSize2))

        $rtb2 = New-Object System.Windows.Media.Imaging.RenderTargetBitmap (
            $iconSize2, $iconSize2, 96, 96,
            [System.Windows.Media.PixelFormats]::Pbgra32
        )
        $rtb2.Render($iconCanvas2)
        $progWin.Icon = $rtb2
    } catch { }
    $progLabel = $progWin.FindName("ProgressLabel")
    $fileHelpPanel = $progWin.FindName('FileHelpPanel')
    $fileHelpPath = $progWin.FindName('FileHelpPath')
    $fileHelpText = $progWin.FindName('FileHelpText')
    $fileHelpError = $progWin.FindName('FileHelpError')
    $showFileButton = $progWin.FindName('ShowFileButton')
    $showFileButton.Add_Click({
        try { Show-UpdateBlockedFile; $fileHelpError.Visibility='Collapsed' }
        catch { $fileHelpError.Text='Could not open File Explorer. File: '+$script:updateBlockedPath; $fileHelpError.Visibility='Visible' }
    })
    if ($ClassicFallback) {
        $progWin.Title = 'PCVR Mods Hub Update (PowerShell)'
        $progWin.FindName('PowerShellHeading').Text = 'PowerShell updater'
    }

    $progWin.Add_Closed({ if (-not $updateDone) { $script:updateCancelled=$true } })
    $progWin.Show()
    $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{})
    if ($ClassicFallback) { Write-NativeUpdateEvent 'classic-visible' }
    }
    Write-UpdatePerformance 'hub_update' 'progress_window_rendered' $updaterStart
    if ($requestError) { throw $requestError }

    if ($ClassicFallback) { Write-NativeUpdateEvent 'classic-started' }
    $installDir = Resolve-UpdateDirectory $installDir
    $lockHash = [Security.Cryptography.SHA256]::Create()
    try { $lockKey = [BitConverter]::ToString($lockHash.ComputeHash([Text.Encoding]::UTF8.GetBytes($installDir.ToLowerInvariant()))).Replace('-', '') }
    finally { $lockHash.Dispose() }
    $updateMutex = [Threading.Mutex]::new($false, "Local\PCVRHubClassicUpdate_$lockKey")
    Test-UpdateCancellation
    while (-not $ownsUpdate) {
        try { $ownsUpdate = $updateMutex.WaitOne(50) }
        catch [Threading.AbandonedMutexException] { $ownsUpdate = $true }
        if (-not $ownsUpdate) {
            Write-NativeUpdateEvent 'another-update' 'An updater is already running for this Hub. This duplicate window will close.'
            if ($progWin) { $progWin.Close() }
            exit 0
        }
    }

    [void][IO.Directory]::CreateDirectory((ConvertTo-UpdateLongPath $tempWork))
    $script:updateTempCreated=$true
    $archivePath = $LocalZip
    $copyPermissionGranted = $false
    for ($archiveAttempt = 0; ; $archiveAttempt++) {
        $archivePrepared = $false
        try {
            if (-not $archivePath) {
                $downloadText = if ($archiveAttempt -eq 0) { "Downloading $latestVersion..." } else { "Downloading $latestVersion again with a different ZIP filename..." }
                Set-UpdatePhase 'download' $downloadText
                Write-Output "Downloading $latestVersion..."
                $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
                Write-UpdatePerformance 'hub_update_download' 'started' $phaseStart
                for ($attempt = 0; ; $attempt++) {
                    try {
                        Save-NativeRelease $downloadUrl $tempZip
                        break
                    } catch {
                        if ($attempt -ge 2 -or -not (Test-TransientUpdateDownloadError $_.Exception)) { throw }
                        Set-UpdatePhase 'download' 'Connection interrupted. Retrying the download...'
                        Start-Sleep -Milliseconds (150 * ($attempt + 1))
                    }
                }
                Write-UpdatePerformance 'hub_update_download' 'completed' $phaseStart
                $archivePath = $tempZip
            }

            Set-UpdatePhase 'extract' 'Extracting the release ZIP...'
            Write-Output 'Extracting the release ZIP...'
            $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
            Write-UpdatePerformance 'hub_update_extract' 'started' $phaseStart
            $script:updateArchive = $archivePath
            Expand-UpdateArchive $archivePath $tempExtract
            Write-UpdatePerformance 'hub_update_extract' 'completed' $phaseStart

            $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
            $extractedRoot = ConvertTo-UpdateLongPath ([IO.Path]::Combine($tempExtract, 'PCVR Mods Installer Hub'))
            foreach ($required in @('Start PCVR Mods Hub.bat', 'Core/Modules/Catalog.ps1', 'Core/Modules/Catalog.json', 'Core/Utils/pcvr-hub.exe')) {
                if (-not [IO.File]::Exists([IO.Path]::Combine($extractedRoot, $required.Replace('/', '\')))) {
                    throw 'The ZIP does not contain a complete Hub release.'
                }
            }
            $newVer = $latestVersion.TrimStart('v','V')
            try {
                $catalogText = [IO.File]::ReadAllText([IO.Path]::Combine($extractedRoot, 'Core\Modules\Catalog.json'))
                $catalog = ConvertFrom-Json -InputObject $catalogText -ErrorAction Stop
                if ($catalog.games -isnot [array]) { throw 'The games list is missing.' }
            } catch {
                throw 'The release ZIP contains an invalid Hub catalog. The installed files were kept.'
            }
            $archiveVersion = [IO.File]::ReadAllText([IO.Path]::Combine($extractedRoot, 'Core\version.txt')).Trim().TrimStart('v','V')
            if ($archiveVersion -cne $newVer) { throw 'The ZIP version does not match the selected Hub release.' }
            $exe = [IO.BinaryReader]::new([IO.File]::OpenRead([IO.Path]::Combine($extractedRoot, 'Core\Utils\pcvr-hub.exe')))
            try {
                if ($exe.BaseStream.Length -lt 64 -or $exe.ReadUInt16() -ne 0x5A4D) { throw 'The ZIP contains an invalid Hub executable.' }
                $exe.BaseStream.Position = 60
                $header = $exe.ReadUInt32()
                if ($header -gt ($exe.BaseStream.Length - 4)) { throw 'The ZIP contains an invalid Hub executable.' }
                $exe.BaseStream.Position = $header
                if ($exe.ReadUInt32() -ne 0x4550) { throw 'The ZIP contains an invalid Hub executable.' }
            } finally { $exe.Dispose() }
            Write-UpdatePerformance 'hub_update_validate' 'completed' $phaseStart
            $archivePrepared = $true

            if ($HubOwnerPid -gt 0) {
                $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
                $owner = Get-Process -Id $HubOwnerPid -ErrorAction SilentlyContinue
                if ($owner) {
                    try {
                        Close-UpdateHubProcess $owner
                    } finally { $owner.Dispose() }
                }
                Write-UpdatePerformance 'hub_update_wait_for_close' 'completed' $phaseStart
            }
            Close-OtherHubWindows

            # The Rust window can stop the prepared attempt until it permits the first
            # write to the Hub. A closed pipe also leaves the installed files untouched.
            if ($NativeProgress -and $NativeWorkId -and -not $copyPermissionGranted) {
                Write-NativeUpdateEvent 'ready'
                $permission = [Console]::ReadLine()
                Test-UpdateCancellation
                if ($permission -cne 'apply') {
                    $script:updateCancelled = $true
                    Write-NativeUpdateEvent 'cancelled' 'Update stopped before copying.'
                    exit 2
                }
                $copyPermissionGranted = $true
            }
            Set-UpdatePhase 'install' 'Installing files...'
            Write-Output 'Installing files...'
            $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
            Write-UpdatePerformance 'hub_update_copy' 'started' $phaseStart

            Install-UpdateFiles $extractedRoot $installDir
            if ($updateRuntimeDir) {
                # Other updater processes may already have removed this optional status file.
                try { [IO.File]::Delete((Join-Path $updateRuntimeDir 'pending-files.txt')) } catch { }
            }
            Write-UpdatePerformance 'hub_update_copy' 'completed' $phaseStart
            break
        } catch {
            Test-UpdateCancellation
            if ($LocalZip) { throw }
            $archiveFileError = Test-UpdateArchiveFileError $_.Exception
            if ($archiveAttempt -ge 1 -and (-not $archivePrepared -or $archiveFileError)) {
                $script:updateArchiveUnavailable = $true
                $failure = [IO.IOException]::new('The update ZIP is missing or unreadable after two download attempts. Check Windows Security > Protection history for a block; also check TEMP access and free space. The update could not be completed.', $_.Exception)
                $failure.Data['PCVRKind'] = 'archive-unavailable'
                throw $failure
            }
            if (-not $archiveFileError) { throw }
            $tempZip = Join-Path $tempWork ('PCVR-Mods-Hub-v' + $latestVersion.TrimStart('v','V') + '-' + [guid]::NewGuid().ToString('N') + '.zip')
            $tempExtract = Join-Path $tempWork 'extracted-retry'
            $archivePath = $null
            Write-Output 'The update ZIP is unavailable. Downloading it once more with a different filename...'
        }
    }

    # Step 5: Clean temp
    $updateDone = $true
    Set-UpdatePhase 'finish' 'Finishing the update...'
    if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
    $phaseStart = [Diagnostics.Stopwatch]::GetTimestamp()
    Remove-UpdateTemp

    # Remove update marker
    Remove-Item -LiteralPath $updateInfoFile -Force -ErrorAction SilentlyContinue
    Write-UpdatePerformance 'hub_update_cleanup' 'completed' $phaseStart

    # Point of no return: files are in place and the version is written. From
    # here on, the update has succeeded no matter what the relaunch does.
    Set-UpdatePhase 'restart' 'Done! Restarting...'
    Write-Output 'Done! Restarting...'
    Write-UpdatePerformance 'hub_update' 'restart_requested' $updaterStart
    if ($progWin) { $progWin.Dispatcher.Invoke([System.Windows.Threading.DispatcherPriority]::Background, [action]{}) }
    $restarted = Invoke-HubRelaunch
    try { $progWin.Close() } catch {}
    if ($restarted) {
        Write-UpdatePerformance 'hub_update' 'restart_confirmed' $updaterStart
        Write-NativeUpdateEvent 'complete'
    } elseif (($NativeProgress -or $ClassicFallback) -and -not $DirectFallback) {
        Write-UpdatePerformance 'hub_update' 'restart_failed' $updaterStart
        Write-NativeUpdateEvent 'error' 'The update is installed. Open the Hub again to finish.'
    } else {
        Write-UpdatePerformance 'hub_update' 'restart_failed' $updaterStart
        [System.Windows.MessageBox]::Show(
            "Update installed successfully, but the Hub could not be relaunched automatically.`n`nPlease start it again from the 'VR Mods Hub' desktop shortcut.",
            "Update Complete",
            [System.Windows.MessageBoxButton]::OK,
            [System.Windows.MessageBoxImage]::Information
        ) | Out-Null
    }
    exit 0
}
catch {
    $failure = $_.Exception
    if ($script:updateCancelled -or ($script:updateWindowOwner -and $script:updateWindowOwner.HasExited)) {
        $script:updateCancelled = $true
        Write-NativeUpdateEvent 'cancelled' 'Update stopped. Run the update again to finish.'
        exit 2
    }
    if ($script:updateArchiveUnavailable) { Remove-UpdateTemp }
    $failureStatus = Get-UpdateFailure $failure
    $errMsg = $failureStatus.Message
    if ($updateRuntimeDir) {
        try {
            [void][IO.Directory]::CreateDirectory($updateRuntimeDir)
            $log = (Get-Date -Format o) + [Environment]::NewLine + $failure.ToString()
            [IO.File]::WriteAllText((Join-Path $updateRuntimeDir 'last-update-error.txt'), $log.Substring(0, [Math]::Min($log.Length, 16384)))
        } catch { }
    }
    Write-UpdatePerformance 'hub_update' 'failed' $updaterStart
    try { $progWin.Close() } catch {}

    if ($NativeProgress -or $ClassicFallback) {
        if ($updateDone -and (Invoke-HubRelaunch)) {
            Write-NativeUpdateEvent 'complete'
            exit 0
        }
        $managedAttemptFailed = ($NativeProgress -or $ClassicFallback) -and $NativeWorkId
        # Keep the downloaded package and extracted new files for recovery.
        Write-NativeUpdateEvent $failureStatus.Event $errMsg
        if ($DirectFallback -and -not $headlessTest) {
            [System.Windows.MessageBox]::Show($errMsg, 'PCVR Mods Hub Update',
                [System.Windows.MessageBoxButton]::OK, [System.Windows.MessageBoxImage]::Warning) | Out-Null
        }
        exit 1
    }

    if ($updateDone) {
        # The update itself completed (new files in place, version written).
        # Only a post-install step hiccuped - restart the Hub and never report
        # this as a failed update.
        # Only say something if the Hub really did NOT come back. This branch
        # used to show the box unconditionally, so a completed update with a
        # working restart still told the user to start the Hub by hand.
        if (-not (Invoke-HubRelaunch)) {
            [System.Windows.MessageBox]::Show(
                "Update installed successfully, but the Hub could not be relaunched automatically.`n`nPlease start it again from the 'VR Mods Hub' desktop shortcut.",
                "Update Complete",
                [System.Windows.MessageBoxButton]::OK,
                [System.Windows.MessageBoxImage]::Information
            ) | Out-Null
        }
        exit 0
    }

    # Keep the new package available; no rollback or removal of placed files.
    Write-Error $errMsg -ErrorAction Continue
    [System.Windows.MessageBox]::Show(
        "Update failed:`n$errMsg`n`nYou can update manually at:`n$releaseUrl",
        "Update Error",
        [System.Windows.MessageBoxButton]::OK,
        [System.Windows.MessageBoxImage]::Warning
    ) | Out-Null
    exit 1
} finally {
    if ($script:updateCancelled -or $script:updateArchiveUnavailable) { Remove-UpdateTemp }
    if ($script:updateWindowOwner) { $script:updateWindowOwner.Dispose() }
    if ($ownsUpdate) { $updateMutex.ReleaseMutex() }
    if ($updateMutex) { $updateMutex.Dispose() }
    if ($managedAttemptFailed) {
        Start-NativeUpdateWindowCleanup
    } elseif ($NativeProgress -or $ClassicFallback) {
        Remove-NativeUpdateWindowCopy
    }
}
