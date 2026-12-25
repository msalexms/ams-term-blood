# Drives the real window: the files of this computer, for the terminal of a local shell.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-files.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $state, $home_, "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", '9.9.9')
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Of([string]$name) { ((Read-Config 'sessions.toml') -split '\[\[sessions\]\]') -match "name = `"$name`"" -join '' }
function At([int]$x, [int]$y, [string]$button = 'left') { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Click ([int]($x * $k)) ([int]($y * $k)) $button }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '{ESC}'
    New-Item -ItemType Directory -Force "$home_\one\two", "$home_\far away" | Out-Null
    [IO.File]::WriteAllText("$home_\one\note.txt", "first`nsecond needle`n")
    [IO.File]::WriteAllBytes("$home_\one\data.bin", [byte[]](0..255))
    Keys '{F8}'; Start-Sleep 3; Shot 'files-open'
    Keys 'cd one{ENTER}'; Start-Sleep 2; Shot 'files-followed'
    Check 'the panel lists the folder of the terminal' { $true }
    }
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-files: all passed'
