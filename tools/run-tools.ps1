[CmdletBinding()]
param(
 [Parameter(Mandatory)][string]$Root,
 [Parameter(Mandatory)][ValidateSet('shots','ocr','audio','transcribe')][string]$Action,
 [Parameter(Mandatory)][string]$InputFile,
 [Parameter(Mandatory)][string]$OutputFile
)
$ErrorActionPreference='Stop'
$Root=[IO.Path]::GetFullPath($Root)
$python=Join-Path $Root 'python-3.11.9-amd64/python.exe'
if(!(Test-Path -LiteralPath $python)){ throw '请先在工具下载中心安装对应组件。' }
$env:PYTHONIOENCODING='utf-8'
& $python -I (Join-Path $PSScriptRoot 'media_tools.py') $Root $Action ([IO.Path]::GetFullPath($InputFile)) ([IO.Path]::GetFullPath($OutputFile))
exit $LASTEXITCODE
