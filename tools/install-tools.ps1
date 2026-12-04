[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('analysis','speech','motion','standard')][string]$Pack,
    [Parameter(Mandatory)][string]$Root
)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=New-Object Text.UTF8Encoding($false)
$env:PYTHONIOENCODING='utf-8'
$archiveHash='009D6BF7E3B2DDCA3D784FA09F90FE54336D5B60F0E0F305C37F400BF83CFD3B'
function Stage([string]$Message) { [Console]::WriteLine("LINGDA_STAGE: $Message") }
function Install-PythonRuntime {
    $runtime=Join-Path $Root 'python-3.11.9-amd64'
    $exe=Join-Path $runtime 'python.exe'
    if(Test-Path -LiteralPath $exe){
        & $exe -I -c 'import ssl,sys; sys.exit(sys.version_info[:3] != (3,11,9))'
        if($LASTEXITCODE -eq 0){ return $exe }
        throw '本地工具 Python 无法启动，请检查安装目录和系统运行库后重试。'
    }
    Stage '准备工具专用 Python'
    $cache=Join-Path $Root 'cache'
    [IO.Directory]::CreateDirectory($cache)|Out-Null
    $zip=Join-Path $cache 'python-3.11.9-embed-amd64.zip'
    if(!(Test-Path -LiteralPath $zip) -or (Get-FileHash -LiteralPath $zip).Hash -ne $archiveHash){
        $tmpZip="$zip.partial"
        & "$env:SystemRoot\System32\curl.exe" --fail --location --silent --show-error --connect-timeout 20 --max-time 900 --retry 2 'https://www.python.org/ftp/python/3.11.9/python-3.11.9-embed-amd64.zip' --output $tmpZip
        if($LASTEXITCODE -ne 0){ throw 'Python 下载失败，检查网络后重试。' }
        if((Get-FileHash -LiteralPath $tmpZip).Hash -ne $archiveHash){throw 'Python 文件校验失败，请重试。'}
        Move-Item -LiteralPath $tmpZip -Destination $zip -Force
    }
    $stageDir=Join-Path $Root ('python-stage-'+[Guid]::NewGuid().ToString('N'))
    Expand-Archive -LiteralPath $zip -DestinationPath $stageDir
    Move-Item -LiteralPath $stageDir -Destination $runtime
    return $exe
}
try {
    $Root=[IO.Path]::GetFullPath($Root)
    [IO.Directory]::CreateDirectory($Root)|Out-Null
    $guard=[IO.File]::Open((Join-Path $Root 'installation.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        $packs=if($Pack -eq 'standard'){@('analysis','speech','motion')}else{@($Pack)}
        foreach($part in $packs){
            if($part -eq 'motion'){
                & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'install-motion.ps1') -Root $Root
            }else{
                $python=Install-PythonRuntime
                & $python -I -u (Join-Path $PSScriptRoot 'install_pack.py') $Root $part
            }
            if($LASTEXITCODE -ne 0){throw "组件 $part 安装未完成，可重试。"}
        }
    }finally{$guard.Dispose()}
}catch{[Console]::Error.WriteLine($_.Exception.Message); exit 1}
