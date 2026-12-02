if(-not(Get-Command Test-OnlineVersionIsNewer -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Helpers.ps1')}
if(-not(Get-Command Get-GithubLatestTagCached -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'Filter.ScanSources.ps1')}

function Get-PCVRInstallerChoiceStatus {
    param([string]$Repo,[string[]]$Roots=@(),[string[]]$VersionFiles=@('.pcvrhub_version'),
        [bool]$Present,[switch]$Prerelease,[string]$TagOrder='',
        [string]$OnlineVersion='',[switch]$NoOnline,[switch]$ForceUpdate,[string[]]$AssetPatterns=@())
    $installed=''
    if($Present){
        foreach($root in $Roots|Where-Object {$_}|Select-Object -Unique){
            foreach($relative in $VersionFiles){
                try{$path=[IO.Path]::Combine($root,$relative);if([IO.File]::Exists($path)){$value=[IO.File]::ReadAllText($path).Trim();if(Test-IsTrackableInstalledVersion $value){$installed=$value;break}}}catch{}
            }
            if($installed){break}
        }
    }
    $online=$OnlineVersion
    if(-not $online -and -not $NoOnline){
        try{$online=Get-GithubLatestTagCached -Repo $Repo -IncludePrerelease:$Prerelease -TagOrder $TagOrder -RequiredAssetPatterns $AssetPatterns}catch{}
    }
    $state='NotInstalled';$text=if($online){'Not installed, available: '+$online}else{'Not installed, latest version unavailable'}
    if($Present){
        $text='Installed: '+$(if($installed){$installed}else{'version unknown'})
        if($online){$text+=', available: '+$online}else{$text+=', latest version unavailable'}
        $state='Unknown'
        if($ForceUpdate -or ($installed -and $online -and (Test-GithubReleaseIsNewer -Repo $Repo -Installed $installed -Online $online -TagOrder $TagOrder))){$state='Update';$text='UPDATE AVAILABLE, '+$text}
        elseif($installed -and $online){$state='Current';$text='Up to date, '+$text}
    }
    [pscustomobject]@{State=$state;Text=$text;InstalledVersion=$installed;OnlineVersion=$online;Repo=$Repo}
}
