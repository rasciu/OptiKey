# Builds OptiKey Chat in Release and packs it into a self-installing zip.
# Usage: powershell -ExecutionPolicy Bypass -File installer\portable\Build-ChatPackage.ps1 [-SkipBuild]
param(
    [switch]$SkipBuild,
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'dist')
)
$ErrorActionPreference = 'Stop'

$root = Split-Path (Split-Path $PSScriptRoot)
$binDirectory = Join-Path $root 'src\JuliusSweetland.OptiKey.Chat\bin\Release'
$vcRedist = Join-Path $root 'installer\Prerequisites\Visual C++ Redistributable for Visual Studio 2012\vcredist_x86.exe'

# 1. Build
if (-not $SkipBuild) {
    $vsWhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    $msbuild = & $vsWhere -latest -products * -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
    $solution = Join-Path $root 'OptiKey.sln'
    $properties = '/p:Configuration=Release', '/p:Platform=x86'

    & $msbuild $solution /t:Restore /p:RestorePackagesConfig=true $properties /v:quiet /nologo
    if ($LASTEXITCODE -ne 0) { throw 'Restore failed' }
    & $msbuild $solution /m $properties /v:quiet /nologo
    if ($LASTEXITCODE -ne 0) { throw 'Build failed' }
}

# 2. Stage the files
$version = (Get-Item (Join-Path $binDirectory 'OptikeyChat.exe')).VersionInfo.ProductVersion
$packageName = "OptiKeyChat-$version"
$stage = Join-Path $OutputDirectory $packageName
$zip = "$stage.zip"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
if (Test-Path $zip) { Remove-Item $zip -Force }
$appDirectory = New-Item -ItemType Directory -Force (Join-Path $stage 'app')

Copy-Item (Join-Path $binDirectory '*') $appDirectory -Recurse

# Debug symbols and the XML documentation of the libraries are not needed at run time
Get-ChildItem $appDirectory -Recurse -Filter '*.pdb' | Remove-Item
Get-ChildItem $appDirectory -Recurse -Filter '*.dll' | ForEach-Object {
    $documentation = [System.IO.Path]::ChangeExtension($_.FullName, '.xml')
    if (Test-Path $documentation) { Remove-Item $documentation }
}

# Custom keyboards are not part of the build output
$keyboards = New-Item -ItemType Directory -Force (Join-Path $appDirectory 'Keyboards\QuattroAngoli')
Copy-Item (Join-Path $root 'keyboards\QuattroAngoli\QA-*.xml') $keyboards

Copy-Item $vcRedist $stage
Copy-Item (Join-Path $PSScriptRoot 'package\*') $stage

# 3. Zip
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $zip
Remove-Item $stage -Recurse -Force
Write-Host "Package ready: $zip"
