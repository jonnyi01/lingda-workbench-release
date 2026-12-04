[CmdletBinding()]
param(
  [Parameter(Mandatory)][string]$Root,
  [Parameter(Mandatory)][string]$InputJson,
  [Parameter(Mandatory)][string]$OutputFile
)
$ErrorActionPreference = 'Stop'
$ready = Join-Path $Root 'ready/motion.json'
if (-not (Test-Path -LiteralPath $ready -PathType Leaf)) { throw '请先在工作台工具中心安装动态包装。' }
$config = Get-Content -Raw -Encoding UTF8 -LiteralPath $ready | ConvertFrom-Json
$installation = (Get-Item -LiteralPath (Join-Path $Root 'motion')).FullName.TrimEnd('\') + '\'
$node = (Get-Item -LiteralPath $config.node).FullName
$runner = (Get-Item -LiteralPath $config.renderer).FullName
if (-not $node.StartsWith($installation,[StringComparison]::OrdinalIgnoreCase) -or -not $runner.StartsWith($installation,[StringComparison]::OrdinalIgnoreCase)) { throw '动效工具安装信息无效，请重新安装。' }
$source = (Get-Item -LiteralPath $InputJson).FullName
$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputFile)
Push-Location -LiteralPath (Split-Path -Parent $runner)
try {
  & $node $runner $source $target
  if ($LASTEXITCODE -ne 0) { throw '动效渲染未完成，请查看上方具体原因。' }
} finally { Pop-Location }
Get-Item -LiteralPath $target | Select-Object FullName, Length
