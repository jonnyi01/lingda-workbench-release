[CmdletBinding()]
param([ValidateSet('analysis','speech','motion','standard')][string]$Pack,[string]$Root,[guid]$Job)
$ErrorActionPreference='Stop'
$jobDir=Join-Path (Join-Path $Root 'jobs') $Job.ToString()
$enc=New-Object System.Text.UTF8Encoding($false)
$code=1
try {
    $installer=Join-Path $PSScriptRoot 'install-tools.ps1'
    $shell=Join-Path $PSHOME 'powershell.exe'
    [Console]::OutputEncoding=$enc
    $ErrorActionPreference="Continue"
    & $shell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $installer -Pack $Pack -Root $Root 2>&1 | ForEach-Object {
        $line=[string]$_
        if($line.StartsWith('LINGDA_STAGE:')){
            [IO.File]::AppendAllText((Join-Path $jobDir 'progress.log'),$line+[Environment]::NewLine,$enc)
        }
    }
    $code=$LASTEXITCODE
    $ErrorActionPreference="Stop"
    $required=if($Pack -eq 'standard'){@('analysis','speech','motion')}else{@($Pack)}
    foreach($id in $required){
        if(!(Test-Path -LiteralPath (Join-Path $Root "ready/$id.json") -PathType Leaf)){$code=1}
    }
} finally {
    $tmp=Join-Path $jobDir 'result.tmp'
    [IO.File]::WriteAllText($tmp,(@{success=($code -eq 0);code=$code}|ConvertTo-Json -Compress),$enc)
    [IO.File]::Move($tmp,(Join-Path $jobDir 'result.json'))
}
exit $code
