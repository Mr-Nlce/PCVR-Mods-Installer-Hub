. (Join-Path $PSScriptRoot 'LateNovemberVRSetup.ps1')

function Get-PCVRDSVRProfile {
    return @{Id='dead-space-2008-vr';Title='Dead Space (2008) VR';SteamId='17470';SteamFolder='Dead Space';GameExe='Dead Space.exe';GogProductIds=@('1312818781');
        BaseGameProofFiles=@('Dead Space.exe','global_assets\global_assets\ds_assets\char_str\corp\corcap_cct\corpse_captain.str','17470_install.vdf|goggame-1312818781.info');
        DownloadUrl='https://talemann-vr.com/DeadSpace/';Required=@('dsvr_core.dll','dinput8.dll','openxr_loader.dll','d3d9_dxvk.dll|d3d9_dgvoodoo.dll')}
}

function Get-PCVRDSVRUninstaller([string]$Root) {
    $key='SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{C4BFC59C-31CF-476B-B8DD-D200AFFD8686}_is1'
    foreach($hive in [Microsoft.Win32.RegistryHive]::CurrentUser,[Microsoft.Win32.RegistryHive]::LocalMachine){
        foreach($view in [Microsoft.Win32.RegistryView]::Registry32,[Microsoft.Win32.RegistryView]::Registry64){
            $base=$null;$entry=$null
            try{
                $base=[Microsoft.Win32.RegistryKey]::OpenBaseKey($hive,$view);$entry=$base.OpenSubKey($key)
                if(-not $entry){continue}
                $location=([string]$entry.GetValue('InstallLocation')).Trim().Trim('"')
                if(-not $location){$location=([string]$entry.GetValue('Inno Setup: App Path')).Trim().Trim('"')}
                if(-not $location -or [IO.Path]::GetFullPath($location).TrimEnd('\') -ine [IO.Path]::GetFullPath($Root).TrimEnd('\')){continue}
                $command=[string]$entry.GetValue('UninstallString')
                $m=[regex]::Match($command,'^"([^"]+[.]exe)"|^(.+[.]exe)$')
                if($m.Success){$app=if($m.Groups[1].Success){$m.Groups[1].Value}else{$m.Groups[2].Value};if([IO.Path]::GetDirectoryName($app).TrimEnd('\') -ieq [IO.Path]::GetFullPath($Root).TrimEnd('\') -and (Test-PublisherVrPe $app)){return $app}}
            }finally{if($entry){$entry.Dispose()};if($base){$base.Dispose()}}
        }
    }
    throw 'The DSVR uninstaller was not registered for this folder. Use Windows Installed apps, or rerun DSVR setup here first.'
}

function Invoke-PCVRDSVRSetup {
    param([string]$InstallerFolder,[string]$GameDir,[switch]$Uninstall,[switch]$HubConfirmed)
    $ErrorActionPreference='Stop';$profile=Get-PCVRDSVRProfile
    while($true){
        $work=$null
        try{
            Write-Host '  Dead Space (2008) VR - Talemann DSVR' -ForegroundColor Cyan
            Write-Host '  Use the original Steam or GOG game. EA App and the remake are unsupported.'
            Write-Host '  The publisher wizard patches the game EXE for 4 GB and offers optional HD textures.'
            Write-Host '  Use SteamVR OpenXR or Virtual Desktop VDXR. Oculus and Pimax XR have 32-bit compatibility problems.'
            Show-AntivirusNotice -Compact
            [void](Wait-PCVRExplicitEnter -Message 'After reading this, press Enter to locate the game...')
            $root=if($GameDir){Resolve-PCVRGameInstallRoot -GameId $profile.Id -Path $GameDir}else{Get-PCVRArchiveGameFolder $profile}
            if(-not $root -or -not(Test-PublisherVRGame @{Base=$profile.BaseGameProofFiles} $root)){throw 'Choose the original Steam or GOG game folder or Dead Space.exe.'}
            if(-not (Save-HubRememberedGameFolder -GameId $profile.Id -Title $profile.Title -GameDir $root -ProbeFiles @($profile.GameExe) -UserSelected)){throw 'The verified game folder could not be remembered. Retry before opening the publisher setup.'}
            if(Get-Process -Name 'Dead Space' -ErrorAction SilentlyContinue){throw 'Close Dead Space before changing VR files.'}
            $work=New-PCVRInstallerTempSession -BasePath ([IO.Path]::GetTempPath())
            $logRoot=Join-Path (Get-HubRuntimeRoot) 'Logs';[void][IO.Directory]::CreateDirectory($logRoot)
            $log=Join-Path $logRoot ('dsvr-publisher-'+[guid]::NewGuid().ToString('N')+'.log')
            $settings=Join-Path $root 'dsvr\dsvr_settings.ini'
            $saved=if([IO.File]::Exists($settings)){[IO.File]::ReadAllBytes($settings)}else{$null}
            if($Uninstall){
                $app=Get-PCVRDSVRUninstaller $root
                Write-Host '  Complete the DSVR publisher uninstaller. Personal VR settings and game saves are kept.'
                if(-not $HubConfirmed){[void](Wait-PCVRExplicitEnter -Message 'Press Enter to open the DSVR uninstaller...')}
                try{Invoke-PCVRLateProgram -App $app -Arguments ('/NORESTART /LOG="'+$log+'"') -WorkingDirectory $root -LogDirectory $work}
                finally{if($null -ne $saved){[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($settings));[IO.File]::WriteAllBytes($settings,$saved)}}
                if([IO.File]::Exists((Join-Path $root 'dsvr_core.dll'))){throw 'DSVR is still installed. Complete its uninstaller before retrying.'}
                foreach($name in @('.installed_path','.installed_version')){[IO.File]::Delete((Join-Path $InstallerFolder $name))}
                [IO.File]::Delete((Join-Path $root '.pcvrhub_version'))
                foreach($name in @('installed_path','installed_version')){Reset-PersistentGameStateValue -Game $profile -Name $name}
                Write-Host '  DSVR removed. If needed, verify the original game through Steam or GOG.' -ForegroundColor Green
            }else{
                Write-Host '  Checking official setup versions. Missing future downloads are skipped, please wait...' -ForegroundColor Cyan
                $app=Join-Path $work 'DSVR_Setup.exe';$manual=Get-PCVRRecoveryInput -PathType Leaf
                if($manual -and [IO.Path]::GetExtension($manual) -ieq '.exe' -and [IO.Path]::GetFileName($manual) -ine 'Dead Space.exe'){
                    Copy-Item -LiteralPath $manual -Destination $app;[void](Set-PCVRRecoveryInput '')
                    $version=([Diagnostics.FileVersionInfo]::GetVersionInfo($app)).ProductVersion
                    if(-not(Test-IsTrackableInstalledVersion $version)){$version=Read-PCVRPublisherVersion}
                }else{
                    $release=Resolve-PCVRDSVRSetup
                    $result=Invoke-SafeDownload -Urls @($release.Url) -Destination $app -Label ('DSVR '+$release.Version+' setup') -ManualUrl $profile.DownloadUrl -AllowSkip:$false -FunctionalPayloadOnly -DisableGitHubAssetReresolution
                    if([string]$result -notin @('True','ok','retry')){throw 'The DSVR setup download did not complete.'}
                    $version=if([string]$result -eq 'retry'){Read-PCVRPublisherVersion}else{$release.Version}
                }
                if(-not(Test-PublisherVrPe $app)){throw 'Choose the official DSVR Windows setup EXE, not a web page.'}
                Write-Host ('  In the publisher wizard, confirm this game folder: '+$root) -ForegroundColor Cyan
                Write-Host '  Choose VR Mod only or VR Mod + HD Texture Pack, then finish installation and close Setup.'
                Write-Host '  Follow the wizard progress. The texture option downloads additional files and can take several minutes.'
                [void](Wait-PCVRExplicitEnter -Message 'Press Enter to open DSVR Setup...')
                try{Invoke-PCVRLateProgram -App $app -Arguments ('/SP- /NORESTART /DIR="'+$root+'" /LOG="'+$log+'"') -WorkingDirectory $work -LogDirectory $work}
                finally{if($null -ne $saved){[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($settings));[IO.File]::WriteAllBytes($settings,$saved)}}
                # The shared process adapter returns only after a real exit 0.
                # File observations and generated logs are never completion gates.
                foreach($group in $profile.Required){$found=[bool]@($group.Split('|')|Where-Object {[IO.File]::Exists((Join-Path $root $_))});Write-Information ('Non-blocking publisher file observation: '+$group+'; present='+$found) -InformationAction SilentlyContinue}
                $contract=New-PCVRInstallerContract -Id $profile.Id -GameName $profile.Title -Acquisition External -RequiredInstalledFileGroups @() -PublisherManaged -ReleasePageUrl $profile.DownloadUrl -AntivirusNotice
                [void](Complete-PCVRInstallTransaction -Contract $contract -GameDir $root -Version $version -Route Default -InstalledPathReceiptPaths @((Join-Path $InstallerFolder '.installed_path')) -InstalledVersionReceiptPaths @((Join-Path $InstallerFolder '.installed_version')) -PublisherExitCode 0)
                Write-Host '  Use Start in VR in the Hub. Start your OpenXR runtime first.' -ForegroundColor Green
            }
            Write-Host '';Write-Host '  Somebody has to fix the Ishimura.' -ForegroundColor Magenta
            [void](Wait-PCVRExplicitEnter -Message 'Press Enter to close setup...');return
        }catch{
            if($env:PCVR_HUB_TEST_MODE -eq '1'){throw}
            [void](Invoke-PCVRUniversalRecovery -FailureMessage $_.Exception.Message -GameId $profile.Id -InstallerFolder $InstallerFolder -RecoveryPageUrl $profile.DownloadUrl)
            $GameDir=''
        }finally{if($work){Remove-PCVRInstallerTempSession -Path $work}}
    }
}
