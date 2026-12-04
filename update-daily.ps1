[CmdletBinding()]
param([switch]$Register,[switch]$Disable,[switch]$Enable)
$ErrorActionPreference='Stop'
$script:Root=$PSScriptRoot
$script:Meta=Join-Path $script:Root '.lifecycle'
$script:PublicRepo='https://github.com/jonnyi01/lingda-workbench-release'

function Test-LingdaRunning {
  $running=Get-CimInstance Win32_Process -Filter "Name='LingdaWorkbench.exe' OR Name='lingda-bridge.exe'"
  $owned=@((Join-Path $script:Root 'LingdaWorkbench.exe'),(Join-Path $script:Root 'plugin\lingda-bridge.exe'))
  if(@($running | Where-Object { -not $_.ExecutablePath -or $_.ExecutablePath -in $owned }).Count){return $true}
  # Optional pack installs can continue after the workbench window closes.
  $jobScript=Join-Path $script:Root 'tools\install-job.ps1'
  $workers=Get-CimInstance Win32_Process -Filter "Name='powershell.exe'"
  return [bool](@($workers | Where-Object { $_.CommandLine -and $_.CommandLine.IndexOf($jobScript,[StringComparison]::OrdinalIgnoreCase) -ge 0 }).Count)
}
function Get-LingdaReleaseTag {
  $release=Invoke-RestMethod -Uri 'https://api.github.com/repos/jonnyi01/lingda-workbench-release/releases/latest' -TimeoutSec 20
  $tag=[string]$release.tag_name
  if($tag -notmatch '^v\d+\.\d+\.\d+$' -or $release.draft -or $release.prerelease){throw 'invalid release'}
  if(-not ($release.assets | Where-Object name -eq "lingda-runtime-win64-$tag.zip")){throw 'missing runtime release'}
  return $tag
}
function Invoke-LingdaGit {
  param([string[]]$Arguments)
  # PowerShell 5.1 emits a non-terminating error for normal Git progress on stderr.
  $ErrorActionPreference='Continue'
  $result=& git.exe -C $script:Root -c core.hooksPath=/dev/null -c fetch.recurseSubmodules=false @Arguments 2>$null
  if($Arguments[0] -eq 'merge-base' -and $LASTEXITCODE -le 1){return ($LASTEXITCODE -eq 0)}
  if($LASTEXITCODE -ne 0){throw 'git operation failed'}
  return $result
}
function Install-LingdaRuntime {
  $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  & $exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $script:Root 'install-and-start.ps1') -PrepareOnly | Out-Null
  if($LASTEXITCODE -ne 0){throw 'runtime preparation failed'}
}
function Invoke-LingdaUpdate {
  if(Test-LingdaRunning){return 'running'}
  if((Invoke-LingdaGit @('branch','--show-current')) -ne 'main'){return 'other-branch'}
  if(Invoke-LingdaGit @('status','--porcelain','--untracked-files=no')){return 'dirty'}
  $base=Invoke-LingdaGit @('rev-parse','HEAD')
  $tag=Get-LingdaReleaseTag
  Invoke-LingdaGit @('fetch','--no-tags',$script:PublicRepo,"refs/tags/$tag") | Out-Null
  $target=Invoke-LingdaGit @('rev-parse','FETCH_HEAD^{commit}')
  $pending=Join-Path $script:Meta 'runtime-update.pending'
  $changed=$base -ne $target
  if($changed -and (Invoke-LingdaGit @('merge-base','--is-ancestor',$target,$base))){
    $changed=$false  # Keep local instructions which are ahead of the release tag.
  }
  if($changed){
    if(-not (Invoke-LingdaGit @('merge-base','--is-ancestor',$base,$target))){return 'diverged'}
    $paths=Invoke-LingdaGit @('diff','--name-only',$base,$target)
    if($paths -match '^(data|media|workbench-input|\.lifecycle)(/|$)'){return 'protected-files'}
    if(Test-LingdaRunning){return 'running'}
    if((Invoke-LingdaGit @('branch','--show-current')) -ne 'main' -or (Invoke-LingdaGit @('rev-parse','HEAD')) -ne $base -or (Invoke-LingdaGit @('status','--porcelain','--untracked-files=no'))){return 'dirty'}
    [IO.File]::WriteAllText($pending,'pending')
    Invoke-LingdaGit @('merge','--ff-only',$target)|Out-Null
  }
  if(-not (Test-Path -LiteralPath $pending)){return 'current'}
  if(Test-LingdaRunning){return 'running'}
  Install-LingdaRuntime
  [IO.File]::Delete($pending)
  return 'updated'
}

if($MyInvocation.InvocationName -eq '.'){return}
$null=New-Item -ItemType Directory -Path $script:Meta -Force
$disabled=Join-Path $script:Meta 'daily-update.disabled'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent().Name
$hash=[Security.Cryptography.SHA256]::Create()
try{
  $id=[BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($identity+'|'+$script:Root.ToLowerInvariant()))).Replace('-','').Substring(0,16)
}finally{$hash.Dispose()}
$taskName='LingdaDailyUpdate-'+$id
if($Disable){
  [IO.File]::WriteAllText($disabled,'disabled')
  if(Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue){Unregister-ScheduledTask -TaskName $taskName -Confirm:$false}
  Write-Host '已关闭灵搭每日更新，可继续手动更新。'
  return
}
if($Enable){[IO.File]::Delete($disabled)}
if(Test-Path -LiteralPath $disabled){return}
if($Register -or $Enable){
  $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $argument='-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+$PSCommandPath+'"'
  $action=New-ScheduledTaskAction -Execute $exe -Argument $argument -WorkingDirectory $script:Root
  $trigger=New-ScheduledTaskTrigger -Daily -At ([datetime]::Today.AddHours(3))
  $principal=New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
  $options=New-ScheduledTaskSettingsSet -StartWhenAvailable -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Minutes 35)
  Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Settings $options -Force | Out-Null
  Write-Host '每日更新已开启。工作台运行时暂缓。'
  return
}

$env:GIT_TERMINAL_PROMPT='0'
$env:GCM_INTERACTIVE='Never'
$result='failed'
try{$result=Invoke-LingdaUpdate}
finally{
  [IO.File]::WriteAllText((Join-Path $script:Meta 'daily-update.log'),((Get-Date -Format o)+' '+$result+[Environment]::NewLine))
}
