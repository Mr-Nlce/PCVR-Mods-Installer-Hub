. (Join-Path $PSScriptRoot 'PublisherInteractiveVRSetup.ps1')
. (Join-Path $PSScriptRoot 'PublisherGameHandoff.ps1')
. (Join-Path $PSScriptRoot 'HubState.ps1')
. (Join-Path $PSScriptRoot 'InstallerTestReport.ps1')
. (Join-Path $PSScriptRoot 'NumberedPublisherSetup.ps1')
. (Join-Path $PSScriptRoot 'LibertyCityVRProof.ps1')

function global:Invoke-PCVRLateProgram {
    param([string]$App,[string]$Arguments,[string]$WorkingDirectory,[string]$LogDirectory,[switch]$Elevated,[scriptblock]$StartProgram=$null)
    if (-not $WorkingDirectory) { $WorkingDirectory=[IO.Path]::GetDirectoryName($App) }
    if (-not $LogDirectory) { $LogDirectory=[IO.Path]::GetTempPath() }
    $output=Join-Path $LogDirectory ('publisher-'+[guid]::NewGuid().ToString('N')+'.out')
    $errorFile=$output+'.err'
    # Start-Process expands working/log paths as wildcards. Keep all native
    # paths literal and drain both output streams before checking the exit.
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$App;$start.Arguments=$Arguments;$start.WorkingDirectory=$WorkingDirectory
    $start.UseShellExecute=[bool]$Elevated
    if($Elevated){$start.Verb='RunAs'}else{$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true}
    try{$p=if($StartProgram){& $StartProgram $start}else{[Diagnostics.Process]::Start($start)}}catch{
        $exception=$_.Exception;$elevation=$false
        while($exception){if($exception -is [ComponentModel.Win32Exception] -and $exception.NativeErrorCode -eq 740){$elevation=$true;break};$exception=$exception.InnerException}
        if(-not $Elevated -and $elevation -and [IO.Path]::DirectorySeparatorChar -eq '\'){
            Write-Host '  The publisher requires administrator permission. Confirm the Windows UAC prompt to continue.' -ForegroundColor Yellow
            $start.RedirectStandardOutput=$false;$start.RedirectStandardError=$false
            $start.UseShellExecute=$true;$start.Verb='RunAs'
            $p=if($StartProgram){& $StartProgram $start}else{[Diagnostics.Process]::Start($start)}
        }else{throw}
    }
    if($null -eq $p){throw 'The publisher program could not be started.'}
    try{
        $stdout=$null;$stderr=$null
        if(-not $start.UseShellExecute){$stdout=$p.StandardOutput.ReadToEndAsync();$stderr=$p.StandardError.ReadToEndAsync()}
        $p.WaitForExit();$code=$p.ExitCode
        if($stdout){[IO.File]::WriteAllText($output,$stdout.GetAwaiter().GetResult())}
        if($stderr){[IO.File]::WriteAllText($errorFile,$stderr.GetAwaiter().GetResult())}
    }finally{$p.Dispose()}
    foreach($file in @($output,$errorFile)) {
        if ([IO.File]::Exists($file)) { foreach($line in [IO.File]::ReadAllLines($file)) { if($line){Write-Host $line} } }
    }
    if ($code -ne 0) { throw "Publisher program exited with code $code. Review the output, then retry or supply the current official package." }
}

function global:Get-PCVRLateInstallerFileGroups($Profile) {
    if ($Profile.Id -eq 'blood-dragon-vr') {
        # Publisher defaults work without the personal INI or prompt file;
        # its menu also has built-in font fallbacks. Copy the entire kit,
        # but only the VR hook and OpenXR loader block setup completion.
        return @('bin\version.dll|bin\dinput8.dll','bin\openxr_loader.dll')
    }
    return @($Profile.VrInstallEvidence | Where-Object { $_ -ne '.pcvrhub_version' })
}

function global:Get-PCVRLateRequired($Profile,[string]$Root) {
    $paths=@()
    foreach($group in @(Get-PCVRLateInstallerFileGroups $Profile)) {
        $found=@($group -split '\|'|ForEach-Object {Join-Path $Root $_}|Where-Object {[IO.File]::Exists($_)})
        if(-not $found.Count){throw ('Required VR file is missing: '+$group)}
        $paths+=$found[0]
    }
    return $paths
}

function global:Get-PCVRLatePackage($Profile,[string]$Work) {
    # A dragged original EXE or ISO belongs to game selection, never ZIP selection.
    $inputPath=Get-PCVRRecoveryInput
    $isZip=$inputPath -and [IO.File]::Exists($inputPath) -and [IO.Path]::GetExtension($inputPath) -ieq '.zip'
    if($inputPath -and -not $isZip){[void](Set-PCVRRecoveryInput '')}
    try { return Get-PCVRPublisherZip $Profile $Work }
    finally { if($inputPath -and -not $isZip){[void](Set-PCVRRecoveryInput $inputPath)} }
}

function global:ConvertTo-PCVRLateFileSystemPath([string]$Path) {
    $full=[IO.Path]::GetFullPath($Path)
    if([IO.Path]::DirectorySeparatorChar -ne '\' -or $full.StartsWith('\\?\')){return $full}
    if($full.StartsWith('\\')){return '\\?\UNC\'+$full.Substring(2)}
    return '\\?\'+$full
}

function global:Install-PCVRLatePayload($Profile,[string]$Stage,[string]$Root) {
    # Publisher kits include deeply nested licenses. Windows PowerShell 5
    # needs extended paths for enumeration and copying beyond MAX_PATH.
    $Stage=ConvertTo-PCVRLateFileSystemPath $Stage
    $Root=ConvertTo-PCVRLateFileSystemPath $Root
    $manifest=[IO.Path]::Combine($Root,('.pcvrhub_'+$Profile.Id+'_ownership.csv'))
    $old=@{}
    if([IO.File]::Exists($manifest)){foreach($row in ([IO.File]::ReadAllText($manifest)|ConvertFrom-Csv)){$old[(Assert-PCVROwnedRelativePath $row.RelativePath)]=$row}}
    $keep=@('thiefgoldvr.ini','cam.cfg','cam_ext.cfg','cam_mod.ini','install.cfg','lg.ini','DARK.CFG','alsoft.ini','imgui.ini')
    $rows=[Collections.Generic.List[object]]::new()
    $files=@(Get-ChildItem -LiteralPath $Stage -File -Recurse -Force)
    $number=0
    try{foreach($file in $files){
        $relative=$file.FullName.Substring($Stage.TrimEnd([char[]]'\/').Length+1)
        if($file.Name -ieq 'AGENTS.md' -or $relative -match '(^|[\\/])\.git[^\\/]*([\\/]|$)'){continue}
        $relative=Assert-PCVROwnedRelativePath $relative
        $target=[IO.Path]::Combine($Root,$relative.Replace('\',[IO.Path]::DirectorySeparatorChar))
        if($keep -contains $relative -and [IO.File]::Exists($target)){if($old[$relative]){$rows.Add($old[$relative])};continue}
        $number++;Write-Progress -Activity 'Installing publisher VR files' -Status ($number.ToString()+' / '+$files.Count) -PercentComplete ([int](100*$number/[Math]::Max(1,$files.Count)))
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy($file.FullName,$target,$true)
        $rows.Add([pscustomobject]@{RelativePath=$relative;HadOriginal=$false;InstalledSha256=(Get-PCVRLateFileHash $target)})
    }}finally{Write-Progress -Activity 'Installing publisher VR files' -Completed}
    $names=@($rows|ForEach-Object RelativePath)
    foreach($row in $old.Values){
        $target=[IO.Path]::Combine($Root,$row.RelativePath.Replace('\',[IO.Path]::DirectorySeparatorChar))
        if($names -notcontains $row.RelativePath -and [IO.File]::Exists($target)){
            if($row.InstalledSha256 -eq (Get-PCVRLateFileHash $target)){[IO.File]::Delete($target)}else{$rows.Add($row)}
        }
    }
    [IO.File]::WriteAllLines($manifest,([string[]]@($rows|ConvertTo-Csv -NoTypeInformation)),[Text.UTF8Encoding]::new($true))
}

function global:Get-PCVRLateFileHash([string]$Path){
    $stream=[IO.File]::OpenRead($Path);$sha=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose();$sha.Dispose()}
}

function global:Remove-PCVRLatePayload([string]$Root,[string]$Id){
    $rootPath=ConvertTo-PCVRLateFileSystemPath $Root
    $manifest=[IO.Path]::Combine($rootPath,('.pcvrhub_'+$Id+'_ownership.csv'))
    if(-not [IO.File]::Exists($manifest)){throw 'No Hub-owned program record was found. Locate the original installation or remove it with its publisher.'}
    foreach($row in ([IO.File]::ReadAllText($manifest)|ConvertFrom-Csv)){
        $relative=Assert-PCVROwnedRelativePath $row.RelativePath
        $target=[IO.Path]::Combine($rootPath,$relative.Replace('\',[IO.Path]::DirectorySeparatorChar))
        if([string]$row.HadOriginal -eq 'True'){throw 'This program record contains an original-file backup; use its original publisher to restore it.'}
        if([IO.File]::Exists($target) -and $row.InstalledSha256 -eq (Get-PCVRLateFileHash $target)){[IO.File]::Delete($target)}
    }
    [IO.File]::Delete($manifest)
}

function global:Find-PCVRLatePayload([string]$Root,[string]$Anchor){
    $Anchor=$Anchor.Replace('\',[IO.Path]::DirectorySeparatorChar).Replace('/',[IO.Path]::DirectorySeparatorChar)
    $files=@(Get-ChildItem -LiteralPath (ConvertTo-PCVRLateFileSystemPath $Root) -File -Recurse -Filter ([IO.Path]::GetFileName($Anchor)))
    foreach($file in $files){if($file.FullName.EndsWith(([string][IO.Path]::DirectorySeparatorChar)+$Anchor,[StringComparison]::OrdinalIgnoreCase)){
        $path=$file.FullName.Substring(0,$file.FullName.Length-$Anchor.Length-1)
        if($path.StartsWith('\\?\UNC\')){return '\\'+$path.Substring(8)}
        if($path.StartsWith('\\?\')){return $path.Substring(4)}
        return $path
    }}
    throw ('Publisher package is missing required file '+$Anchor)
}

function global:Get-PCVRDarkwatchBackend([string]$Root) {
    return @{App=(Join-Path $Root 'bundle\payload\python\python.exe');Args=('-B "'+(Join-Path $Root 'setup\launcher_install_backend.py')+'" --package "'+$Root+'" --install-root "'+(Join-Path $Root 'State')+'" ')}
}

function global:Install-PCVRDarkwatchTextures([string]$Root,[string]$Work) {
    Write-Host '  Optional HD textures: five parts, about 4.8 GiB download and 8.8 GiB unpacked.'
    Write-Host '  [1] Keep original textures (default)  [2] Download HD textures  [3] Use an existing .zip.001 set'
    do {$choice=([string](Read-Host 'Texture choice [1]')).Trim()}until($choice -in @('','1','2','3'))
    if($choice -in @('','1')){return}
    if($choice -eq '3'){
        $first=ConvertTo-PCVRCanonicalUserPath (Read-Host 'Drop the first .zip.001 part; keep all other parts beside it')
        if(-not [IO.File]::Exists($first) -or $first -notmatch '[.]zip[.]001$'){throw 'Choose the first .zip.001 part of the complete official HD texture set.'}
    }else{
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to download the five optional texture parts...')
        $textures=Join-Path $Work 'HD-textures';[void][IO.Directory]::CreateDirectory($textures)
        $first=''
        foreach($number in 1..5){
            $part='Darkwatch-Darker-Edition-HD-Textures-0.7.zip.'+$number.ToString('000')
            $target=Join-Path $textures $part
            $url='https://github.com/linkssy2/DarkwatchDarkerEdition/releases/download/v0.7/'+$part
            $result=Invoke-SafeDownload -Urls @($url) -Destination $target -Label ('HD texture part '+$number+' / 5') -ManualUrl 'https://github.com/linkssy2/DarkwatchDarkerEdition/releases/tag/v0.7' -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
            if([string]$result -notin @('True','ok','retry')){throw 'The texture download did not complete. Retry or choose an existing complete set.'}
            if($number -eq 1){$first=$target}
        }
    }
    $backend=Get-PCVRDarkwatchBackend $Root
    Write-Host '  The publisher is installing HD textures. This can take several minutes.' -ForegroundColor Cyan
    Invoke-PCVRLateProgram -App $backend.App -Arguments ($backend.Args+'--install-hd-textures "'+$first+'"') -WorkingDirectory $Root -LogDirectory $Work
    Write-Host '  Enable HD textures in the game Graphics settings.'
}

function global:Install-PCVRDarkwatch($Profile,[string]$Stage,[string]$Root,[string]$Work) {
    Install-PCVRLatePayload $Profile $Stage $Root
    $backend=Get-PCVRDarkwatchBackend $Root
    $assets=Join-Path $Root 'GameData\runtime\assets\packfile.pck'
    if(-not [IO.File]::Exists($assets)){
        $iso=Get-PCVRRecoveryInput -PathType Leaf
        if(-not $iso -or [IO.Path]::GetExtension($iso) -ine '.iso'){$iso=ConvertTo-PCVRCanonicalUserPath (Read-Host 'Drop your own supported USA Xbox ISO/XISO file, or paste its full path (Q cancels)')}
        if(-not [IO.File]::Exists($iso) -or [IO.Path]::GetExtension($iso) -ine '.iso'){throw 'A readable USA original Xbox ISO/XISO is required; no game data is downloaded.'}
        [void](Set-PCVRRecoveryInput '')
        Write-Host '  The publisher imports and prepares your own Xbox data. Keep at least 12 GiB free.'
        [void](Wait-PCVRExplicitEnter -Message 'Press Enter to import this Xbox disc with the publisher backend...')
        Invoke-PCVRLateProgram -App $backend.App -Arguments ($backend.Args+'--import-iso "'+$iso+'"') -WorkingDirectory $Root -LogDirectory $Work
    }else{
        Write-Host '  Existing imported game data and saves are kept. Updating the VR launcher through its own backend.'
        Invoke-PCVRLateProgram -App $backend.App -Arguments ($backend.Args+'--download-update') -WorkingDirectory $Root -LogDirectory $Work
    }
    Invoke-PCVRLateProgram -App $backend.App -Arguments ($backend.Args+'--verify') -WorkingDirectory $Root -LogDirectory $Work
    Install-PCVRDarkwatchTextures $Root $Work
}

function global:Get-PCVRBloodDragonVersion([string]$Root) {
    $file=Join-Path $Root 'BloodDragonVR\install.ini'
    if(-not [IO.File]::Exists($file)){return}
    # Publisher build strings include descriptive suffixes, e.g.
    # v0.72 BETA (bd163); the release version remains v0.72.
    $match=[regex]::Match([IO.File]::ReadAllText($file),'(?im)^Build\s*=\s*(v?\d+(?:\.\d+)+(?:[-+][0-9A-Za-z.-]+)?)')
    if($match.Success -and (Test-IsTrackableInstalledVersion $match.Groups[1].Value)){return $match.Groups[1].Value}
}

function global:Invoke-PCVRBloodDragon($Profile,[string]$Stage,[string]$Root,[string]$Work,[switch]$Uninstall) {
    $apps=@(Get-ChildItem -LiteralPath (ConvertTo-PCVRLateFileSystemPath $Stage) -Recurse -File -Filter 'BloodDragonVR-Setup*.exe')
    if($apps.Count -ne 1 -or -not(Test-PublisherVrPe $apps[0].FullName)){throw 'Choose the official Blood Dragon VR ZIP containing its publisher setup.'}
    $args=if($Uninstall){'/uninstall "'+$Root+'"'}else{'/install "'+$Root+'" /nolock /noshortcut'}
    Write-Host '  Publisher setup keeps your VR INI, handles the LAA fix and original-file restoration.'
    Write-Host '  Steam auto-updates are not locked and no desktop shortcut is created by this Hub route.'
    Invoke-PCVRLateProgram -App $apps[0].FullName -Arguments $args -WorkingDirectory $Stage -LogDirectory $Work -Elevated:(-not (Test-InstallerTargetWritable -TargetPath $Root))
    if(-not $Uninstall -and -not (Get-PCVRBloodDragonVersion $Root)){throw 'Publisher setup did not write its installed Build record. No success has been recorded.'}
}

function global:Invoke-PCVRBorderlands3($Profile,[string]$Root,[string]$Work,[switch]$Uninstall) {
    Write-Host '  Trilex supports multiple games. Choose your scope before opening its installer.'
    Write-Host '  [1] Only Borderlands 3 (default)  [2] All compatible games you select  [Q] Cancel'
    do{$scope=([string](Read-Host 'Scope [1]')).Trim()}until($scope -in @('','1','2','Q','q'))
    if($scope -in @('Q','q')){throw 'Cancelled before opening the publisher installer.'}
    $app=Get-PublisherVrApp -Work $Work -Repo 'trilex07/TrilexModInstaller' -AssetPatterns $Profile.GithubReleaseAssetPatterns -Trilex -AllowStandaloneTrilex
    Write-Host ('  Select Borderlands 3, the matching Steam/Epic edition and this folder: '+$Root)
    if($scope -ne '2'){Write-Host '  Leave all other games unchecked.'}else{Write-Host '  Keep Borderlands 3 selected. The Hub scans installed games after setup.'}
    if($Uninstall){Write-Host '  Choose Restore / uninstall and close Trilex when it completes.'}
    else{Write-Host '  Use DirectX 11. In Trilex, choose Install mod or Update mod and close it when the operation completes.'}
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the Borderlands 3 publisher setup...')
    $before=Get-PCVRTrilexReceipt $Root 'borderlands3' $Profile.TrilexHashProof
    $publisherStarted=[datetime]::UtcNow
    Invoke-PCVRLateProgram -App $app -WorkingDirectory ([IO.Path]::GetDirectoryName($app)) -LogDirectory $Work
    if(-not $Uninstall){Save-PCVRTrilexSiblingLocations -GameId $Profile.Id -Started $publisherStarted}
    $installed=Get-PCVRTrilexReceipt $Root 'borderlands3' $Profile.TrilexHashProof
    if($Uninstall){if($installed){throw 'Trilex still reports Borderlands 3 VR installed. Complete Restore / uninstall, then retry.'};return}
    if(-not $installed -or ($before -and $before.transactionId -eq $installed.transactionId)){throw 'Trilex closed without a new complete Borderlands 3 install/repair. Retry and select the correct game and folder.'}
    return [string]$installed.version
}

function global:Get-PCVRLibertyLayout([string]$Root, [string]$PortableRoot) {
    if ($PortableRoot) {
        $app = Join-Path $PortableRoot 'app'
        $data = Join-Path $PortableRoot 'data'
        $user = Join-Path $PortableRoot 'user'
        $marker = Join-Path $app '.portable-pcvr'
        if (-not [IO.File]::Exists($marker) -or [IO.File]::ReadAllText($marker).Trim() -cne 'WindowsPcvr') {
            throw ('The folder reported by Setup has no Windows PCVR installation: '+$PortableRoot)
        }
    } else {
    $settings=Join-Path $Root 'PublisherSettings\settings.json'
    if(-not [IO.File]::Exists($settings)){throw 'Complete Windows PCVR installation in Liberty City VR Setup first.'}
    $s=[IO.File]::ReadAllText($settings)|ConvertFrom-Json
    $base=Join-Path $s.Workplace 'windows-pcvr'
    $app=if($s.PcvrInstallDirectory){[string]$s.PcvrInstallDirectory}else{Join-Path $base 'app'}
    $data=if($s.PcvrDataDirectory){[string]$s.PcvrDataDirectory}else{Join-Path $base 'data'}
    $user=if($s.PcvrUserDirectory){[string]$s.PcvrUserDirectory}else{Join-Path $base 'user'}
    if(-not [IO.File]::Exists((Join-Path $app 'libertyvr-game.exe'))){
        if([IO.File]::Exists((Join-Path $app 'current\libertyvr-game.exe'))){$app=Join-Path $app 'current'}
        elseif([IO.File]::Exists((Join-Path $app 'current.json'))){
            $current=[IO.File]::ReadAllText((Join-Path $app 'current.json'))|ConvertFrom-Json
            if($current.Version -notin @(1,2) -or $current.Directory -notmatch '^versions/[^/\\]+$'){throw 'Unsupported PCVR runtime record. Repair through Liberty City Setup.'}
            $app=Join-Path $app $current.Directory
        }
    }
    }
    $required=Get-PCVRLibertyRuntimeFiles $app
    foreach($file in $required){if(-not [IO.File]::Exists((Join-Path $app $file))){throw ('Liberty City PCVR runtime is incomplete: '+$file)}}
    foreach($component in @('SDL3','avcodec','avformat','avutil','swresample','avdevice','avfilter','swscale')){if(-not @(Get-ChildItem -LiteralPath $app -File -Filter ($component+'*.dll')).Count){throw ('Liberty City runtime dependency is missing: '+$component)}}
    if(-not [IO.File]::Exists((Join-Path $data '.libertyvr-pcvr-data'))){throw 'The publisher has not prepared the original game data.'}
    $variants=@($data,(Join-Path $data 'variants\classic'),(Join-Path $data 'variants\pc'),(Join-Path $data 'variants\xbox'))
    if([IO.Directory]::Exists((Join-Path $data 'variants'))){$variants+=@(Get-ChildItem -LiteralPath (Join-Path $data 'variants') -Directory|Select-Object -ExpandProperty FullName)}
    $valid=@($variants|Where-Object {[IO.File]::Exists((Join-Path $_ 'data\gta3.dat')) -and [IO.File]::Exists((Join-Path $_ 'models\gta3.img'))})
    if(-not $valid.Count){throw 'Prepared GTA III game data is incomplete. Re-import your own PC files or Xbox ISO in Setup.'}
    return @{App=$app;Data=$data;User=$user;Original=$valid[0];Required=$required;PortableRoot=$PortableRoot}
}

function global:Find-PCVRLibertyPython([string]$Preferred) {
    $candidates = @($Preferred)
    $candidates += @(Get-Command python3.exe,python.exe -All -CommandType Application -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source)
    foreach ($path in @((Join-Path $env:LOCALAPPDATA 'Programs\Python'), $env:ProgramFiles) | Where-Object { $_ -and [IO.Directory]::Exists($_) }) {
        $candidates += @(Get-ChildItem -LiteralPath $path -Directory -Filter 'Python*' | Sort-Object Name -Descending | ForEach-Object { Join-Path $_.FullName 'python.exe' })
    }
    foreach ($hive in 'HKCU:\Software\Python\PythonCore','HKLM:\Software\Python\PythonCore','HKLM:\Software\WOW6432Node\Python\PythonCore') {
        $candidates += @(Get-ChildItem -LiteralPath $hive -ErrorAction SilentlyContinue | ForEach-Object { (Get-ItemProperty -LiteralPath ($_.PSPath+'\InstallPath') -ErrorAction SilentlyContinue).ExecutablePath })
    }
    foreach ($candidate in $candidates | Where-Object { $_ } | Select-Object -Unique) {
        if ($candidate -match '(?i)[\\/]WindowsApps[\\/]' -or [IO.Path]::GetFileName($candidate) -notin 'python.exe','python3.exe' -or -not [IO.File]::Exists($candidate)) { continue }
        $start = [Diagnostics.ProcessStartInfo]::new($candidate, '-I -c "import sys; sys.exit(sys.version_info < (3, 11) or sys.version_info.major != 3)"')
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        try {
            $process = [Diagnostics.Process]::Start($start)
            try {
                if (-not $process.WaitForExit(3000)) { $process.Kill(); continue }
                if ($process.ExitCode -eq 0) { return $candidate }
            } finally { $process.Dispose() }
        } catch { Write-Verbose $_.Exception.Message }
    }
}

function global:Read-PCVRLibertyTriPack([string]$PreferredPython) {
    Write-Host '  [1] VR only (default)'
    Write-Host '  [2] VR with Tri-Pack III for PC Classic: HD vehicles and weapons, updated HUD, fonts, particles and Claude.'
    do { $selection = Read-Host 'Choose setup [1/2]' } until ($null -eq $selection -or $selection -in '','1','2')
    if ($selection -ne '2') { return }
    $pythonUrl = 'https://www.python.org/ftp/python/3.15.2/python-3.15.2-amd64.exe'
    $packUrl = 'https://libertycity.net/files/gta-3/38239-gta3-hd-vehicles-tri-pack-iii.html'
    Write-Host ''
    Write-Host '  TRI-PACK III PREREQUISITES' -ForegroundColor Cyan
    do {
        $python = Find-PCVRLibertyPython $PreferredPython
        if ($python) { break }
        Write-Host '  Python 3.11 or newer is required for Tri-Pack III.' -ForegroundColor Yellow
        Write-Host '  [R] Search again   [V] VR only   [P] Open Python download'
        $answer = Read-Host 'Choose an action or paste the path to python.exe'
        if ($null -eq $answer -or $answer -in '','V') { return }
        if ($answer -eq 'P') {
            try { Start-Process $pythonUrl -ErrorAction Stop } catch { Write-Host ('  Open this link in your browser: '+$pythonUrl) }
        } elseif ($answer -ne 'R') {
            $PreferredPython = ConvertTo-PCVRCanonicalUserPath $answer
        }
    } while ($true)
    Write-Host ('  [OK] Python 3.11+ found: '+$python) -ForegroundColor Green

    $downloads = Get-PCVRDownloadsFolder
    do {
        $archive = if ($downloads) {
            Get-ChildItem -LiteralPath $downloads -File -Filter '*.rar' -ErrorAction SilentlyContinue |
                Where-Object Name -Match '(?i)tri[ -]*pack[ -]*iii' |
                Sort-Object LastWriteTime -Descending |
                Select-Object -First 1 -ExpandProperty FullName
        }
        if ($archive) { break }
        Write-Host '  No Tri-Pack III RAR was found in Downloads.' -ForegroundColor Yellow
        if ($downloads) { Write-Host ('  Searched: '+$downloads) -ForegroundColor Cyan }
        Write-Host '  [R] Search Downloads again   [V] VR only   [T] Open Tri-Pack page'
        $answer = Read-Host 'Choose an action or drag/paste the Tri-Pack III RAR'
        if ($null -eq $answer -or $answer -in '','V') { return }
        if ($answer -eq 'T') {
            try { Start-Process $packUrl -ErrorAction Stop } catch { Write-Host ('  Open this link in your browser: '+$packUrl) }
        } elseif ($answer -ne 'R') {
            $candidate = ConvertTo-PCVRCanonicalUserPath $answer
            if ([IO.File]::Exists($candidate) -and [IO.Path]::GetExtension($candidate) -ieq '.rar') {
                $archive = $candidate
                break
            }
            Write-Host '  Select the downloaded Tri-Pack III .rar file.' -ForegroundColor Yellow
        }
    } while ($true)
    Write-Host ('  [OK] Tri-Pack III archive found: '+$archive) -ForegroundColor Green
    return @{Python=$python;Archive=$archive}
}

function global:Invoke-PCVRTEW2Publisher($Profile,[string]$Root,[string]$Work,[switch]$Uninstall) {
    $log=Join-Path $Work 'tew2-publisher.log'
    if($Uninstall){
        $app=Join-Path $Root 'unins000.exe'
        if(-not(Test-PublisherVrPe $app)){throw 'The TEW2VR publisher uninstaller is missing. Reinstall the mod first, then remove it.'}
        $settings=Join-Path $Root 'tew2vr\tew2vr_settings.ini'
        $saved=if([IO.File]::Exists($settings)){[IO.File]::ReadAllBytes($settings)}else{$null}
        Write-Host '  The publisher removes TEW2VR. Your VR settings and game saves are kept.'
        try{Invoke-PCVRLateProgram -App $app -Arguments ('/NORESTART /LOG="'+$log+'"') -WorkingDirectory $Root -LogDirectory $Work}
        finally{if($null -ne $saved){[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($settings));[IO.File]::WriteAllBytes($settings,$saved)}}
        if([IO.File]::Exists((Join-Path $Root 'tew2vr_core.dll'))){throw 'The publisher has not removed TEW2VR. Complete its uninstaller and retry.'}
        return
    }
    Write-Host '  Checking numbered official TEW2VR setups from 1.5 down to 0.1. Missing future versions are skipped.'
    $manual=Get-PCVRRecoveryInput -PathType Leaf
    $app=Join-Path $Work 'TEW2VR_Setup.exe'
    if($manual -and [IO.Path]::GetExtension($manual) -ieq '.exe' -and [IO.Path]::GetFileName($manual) -ine 'TEW2.exe'){
        Copy-Item -LiteralPath $manual -Destination $app -Force
        [void](Set-PCVRRecoveryInput '')
        $match=[regex]::Match([IO.Path]::GetFileName($manual),'(?i)TEW2VR_(\d+(?:\.\d+)*)_Setup[.]exe')
        $version=if($match.Success){$match.Groups[1].Value}else{Read-PCVRPublisherVersion}
    }else{
        $release=Resolve-PCVRTEW2Setup
        $result=Invoke-SafeDownload -Urls @($release.Url) -Destination $app -Label 'TEW2VR publisher setup' -ManualUrl $Profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
        if([string]$result -notin @('True','ok','retry')){throw 'TEW2VR setup download did not complete.'}
        $version=if([string]$result -eq 'retry'){Read-PCVRPublisherVersion}else{$release.Version}
    }
    if(-not(Test-PublisherVrPe $app)){throw 'Choose the official TEW2VR Windows setup EXE, not a web page.'}
    Write-Host ('  Confirm this Steam game folder in the publisher wizard: '+$Root)
    Write-Host '  Click Next, choose OpenVR or OpenXR and finish installation. Close Setup afterward.'
    Write-Host '  This is an unfinished beta. The publisher version resource says 1.0 Beta; the download version identifies the actual release.'
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open TEW2VR Setup...')
    Invoke-PCVRLateProgram -App $app -Arguments ('/SP- /NORESTART /DIR="'+$Root+'" /LOG="'+$log+'"') -WorkingDirectory $Work -LogDirectory $Work
    if(-not [IO.File]::Exists($log) -or [IO.File]::ReadAllText($log) -notmatch 'Installation process succeeded[.]'){throw 'The publisher wizard did not complete installation. Check the selected game folder and retry.'}
    return $version
}

function global:Install-PCVRLiberty($Profile,[string]$Stage,[string]$Root,[string]$Work,[string]$PortableDestination) {
    $kit=Join-Path $Root 'Kit'
    $settings=Join-Path $Root 'PublisherSettings';[void][IO.Directory]::CreateDirectory($settings)
    $file=Join-Path $settings 'settings.json'
    $s=@{Version=1;Repository=$kit;Workplace=(Join-Path $Root 'Workplace');PcvrInstallDirectory=(Join-Path $Root 'Player\app');PcvrDataDirectory=(Join-Path $Root 'Player\data');PcvrUserDirectory=(Join-Path $Root 'Player\user');AllowToolDownloads=$true}
    if ([IO.File]::Exists($file)) {
        foreach ($prop in ([IO.File]::ReadAllText($file)|ConvertFrom-Json).PSObject.Properties) { $s[$prop.Name] = $prop.Value }
    }
    $s.Repository = $kit
    $original=Get-PCVRRememberedGameFolder -GameId $Profile.Id -StateNames @('user_located','base_game_path') -ProbeFiles @('data\gta3.dat','models\gta3.img')
    if (-not $original) {
        $steam = Find-SteamGameFolder -AppId $Profile.SteamId -SteamFolderNames @($Profile.SteamFolder) -ProbeExe $Profile.GameExe -HubGameId $Profile.Id
        if (Test-PublisherVRGame @{Base=$Profile.BaseGameProofFiles} $steam) { $original = $steam }
    }
    if (-not $original -and (Test-PublisherVRGame @{Base=$Profile.BaseGameProofFiles} $s.GameDirectory)) { $original=$s.GameDirectory }
    if ($original) { $s.GameDirectory=$original }
    $triPack = Read-PCVRLibertyTriPack $s.Python
    if ($triPack) { $s.Python=$triPack.Python }
    [IO.File]::WriteAllText($file,($s|ConvertTo-Json -Depth 20),[Text.UTF8Encoding]::new($false))
    $map = Join-Path $Root 'pcvrhub-liberty-launch.json'
    if (-not $PortableDestination -and [IO.File]::Exists($map)) {
        try { $PortableDestination=([IO.File]::ReadAllText($map)|ConvertFrom-Json).PortableRoot } catch { Write-Verbose $_.Exception.Message }
    }
    if (-not $PortableDestination) {
        $PortableDestination = 'C:\LCVRBuild-PCVR'
        # A previous Hub build could leave a successful publisher install unregistered.
        $latest = Get-ChildItem -LiteralPath (Join-Path $settings 'logs') -File -Filter 'setup-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
        if ($latest) {
            $past = Get-PCVRLibertyPublisherDestination @($latest)
            if ($past -and [IO.File]::Exists((Join-Path $past 'app\.portable-pcvr'))) { $PortableDestination=$past }
        }
    }
    Write-Host '  Preparing the publisher setup files...' -ForegroundColor Gray
    Install-PCVRLatePayload $Profile $Stage $kit

    Write-Host ''
    Write-Host '  MANUAL STEPS IN LIBERTY CITY VR SETUP  ' -ForegroundColor Black -BackgroundColor Yellow
    Write-Host ''
    Write-Host '  1. Select Windows PCVR' -ForegroundColor Yellow
    Write-Host '     Set Install folder to the VR destination:'
    Write-Host ('     '+$PortableDestination) -ForegroundColor Cyan
    if ($triPack) {
        Write-Host '     Tick Install Tri-Pack III.'
    } else {
        Write-Host '     Leave Install Tri-Pack III unticked.'
    }

    Write-Host ''
    Write-Host '  2. Open Your game files and select PC copy' -ForegroundColor Yellow
    Write-Host '     Choose the original GTA III folder with data, models and audio.'
    if ($original) { Write-Host ('     '+$original) -ForegroundColor Cyan }
    Write-Host '     Copy from an existing installation is for moving a VR install.' -ForegroundColor DarkGray
    if ($triPack) {
        Write-Host ''
        Write-Host '  3. Open Setup help and select the Tri-Pack III archive' -ForegroundColor Yellow
        Write-Host '     Use this Tri-Pack III archive:'
        Write-Host ('     '+$triPack.Archive) -ForegroundColor Cyan
        Write-Host '     If needed, set Tool locations > Python 3 executable to:'
        Write-Host ('     '+$triPack.Python) -ForegroundColor Cyan
        $installStep = 4
    } else {
        Write-Host '     VR only can also import a supported original Xbox ISO.' -ForegroundColor DarkGray
        $installStep = 3
    }

    Write-Host ''
    Write-Host ('  '+$installStep+'. Install and close Setup') -ForegroundColor Yellow
    Write-Host '     Wait for Setup to confirm installation before closing it.'
    Write-Host ''
    [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open Liberty City VR Setup...')
    if ($original) {
        try { Set-Clipboard -Value $original -DeferManualFallback -ErrorAction Stop } catch { Write-Verbose $_.Exception.Message }
        if ($global:PCVRLastClipboardWriteSucceeded) { Write-Host '  GTA III folder copied. In PC copy > Choose folder, focus the address bar, then paste with Ctrl+V.' }
    }
    $logs = Join-Path $settings 'logs'
    $oldLogs = @(Get-ChildItem -LiteralPath $logs -File -Filter 'setup-*.log' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    $portableKit = [IO.File]::Exists((Join-Path $kit 'PCVR\win-x64\app\libertyvr-engine-classic.dll'))
    $previousWrite = $null
    if (-not $portableKit) {
        $previous = try { Get-PCVRLibertyLayout $Root } catch { $null }
        if ($previous) { $previousWrite = [IO.File]::GetLastWriteTimeUtc((Join-Path $previous.App 'libertyvr-game.exe')) }
    }
    $old=$env:LCVR_SETTINGS_DIR
    try{$env:LCVR_SETTINGS_DIR=$settings;Invoke-PCVRLateProgram -App (Join-Path $kit 'Setup\LibertySetup.exe') -WorkingDirectory $kit -LogDirectory $Work}
    finally{$env:LCVR_SETTINGS_DIR=$old}
    $newLogs = @(Get-ChildItem -LiteralPath $logs -File -Filter 'setup-*.log' -ErrorAction SilentlyContinue | Where-Object Name -NotIn $oldLogs)
    $destination = Get-PCVRLibertyPublisherDestination $newLogs
    if ($destination) {
        $layout=Get-PCVRLibertyLayout $Root $destination
    } elseif ($portableKit) {
        throw 'Setup closed without confirming a Windows PCVR installation. Finish Install in the publisher window and check its setup log.'
    } else {
        $layout=Get-PCVRLibertyLayout $Root
        if ($previousWrite -and [IO.File]::GetLastWriteTimeUtc((Join-Path $layout.App 'libertyvr-game.exe')) -eq $previousWrite) { throw 'Setup closed before completing the Windows PCVR installation.' }
    }
    Write-Host ('  [OK] Publisher installed Windows PCVR in: '+$(if($destination){$destination}else{$layout.App})) -ForegroundColor Green
    $runtimeManifest=Join-Path $layout.App '.pcvrhub_liberty-city-vr_ownership.csv'
    $runtimeRoot=ConvertTo-PCVRLateFileSystemPath $layout.App
    @(Get-ChildItem -LiteralPath $runtimeRoot -File -Recurse|Where-Object {$_.Name -notmatch '^[.]pcvrhub' -and $_.Name -ne '.portable-pcvr' -and $_.Extension -notin @('.ini','.cfg','.log')}|ForEach-Object {
        [pscustomobject]@{RelativePath=$_.FullName.Substring($runtimeRoot.Length+1);HadOriginal=$false;InstalledSha256=(Get-PCVRLateFileHash $_.FullName)}
    })|Export-Csv -LiteralPath $runtimeManifest -NoTypeInformation -Encoding UTF8
    [IO.File]::WriteAllText((Join-Path $Root 'pcvrhub-liberty-launch.json'),($layout|ConvertTo-Json -Depth 5),[Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'LibertyCityVRLaunch.ps1') -Destination (Join-Path $Root 'LibertyCityVRLaunch.ps1') -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'LibertyCityVRProof.ps1') -Destination (Join-Path $Root 'LibertyCityVRProof.ps1') -Force
    [IO.File]::WriteAllText((Join-Path $Root 'PLAY-LIBERTY-CITY-VR.cmd'),'@echo off'+"`r`n"+'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0LibertyCityVRLaunch.ps1"'+"`r`n"+'exit /b %errorlevel%'+"`r`n",[Text.UTF8Encoding]::new($false))
}

function global:Get-PCVRLibertyPublisherDestination([IO.FileInfo[]]$Logs) {
    foreach ($log in $Logs | Sort-Object LastWriteTimeUtc -Descending) {
        foreach ($line in [IO.File]::ReadAllLines($log.FullName)) {
            if ($line -match '^PCVR installed: (.+)$') {
                $path = $Matches[1].Trim()
                if ($path -match '^(?:[A-Za-z]:[\\/]|\\\\[^\\]+\\[^\\]+\\)' -and [IO.Directory]::Exists($path)) { return [IO.Path]::GetFullPath($path) }
            }
        }
    }
}

function global:Invoke-PCVRLateNovemberSetup {
    param([string]$Id,[string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
    $ErrorActionPreference='Stop'
    $profile=Get-PCVRPublisherArchiveProfile $Id
    while($true){
        $work=$null;$report=$null
        try{
            if (-not $Uninstall) { Show-PCVRInstallerHeading -Title $profile.Title }
            Write-Host ('  VR mod by '+$profile.Author) -ForegroundColor Gray
            Write-Host ('  '+$profile.Notice)
            Show-AntivirusNotice -Compact
            if($profile.StandaloneVR){
                $libertyDestination = ''
                if($Id -eq 'liberty-city-vr' -and -not $GameDir){
                    $manual=Get-PCVRRecoveryInput
                    if($manual -and ([IO.File]::Exists($manual) -or [IO.Directory]::Exists($manual))){
                        $original=Resolve-PCVRGameInstallRoot -GameId $Id -Path $manual
                        if($original){$GameDir=$original}
                    }
                }
                # A detected retail GTA III folder is an import source, never
                # the destination of this separate native VR application.
                if($Id -eq 'liberty-city-vr' -and $GameDir -and
                    [IO.File]::Exists((Join-Path $GameDir 'data\gta3.dat')) -and [IO.File]::Exists((Join-Path $GameDir 'models\gta3.img'))){
                    [void](Save-HubRememberedGameFolder -GameId $Id -Title $profile.Title -GameDir $GameDir -ProbeFiles @('data\gta3.dat','models\gta3.img') -StateName 'base_game_path' -UserSelected)
                    $GameDir=''
                }
                if($Id -eq 'liberty-city-vr' -and $GameDir -and -not $Uninstall -and
                    [IO.File]::Exists((Join-Path $GameDir 'app\.portable-pcvr')) -and
                    -not [IO.File]::Exists((Join-Path $GameDir 'pcvrhub-liberty-launch.json'))){
                    $libertyDestination=$GameDir
                    $GameDir=''
                }
                $saved=Get-PCVRRememberedGameFolder -GameId $Id -ProbeFiles @($profile.LaunchExe)
                if (-not $saved -and $Id -eq 'liberty-city-vr') {
                    $receipt = Join-Path $InstallerFolder '.installed_path'
                    if ([IO.File]::Exists($receipt)) {
                        $recorded = [IO.File]::ReadAllText($receipt).Trim()
                        if ($recorded -and (Test-PCVRLibertyRuntime $recorded)) { $saved = $recorded }
                    }
                }
                $root=if($GameDir){ConvertTo-PCVRCanonicalUserPath $GameDir}elseif($saved){$saved}else{Join-Path $env:LOCALAPPDATA ('PCVR Mods Installer Hub\'+$profile.ArchivePortableFolder)}
                if(-not $Uninstall -and -not $GameDir -and -not $saved){
                    $label=if($Id -eq 'liberty-city-vr'){'Hub integration folder'}else{'VR installation folder'}
                    Write-Host ('  Suggested '+$label+': '+$root)
                    $question=if($Id -eq 'liberty-city-vr'){'Press Enter to use this Hub folder. The VR game destination is selected in publisher Setup (Q cancels)'}else{'Press Enter to use this folder, or paste a different dedicated destination (Q cancels)'}
                    $answer=Read-Host $question
                    if($null -eq $answer -or $answer.Trim() -ieq 'Q'){throw 'Setup cancelled.'}
                    if($answer.Trim()){$root=ConvertTo-PCVRCanonicalUserPath $answer}
                }
            }else{
                $root=if($GameDir){Resolve-PCVRGameInstallRoot -GameId $Id -Path $GameDir}else{Get-PCVRArchiveGameFolder $profile}
                if(-not $root -or -not (Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $root)){throw 'Choose the original game folder or its EXE. Required original game files were not found.'}
                [void](Save-HubRememberedGameFolder -GameId $Id -Title $profile.Title -GameDir $root -ProbeFiles $profile.BaseGameProofFiles -UserSelected)
            }
            if(-not [IO.Path]::IsPathRooted($root)){throw 'Choose an absolute writable installation folder.'}
            if (-not $Uninstall) {
                $label=if($Id -eq 'liberty-city-vr'){'Hub integration folder'}else{'Installation folder'}
                Write-Host ('  '+$label+': '+$root) -ForegroundColor Cyan
            }
            if(Get-Process -Name @([IO.Path]::GetFileNameWithoutExtension($profile.LaunchExe),[IO.Path]::GetFileNameWithoutExtension($profile.GameExe)) -ErrorAction SilentlyContinue){throw 'Close the game and its VR launcher before continuing.'}
            $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            if ($profile.UntestedInstaller) {
                $report=Start-PCVRInstallerTestReport -InstallerId $Id -GameTitle $profile.Title -ModName $profile.Mod -InstallerFolder $InstallerFolder
                Add-PCVRInstallerTestReportTarget -Session $report -Path $root -GameDir $root -Route 'Default'
            }
            [void](Wait-PCVRExplicitEnter -Message $(if($Uninstall){'Press Enter to remove this VR integration; original game data and saves are kept...'}else{'Press Enter to download or use the current official publisher package...'}))
            if($Id -eq 'the-evil-within-2-vr'){
                $version=Invoke-PCVRTEW2Publisher $profile $root $work -Uninstall:$Uninstall
            }elseif($Id -eq 'borderlands-3-trilex-vr'){
                $version=Invoke-PCVRBorderlands3 $profile $root $work -Uninstall:$Uninstall
                if(-not $Uninstall){
                    $store=if($version -match 'epic'){'epic'}else{'steam'}
                    [IO.File]::WriteAllText((Join-Path $root 'pcvrhub-borderlands3-launch.json'),(@{Store=$store}|ConvertTo-Json),[Text.UTF8Encoding]::new($false))
                    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Borderlands3VRLaunch.ps1') -Destination (Join-Path $root 'Borderlands3VRLaunch.ps1') -Force
                    [IO.File]::WriteAllText((Join-Path $root 'PLAY-BORDERLANDS3-VR.cmd'),'@echo off'+"`r`n"+'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Borderlands3VRLaunch.ps1"'+"`r`n",[Text.UTF8Encoding]::new($false))
                }
            }elseif($Uninstall -and $Id -ne 'blood-dragon-vr'){
                $target=if($Id -eq 'liberty-city-vr'){Join-Path $root 'Kit'}else{$root}
                if($Id -eq 'liberty-city-vr'){
                    $map=Join-Path $root 'pcvrhub-liberty-launch.json'
                    if([IO.File]::Exists($map)){
                        $layout=[IO.File]::ReadAllText($map)|ConvertFrom-Json
                        Remove-PCVRLatePayload -Root $layout.App -Id $Id
                    }
                    foreach($file in @('PLAY-LIBERTY-CITY-VR.cmd','LibertyCityVRLaunch.ps1','LibertyCityVRProof.ps1','pcvrhub-liberty-launch.json')){
                        $path=Join-Path $root $file;if([IO.File]::Exists($path)){Remove-Item -LiteralPath $path -Force}
                    }
                }
                if(-not [IO.File]::Exists((Join-Path $target ('.pcvrhub_'+$Id+'_ownership.csv')))){throw 'No Hub-owned program record was found. Locate the original installation or remove it with its publisher.'}
                Remove-PCVRLatePayload -Root $target -Id $Id
            }else{
                $archive=Get-PCVRLatePackage $profile $work
                $expanded=Expand-PublisherVRArchive $archive (Join-Path $work 'package')
                $anchor=switch($Id){'darkwatch-darker-vr'{'Darkwatch Darker VR.exe'}'blood-dragon-vr'{'Manual install\bin\version.dll'}'thief-gold-darkproject-vr'{'DarkProjectVR.exe'}'liberty-city-vr'{'Setup\LibertySetup.exe'}default{throw 'Unknown publisher route.'}}
                $stage=Find-PCVRLatePayload $expanded $anchor
                switch($Id){
                    'darkwatch-darker-vr'{Install-PCVRDarkwatch $profile $stage $root $work}
                    'blood-dragon-vr'{Invoke-PCVRBloodDragon $profile $stage $root $work -Uninstall:$Uninstall}
                    'thief-gold-darkproject-vr'{
                        Write-Host '  Use a clean Thief Gold folder. The complete launcher bundle is placed next to THIEF.EXE.'
                        Install-PCVRLatePayload $profile $stage $root
                        Write-Host '  On first Play in Dark Project VR, choose Thief Gold. The launcher applies its NewDark configuration.'
                    }
                    'liberty-city-vr'{Install-PCVRLiberty $profile $stage $root $work $libertyDestination}
                }
                $version=if($Id -eq 'blood-dragon-vr' -and -not $Uninstall){Get-PCVRBloodDragonVersion $root}else{$archive.Tag}
            }
            if($Uninstall){
                if($Id -eq 'borderlands-3-trilex-vr'){
                    foreach($name in @('PLAY-BORDERLANDS3-VR.cmd','Borderlands3VRLaunch.ps1','pcvrhub-borderlands3-launch.json')){
                        $file=Join-Path $root $name;if([IO.File]::Exists($file)){Remove-Item -LiteralPath $file -Force}
                    }
                }
                foreach($file in @((Join-Path $InstallerFolder '.installed_path'),(Join-Path $InstallerFolder '.installed_version'),(Join-Path $root '.pcvrhub_version'))){if([IO.File]::Exists($file)){Remove-Item -LiteralPath $file -Force}}
                foreach($name in @('installed_path','installed_version')){Reset-PersistentGameStateValue -Game $profile -Name $name}
                Write-Host '  [OK] VR integration removed. Original game data, saves and settings are kept.' -ForegroundColor Green
            }else{
                $paths=Get-PCVRLateRequired $profile $root
                foreach($path in $paths){Write-PCVRFileCheckResult -Path $path -Present $true -Phase 'after-publisher'}
                # Retry returns to the same publisher route, without fabricating success.
                $retry={throw 'Required files disappeared. Use Retry to run this publisher setup again.'}
                Confirm-PCVRPublisherSetupFiles -Paths $paths -Folder $root -Retry $retry
                $required=@(Get-PCVRLateInstallerFileGroups $profile)
                $contract=New-PCVRInstallerContract -Id $Id -GameName $profile.Title -Acquisition $(if($Id -eq 'the-evil-within-2-vr'){'External'}else{'GitHub'}) -RequiredInstalledFileGroups $required -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -Route 'Default' -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version')))
                Write-Host ('  [OK] '+$profile.Title+' '+$version+' installed. Use Start in VR in the Hub.') -ForegroundColor Green
            }
            if ($report) {
                $reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Success -ModVersion $version
                Show-PCVRInstallerTestReportResult -ReportPath $reportPath
            }
            Write-Host ''
            Write-Host ('  '+$profile.Quip) -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...')
            return
        }catch{
            if($report -and -not $report.Completed){try{$reportPath=Complete-PCVRInstallerTestReport -Session $report -Outcome Failed -FailureMessage $_.Exception.Message;Show-PCVRInstallerTestReportResult -ReportPath $reportPath}catch{Write-Host ('  Report: '+$_.Exception.Message)}}
            if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        }finally{if($work){Remove-PCVRInstallerTempSession -Path $work}}
    }
}
