function global:Start-ClassicLibraryRequest {
    param(
        [string]$Action, [string]$Folder, [scriptblock]$Completed,
        [int]$TimeoutSeconds = 60
    )
    $process = $null
    try {
        $exe = Join-Path $global:scriptDir 'Utils\pcvr-hub.exe'
        if (-not [IO.File]::Exists($exe)) { throw 'The native library reader is unavailable in this copy of the Hub.' }
        $cache = Get-HubRuntimeCacheRoot
        if (-not $cache) { throw 'The Hub library cache is unavailable.' }
        [void][IO.Directory]::CreateDirectory($cache)
        $output = Join-Path $cache ('classic-library-{0}.json' -f [Guid]::NewGuid().ToString('N'))
        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = $exe
        $start.Arguments = '--classic-library "{0}" {1}' -f $output,$Action
        if ($Folder) { $start.Arguments += ' "{0}"' -f ($Folder -replace '(\\+)$', '$1$1') }
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.EnvironmentVariables['PCVR_HUB_CORE'] = $global:scriptDir
        $process = [Diagnostics.Process]::Start($start)
        $timer = [Windows.Threading.DispatcherTimer]::new()
        $timer.Interval = [TimeSpan]::FromMilliseconds(80)
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $request = @{ Timer=$timer; Process=$process; Output=$output }
        $global:ClassicLibraryRequests.Add($request)
        $timer.Add_Tick({
            if (-not $process.HasExited -and $watch.Elapsed.TotalSeconds -lt $TimeoutSeconds) { return }
            $result = $null
            $failure = $null
            try {
                if (-not $process.HasExited) { throw 'The library reader took too long to respond.' }
                if ($process.ExitCode -ne 0 -or -not [IO.File]::Exists($output)) { throw 'The library reader could not finish.' }
                $result = [IO.File]::ReadAllText($output) | ConvertFrom-Json -ErrorAction Stop
                $failure = $result.error
            } catch {
                $failure = $_.Exception.Message
            } finally {
                Stop-ClassicLibraryRequest $request
            }
            & $Completed $result $failure
        }.GetNewClosure())
        $timer.Start()
    } catch {
        $failure = $_.Exception.Message
        if ($process) {
            if (-not $process.HasExited) { try { $process.Kill() } catch {} }
            $process.Dispose()
        }
        & $Completed $null $failure
    }
}

function global:Stop-ClassicLibraryRequest {
    param($Request)
    $Request.Timer.Stop()
    if (-not $Request.Process.HasExited) { try { $Request.Process.Kill() } catch {} }
    $Request.Process.Dispose()
    try { [IO.File]::Delete($Request.Output) } catch {}
    [void]$global:ClassicLibraryRequests.Remove($Request)
}

function global:Update-ClassicOwnedTiles {
    $view = $global:ClassicOwned
    if (-not $view.Toggle.IsChecked) {
        $view.Tiles.ItemsSource = $null
        $view.Tiles.Visibility = 'Collapsed'
        if (-not $view.Message) { $view.Status.Visibility = 'Collapsed' }
        return
    }
    if ($view.Busy -or -not $view.Report) { return }
    $catalog = @{}
    foreach ($game in $global:cardGameMap.Values) {
        if ($game.Id) { $catalog[[string]$game.Id] = $game }
    }
    $rows = foreach ($entry in $view.Report.games) {
        $game = $catalog[[string]$entry.id]
        if (-not $game -or $game.UntestedInstaller) { continue }
        $known = $global:gameStateMap[$game.Title]
        if ($known -and $known.Tag -in 'installed','vrinstalled','vrupdate') { continue }
        $stores = @($entry.stores | Where-Object { $_ })
        if ($entry.playnite) { $stores += 'Playnite' }
        [pscustomobject]@{ Game=$game; Title=$game.Title; Stores=($stores -join ' · ') }
    }
    $view.Tiles.ItemsSource = @($rows | Sort-Object Title)
    $view.Tiles.Visibility = if ($rows) { 'Visible' } else { 'Collapsed' }
    $view.Status.Text = if ($view.Message) { $view.Message } elseif ($rows) { '' } else { 'No matching uninstalled games were found in your libraries.' }
    $view.Status.Visibility = if ($view.Status.Text) { 'Visible' } else { 'Collapsed' }
}

function global:Read-ClassicOwnedLibrary {
    param([string]$Action = 'owned', [string]$Folder)
    $view = $global:ClassicOwned
    if ($view.Busy) { return }
    $view.Busy = $true
    $view.Message = $null
    $view.Status.Text = if ($Action -eq 'owned') { 'Reading your local game libraries…' } else { 'Importing your Playnite library…' }
    $view.Status.Visibility = 'Visible'
    Start-ClassicLibraryRequest -Action $Action -Folder $Folder -Completed {
        param($report, $failure)
        $view = $global:ClassicOwned
        $view.Busy = $false
        if ($failure) {
            $view.Message = "$failure"
            $view.Status.Text = $view.Message
            $view.Status.Visibility = 'Visible'
            return
        }
        $view.Report = $report
        if ($null -ne $report.imported) {
            $view.Message = "Imported $($report.imported) matching games from Playnite. Scan installed games to check their folders."
        }
        $view.Status.Text = [string]$view.Message
        $view.Status.Visibility = if ($view.Message) { 'Visible' } else { 'Collapsed' }
        Update-ClassicOwnedTiles
    }
}

$global:ClassicLibraryRequests = [Collections.Generic.List[hashtable]]::new()
$global:ClassicOwned = @{
    Toggle=$window.FindName('ClassicOwnedToggle')
    Status=$window.FindName('ClassicOwnedStatus')
    Tiles=$window.FindName('ClassicOwnedTiles')
    Busy=$false
    Report=$null
    Message=$null
}
$global:ClassicOwned.Toggle.Add_Checked({
    if ($global:ClassicOwned.Report) { Update-ClassicOwnedTiles }
    else { Read-ClassicOwnedLibrary }
})
$global:ClassicOwned.Toggle.Add_Unchecked({ Update-ClassicOwnedTiles })
$global:ClassicOwned.Tiles.AddHandler([Windows.Controls.Button]::ClickEvent, [Windows.RoutedEventHandler]{
    param($sender, $eventArgs)
    $game = $eventArgs.OriginalSource.Tag
    if ($game -and $game.Id) { Open-DiscoverDetailFromList -Game $game }
})
$classicOwnedMenu = $window.FindName('ClassicOwnedMenu')
$classicOwnedMenu.Add_Click({
    param($sender, $eventArgs)
    $sender.ContextMenu.PlacementTarget = $sender
    $sender.ContextMenu.Placement = 'Bottom'
    $sender.ContextMenu.IsOpen = $true
})
$classicOwnedMenu.ContextMenu.Items[0].Add_Click({ Read-ClassicOwnedLibrary -Action 'playnite' })
$classicOwnedMenu.ContextMenu.Items[1].Add_Click({
    Add-Type -AssemblyName System.Windows.Forms
    $picker = [Windows.Forms.FolderBrowserDialog]::new()
    try {
        $picker.Description = 'Select the Playnite library or portable Playnite folder.'
        $picker.ShowNewFolderButton = $false
        if ($picker.ShowDialog() -eq 'OK') {
            Read-ClassicOwnedLibrary -Action 'playnite-folder' -Folder $picker.SelectedPath
        }
    } finally { $picker.Dispose() }
})
$classicOwnedMenu.ContextMenu.Items[3].Add_Click({ Read-ClassicOwnedLibrary })
$window.Add_Closed({
    foreach ($request in @($global:ClassicLibraryRequests.ToArray())) { Stop-ClassicLibraryRequest $request }
})
