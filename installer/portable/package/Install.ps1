# Installs OptiKey Chat for the current user. Run it through Installa.cmd.
# Use -Uninstall to remove it.
param(
    [switch]$Uninstall,
    [string]$InstallDirectory = (Join-Path $env:LOCALAPPDATA 'Programs\OptiKeyChat')
)
$ErrorActionPreference = 'Stop'

# "Release" registry value of .NET Framework 4.6.2
$minimumNetRelease = 394802

$shortcutFolders = [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')
$fourCornersShortcut = 'OptiKey Chat - Quattro Angoli'
$plainShortcut = 'OptiKey Chat'

function Stop-IfRunning {
    if (Get-Process -Name 'OptikeyChat' -ErrorAction SilentlyContinue) {
        throw 'OptiKey Chat e'' aperto: chiudilo e riprova.'
    }
}

function New-AppShortcut([string]$folder, [string]$name, [string]$arguments) {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $folder "$name.lnk"))
    $shortcut.TargetPath = Join-Path $InstallDirectory 'OptikeyChat.exe'
    $shortcut.Arguments = $arguments
    $shortcut.WorkingDirectory = $InstallDirectory
    $shortcut.Save()
}

function Test-VcRedist {
    # The x86 runtime is registered under WOW6432Node on 64 bit Windows
    $keys = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\VisualStudio\11.0\VC\Runtimes\x86',
            'HKLM:\SOFTWARE\Microsoft\VisualStudio\11.0\VC\Runtimes\x86'
    foreach ($key in $keys) {
        if ((Get-ItemProperty $key -ErrorAction SilentlyContinue).Installed -eq 1) { return $true }
    }
    return $false
}

Stop-IfRunning

if ($Uninstall) {
    foreach ($folder in $shortcutFolders) {
        foreach ($name in $fourCornersShortcut, $plainShortcut) {
            $link = Join-Path $folder "$name.lnk"
            if (Test-Path $link) { Remove-Item $link }
        }
    }
    # Only delete a folder which really contains the application
    if (Test-Path (Join-Path $InstallDirectory 'OptikeyChat.exe')) {
        Remove-Item $InstallDirectory -Recurse -Force
    }
    Write-Host 'OptiKey Chat disinstallato.'
    return
}

$source = Join-Path $PSScriptRoot 'app'
if (-not (Test-Path (Join-Path $source 'OptikeyChat.exe'))) {
    throw 'File mancanti: estrai tutto lo zip in una cartella prima di installare.'
}

$release = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
if (-not $release -or $release -lt $minimumNetRelease) {
    throw 'Serve .NET Framework 4.6.2 o successivo: installalo da Windows Update e riprova.'
}

if (-not (Test-VcRedist)) {
    Write-Host 'Installo Visual C++ 2012 x86 (Windows chiedera'' conferma)...'
    $redist = Join-Path $PSScriptRoot 'vcredist_x86.exe'
    $process = Start-Process $redist -ArgumentList '/q', '/norestart' -Verb RunAs -Wait -PassThru
    # 3010 means success, restart required
    if ($process.ExitCode -notin 0, 3010) { throw "Installazione di Visual C++ fallita (codice $($process.ExitCode))." }
}

Write-Host "Copio i file in $InstallDirectory ..."
# Replace a previous installation, so that no stale file is left behind
if (Test-Path (Join-Path $InstallDirectory 'OptikeyChat.exe')) { Remove-Item $InstallDirectory -Recurse -Force }
New-Item -ItemType Directory -Force $InstallDirectory | Out-Null
Copy-Item (Join-Path $source '*') $InstallDirectory -Recurse -Force

# Files coming from a downloaded zip are marked as unsafe and .NET would refuse to load them
Get-ChildItem $InstallDirectory -Recurse -File | Unblock-File

$homePage = Join-Path $InstallDirectory 'Keyboards\QuattroAngoli\QA-Home.xml'
foreach ($folder in $shortcutFolders) {
    New-AppShortcut $folder $fourCornersShortcut "`"$homePage`""
    New-AppShortcut $folder $plainShortcut ''
}

Write-Host 'Installazione completata: trovi i collegamenti sul desktop e nel menu Start.'
