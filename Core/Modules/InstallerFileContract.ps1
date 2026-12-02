# Shared file roles for explicitly migrated installers and their catalog evidence.
# Package presence, installed presence, detection and preservation are independent.

function global:ConvertTo-PCVRFileSystemIOPath {
    param([AllowNull()][AllowEmptyString()][string]$Path)
    if([IO.Path]::DirectorySeparatorChar -ne '\' -or -not $Path -or $Path.Length -lt 240 -or $Path.StartsWith('\\?\')){return $Path}
    $absolute=[IO.Path]::GetFullPath($Path)
    if($absolute.StartsWith('\\')){return '\\?\UNC\'+$absolute.Substring(2)}
    return '\\?\'+$absolute
}

function global:ConvertTo-PCVRContractRelativePath {
    param([Parameter(Mandatory=$true)][string]$Path)
    $value=$Path.Trim().Replace('/','\')
    if(-not $value -or $value -match '^[\\/]|:|[|*?]|(^|\\)\.\.?($|\\)' -or [IO.Path]::IsPathRooted($value)){
        throw ('File-contract paths must be literal and relative: '+$Path)
    }
    return $value
}

function global:New-PCVRFileContract {
    param([Parameter(Mandatory=$true)][string]$Id,[Parameter(Mandatory=$true)][object[]]$Rules)
    if($Id -notmatch '^[a-z0-9][a-z0-9._-]*$'){throw 'A stable file-contract ID is required.'}
    $ids=@{};$normalized=@()
    $allowed=@('Id','Paths','PackagePaths','Role','RequiredInPackage','RequiredInstalled','RequiredForDetection','PreserveExisting','GeneratedBy','PackageIfTargetMissing')
    foreach($rule in $Rules){
        if($rule -isnot [Collections.IDictionary]){throw 'Each file rule must be a declaration.'}
        foreach($key in $rule.Keys){if($key -notin $allowed){throw ('Unknown file-rule property: '+$key)}}
        foreach($flag in @('RequiredInPackage','RequiredInstalled','RequiredForDetection','PreserveExisting','PackageIfTargetMissing')){
            if($rule.Contains($flag) -and $rule[$flag] -isnot [bool]){throw ('File-rule flags must be true or false values: '+$flag)}
        }
        $key=(''+$rule['Id']).Trim()
        if(-not $key -or $ids.ContainsKey($key)){throw ('Missing or repeated file-rule ID: '+$key)}
        $ids[$key]=$true
        $paths=@($rule['Paths']|ForEach-Object {ConvertTo-PCVRContractRelativePath -Path $_}|Select-Object -Unique)
        if(-not $paths.Count){throw ('File rule has no target paths: '+$key)}
        $packagePaths=@(if($rule.Contains('PackagePaths')){$rule['PackagePaths']|ForEach-Object {ConvertTo-PCVRContractRelativePath -Path $_}|Select-Object -Unique}else{$paths})
        if([bool]$rule['RequiredInPackage'] -and -not $packagePaths.Count){throw ('Required package rule has no publisher path: '+$key)}
        $generated=if($rule['GeneratedBy']){[string]$rule['GeneratedBy']}else{'Publisher'}
        if($generated -notin @('Publisher','Installer','Game','OriginalGame')){throw ('Unknown file producer: '+$generated)}
        if($generated -ne 'Publisher' -and [bool]$rule['RequiredInPackage']){throw ('A generated or original-game file cannot be a publisher archive requirement: '+$key)}
        if([bool]$rule['PackageIfTargetMissing'] -and -not [bool]$rule['RequiredInPackage']){throw ('Conditional package requirement needs RequiredInPackage: '+$key)}
        if([bool]$rule['RequiredForDetection']){
            foreach($path in $paths){
                if($path -match '(?i)(^|\\)(\.installed_(path|version)(_[\w.-]+)?|\.pcvrhub_version(_[\w.-]+)?|\.pcvrhub.*(ownership|install).*\.(csv|tsv)|install_[\w.-]+\.json)$'){
                    throw ('A receipt is not evidence of VR runtime files: '+$path)
                }
            }
        }
        $normalized+=[pscustomobject]@{
            Id=$key;Paths=$paths;PackagePaths=$packagePaths;Role=[string]$rule['Role']
            RequiredInPackage=[bool]$rule['RequiredInPackage'];RequiredInstalled=[bool]$rule['RequiredInstalled']
            RequiredForDetection=[bool]$rule['RequiredForDetection'];PreserveExisting=[bool]$rule['PreserveExisting']
            GeneratedBy=$generated;PackageIfTargetMissing=[bool]$rule['PackageIfTargetMissing']
        }
    }
    if(-not $normalized.Count){throw 'A file contract requires file roles.'}
    return [pscustomobject]@{SchemaVersion=1;Id=$Id;Rules=$normalized}
}

function global:Get-PCVRFileContract {
    param([Parameter(Mandatory=$true)][string]$Id,[string]$DefinitionsPath=(Join-Path $PSScriptRoot 'InstallerFileContracts.psd1'))
    $data=Import-PowerShellDataFile -LiteralPath $DefinitionsPath -ErrorAction Stop
    if($data.SchemaVersion -ne 1 -or -not $data.Profiles.ContainsKey($Id)){throw ('Unknown file contract: '+$Id)}
    return New-PCVRFileContract -Id $Id -Rules @($data.Profiles[$Id])
}

function global:Get-PCVRFileContractGroups {
    param([Parameter(Mandatory=$true)]$Contract,[Parameter(Mandatory=$true)][ValidateSet('Package','Installed','Detection')][string]$Stage,[string]$GameDir='')
    if(-not $Contract -or $Contract.SchemaVersion -ne 1){throw 'A valid file contract is required.'}
    foreach($rule in $Contract.Rules){
        $required=switch($Stage){Package{$rule.RequiredInPackage};Installed{$rule.RequiredInstalled};Detection{$rule.RequiredForDetection}}
        if(-not $required){continue}
        if($Stage -eq 'Package' -and $rule.PackageIfTargetMissing -and $GameDir){
            $present=@($rule.Paths|Where-Object {[IO.File]::Exists((ConvertTo-PCVRFileSystemIOPath ([IO.Path]::Combine($GameDir,$_.Replace('\',[IO.Path]::DirectorySeparatorChar)))))})
            if($present.Count){continue}
        }
        $paths=if($Stage -eq 'Package'){@($rule.PackagePaths)}else{@($rule.Paths)}
        $paths -join '|'
    }
}

function global:Get-PCVRFileContractPreservedPaths {
    param([Parameter(Mandatory=$true)]$Contract)
    @($Contract.Rules|Where-Object PreserveExisting|ForEach-Object {$_.Paths}|Select-Object -Unique)
}

function global:Test-PCVRFileContract {
    param([Parameter(Mandatory=$true)]$Contract,[Parameter(Mandatory=$true)][string]$Root,[Parameter(Mandatory=$true)][ValidateSet('Package','Installed','Detection')][string]$Stage,[string]$GameDir='',[string]$Phase='',[switch]$NoLog)
    $rootPath=[IO.Path]::GetFullPath($Root)
    $missing=@();$present=@();$checked=@()
    foreach($group in @(Get-PCVRFileContractGroups -Contract $Contract -Stage $Stage -GameDir $GameDir)){
        $found=$false
        foreach($relative in @($group -split '\|')){
            $safe=ConvertTo-PCVRContractRelativePath -Path $relative
            $path=[IO.Path]::Combine($rootPath,$safe.Replace('\',[IO.Path]::DirectorySeparatorChar))
            $exists=[IO.File]::Exists((ConvertTo-PCVRFileSystemIOPath $path))
            $checked+=[pscustomobject]@{Path=$path;Present=$exists}
            if(-not $NoLog){
                $detail='File check ['+$Phase+'/'+$Stage+']: '+$path+' = '+$exists
                Write-Information -MessageData $detail -Tags 'PCVRFileCheck' -InformationAction SilentlyContinue
                if(-not (Get-Variable PCVRInstallerFileCheckDiagnostics -Scope Global -ErrorAction SilentlyContinue)){
                    $global:PCVRInstallerFileCheckDiagnostics=[Collections.Generic.List[string]]::new()
                }
                if($global:PCVRInstallerFileCheckDiagnostics.Count -ge 2048){$global:PCVRInstallerFileCheckDiagnostics.RemoveAt(0)}
                [void]$global:PCVRInstallerFileCheckDiagnostics.Add($detail)
            }
            if($exists){$found=$true;$present+=$path;break}
        }
        if(-not $found){$missing+=$group}
    }
    [pscustomobject]@{Complete=($missing.Count -eq 0);Missing=$missing;Present=$present;Checked=$checked;ContractId=$Contract.Id;Stage=$Stage}
}

function global:Assert-PCVRFileContract {
    param([Parameter(Mandatory=$true)]$Contract,[Parameter(Mandatory=$true)][string]$Root,[Parameter(Mandatory=$true)][ValidateSet('Package','Installed','Detection')][string]$Stage,[string]$GameDir='',[string]$Phase='')
    $result=Test-PCVRFileContract -Contract $Contract -Root $Root -Stage $Stage -GameDir $GameDir -Phase $Phase
    if(-not $result.Complete){
        if($Stage -eq 'Installed'){throw ('Installed payload is incomplete; missing evidence: '+($result.Missing -join ', '))}
        throw ('Required files are missing ('+$Stage+'): '+($result.Missing -join ', '))
    }
}

function global:Find-PCVRFileContractPayloadRoot {
    param([Parameter(Mandatory=$true)]$Contract,[Parameter(Mandatory=$true)][string]$ExtractDir,[string]$GameDir='')
    $root=[IO.Path]::GetFullPath($ExtractDir).TrimEnd('\','/')
    if(-not [IO.Directory]::Exists($root)){throw 'The extracted publisher folder is missing.'}
    $comparison=if([IO.Path]::DirectorySeparatorChar -eq '\'){[StringComparison]::OrdinalIgnoreCase}else{[StringComparison]::Ordinal}
    $pathComparer=if([IO.Path]::DirectorySeparatorChar -eq '\'){[StringComparer]::OrdinalIgnoreCase}else{[StringComparer]::Ordinal}
    $candidates=[Collections.Generic.Dictionary[string,bool]]::new($pathComparer);$candidates[$root]=$true
    $anchors=@(Get-PCVRFileContractGroups -Contract $Contract -Stage Package -GameDir $GameDir|ForEach-Object {$_ -split '\|'}|Select-Object -Unique)
    if(-not $anchors.Count){throw 'Payload discovery requires functional publisher-file requirements.'}
    foreach($file in @(Get-ChildItem -LiteralPath $root -Recurse -File -Force -ErrorAction Stop)){
        foreach($anchor in $anchors){
            $suffix=[IO.Path]::DirectorySeparatorChar+$anchor.Replace('\',[IO.Path]::DirectorySeparatorChar)
            if($file.FullName.EndsWith($suffix,$comparison)){
                $candidate=$file.FullName.Substring(0,$file.FullName.Length-$suffix.Length)
                if($candidate.Equals($root,$comparison) -or $candidate.StartsWith($root+[IO.Path]::DirectorySeparatorChar,$comparison)){$candidates[$candidate]=$true}
            }
        }
    }
    $scored=@(foreach($candidate in $candidates.Keys){
        $proof=Test-PCVRFileContract -Contract $Contract -Root $candidate -Stage Package -GameDir $GameDir -NoLog
        [pscustomobject]@{Path=$candidate;Score=$proof.Present.Count;Complete=$proof.Complete}
    })
    $best=@($scored|Sort-Object Score -Descending)
    $winners=@($best|Where-Object {$_.Score -eq $best[0].Score})
    if($winners.Count -ne 1){throw 'The archive has multiple possible payload roots. Use a package with one matching mod payload.'}
    return $winners[0].Path
}
