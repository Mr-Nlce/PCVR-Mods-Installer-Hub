# Compatibility checks shared by installation and both Hub/Desktop launchers.
function Get-CyberpunkIncompatibleOccluderScripts {
    param([string]$GameRoot,[string]$GameVersion='2.5')
    if($GameVersion -ne '2.5'){return}
    $scripts=[IO.Path]::Combine($GameRoot,'r6\scripts')
    if(-not(Test-Path -LiteralPath $scripts -PathType Container)){return}
    if((Get-Item -LiteralPath $scripts).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'The linked script folder needs manual handling. No scripts were moved.'}
    foreach($file in Get-ChildItem -LiteralPath $scripts -Filter 'MoreOccluders.reds' -File -Recurse -ErrorAction Stop){
        $text=[IO.File]::ReadAllText($file.FullName)
        $text=[regex]::Replace($text,'(?s)/\*.*?\*/|(?m)//[^\r\n]*','')
        foreach($declaration in [regex]::Matches($text,'\blet\s+(\w+)\s*=\s*[^;\r\n]+\bas\s+worldInstancedMeshNode\b')){
            if($text -notmatch ('\b'+[regex]::Escape($declaration.Groups[1].Value)+'\s*\.\s*occluderType\b')){continue}
            $cursor=$file
            while($cursor -and $cursor.FullName.Length -ge $scripts.Length){
                if($cursor.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'A linked More Occluders script needs manual handling. No scripts were moved.'}
                $cursor=if($cursor -is [IO.FileInfo]){$cursor.Directory}else{$cursor.Parent}
            }
            [pscustomobject]@{Path=$file.FullName;RelativePath=$file.FullName.Substring([IO.Path]::GetFullPath($GameRoot).TrimEnd('\').Length+1);Reason='worldInstancedMeshNode.occluderType was removed in game 2.5'}
            break
        }
    }
}

function Get-CyberpunkIncompatibleModSettingsVersion {
    param([string]$GameRoot)
    $modSettings=[IO.Path]::Combine($GameRoot,'red4ext\plugins\mod_settings\mod_settings.dll')
    if([IO.File]::Exists($modSettings)){
        $v=([regex]::Match([string][Diagnostics.FileVersionInfo]::GetVersionInfo($modSettings).FileVersion,'\d+\.\d+\.\d+')).Value
        if($v -and [version]$v -lt [version]'0.2.22'){return $v}
    }
}

function Get-CyberpunkCurrentStartupProblems {
    param([string]$GameRoot,[string]$GameVersion)
    if($GameVersion -ne '2.5'){return}
    if(Test-CyberpunkSelfContainedRoot $GameRoot){return}
    $modSettingsVersion=Get-CyberpunkIncompatibleModSettingsVersion $GameRoot
    if($modSettingsVersion){Write-Output ('Mod Settings '+$modSettingsVersion+' is incompatible with game 2.5. Update it in your mod manager or run the Hub Current installer to back it up and disable it.')}
    if(@(Get-CyberpunkIncompatibleOccluderScripts -GameRoot $GameRoot).Count){Write-Output 'The installed More Occluders script cannot compile on game 2.5. Run the Hub Current installer to back it up and disable it. It remains supported by the separate 2.31 Depot.'}
}

function Test-CyberpunkSelfContainedRoot([string]$GameRoot){
    if([string]::IsNullOrWhiteSpace($GameRoot)){return $false}
    if(-not(Get-Command ConvertTo-PCVROwnedIOPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'OwnedModFiles.ps1')}
    $GameRoot=ConvertTo-PCVROwnedIOPath $GameRoot -Force
    $dll=[IO.Path]::Combine($GameRoot,'cyberpunkvrport\cyberpunkvrport.dll')
    return ([IO.File]::Exists($dll) -or [IO.File]::Exists($dll+'.pcvrhub_off'))
}

function Get-CyberpunkNativeLoader {
    param([string]$Root,[switch]$PublisherPayload)
    if($Root){
        if(-not(Get-Command ConvertTo-PCVROwnedIOPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'OwnedModFiles.ps1')}
        $Root=ConvertTo-PCVROwnedIOPath $Root -Force
    }
    $supported=@('bin\x64\XINPUT9_1_0.dll','bin\x64\powrprof.dll')
    if($Root -and -not $PublisherPayload){
        $receipt=[IO.Path]::Combine($Root,'.pcvrhub_cyberpunk_25_profile.json')
        if([IO.File]::Exists($receipt)){
            $record=[IO.File]::ReadAllText($receipt)|ConvertFrom-Json -ErrorAction Stop
            if($record.PortLoader){
                if($record.GameVersion -ne '2.5' -or $record.PortLoader -notin $supported){throw 'The Cyberpunk loader receipt needs repair.'}
                # The recorded selected loader remains required even when an older proxy survives.
                return [string]$record.PortLoader
            }
        }
    }
    foreach($rel in $supported){if($Root -and [IO.File]::Exists(([IO.Path]::Combine($Root,$rel)))){return $rel}}
    return 'bin\x64\powrprof.dll'
}

function Get-CyberpunkSelfContainedRequiredFiles {
    param([string]$Root='', [switch]$PublisherPayload)
    $loader=Get-CyberpunkNativeLoader -Root $Root -PublisherPayload:$PublisherPayload
    @('cyberpunkvrport\cyberpunkvrport.dll',$loader,'bin\x64\openvr_api.dll',
      'cyberpunkvrport\archive\cyberpunkvrport.archive',
      'cyberpunkvrport\config\archive.yaml','cyberpunkvrport\config\UserSettings.json',
      'cyberpunkvrport\config\tweakdb\tweakdbstr.kark','cyberpunkvrport\config\tweakdb\usedhashes.kark',
      'cyberpunkvrport\dxc\dxcompiler.dll','cyberpunkvrport\dxc\dxil.dll')
    if($loader -eq 'bin\x64\XINPUT9_1_0.dll'){'cyberpunkvrport\nvngx.dll_dlssnr.dll'}
}

function Resolve-CyberpunkPortPayload {
    param([Parameter(Mandatory=$true)][string]$ExtractRoot,[string]$GameVersion='2.5',[string]$ResolvedVersion='')
    if(-not(Get-Command ConvertTo-PCVROwnedIOPath -ErrorAction SilentlyContinue)){. (Join-Path $PSScriptRoot 'OwnedModFiles.ps1')}
    $ExtractRoot=ConvertTo-PCVROwnedIOPath $ExtractRoot -Force
    # Select from functional plugin locations, before applying a historical requirement list.
    # Documentation and its name are not payload anchors or install prerequisites.
    $markers=@('cyberpunkvrport\cyberpunkvrport.dll','red4ext\plugins\cyberpunkvrport\cyberpunkvrport.dll','red4ext\plugins\CyberpunkVR_Stereo\CyberpunkVR_Stereo.dll')
    $candidates=@{}
    foreach($file in Get-ChildItem -LiteralPath $ExtractRoot -Recurse -File -Force -ErrorAction Stop){
        # The consolidated RED4ext path ends in the native marker as well.
        # Match its longest functional suffix first so one DLL cannot invent
        # a second, incompatible payload rooted at red4ext\plugins.
        foreach($marker in @($markers|Sort-Object Length -Descending)){
            $suffix='\'+$marker
            if($file.FullName.EndsWith($suffix,[StringComparison]::OrdinalIgnoreCase)){
                $root=$file.FullName.Substring(0,$file.FullName.Length-$suffix.Length)
                $candidates[$root.ToLowerInvariant()+'|'+$marker]=@{Root=$root;Marker=$marker}
                break
            }
        }
    }
    if($candidates.Count -ne 1){
        throw ('The VR archive contains '+$candidates.Count+' supported payloads. Choose one Windows runtime ZIP from the publisher, not a source archive or a collection. No VR files were copied.')
    }
    $candidate=@($candidates.Values)[0];$root=[string]$candidate.Root;$marker=[string]$candidate.Marker
    $native=($marker -eq $markers[0]);$version=$ResolvedVersion
    $notePath=[IO.Path]::Combine($root,'INSTALL.txt')
    if([IO.File]::Exists($notePath)){
        $note=[IO.File]::ReadAllText($notePath)
        $packageGame=([regex]::Match($note,'(?im)^\s*Cyberpunk\s+2077\s+(\d+\.\d+)')).Groups[1].Value
        if($packageGame -and $packageGame -ne $GameVersion){throw "This VR package requires game $packageGame, but the selected route uses $GameVersion. No VR files were copied."}
        $documented=([regex]::Match($note,'(?im)^CyberpunkVRPort\s+v?(\d+(?:\.\d+){2,3})\s*$')).Groups[1].Value
        if($documented){$version=$documented}
    }
    if($GameVersion -eq '2.31'){
        if($native -or $marker -ne $markers[2] -or ($version -and $version -ne '0.1.8')){throw 'This VR package belongs to another game route. Use the fixed Depot 0.1.8 release.'}
        $required=@($marker,'archive\pc\mod\cyberpunkvrport.archive','r6\input\CyberpunkVRPort_ScannerHud.xml','bin\x64\plugins\cyber_engine_tweaks\mods\CyberpunkVRPort_Stereo\init.lua')
    }elseif($native){
        $loader=Get-CyberpunkNativeLoader -Root $root -PublisherPayload
        if(-not [IO.File]::Exists(([IO.Path]::Combine($root,$loader)))){throw 'The native VR package has no supported loader, bin\x64\XINPUT9_1_0.dll or bin\x64\powrprof.dll. No VR files were copied.'}
        $required=@(Get-CyberpunkSelfContainedRequiredFiles -Root $root -PublisherPayload)
    }
    elseif($marker -eq $markers[1]){$required=@(Get-CyberpunkModernRequiredFiles -ModVersion $version)}
    else{throw 'This historical Stereo package needs the fixed Depot route. Select its matching game and mod release.'}
    if(-not $version -or $version -notmatch '^\d+(?:\.\d+){2,3}$'){throw 'The VR package has no trackable version. Retry the official release download or hand over its complete Windows ZIP.'}
    foreach($rel in $required){
        $p=[IO.FileInfo]::new(([IO.Path]::Combine($root,$rel)))
        if(-not $p.Exists -or $p.Length -eq 0){throw "The VR package is missing or empty: $rel. No VR files were copied."}
    }
    # The current package, not an old archive inventory, supplies the additional
    # program/resource paths. Defaults edited by the player are preserved separately.
    $runtime=@(Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction Stop |
        Where-Object {$_.Extension -in '.dll','.asi','.archive','.nrx','.spv','.cso','.hlsl','.hlsli','.dxil','.dds','.yaml','.yml','.xml','.lua','.reds','.wav','.ogg','.png','.bin','.kark' -or
            $_.FullName.EndsWith('\lua\CyberpunkVRPort_Stereo\vrcam.json',[StringComparison]::OrdinalIgnoreCase)} |
        ForEach-Object {$_.FullName.Substring($root.TrimEnd('\').Length+1)})
    return @{Root=$root;Marker=$marker;Version=$version;SelfContained=$native;Loader=$(if($native){Get-CyberpunkNativeLoader -Root $root -PublisherPayload}else{''});Required=@($required+$runtime|Select-Object -Unique);RuntimeFiles=$runtime}
}

function Get-CyberpunkModernRequiredFiles {
    param([string]$ModVersion='')
    if($ModVersion -match '^0\.2\.5\.\d+$'){Get-CyberpunkSelfContainedRequiredFiles;return}
    $base='red4ext\plugins\cyberpunkvrport\'
    $parsed=$null
    $knownVersion=[version]::TryParse($ModVersion.TrimStart('v','V'),[ref]$parsed)
    $base+'cyberpunkvrport.dll'
    # Existing releases retain their established layout. New installs beyond
    # that range record the runtime files of the actual publisher package.
    if($knownVersion -and $parsed -gt [version]'0.2.45'){return}
    foreach($file in @('archive\cyberpunkvrport.archive','config\archive.yaml','config\UserSettings.json','config\input\CyberpunkVRPort_ScannerHud.xml','redscript\scc_lib.dll','scripts\CyberpunkVRPort_EngineStereo\vrport_engine_stereo_menu.reds','lua\CyberpunkVRPort_Stereo\init.lua')){$base+$file}
    if(-not $knownVersion){return}
    if($parsed -ge [version]'0.2.1'){$base+'scripts\CyberpunkVRPort_Optics\vrport_optics.reds'}
    if($parsed -ge [version]'0.2.2'){
        $base+'dxc\dxcompiler.dll';$base+'dxc\dxil.dll'
    }
}

function Get-CyberpunkRecordedRuntimeFiles([string]$GameRoot){
    $path=[IO.Path]::Combine($GameRoot,'.pcvrhub_cyberpunk_25_profile.json')
    if(-not [IO.File]::Exists($path)){return}
    try{$record=[IO.File]::ReadAllText($path) | ConvertFrom-Json -ErrorAction Stop}catch{return}
    foreach($file in @($record.PortRuntimeFiles | Where-Object {$_})){
        if([IO.Path]::IsPathRooted($file) -or $file -match '[:\x00-\x1F]|^[\\/]|[\\/]$|(?:^|[\\/])\.{1,2}(?:[\\/]|$)'){
            throw 'An installed Cyberpunk runtime file path is invalid. Run Repair.'
        }
        [string]$file
    }
}

function Get-CyberpunkPortVersionHint {
    param([string]$GameRoot)
    # Hints only strengthen required files; none establishes an installation,
    # an exact installed version, ownership or a base-game proof.
    $versions=@()
    $selfContained=Test-CyberpunkSelfContainedRoot $GameRoot
    foreach($leaf in @('INSTALL.txt','.pcvrhub_cyberpunk_25_profile.json','.pcvrhub_version')){
        $path=[IO.Path]::Combine($GameRoot,$leaf)
        if(-not [IO.File]::Exists($path)){continue}
        try{
            $text=[IO.File]::ReadAllText($path)
            $value=if($leaf -like '*.json'){[string](($text|ConvertFrom-Json).VRModVersion)}elseif($leaf -eq 'INSTALL.txt'){([regex]::Match($text,'(?im)^CyberpunkVRPort\s+v?(\d+(?:\.\d+){2,3})\s*$')).Groups[1].Value}else{$text.Trim()}
            $v=$null;if([version]::TryParse($value.TrimStart('v','V'),[ref]$v)){if($selfContained){return [string]$v};$versions+=@($v)}
        }catch{}
    }
    if($versions.Count){return [string]($versions|Sort-Object -Descending|Select-Object -First 1)}
    return ''
}
