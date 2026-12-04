[CmdletBinding()]
param([Parameter(Mandatory)][string]$Root)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if (-not [IO.Path]::IsPathRooted($Root)) { throw '动效工具目录需要绝对路径。' }
$Root = [IO.Path]::GetFullPath($Root)
$ready = Join-Path $Root 'ready'
$cache = Join-Path $Root 'motion-cache'
$motion = Join-Path $Root 'motion'
$template = Join-Path $PSScriptRoot 'motion'
$readyFile = Join-Path $ready 'motion.json'
$nodeVersion = '22.23.5'
$nodeDir = "node-v$nodeVersion-win-x64"
$browserVersion = '158.0.8127.107'
$version = '4.0.548'
$manifest = @('package.json','package-lock.json','composition.jsx','render.cjs','smoke.json','example.json')
$fingerprint = ($manifest | ForEach-Object { (Get-FileHash -LiteralPath (Join-Path $template $_) -Algorithm SHA256).Hash }) -join '-'
foreach ($dir in $ready,$cache,$motion) { [IO.Directory]::CreateDirectory($dir) | Out-Null }

function Get-Archive([string]$Name,[string]$Uri,[string]$Sha) {
  $target = Join-Path $cache $Name
  if ((Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target).Hash -eq $Sha) { return $target }
  $partial = Join-Path $cache ($Name + '.' + [guid]::NewGuid() + '.tmp')
  try {
    & curl.exe -fsSL --retry 3 --connect-timeout 25 --max-time 1200 $Uri --output $partial
    if ($LASTEXITCODE -ne 0) { throw "下载失败，可重试：$Name" }
    if ((Get-FileHash -LiteralPath $partial).Hash -ne $Sha) { throw "下载校验失败：$Name" }
    Move-Item -LiteralPath $partial -Destination $target -Force
    return $target
  } finally { if (Test-Path -LiteralPath $partial) { Remove-Item -LiteralPath $partial } }
}
function Set-Ready($value) {
  $tmp = Join-Path $ready ([guid]::NewGuid().ToString()+'.tmp')
  [IO.File]::WriteAllText($tmp, ($value | ConvertTo-Json -Depth 4))
  if ([IO.File]::Exists($readyFile)) {
    $backup = $tmp + '.previous'
    [IO.File]::Replace($tmp,$readyFile,$backup)
    [IO.File]::Delete($backup)
  }
  else { [IO.File]::Move($tmp,$readyFile) }
}
$stage = $null
$published = $false
$lock = [IO.File]::Open((Join-Path $cache 'install.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
try {
  if (Test-Path -LiteralPath $readyFile) {
    try { $prior = Get-Content -Raw -Encoding UTF8 -LiteralPath $readyFile | ConvertFrom-Json } catch { $prior = $null }
    if ($prior -and $prior.version -eq $version -and $prior.fingerprint -eq $fingerprint -and
        (Test-Path -LiteralPath $prior.node) -and (Test-Path -LiteralPath $prior.renderer) -and
        (Test-Path -LiteralPath $prior.browser) -and (Test-Path -LiteralPath $prior.sample) -and
        (Test-Path -LiteralPath (Join-Path (Split-Path $prior.renderer) 'node_modules/@remotion/renderer/package.json'))) {
      Write-Output 'LINGDA_STAGE: 动效包已就绪'; return
    }
    # The previously working installation remains available until the replacement passes.
  }
  Write-Output 'LINGDA_STAGE: 下载并校验独立 Node 运行时'
  $nodeZip = Get-Archive "$nodeDir.zip" "https://nodejs.org/dist/v$nodeVersion/$nodeDir.zip" '4A191082E9706866830379D577D2CC8A50C776FCD9436A8D061B063ED0D9A0E3'
  Write-Output 'LINGDA_STAGE: 下载并校验动效渲染浏览器'
  $chromeZip = Get-Archive "chrome-$browserVersion.zip" "https://storage.googleapis.com/chrome-for-testing-public/$browserVersion/win64/chrome-headless-shell-win64.zip" '8D16D67CAB7CD6A45A90AF8CB56446C02AFAD7E5D6F2E3741F026054607B7DE8'
  $stage = Join-Path $motion ($version+'-'+[guid]::NewGuid().ToString('N'))
  [IO.Directory]::CreateDirectory($stage) | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  foreach ($archive in $nodeZip,$chromeZip) { [IO.Compression.ZipFile]::ExtractToDirectory($archive,$stage) }
  foreach ($f in $manifest) { Copy-Item -LiteralPath (Join-Path $template $f) -Destination $stage }
  $node = Join-Path $stage "$nodeDir/node.exe"
  $cli = Join-Path $stage "$nodeDir/node_modules/npm/bin/npm-cli.js"
  $renderer = Join-Path $stage 'render.cjs'
  $sample = Join-Path $stage 'self-test.mp4'
  Write-Output 'LINGDA_STAGE: 安装锁定版本的动效组件'
  Push-Location -LiteralPath $stage
  try {
    & $node $cli ci --ignore-scripts --no-audit --no-fund --registry=https://registry.npmjs.org --cache (Join-Path $cache 'npm')
    if ($LASTEXITCODE -ne 0) { throw '动效组件安装失败，可重试。' }
    Write-Output 'LINGDA_STAGE: 正在渲染短片验证引擎'
    & $node $renderer (Join-Path $stage 'smoke.json') $sample
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $sample) -or (Get-Item -LiteralPath $sample).Length -lt 500) { throw '真实短片渲染失败。' }
    $probe = Join-Path $stage 'node_modules/@remotion/compositor-win32-x64-msvc/ffprobe.exe'
    $streams = & $probe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,nb_frames -of json $sample | Out-String | ConvertFrom-Json
    $video = $streams.streams[0]
    if ($LASTEXITCODE -ne 0 -or $video.codec_name -ne 'h264' -or $video.width -ne 240 -or $video.height -ne 320 -or $video.nb_frames -ne '15') { throw '短片编码或帧数自检失败。' }
  } finally { Pop-Location }
  Set-Ready ([ordered]@{pack='motion';version=$version;fingerprint=$fingerprint;node=$node;renderer=$renderer;browser=(Join-Path $stage 'chrome-headless-shell-win64/chrome-headless-shell.exe');sample=$sample;example=(Join-Path $stage 'example.json');license='https://www.remotion.dev/pricing';installedAt=[DateTimeOffset]::UtcNow.ToString('o')})
  Write-Output 'LINGDA_STAGE: 动效包已就绪'
  $published = $true
} finally {
  if ($stage -and -not $published -and [IO.Directory]::Exists($stage)) {
    $resolved = [IO.Path]::GetFullPath($stage)
    if ([IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetFullPath($motion) -and
        [IO.Path]::GetFileName($resolved) -match '^4[.]0[.]548-[a-f0-9]{32}$') {
      Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
  $lock.Dispose()
}
