# Numbered Talemann setup discovery. Inspect the live response format, never
# historical size/hash identities. A missing future version is an ordinary miss.
function global:Test-PCVRNumberedSetupUrl {
    param([string]$Url)
    $response=$null;$stream=$null
    try {
        $request=[Net.HttpWebRequest]::Create($Url)
        $request.Timeout=5000;$request.ReadWriteTimeout=5000
        $request.UserAgent='PCVR Mods Installer Hub'
        $request.AddRange(0,1)
        $response=$request.GetResponse()
        if([int]$response.StatusCode -notin @(200,206)){return $false}
        $stream=$response.GetResponseStream()
        return $stream.ReadByte() -eq 77 -and $stream.ReadByte() -eq 90
    }catch{return $false}
    finally{if($stream){$stream.Dispose()};if($response){$response.Dispose()}}
}

function global:Resolve-PCVRTEW2Setup {
    param([scriptblock]$Probe)
    if(-not $Probe){$Probe={param($url) Test-PCVRNumberedSetupUrl $url}}
    $versions=@('1.5','1.4','1.3','1.2','1.1','1.0','0.9','0.8','0.7','0.6','0.5','0.4','0.3','0.2','0.1')
    foreach($version in $versions){
        $url='https://biohazardvr.com/downloads/click.php?id=TEW2VR_'+$version+'_Setup.exe'
        if(& $Probe $url){return @{Version=$version;Url=$url}}
    }
    throw 'No usable TEW2VR setup was found on the publisher server. Retry or supply the current official setup EXE.'
}

function global:Resolve-PCVRDSVRSetup {
    param([scriptblock]$Probe,[scriptblock]$ReadIndex)
    if(-not $Probe){$Probe={param($url) Test-PCVRNumberedSetupUrl $url}}
    if(-not $ReadIndex){$ReadIndex={
        $request=[Net.HttpWebRequest]::Create('https://talemann-vr.com/DeadSpace/download.js')
        $request.Timeout=5000;$request.ReadWriteTimeout=5000
        $response=$null;$reader=$null
        try{$response=$request.GetResponse();$reader=[IO.StreamReader]::new($response.GetResponseStream());$reader.ReadToEnd()}
        finally{if($reader){$reader.Dispose()};if($response){$response.Dispose()}}
    }}
    $versions=@('1.5','1.4.1','1.4','1.3.1','1.3','1.2','1.1','1.0','0.9','0.8','0.7','0.6','0.5','0.4','0.3','0.2','0.1')
    try{
        $body=& $ReadIndex
        $m=[regex]::Match($body,'(?m)^\s*var\s+DOWNLOAD_URL\s*=\s*"https://(?:www[.])?biohazardvr[.]com/downloads/click[.]php[?]id=DSVR_([0-9]+(?:[.][0-9]+){1,3})_Setup[.]exe"\s*;')
        if($m.Success){$versions+= $m.Groups[1].Value}
    }catch{Write-Verbose ('Publisher index unavailable, checking numbered downloads: '+$_.Exception.Message)}
    foreach($version in @($versions|Sort-Object {[version]$_} -Descending -Unique)){
        $url='https://www.biohazardvr.com/downloads/click.php?id=DSVR_'+$version+'_Setup.exe'
        if(& $Probe $url){return @{Version=$version;Url=$url}}
    }
    throw 'No usable DSVR setup was found. Retry or supply the official Windows setup EXE.'
}

function global:Resolve-PCVRGearsSetup {
    param([scriptblock]$Probe,[scriptblock]$ReadIndex)
    if (-not $Probe) { $Probe = { param($url) Test-PCVRNumberedSetupUrl $url } }
    if (-not $ReadIndex) {
        $ReadIndex = {
            $request = [Net.HttpWebRequest]::Create('https://talemann-vr.com/GearsOfWar/download.js')
            $request.Timeout = 5000
            $request.ReadWriteTimeout = 5000
            $response = $request.GetResponse()
            try {
                $reader = [IO.StreamReader]::new($response.GetResponseStream())
                try { $reader.ReadToEnd() } finally { $reader.Dispose() }
            } finally { $response.Dispose() }
        }
    }

    $versions = @('2.0') + @(9..0 | ForEach-Object { "1.$_" })
    try {
        $index = & $ReadIndex
        $advertised = [regex]::Match($index, '(?m)^\s*var\s+DOWNLOAD_URL\s*=\s*"https://(?:www\.)?biohazardvr\.com/downloads/(?:files/gearsvr/|click\.php\?id=)GearsVR_([0-9]+(?:\.[0-9]+){1,3})_Setup\.exe"\s*;')
        if ($advertised.Success) { $versions += $advertised.Groups[1].Value }
    } catch { Write-Verbose ('Gears VR download page could not be read: ' + $_.Exception.Message) }

    foreach ($version in ($versions | Sort-Object { [version]$_ } -Descending -Unique)) {
        $url = 'https://www.biohazardvr.com/downloads/files/gearsvr/GearsVR_' + $version + '_Setup.exe'
        if (& $Probe $url) { return @{ Version = $version; Url = $url } }
    }
    throw 'No usable Gears VR setup was found on the publisher server. Retry or supply the official Windows setup EXE.'
}
