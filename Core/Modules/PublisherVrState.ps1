# State read from the publisher, tied to the selected game folder.
function global:Get-PCVRTrilexCatalogUrls([string]$Body){
    $items=@()
    try{$items=@(($Body|ConvertFrom-Json).assets|ForEach-Object {@{Name=$_.name;Url=$_.browser_download_url}})}catch{
        $items=@([regex]::Matches($Body,'href="(?<url>/trilex07/TrilexModInstaller/releases/download/[^"<>]+/(?<name>catalog-[0-9.]+[.]signed[.]json))"')|ForEach-Object {@{Name=$_.Groups['name'].Value;Url=('https://github.com'+$_.Groups['url'].Value)}})
    }
    $valid=@($items|Where-Object {$_.Name -match '^catalog-(\d+(?:[.]\d+){1,3})[.]signed[.]json$' -and $_.Url.StartsWith('https://github.com/trilex07/TrilexModInstaller/releases/download/')}|Sort-Object { [version]([regex]::Match($_.Name,'\d+(?:[.]\d+)+').Value) } -Descending)
    if($valid.Count){return @($valid|ForEach-Object {[string]$_.Url})}
    return 'https://github.com/trilex07/TrilexModInstaller/releases/latest/download/catalog.signed.json'
}

function global:Select-PCVRTrilexCatalogUrl([string]$Body){return @(Get-PCVRTrilexCatalogUrls $Body)[0]}

function global:Test-PCVRTrilexVersionIsNewer([string]$Installed,[string]$Online){
    # The publisher's same-day HUD -> left-eye update has no larger numeric
    # component. Only these evidenced predecessors opt in; keep stores separate.
    if (($Installed -match '(?i)epic') -ne ($Online -match '(?i)epic')) { return $false }
    if (($Installed -eq '2026.11.25-hud' -and $Online -eq '2026.11.25-steam-left-eye') -or
        ($Installed -eq '2026.11.25-epic-hud-preview' -and $Online -eq '2026.11.25-epic-left-eye')) { return $true }
    return Test-OnlineVersionIsNewer -Installed $Installed -Online $Online
}

function global:ConvertFrom-PCVRPublisherResponse($Content){
    if($Content -is [byte[]]){return [Text.Encoding]::UTF8.GetString($Content)}
    return [string]$Content
}

function global:Resolve-PCVRTrilexCatalogUrl {
    param([string]$BuildProfile='steam')
    $headers=@{'User-Agent'='PCVR-Mods-Hub'}
    if($env:PCVR_GITHUB_TOKEN){$headers.Authorization='Bearer '+$env:PCVR_GITHUB_TOKEN}
    try{$page=Invoke-WebRequest -UseBasicParsing -Uri 'https://api.github.com/repos/trilex07/TrilexModInstaller/releases/latest' -Headers $headers -TimeoutSec 2 -ErrorAction Stop;$body=ConvertFrom-PCVRPublisherResponse $page.Content}catch{
        $page=Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/trilex07/TrilexModInstaller/releases/latest' -TimeoutSec 2 -ErrorAction Stop
        $tag=[regex]::Match([string]$page.BaseResponse.ResponseUri,'/releases/tag/([^/?]+)').Groups[1].Value
        if(-not $tag){throw 'The current Trilex release could not be resolved.'}
        $assets=Invoke-WebRequest -UseBasicParsing -Uri ('https://github.com/trilex07/TrilexModInstaller/releases/expanded_assets/'+$tag) -TimeoutSec 2 -ErrorAction Stop
        $body=ConvertFrom-PCVRPublisherResponse $assets.Content
    }
    foreach($url in @(Get-PCVRTrilexCatalogUrls $body)){
        $payload=Invoke-WebRequest -UseBasicParsing -Uri $url -TimeoutSec 2 -ErrorAction Stop
        $version=Get-PCVRTrilexSignedVersion -Envelope (ConvertFrom-PCVRPublisherResponse $payload.Content) -Game 'borderlands3' -BuildProfile $BuildProfile
        if($version){return $url}
    }
    throw 'No current signed Borderlands 3 catalog matches this store. Retry the publisher check.'
}

function global:ConvertTo-PCVRPublisherStatePath([string]$Path){
    if([IO.Path]::DirectorySeparatorChar -ne '\' -or $Path.StartsWith('\\?\')){return $Path}
    if($Path.StartsWith('\\')){return '\\?\UNC\'+$Path.Substring(2)}
    return '\\?\'+$Path
}

function global:Get-PCVRTrilexReceipt {
    param([string]$Root,[string]$Game,[string[]]$Runtime)
    if (-not $Root -or -not $Game) { return }
    try {
        $rootPath = [IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')
        $key = [Security.Cryptography.SHA256]::Create()
        try { $id = [BitConverter]::ToString($key.ComputeHash([Text.Encoding]::UTF8.GetBytes($rootPath.ToUpperInvariant()))).Replace('-','') }
        finally { $key.Dispose() }
        $homePath = Join-Path $env:LOCALAPPDATA 'Trilex\ModInstaller'
        $folder = Join-Path $homePath "installations\$id"
        $receiptPath = ConvertTo-PCVRPublisherStatePath (Join-Path $folder 'installed.json')
        if (-not [IO.File]::Exists($receiptPath) -or ([IO.FileInfo]::new($receiptPath)).Length -gt 4MB) { return }
        $journal = ConvertTo-PCVRPublisherStatePath (Join-Path $folder 'journal.json')
        if ([IO.File]::Exists($journal) -and ([IO.File]::ReadAllText($journal) | ConvertFrom-Json).phase -ne 'committed') { return }
        $record = [IO.File]::ReadAllText($receiptPath) | ConvertFrom-Json
        if ($record.schema -cne 'trilex-install-v1' -or $record.gameId -cne $Game -or
            $record.root.TrimEnd([char[]]'\/') -ine $rootPath -or -not $record.transactionId -or
            $record.version -notmatch '^v?\d[\w.-]{0,79}$') { return }
        foreach ($relative in $Runtime) {
            $match = @($record.files | Where-Object { $_.path.Replace('\','/') -ieq $relative.Replace('\','/') })
            $file = ConvertTo-PCVRPublisherStatePath (Join-Path $rootPath $relative)
            if ($match.Count -ne 1 -or -not [IO.File]::Exists($file)) { return }
            $stream=[IO.File]::OpenRead($file);$sha=[Security.Cryptography.SHA256]::Create()
            try{$actual=[BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose();$sha.Dispose()}
            if($actual -ine $match[0].installedHash){return}
        }
        return $record
    } catch { return }
}

function global:Get-PCVRGothic3Version {
    param([string]$Root)
    if (-not $Root) { return }
    $launcher = Join-Path $Root 'Gothic3VRLauncher.exe'
    if (-not [IO.File]::Exists($launcher)) { return }
    $known = (Get-Item -LiteralPath $launcher).VersionInfo.ProductVersion
    if ($known -match '^v?(\d+\.\d+\.\d+)(?:\.0)?\s*$') { return ('v' + $Matches[1]) }
    $expectedRoot = [IO.Path]::GetFullPath($Root).TrimEnd([char[]]'\/')
    foreach ($hive in 'HKCU:\SOFTWARE','HKLM:\SOFTWARE','HKLM:\SOFTWARE\WOW6432Node') {
        $entries = Get-ItemProperty "$hive\Microsoft\Windows\CurrentVersion\Uninstall\*" -ErrorAction SilentlyContinue
        foreach ($item in $entries) {
            if ($item.DisplayName -eq 'Gothic 3 VR' -and $item.InstallLocation -and
                $item.InstallLocation.TrimEnd([char[]]'\/') -ieq $expectedRoot -and
                $item.DisplayVersion -match '^v?(\d+\.\d+\.\d+)(?:\.0)?\s*$') { return ('v' + $Matches[1]) }
        }
    }
}

function global:Get-PCVRTrilexSignedVersion {
    param([string]$Envelope,[string]$Game,[string]$BuildProfile='')
    try {
        if ($Envelope.Length -gt 4MB) { return }
        $signed = ConvertFrom-Json -InputObject $Envelope
        if ($signed.algorithm -cne 'ECDSA-P256-SHA256-P1363') { return }
        $public = [Convert]::FromBase64String('gU03L5z03wUJMBEyPz9Hnh1W+wvE+kKqXyyyqgyaAIst1S+MS72Q5ANfENO/6xIMB2Hd1m3woAKqD1MucmcTzg==')
        $blob = [byte[]](@(69,67,83,49,32,0,0,0) + $public)
        $key = [Security.Cryptography.CngKey]::Import($blob,[Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob)
        try {
            $ecdsa = [Security.Cryptography.ECDsaCng]::new($key)
            try {
                $payload = [Convert]::FromBase64String($signed.payload)
                if (-not $ecdsa.VerifyData($payload,[Convert]::FromBase64String($signed.signature),[Security.Cryptography.HashAlgorithmName]::SHA256)) { return }
            } finally { $ecdsa.Dispose() }
        } finally { $key.Dispose() }
        $catalog = ConvertFrom-Json -InputObject ([Text.Encoding]::UTF8.GetString($payload))
        if ($catalog.schemaVersion -ne 1 -or [DateTimeOffset]$catalog.expiresUtc -le [DateTimeOffset]::UtcNow) { return }
        $matches = @($catalog.games | Where-Object { $_.id -ceq $Game -and $_.state -ceq 'stable' })
        if ($matches.Count -ne 1) { return }
        $modules=$matches[0].modules
        if($Game -ceq 'borderlands3' -and $BuildProfile){
            $profile=@($matches[0].buildProfiles|Where-Object {$_.id -ceq $BuildProfile})
            if($profile.Count -ne 1){return}
            $modules=$profile[0].modules
        }
        $core = @($modules | Where-Object { $_.id -ceq 'vr-core' -and $_.required -and ($_.state -ceq 'stable' -or ($Game -ceq 'borderlands3' -and $BuildProfile -ceq 'epic' -and $_.state -ceq 'preview')) })
        if ($core.Count -eq 1 -and $core[0].version -match '^v?\d[\w.-]{0,79}$') { return [string]$core[0].version }
    } catch { return }
}
