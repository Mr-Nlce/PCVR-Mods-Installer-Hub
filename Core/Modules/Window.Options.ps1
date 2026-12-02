# Settings use the same durable keys as the native Hub wherever the features match.
$global:ClassicOptionsHost = $window.FindName('ClassicOptionsHost')
$savedSize = ([string](Get-HubSetting -Key 'optionsPageSize' -Default 'M')).ToUpperInvariant()
$savedWheel = 150
try { $savedWheel = [int](Get-HubSetting -Key 'mouseWheelSpeed' -Default 150) } catch { }
$global:ClassicOptions = @{
    ModuleDirectory = (Join-Path $scriptDir 'Modules')
    Size = if ($savedSize -in 'S','M','L') { $savedSize } else { 'M' }
    Wheel = [Math]::Max(50, [Math]::Min(300, $savedWheel))
    View = $null
    SizeButtons = @{}
    Updating = $false
    FrameLog = $null
    FrameHandler = $null
    WheelStart = [long]0
}

function global:Get-ClassicOptionSize {
    param([string]$View)
    switch ($View) {
        'List' {
            switch ($global:SCALE) { 1.5 { 'M' }; 2.0 { 'L' }; default { 'S' } }
        }
        'Library' { $global:LibrarySize }
        'Explore' { $global:ExploreSize }
        'Detail' { $global:DetailSize }
        'Options' { $global:ClassicOptions.Size }
    }
}

function global:Sync-ClassicOptionSizes {
    if (-not $global:ClassicOptions.View) { return }
    $options = $global:ClassicOptions
    $options.Updating = $true
    try {
        foreach ($view in $options.SizeButtons.Keys) {
            $size = Get-ClassicOptionSize $view
            foreach ($button in $options.SizeButtons[$view]) {
                $button.IsChecked = ($button.Tag.Key -eq $size)
            }
        }
    } finally { $options.Updating = $false }
}

function global:Set-ClassicOptionsSize {
    param([ValidateSet('S','M','L')][string]$Size)
    $options = $global:ClassicOptions
    if ($options.Size -ne $Size) {
        $options.Size = $Size
        Set-HubSetting -Key 'optionsPageSize' -Value $Size
    }
    if ($options.View) {
        $section = $options.Nav.SelectedItem
        $scale = @{ S = 0.88; M = 1.0; L = 1.20 }[$Size]
        $options.View.LayoutTransform = [System.Windows.Media.ScaleTransform]::new($scale, $scale)
        $options.View.UpdateLayout()
        if ($section) { Move-ClassicOptionsSection $section }
    }
    Sync-ClassicOptionSizes
    Sync-ScaleButtonsToMode
}

function global:Move-ClassicOptionsSection {
    param($Item)
    $options = $global:ClassicOptions
    $section = $options.View.FindName([string]$Item.Tag)
    $point = $section.TranslatePoint([System.Windows.Point]::new(0,0), $options.Body)
    $options.Scroll.ScrollToVerticalOffset($point.Y)
}

function global:Update-ClassicOptionsSection {
    $options = $global:ClassicOptions
    if ($options.Scroll.ViewportHeight -le 0) { return }
    $last = $options.View.FindName('OptionKeyboard')
    $options.View.FindName('OptionFooter').Height = [Math]::Max(0, $options.Scroll.ViewportHeight - $last.ActualHeight - 12)
    $active = $options.Nav.Items[0]
    foreach ($item in $options.Nav.Items) {
        $section = $options.View.FindName([string]$item.Tag)
        $offset = $section.TranslatePoint([System.Windows.Point]::new(0,0), $options.Body).Y
        if ($offset -le $options.Scroll.VerticalOffset + 12) { $active = $item }
    }
    if ($options.Nav.SelectedItem -ne $active) {
        $options.Updating = $true
        try { $options.Nav.SelectedItem = $active } finally { $options.Updating = $false }
    }
}

function global:Set-ClassicFrameRecording {
    param([bool]$Enabled)
    $options = $global:ClassicOptions
    $errorText = $options.View.FindName('OptionLogError')
    $errorText.Text = ''
    if (-not $Enabled) {
        if ($options.FrameHandler) {
            [System.Windows.Media.CompositionTarget]::remove_Rendering($options.FrameHandler)
            $options.FrameHandler = $null
            $options.FrameLog.SetRecording($false)
        }
        return
    }
    if ($options.FrameHandler) { return }
    try {
        if (-not $options.FrameLog) {
            if (-not ('PcvrHub.ClassicFrameLog' -as [type])) {
                Add-Type -Path (Join-Path $options.ModuleDirectory 'ClassicFrameLog.cs') -ErrorAction Stop
            }
            if (-not $global:HubPerformanceLog.Path) { throw 'The performance log directory is unavailable.' }
            $options.FrameLog = [PcvrHub.ClassicFrameLog]::new((Split-Path -LiteralPath $global:HubPerformanceLog.Path))
        }
        $options.WheelStart = [long]0
        $options.FrameLog.SetRecording($true)
        $options.FrameHandler = [System.EventHandler]{
            param($sender, $eventArgs)
            if (-not $global:window.IsVisible -or $global:window.WindowState -eq 'Minimized') { return }
            $capture = $global:ClassicOptions
            $capture.FrameLog.RecordFrame((Get-CurrentView).ToLowerInvariant(), $eventArgs.RenderingTime.TotalMilliseconds, $capture.WheelStart)
            $capture.WheelStart = [long]0
        }
        [System.Windows.Media.CompositionTarget]::add_Rendering($options.FrameHandler)
    } catch {
        $options.View.FindName('OptionRecordFrames').IsChecked = $false
        $errorText.Text = "Could not start recording. $($_.Exception.Message)"
    }
}

function global:Get-ClassicWheelDelta {
    param([int]$Units, [int]$Lines, [double]$Viewport, [int]$Percent)
    $step = if ($Lines -lt 0) { $Viewport } else { $Lines * 16.0 }
    return ($Units / 120.0) * $step * ($Percent / 100.0)
}

function global:Add-ClassicWheelControl {
    param([System.Windows.Controls.ScrollViewer]$Scroll)
    if (-not $Scroll) { return }
    $Scroll.Add_PreviewMouseWheel({
        param($viewer, $e)
        if ($e.Handled -or -not $viewer.IsMouseOver -or $viewer.ScrollableHeight -le 0) { return }
        if ($global:menuOverlay.IsVisible -or [System.Windows.Input.Keyboard]::Modifiers -ne 'None') { return }
        # A nested scroller keeps its own wheel input, including game carousels.
        $source = $e.OriginalSource
        while ($source -and $source -ne $viewer) {
            if ($source -is [System.Windows.Controls.ScrollViewer]) { return }
            if ($source -is [System.Windows.Media.Visual]) {
                $source = [System.Windows.Media.VisualTreeHelper]::GetParent($source)
            } else {
                $source = [System.Windows.LogicalTreeHelper]::GetParent($source)
            }
        }
        $options = $global:ClassicOptions
        $delta = Get-ClassicWheelDelta $e.Delta ([System.Windows.SystemParameters]::WheelScrollLines) $viewer.ViewportHeight $options.Wheel
        $next = [Math]::Max(0, [Math]::Min($viewer.ScrollableHeight, $viewer.VerticalOffset - $delta))
        if ($next -eq $viewer.VerticalOffset) { return }
        if ($options.FrameHandler -and -not $options.WheelStart) {
            $options.WheelStart = [Diagnostics.Stopwatch]::GetTimestamp()
        }
        $viewer.ScrollToVerticalOffset($next)
        $e.Handled = $true
    })
}

function global:Initialize-ClassicOptionsPage {
    $options = $global:ClassicOptions
    $path = Join-Path $options.ModuleDirectory 'Window.Options.xaml'
    $view = [System.Windows.Markup.XamlReader]::Parse([IO.File]::ReadAllText($path))
    $options.View = $view
    $options.Nav = $view.FindName('OptionNav')
    $options.Scroll = $view.FindName('OptionScroll')
    $options.Body = $view.FindName('OptionBody')
    $sizes = $view.FindName('OptionSizes')
    $options.SavedWheel = $options.Wheel
    $options.WheelTimer = [System.Windows.Threading.DispatcherTimer]::new()
    $options.WheelTimer.Interval = [TimeSpan]::FromMilliseconds(300)
    $options.WheelTimer.Add_Tick({ Save-ClassicWheelSpeed })

    $rows = [ordered]@{ List = 'Mod list'; Library = 'Game library'; Explore = 'Explore'; Detail = 'Detail text'; Options = 'Options & help' }
    foreach ($key in $rows.Keys) {
        $row = $sizes.RowDefinitions.Count
        $sizes.RowDefinitions.Add([System.Windows.Controls.RowDefinition]::new())
        $label = [System.Windows.Controls.TextBlock]::new()
        $label.Text = $rows[$key]
        $label.VerticalAlignment = 'Center'
        [System.Windows.Controls.Grid]::SetRow($label, $row)
        [void]$sizes.Children.Add($label)
        $group = [System.Windows.Controls.StackPanel]::new()
        $group.Orientation = 'Horizontal'
        [System.Windows.Controls.Grid]::SetRow($group, $row)
        [System.Windows.Controls.Grid]::SetColumn($group, 1)
        [void]$sizes.Children.Add($group)
        $options.SizeButtons[$key] = @()
        foreach ($size in 'S','M','L') {
            $button = [System.Windows.Controls.RadioButton]::new()
            $button.Content = $size
            $button.Tag = @{ View = $key; Key = $size }
            $button.GroupName = "pcvr-option-size-$key"
            $button.Foreground = [System.Windows.Media.Brushes]::White
            $button.Margin = [System.Windows.Thickness]::new(6, 6, 0, 6)
            $button.Add_Checked({
                if ($global:ClassicOptions.Updating) { return }
                $key = $this.Tag.Key
                switch ($this.Tag.View) {
                    'Options' { Set-ClassicOptionsSize $key }
                    'List' {
                        $scale = @{ S = 1.0; M = 1.5; L = 2.0 }[$key]
                        Apply-Scale $scale ($global:window.FindName(('Scale{0}' -f $key)))
                    }
                    'Library' { Apply-LibrarySize $key }
                    'Explore' { Apply-ExploreSize $key }
                    'Detail' { Apply-DetailSize $key }
                }
                Sync-ScaleButtonsToMode
            })
            [void]$group.Children.Add($button)
            $options.SizeButtons[$key] += $button
        }
    }

    $options.Nav.SelectedIndex = 0
    $options.Nav.Add_SelectionChanged({
        if (-not $global:ClassicOptions.Updating -and $this.SelectedItem) { Move-ClassicOptionsSection $this.SelectedItem }
    })
    $options.Scroll.Add_ScrollChanged({ Update-ClassicOptionsSection })
    $view.FindName('OptionBack').Add_Click({ Close-ClassicOptionsPage })
    $view.FindName('OptionRecordFrames').Add_Checked({ Set-ClassicFrameRecording $true })
    $view.FindName('OptionRecordFrames').Add_Unchecked({ Set-ClassicFrameRecording $false })
    $view.FindName('OptionOpenLogs').Add_Click({
        if ($global:HubPerformanceLog.Path) {
            $folder = Split-Path -LiteralPath $global:HubPerformanceLog.Path
            Start-Process explorer.exe -ArgumentList ('"{0}"' -f $folder)
        } else {
            $global:ClassicOptions.View.FindName('OptionLogError').Text = 'The performance log directory is unavailable.'
        }
    })
    $view.FindName('OptionWheel').Value = $options.Wheel
    $view.FindName('OptionWheelValue').Text = "$($options.Wheel)%"
    $view.FindName('OptionWheel').Add_ValueChanged({
        $options = $global:ClassicOptions
        $options.Wheel = [int]$this.Value
        $options.View.FindName('OptionWheelValue').Text = "$($options.Wheel)%"
        $options.WheelTimer.Stop()
        $options.WheelTimer.Start()
    })
    $view.FindName('OptionStartView').Add_SelectionChanged({
        if (-not $global:ClassicOptions.Updating -and $this.SelectedItem) {
            Set-HubSetting -Key 'startView' -Value ([string]$this.SelectedItem.Tag)
        }
    })
    $view.FindName('OptionTileStyle').Add_SelectionChanged({
        if ($global:ClassicOptions.Updating -or -not $this.SelectedItem) { return }
        if ([string]$this.SelectedItem.Tag -ne $global:hubStyle) { Switch-HubStyle }
    })
    $view.FindName('OptionDesktopShortcut').Add_Click({
        $enabled = [bool]$this.IsChecked
        Set-HubSetting -Key 'desktopShortcut' -Value $enabled
        [void](Set-HubDesktopShortcut -Enabled $enabled)
        Update-HubShortcutMenuItem
    })
    $view.FindName('OptionScanOnStartup').Add_Click({
        Set-HubSetting -Key 'checkOnStartup' -Value ([bool]$this.IsChecked)
        Update-CheckOnStartupVisualState
    })
    $view.FindName('OptionHideRom').Add_Click({
        Set-HubSetting -Key 'hideRomGames' -Value ([bool]$this.IsChecked)
        $global:HideRomGames = [bool]$this.IsChecked
        Apply-Filter
    })
    $view.FindName('OptionHideRecent').Add_Click({
        Set-HubSetting -Key 'recentlyPlayedHidden' -Value ([bool]$this.IsChecked)
        Build-RecentlyPlayed
    })
    $view.FindName('OptionHideUntested').Add_Click({
        Set-HubSetting -Key 'untestedInstallersHidden' -Value ([bool]$this.IsChecked)
        Apply-Filter
    })
    Add-ClassicWheelControl $options.Scroll
    [void]$global:ClassicOptionsHost.Children.Add($view)
}

function global:Save-ClassicWheelSpeed {
    $options = $global:ClassicOptions
    if (-not $options.WheelTimer) { return }
    $options.WheelTimer.Stop()
    if ($options.SavedWheel -ne $options.Wheel) {
        Set-HubSetting -Key 'mouseWheelSpeed' -Value $options.Wheel
        $options.SavedWheel = $options.Wheel
    }
}

function global:Open-ClassicOptionsPage {
    $begin = [Diagnostics.Stopwatch]::GetTimestamp()
    if (-not $global:ClassicOptions.View) { Initialize-ClassicOptionsPage }
    $options = $global:ClassicOptions
    $view = $options.View
    $view.FindName('OptionHubVersion').Text = "Installed $HUB_VERSION"
    $view.FindName('OptionDesktopShortcut').IsChecked = Get-HubShortcutFlag
    $view.FindName('OptionScanOnStartup').IsChecked = Get-CheckOnStartupFlag
    $view.FindName('OptionHideRom').IsChecked = [bool]$global:HideRomGames
    $view.FindName('OptionHideRecent').IsChecked = [bool](Get-HubSetting -Key 'recentlyPlayedHidden' -Default $false)
    $view.FindName('OptionHideUntested').IsChecked = [bool](Get-HubSetting -Key 'untestedInstallersHidden' -Default $false)
    $options.Updating = $true
    try {
        $start = [string](Get-HubSetting -Key 'startView' -Default 'LIST')
        $picker = $view.FindName('OptionStartView')
        $picker.SelectedItem = $picker.Items | Where-Object Tag -eq $start | Select-Object -First 1
        $tiles = $view.FindName('OptionTileStyle')
        $tiles.SelectedItem = $tiles.Items | Where-Object Tag -eq $global:hubStyle | Select-Object -First 1
        $tiles.IsEnabled = -not [bool]$global:ScanInProgress
    } finally { $options.Updating = $false }
    $global:ClassicOptionsHost.Visibility = 'Visible'
    Set-ClassicOptionsSize $options.Size
    $options.Scroll.Focus() | Out-Null
    [void]$global:window.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::ContextIdle, [action]{
        if ($global:ClassicOptionsHost.IsVisible) {
            Write-PCVRPerformance -Log $global:HubPerformanceLog -Area options_open -Event paint -ElapsedMs (Get-PCVRPerformanceMs $begin)
        }
    }.GetNewClosure())
}

function global:Close-ClassicOptionsPage {
    Save-ClassicWheelSpeed
    $global:ClassicOptionsHost.Visibility = 'Collapsed'
    Sync-ScaleButtonsToMode
}

$miOptions = $window.FindName('MiOptions')
$miOptions.Add_MouseEnter($menuItemEnter)
$miOptions.Add_MouseLeave($menuItemLeave)
$miOptions.Add_MouseLeftButtonUp({
    param($sender, $e)
    $e.Handled = $true
    Close-HubMenu
    Open-ClassicOptionsPage
})
$window.Add_PreviewKeyDown({
    param($sender, $e)
    if ($global:ClassicOptionsHost.IsVisible -and $e.Key -eq 'Escape') {
        Close-ClassicOptionsPage
        $e.Handled = $true
    }
})
$window.Add_Closed({
    Save-ClassicWheelSpeed
    if ($global:ClassicOptions.FrameHandler) { Set-ClassicFrameRecording $false }
    if ($global:ClassicOptions.FrameLog) { $global:ClassicOptions.FrameLog.Dispose() }
})
foreach ($name in 'ListScroll','DiscoverTilesScroll','DiscoverOverviewScroll','DiscoverDetailScroll') {
    Add-ClassicWheelControl ($window.FindName($name))
}
foreach ($name in 'DiscoverBtn','SearchBox','CheckInstalledBtn','HeaderBackBtn') {
    $window.FindName($name).Add_PreviewMouseDown({
        if ($global:ClassicOptionsHost.IsVisible) { Close-ClassicOptionsPage }
    })
}
