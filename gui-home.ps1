# Drives the real window: Home and the lists beside it, with no terminal open.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-home.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $state, $home_, "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Of([string]$name) { ((Read-Config 'sessions.toml') -split '\[\[sessions\]\]') -match "name = `"$name`"" -join '' }
function At([int]$x, [int]$y, [string]$button = 'left') { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Click ([int]($x * $k)) ([int]($y * $k)) $button }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '110' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    # What the settings say of the sides: the sessions at the right, the files at the left, the files at the edge.
    function Sides { $all = [IO.File]::ReadAllText((Get-ChildItem "$root\appdata", "$root\local" -Recurse -Filter config.toml | Select-Object -First 1).FullName); ('sidebar_right', 'files_left', 'files_outer' | ForEach-Object { if ($all -match "(?m)^$_\s*=\s*true") { '1' } else { '0' } }) -join '' }
    function Grab([int]$x, [int]$y, [int]$toX, [int]$toY) { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Drag ([int]($x * $k)) ([int]($y * $k)) ([int]($toX * $k)) ([int]($toY * $k)); Start-Sleep -Milliseconds 600 }
    [IO.File]::WriteAllText("$home_\note.txt", "first`n")
    Shot 'home'
    # The field of the list has the keyboard, and not that of the page.
    Press 150 104; Keys 'zzz'; Shot 'home-find'; Keys '{ESC}'
    Palette 'Settings'; Shot 'home-settings'; Keys '{ESC}'; Shot 'home-again'
    # Its line makes the list wider, and by its top it goes to the other side.
    Grab 364 400 464 400; Shot 'home-wider'
    Grab 250 62 1200 300; Shot 'home-right'
    Check 'a list of Home goes to the other side' { (Sides).StartsWith('1') }
    Grab 1100 62 100 300; Shot 'home-left'
    Check 'and back' { (Sides).StartsWith('0') }
    Keys '^t'; Start-Sleep 2; Keys 'echo here > there.txt{ENTER}'
    Check 'a terminal opens over it' { Test-Path "$home_\there.txt" }
    }
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-home: all passed'
