# Installs ams-term (Blood) for the current user: the exe in %LOCALAPPDATA%\Programs and a Start
# menu shortcut. Build it first with build.ps1. No administrator rights needed.
# Usage: .\install.ps1 [-Uninstall] [-Exe path\to\ams-term.exe]
param([switch]$Uninstall, [string]$Exe = "$PSScriptRoot\ams-term.exe",
    [string]$Menu = [Environment]::GetFolderPath('Programs'))
$ErrorActionPreference = 'Stop'
$dir = "$env:LOCALAPPDATA\Programs\ams-term-blood"
$link = Join-Path $Menu 'ams-term (Blood).lnk'

if ($Uninstall) {
    # Only the files this script creates; settings in %APPDATA%\ams-term-blood stay.
    if (Test-Path $link) { Remove-Item $link }
    foreach ($name in 'ams-term.exe', 'ams-term-mcp.exe', 'ams-term-ssh.exe', 'ams-term-edit.exe', 'OpenMono-Regular.ttf', 'ams-term-oblique.ttf') {
        if (Test-Path "$dir\$name") { Remove-Item "$dir\$name" }
    }
    if ((Test-Path $dir) -and -not (Get-ChildItem $dir -Force)) { Remove-Item $dir }
    'ams-term (Blood) removed.'
    return
}

if (-not (Test-Path $Exe)) { throw "Not found: $Exe. Run build.ps1 first." }
New-Item -ItemType Directory -Force $dir | Out-Null
Copy-Item -Force $Exe "$dir\ams-term.exe"
foreach ($name in 'ams-term-mcp.exe', 'ams-term-ssh.exe', 'ams-term-edit.exe', 'OpenMono-Regular.ttf', 'ams-term-oblique.ttf') {
    $beside = Join-Path (Split-Path -Parent $Exe) $name
    if (Test-Path $beside) { Copy-Item -Force $beside "$dir\$name" }
}
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
$shortcut.TargetPath = "$dir\ams-term.exe"
$shortcut.WorkingDirectory = $env:USERPROFILE
$shortcut.Save()
"Installed to $dir"
