function Test-GTAVXRSuiteRunning {
    $mutex = $null
    try {
        return [Threading.Mutex]::TryOpenExisting('Local\GTAVXR_Suite2', [ref]$mutex)
    } catch [UnauthorizedAccessException] {
        return $true
    } finally {
        if ($mutex) { $mutex.Dispose() }
    }
}

function Test-GTAVXRSuiteExecutable([string]$Path) {
    try {
        $stream = [IO.File]::OpenRead($Path)
        try {
            $reader = [IO.BinaryReader]::new($stream)
            if ($reader.ReadUInt16() -ne 0x5A4D) { return $false }
            $stream.Position = 60
            $stream.Position = $reader.ReadUInt32()
            return ($reader.ReadUInt32() -eq 0x4550 -and $reader.ReadUInt16() -eq 0x8664)
        } finally { $stream.Dispose() }
    } catch { return $false }
}

function Get-GTAVXRInstalledSuite {
    param([string[]]$BaseFiles, [string]$PatchedGame, [string]$ExpectedVersion)

    $homeFolder = Join-Path $env:LOCALAPPDATA 'GTAVXR'
    $library = Join-Path $homeFolder 'Suite'
    $locator = Join-Path $homeFolder 'suite-location.json'
    if ([IO.File]::Exists($locator)) {
        $library = (Get-Content -LiteralPath $locator -Raw | ConvertFrom-Json).path
        if (-not $library -or -not [IO.Path]::IsPathRooted($library)) { throw 'GTAVXR Suite data location is invalid. Locate the existing library in the Suite.' }
    }
    $stateFile = Join-Path $library 'game/state.json'
    if (-not [IO.File]::Exists($stateFile)) { throw 'No finished GTAVXR install was found. In the Suite, choose Install GTAVXR and wait for completion.' }
    $gameState = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
    if ($gameState.version -notmatch '^gtavxr-(\d+)-(\d+)-(\d+)$' -or -not $gameState.game_dir -or -not [IO.Path]::IsPathRooted($gameState.game_dir)) {
        throw 'The GTAVXR Suite has no complete installation for its selected GTA V folder.'
    }
    $version = '{0}.{1}.{2}' -f $Matches[1], $Matches[2], $Matches[3]
    if ($ExpectedVersion -and $version -ne $ExpectedVersion) {
        throw "The Suite still reports GTAVXR $version. Click Update GTAVXR and wait for $ExpectedVersion to finish."
    }
    $receiptPath = Join-Path $library "embedded/$($gameState.version).json"
    if (-not [IO.File]::Exists($receiptPath)) { throw 'The Suite has not recorded a completed GTAVXR installation.' }
    $receipt = Get-Content -LiteralPath $receiptPath -Raw | ConvertFrom-Json
    $game = [IO.Path]::GetFullPath($gameState.game_dir).TrimEnd('\','/')
    if (-not $receipt.game -or [IO.Path]::GetFullPath($receipt.game).TrimEnd('\','/') -ine $game) {
        throw 'The Suite receipt points to a different GTA V folder. Check Settings > Game in the Suite.'
    }
    $runtime = Join-Path $library "runtime/$($gameState.version)"
    $paths = @($stateFile, $receiptPath, (Join-Path $game $PatchedGame)) + @(
        'GTAVXRHost.dll', 'gtavxr_native_openxr.dll', 'openxr_loader.dll' | ForEach-Object { Join-Path $runtime $_ }
    )
    $required = $paths + @($BaseFiles | ForEach-Object { Join-Path $game $_ })
    $missing = @($required | Where-Object { -not [IO.File]::Exists($_) })
    if ($missing.Count) { throw ('GTAVXR setup is incomplete. Check the Suite and game folders. Missing: ' + ($missing -join ', ')) }

    return [pscustomobject]@{ Game = $game; Version = $version; Paths = $paths }
}
