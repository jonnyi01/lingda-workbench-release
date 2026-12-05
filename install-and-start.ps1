# Windows 商业发行包安装与启动
[CmdletBinding()]
param(
  [int]$Port = 5440,
  [string]$GatewayUrl,
  [Alias('Update')][switch]$UpdateRuntime,
  [switch]$PrepareOnly,
  [switch]$NoBrowser,
  [switch]$OpenExternalBrowser,
  [switch]$SkipPluginRegistration
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$script:Repo = $PSScriptRoot
$script:MarketName = 'lingda-workbench-bridge-local'
$script:PluginName = 'lingda-workbench-bridge'
$runtimeNames = @('LingdaWorkbench.exe', 'plugin/lingda-bridge.exe')
$runtimeFileHashes = @('df636113c171295e7c26ef90f19558560314eb948666784b80b024232b10c0a3', 'd32b32bb9cb02d9e058201b98ea0afc281ec8a1250936d605cb0a255fd9f9a7c')
$runtimeUrl = 'https://github.com/jonnyi01/lingda-workbench-release/releases/download/v0.3.1/lingda-runtime-win64-v0.3.1.zip'
$runtimeHash = '33d6a246a0ff78c871641904144b8d184bfa2b952622cd0f332b39181a2ff33a'
$mediaNames = @('bin/ffmpeg.exe', 'bin/ffprobe.exe')
$mediaUrls = @(
  'https://www.gyan.dev/ffmpeg/builds/packages/ffmpeg-9.0.2-essentials_build.zip',
  'https://github.com/GyanD/codexffmpeg/releases/download/9.0.2/ffmpeg-9.0.2-essentials_build.zip'
)
$mediaHash = '60f467265b1e312373dbcd92200c2618a74850f98d3d078e94296bb3fa2047ba'

function Say {
  param([string]$Text)
  Write-Host $Text
}

function Fail {
  param([string]$Text)
  Write-Host ''
  Write-Host ('安装未完成：' + $Text) -ForegroundColor Red
  Write-Host '把上面的中文提示原样发给 Codex 或交付方即可。'
  exit 1
}

function Warn {
  param([string]$Text)
  Write-Host ('提示：' + $Text) -ForegroundColor Yellow
}

function Set-TomlEntry {
  param($Lines,[string]$Header,[string]$Key,[string]$KeyLine,[string[]]$DefaultBody)
  $start = -1
  for($i = 0; $i -lt $Lines.Count; $i++){
    if($Lines[$i].Trim() -eq $Header){ $start = $i; break }
  }
  if($start -lt 0){
    if($Lines.Count -gt 0 -and $Lines[$Lines.Count-1].Trim() -ne ''){ $Lines.Add('') }
    $Lines.Add($Header)
    foreach($entry in $DefaultBody){ $Lines.Add($entry) }
    return
  }
  $end = $Lines.Count
  for($i = $start + 1; $i -lt $Lines.Count; $i++){
    if($Lines[$i].TrimStart().StartsWith('[')){ $end = $i; break }
  }
  $keyPattern = '^\s*' + [regex]::Escape($Key) + '\s*='
  for($i = $start + 1; $i -lt $end; $i++){
    if($Lines[$i] -match $keyPattern){ $Lines[$i] = $KeyLine; return }
  }
  $Lines.Insert($start + 1, $KeyLine)
}

function Sync-CodexConfig {
  param([string]$MarketRoot)
  $codexHome = $env:CODEX_HOME
  if (-not $codexHome) { $codexHome = Join-Path $env:USERPROFILE '.codex' }
  if (-not (Test-Path -LiteralPath $codexHome)) { New-Item -ItemType Directory -Path $codexHome -Force | Out-Null }
  $configPath = Join-Path $codexHome 'config.toml'
  $raw = ''
  if (Test-Path -LiteralPath $configPath) { $raw = [IO.File]::ReadAllText($configPath, [Text.Encoding]::UTF8) }
  $lines = [Collections.Generic.List[string]]::new()
  if ($raw.Length -gt 0) { foreach($line in ($raw -split "\r?\n")) { $lines.Add($line) } }

  $sourceLine = "source = '" + $MarketRoot.Replace("'", "''") + "'"
  Set-TomlEntry -Lines $lines -Header ('[marketplaces.' + $script:MarketName + ']') -Key 'source' -KeyLine $sourceLine -DefaultBody @('source_type = "local"', $sourceLine)
  Set-TomlEntry -Lines $lines -Header ('[plugins."' + $script:PluginName + '@' + $script:MarketName + '"]') -Key 'enabled' -KeyLine 'enabled = true' -DefaultBody @('enabled = true')

  $text = ($lines -join "`n").TrimEnd() + "`n"
  if ($text -ne $raw) {
    if (Test-Path -LiteralPath $configPath) {
      $backup = $configPath + '.bak-lingda-' + (Get-Date).ToString('yyyyMMdd-HHmmss')
      Copy-Item -LiteralPath $configPath -Destination $backup -Force
    }
    [IO.File]::WriteAllText($configPath, $text, (New-Object Text.UTF8Encoding($false)))
  }
  return $configPath
}

$toolManifestHash = 'ba497dfa98187770411f782d601d771ba73cd28622e85b6563e7fef99eaa6589'
$toolDir=Join-Path $script:Repo 'tools'
$toolManifest=Join-Path $toolDir 'SHA256SUMS.txt'
try {
  if((Get-FileHash -LiteralPath $toolManifest).Hash -ne $toolManifestHash){throw '工具组件清单版本不匹配。'}
  foreach($line in [IO.File]::ReadAllLines($toolManifest)){
    if($line -notmatch '^([0-9a-f]{64})  ([a-zA-Z0-9/_\.-]+)$'){throw '工具组件清单格式错误。'}
    $expected=$matches[1]
    $file=Join-Path $toolDir $matches[2]
    if((Get-FileHash -LiteralPath $file).Hash -ne $expected){throw '工具组件文件校验失败。'}
  }
}catch{Fail ('工具下载入口文件不完整，请在原目录更新发行仓。'+$_.Exception.Message)}

function Test-Health {
  param([int]$P)
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ('http://127.0.0.1:' + $P + '/api/health') -TimeoutSec 2
    if ([int]$r.StatusCode -ne 200) { return $null }
    return ($r.Content | ConvertFrom-Json)
  } catch {
    return $null
  }
}

function Get-PortOwner {
  param([int]$P)
  try {
    $conn = Get-NetTCPConnection -LocalPort $P -State Listen -ErrorAction Stop | Select-Object -First 1
    if (-not $conn) { return $null }
    $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
    $name = '未知程序'
    if ($proc) { $name = $proc.ProcessName }
    return [pscustomobject]@{ pid = $conn.OwningProcess; name = $name }
  } catch {
    return $null
  }
}

function Enable-DailyUpdates {
  try { & (Join-Path $script:Repo 'update-daily.ps1') -Register }
  catch { Warn '未能注册每日更新，仍可手动更新。' }
}

function Assert-WorkbenchIdle {
  $owned=@($app,$bridgeExe)
  $running=Get-CimInstance Win32_Process -Filter "Name='LingdaWorkbench.exe' OR Name='lingda-bridge.exe'"
  if($running | Where-Object { -not $_.ExecutablePath -or $_.ExecutablePath -in $owned }){
    throw '工作台正在使用，后台更新暂缓。'
  }
}

function Get-VerifiedDownload {
  param([string[]]$Urls,[string]$Expected,[string]$Target)
  $curlExe=Join-Path $env:SystemRoot 'System32\curl.exe'
  foreach ($url in $Urls) {
    try {
      if (Test-Path -LiteralPath $curlExe -PathType Leaf) {
        & $curlExe --fail --silent --show-error --location --connect-timeout 20 --max-time 900 --speed-limit 4096 --speed-time 45 --output $Target $url
        if ($LASTEXITCODE -ne 0) { throw '下载线路超时或不可用。' }
      } else {
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $Target -TimeoutSec 180
      }
      if ((Get-FileHash -LiteralPath $Target).Hash -ne $Expected) { throw '归档校验失败。' }
      return
    } catch { $downloadFailure=$_.Exception.Message }
  }
  throw ('无法下载或校验 Windows 组件。' + $downloadFailure)
}

function Install-Runtime {
  param([scriptblock]$BeforeReplace,[bool]$NeedRuntime,[bool]$NeedMedia)
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $scratch = Join-Path ([IO.Path]::GetTempPath()) ('lingda-runtime-' + [guid]::NewGuid().ToString('N'))
  $null = New-Item -ItemType Directory -Path $scratch
  $applied = @()
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $installNames=@()
    if ($NeedRuntime) {
      Say '正在下载并校验灵搭运行组件…'
      $archiveFile=Join-Path $scratch 'runtime.zip'
      Get-VerifiedDownload -Urls @($runtimeUrl) -Expected $runtimeHash -Target $archiveFile
      $archive=[IO.Compression.ZipFile]::OpenRead($archiveFile)
      try {
        foreach ($file in $runtimeNames) {
          $entry=$archive.GetEntry($file)
          if (-not $entry) { throw ('归档缺少 '+$file) }
          [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $scratch ('file-'+$installNames.Count)))
          $installNames+=$file
        }
      } finally { $archive.Dispose() }
    }
    if ($NeedMedia) {
      Say '正在下载并校验 Gyan 官方剪辑工具…'
      $archiveFile=Join-Path $scratch 'ffmpeg.zip'
      Get-VerifiedDownload -Urls $mediaUrls -Expected $mediaHash -Target $archiveFile
      $archive=[IO.Compression.ZipFile]::OpenRead($archiveFile)
      try {
        foreach ($file in $mediaNames) {
          $entry=$archive.GetEntry('ffmpeg-9.0.2-essentials_build/'+$file)
          if (-not $entry) { throw ('官方剪辑工具包缺少 '+$file) }
          [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $scratch ('file-'+$installNames.Count)))
          $installNames+=$file
        }
      } finally { $archive.Dispose() }
    }
    if ($BeforeReplace) { & $BeforeReplace }
    foreach ($dir in @('bin','plugin')) {
      $targetDir=Join-Path $script:Repo $dir
      if (Test-Path -LiteralPath $targetDir) {
        if ((Get-Item -LiteralPath $targetDir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
          throw '运行组件目录存在重定向，请使用正常解压的目录。'
        }
      } else { $null=New-Item -ItemType Directory -Path $targetDir }
    }
    for ($index=0; $index -lt $installNames.Count; $index++) {
      $target=Join-Path $script:Repo $installNames[$index]
      $stage=$target+'.lingda-'+[guid]::NewGuid().ToString('N')
      try {
        [IO.File]::Copy((Join-Path $scratch ("file-" + $index)),$stage)
        $exists=Test-Path -LiteralPath $target
        if ($exists) {
          if ((Get-Item -LiteralPath $target -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw '运行文件存在重定向。' }
          $backup=$stage+'.old'
          [IO.File]::Replace($stage,$target,$backup)
        } else {
          [IO.File]::Move($stage,$target)
          $backup=$null
        }
        $applied += [pscustomobject]@{Target=$target;Backup=$backup}
      } finally {
        if ([IO.File]::Exists($stage)) { [IO.File]::Delete($stage) }
      }
    }
    Say '运行组件校验并安装完成。'
  } catch {
    for ($index=$applied.Count-1; $index -ge 0; $index--) {
      $change=$applied[$index]
      if ($change.Backup -and [IO.File]::Exists($change.Backup)) {
        [IO.File]::Replace($change.Backup,$change.Target,$null)
      } elseif (-not $change.Backup) { [IO.File]::Delete($change.Target) }
    }
    throw
  } finally {
    Get-ChildItem -LiteralPath $scratch -File | ForEach-Object { [IO.File]::Delete($_.FullName) }
    [IO.Directory]::Delete($scratch)
  }
  foreach ($change in $applied) { if ($change.Backup) { [IO.File]::Delete($change.Backup) } }
}

$app = Join-Path $script:Repo 'LingdaWorkbench.exe'
$bridgeExe = Join-Path $script:Repo 'plugin\lingda-bridge.exe'
$ffmpeg = Join-Path $script:Repo 'bin\ffmpeg.exe'
$probe = Join-Path $script:Repo 'bin\ffprobe.exe'
if($PrepareOnly){
  try{
    Assert-WorkbenchIdle
    $replace=$false
    for($index=0; -not $replace -and $index -lt $runtimeNames.Count; $index++){
      $installed=Join-Path $script:Repo $runtimeNames[$index]
      $replace=-not (Test-Path -LiteralPath $installed -PathType Leaf) -or (Get-FileHash -LiteralPath $installed).Hash -ne $runtimeFileHashes[$index]
    }
    if($replace){Install-Runtime -BeforeReplace {Assert-WorkbenchIdle} -NeedRuntime $true -NeedMedia $false}
    $marketFile=Join-Path $script:Repo '.agents/plugins/marketplace.json'
    $pluginJsonPath=Join-Path $script:Repo 'plugin/.codex-plugin/plugin.json'
    if(!$SkipPluginRegistration -and ((Test-Path -LiteralPath $marketFile) -or (Test-Path -LiteralPath $pluginJsonPath))){
      $pluginId=$script:PluginName + '@' + $script:MarketName
      try { $null = Sync-CodexConfig -MarketRoot $script:Repo } catch { Warn ('Codex 插件配置同步失败：' + $_.Exception.Message) }
      $cli=Get-Command codex -ErrorAction SilentlyContinue
      if($cli){
        & $cli.Source plugin marketplace add $script:Repo --json 2>$null | Out-Null
        & $cli.Source plugin add $pluginId --json 2>$null | Out-Null
      }
    }
    exit 0
  }catch{Fail $_.Exception.Message}
}
# ---------------- 3. 端口 ----------------
$digest = [Security.Cryptography.SHA256]::Create()
try {
  $folderId = ([BitConverter]::ToString($digest.ComputeHash([Text.Encoding]::UTF8.GetBytes((Resolve-Path -LiteralPath $script:Repo).Path.ToLowerInvariant().Replace('\', '/'))))).Replace('-', '').ToLowerInvariant()
} finally { $digest.Dispose() }
if ($Port -lt 1 -or $Port -gt 65535) { Fail '请输入 1 到 65535 之间的端口。' }
$explicitPort=$PSBoundParameters.ContainsKey('Port')
$listenerPorts=[Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners().Port
if ($Port -in $listenerPorts) {
  $health=Test-Health -P $Port
  if ($health.releaseFolderId -ne $folderId) {
    if ($explicitPort) { Fail ("端口 $Port 已占用，请选择其他端口。") }
    $Port=5445..5499 | Where-Object { $_ -notin $listenerPorts } | Select-Object -First 1
    if (-not $Port) { Fail '没有找到可用的预览端口。' }
  }
}
$alreadyRunning=$Port -in $listenerPorts
if ($Port -ne 5440) { $SkipPluginRegistration=$true }
$needRuntime=$UpdateRuntime.IsPresent
for ($index=0; -not $needRuntime -and $index -lt $runtimeNames.Count; $index++) {
  $installed=Join-Path $script:Repo $runtimeNames[$index]
  $needRuntime=-not (Test-Path -LiteralPath $installed -PathType Leaf) -or
    (Get-FileHash -LiteralPath $installed).Hash -ne $runtimeFileHashes[$index]
}
$missingMedia=@($mediaNames | Where-Object { -not (Test-Path -LiteralPath (Join-Path $script:Repo $_) -PathType Leaf) })
if ($needRuntime -or $missingMedia.Count -gt 0) {
  $stopOwned=$null
  if ($alreadyRunning) {
    $stopOwned={
      $owner=Get-PortOwner -P $Port
      $process=if($owner){ Get-Process -Id $owner.pid -ErrorAction SilentlyContinue }
      if (-not $process -or $process.Path -ne $app) { throw '未能确认正在运行的是当前目录工作台。' }
      Stop-Process -InputObject $process
      $null=$process.WaitForExit(5000)
      if (-not $process.HasExited) { throw '工作台未退出，请关闭当前工作台后重试。' }
    }
  }
  try { Install-Runtime -BeforeReplace $stopOwned -NeedRuntime $needRuntime -NeedMedia ($missingMedia.Count -gt 0) } catch { Fail ('无法更新运行组件。' + $_.Exception.Message) }
  $alreadyRunning=$false
}
Say ('工作台端口：' + $Port)

# ---------------- 4. Codex 插件注册 ----------------
$marketRoot = $script:Repo
$marketJson = Join-Path $script:Repo '.agents\plugins\marketplace.json'
$pluginDir = Join-Path $script:Repo 'plugin'
$pluginJson = Join-Path $pluginDir '.codex-plugin\plugin.json'
$pluginReady = $false

if (-not (Test-Path -LiteralPath $marketJson -PathType Leaf)) {
  if (Test-Path -LiteralPath $pluginJson -PathType Leaf) {
    try {
      $marketDir = Join-Path $script:Repo '.agents\plugins'
      if (-not (Test-Path -LiteralPath $marketDir)) { New-Item -ItemType Directory -Path $marketDir -Force | Out-Null }
      $marketObject = [ordered]@{
        name = $script:MarketName
        interface = [ordered]@{ displayName = '灵搭工作台桥接' }
        plugins = @(
          [ordered]@{
            name = $script:PluginName
            source = [ordered]@{ source = 'local'; path = './plugin' }
            policy = [ordered]@{ installation = 'AVAILABLE'; authentication = 'ON_INSTALL' }
            category = 'Productivity'
          }
        )
      }
      $marketText = $marketObject | ConvertTo-Json -Depth 6
      [IO.File]::WriteAllText($marketJson, $marketText, (New-Object Text.UTF8Encoding($false)))
      Say '已生成插件市场描述（相对路径）'
    } catch {
      Warn ('无法生成插件市场描述：' + $_.Exception.Message)
    }
  }
}

if (Test-Path -LiteralPath $marketJson -PathType Leaf) {
  try {
    $market = Get-Content -LiteralPath $marketJson -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($market.name) { $script:MarketName = [string]$market.name }
    if ($market.plugins -and $market.plugins.Count -gt 0 -and $market.plugins[0].name) { $script:PluginName = [string]$market.plugins[0].name }
    $sourceRel = './plugin'
    if ($market.plugins -and $market.plugins.Count -gt 0 -and $market.plugins[0].source -and $market.plugins[0].source.path) {
      $sourceRel = [string]$market.plugins[0].source.path
    }
    $payloadDir = Join-Path $marketRoot $sourceRel
    if (Test-Path -LiteralPath (Join-Path $payloadDir '.codex-plugin\plugin.json') -PathType Leaf) {
      $pluginReady = $true
    } else {
      Warn '插件市场描述存在，但插件文件不完整，跳过插件注册'
    }
  } catch {
    Warn '插件市场描述无法读取，跳过插件注册'
  }
}

if ($pluginReady -and -not $SkipPluginRegistration) {
  $runtimePath=Join-Path $pluginDir 'runtime.json'
  $runtimeText=@{baseUrl=('http://127.0.0.1:'+$Port+'/')} | ConvertTo-Json -Compress
  if (([IO.File]::ReadAllText($runtimePath) | ConvertFrom-Json).baseUrl -ne ('http://127.0.0.1:'+$Port+'/')) {
    Fail '桥接地址与发行配置不匹配，请恢复发行配置后重试。'
  }
  $codexCmd = Get-Command codex -ErrorAction SilentlyContinue
  $registered = $false
  if ($codexCmd) {
    Say '正在通过 Codex 注册插件（不会修改系统目录）…'
    & $codexCmd.Source plugin marketplace add $marketRoot --json 2>$null | Out-Null
    & $codexCmd.Source plugin add ($script:PluginName + '@' + $script:MarketName) --json 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $registered = $true }
  }

  try {
    $configPath = Sync-CodexConfig -MarketRoot $marketRoot
    $registered = $true
    $sourceLine = "source = '" + $marketRoot.Replace("'", "''") + "'"
    if ([IO.File]::ReadAllText($configPath, [Text.Encoding]::UTF8).Contains($sourceLine)) {
      Say ('插件配置已核对：' + $configPath)
    } else {
      Warn '插件配置已写入，但没有核对到当前安装目录，请关闭 Codex 后重新运行安装脚本。'
    }
  } catch {
    $detailLog = Join-Path $script:Repo '.lifecycle\plugin-register.log'
    try {
      $logDir = Split-Path -Parent $detailLog
      if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
      [IO.File]::AppendAllText($detailLog, ((Get-Date).ToString('o') + ' ' + $_.Exception.Message + [Environment]::NewLine), (New-Object Text.UTF8Encoding($false)))
    } catch { }
    Warn '插件注册没有完成：可能是 Codex 正在运行占用了配置，或当前 Windows 用户没有配置目录写权限。网页仍可用，但 Codex 暂时不能驱动工作台；请关闭 Codex 后重试一次。'
  }
  if (-not $registered) { Warn '本次未完成插件注册，工作台网页功能不受影响。' }
  Say '若 Codex 正在运行，请完全退出后重新打开，并新开一个对话，插件才会加载最新工具。'
} elseif (-not $SkipPluginRegistration) {
  Warn '仓库内没有找到插件包（plugin 或 .agents\plugins\marketplace.json），跳过插件注册。'
}

if ($alreadyRunning) {
  Enable-DailyUpdates
  $runningUrl = 'http://127.0.0.1:' + $Port + '/'
  Say ''
  Say '工作台已经在运行，无需重复启动：'
  Say ('  地址：' + $runningUrl)
  if ($OpenExternalBrowser -and -not $NoBrowser) { Start-Process $runningUrl | Out-Null }
  exit 0
}

# ---------------- 5. 启动 ----------------
Say '正在启动工作台…'
$logDir = Join-Path $script:Repo '.lifecycle'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$outLog = Join-Path $logDir 'manual-service.log'
$errLog = Join-Path $logDir 'manual-service.err.log'
$oldPort = $env:PORT
$oldGateway = $env:LINGDA_GATEWAY_URL
try {
  $env:PORT = [string]$Port
  if ($GatewayUrl) { $env:LINGDA_GATEWAY_URL = $GatewayUrl }
  $started = Start-Process -FilePath $app -WorkingDirectory $script:Repo -WindowStyle Hidden -RedirectStandardOutput $outLog -RedirectStandardError $errLog -PassThru
} finally {
  $env:PORT = $oldPort
  $env:LINGDA_GATEWAY_URL = $oldGateway
}

$deadline = (Get-Date).AddSeconds(30)
$health = $null
while ((Get-Date) -lt $deadline) {
  $health = Test-Health -P $Port
  if ($health -and $health.releaseFolderId -eq $folderId) { break }
  if ($started.HasExited) { break }
  Start-Sleep -Milliseconds 500
}
if (-not $health -or $health.releaseFolderId -ne $folderId -or -not $health.ffmpeg) {
  if (-not $started.HasExited) { Stop-Process -Id $started.Id }
  Fail '工作台启动后没有通过健康检查。请把 .lifecycle\manual-service.err.log 的最后 20 行发给交付方。'
}
if ([int]$health.port -ne $Port) {
  Fail ('健康检查返回的端口是 ' + $health.port + '，与 ' + $Port + ' 不一致，已停止继续。')
}
Say ('健康检查通过：' + $health.product + ' / ' + $health.version + ' / FFmpeg=' + $health.ffmpeg)
Enable-DailyUpdates

try {
  $bridge = Invoke-WebRequest -UseBasicParsing -Uri ('http://127.0.0.1:' + $Port + '/api/codex/projects') -TimeoutSec 5
  if ([int]$bridge.StatusCode -eq 200) { Say 'Codex 桥接接口正常' }
} catch {
  if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 403) {
    Say '工作台已就绪。请在内置网页完成授权后，再使用 Codex 制作工具。'
  } else {
    Warn 'Codex 桥接接口未通过，网页可用但 Codex 驱动可能受限。'
  }
}

$url = 'http://127.0.0.1:' + $Port + '/'
Say ''
Say '安装完成，工作台已启动：'
Say ('  地址：' + $url)
Say ('  FFmpeg：' + $ffmpeg)
Say '若看到激活窗口，请在工作台内输入交付方给你的月卡激活码。'

if ($OpenExternalBrowser -and -not $NoBrowser) {
  Start-Process $url | Out-Null
}
exit 0
