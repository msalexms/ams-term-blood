# Drives the real window: the list of open files behind the button with their number, and the icons of
# the files. Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-docs.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"; $kinds = "$root\home\kinds"
New-Item -ItemType Directory -Force $config, $kinds, "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$open = 'app.log', 'main.rs', 'settings.toml', 'notes.txt'
foreach ($name in $open + '.gitignore', 'Dockerfile', 'README.md', 'a.csv', 'a.pdf', 'a.zip', 'data.db', 'data.json', 'id_ed25519', 'movie.mp4', 'photo.png', 'program.exe', 'run.sh', 'song.mp3') { [IO.File]::WriteAllText("$kinds\$name", "one`ntwo`n") }
function Editors { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count }
function Text([string]$name) { [IO.File]::ReadAllText("$kinds\$name") }
# The list opens under its button. Its rows are counted from 0, and end in a cross.
function Open-List { Press 1084 64 }
function Row([int]$n) { 105 + 42 * $n + 21 }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $kinds }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Keys '^t'; Start-Sleep 2
    foreach ($name in $open) { Palette 'Edit Beside'; Answer-Dialog "$kinds\$name"; Start-Sleep -Milliseconds 700 }
    Check 'four files are open' { (Editors) -eq 4 }

    Open-List; if ($Shots) { Shot 'docs-list' }
    Press 720 (Row 1); Start-Sleep -Milliseconds 400; Keys 'x^s'
    Check 'a file of the list comes to the front' { (Text 'main.rs').StartsWith('x') }
    $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    Open-List; Hover ([int](1082 * $k)) ([int]((Row 0) * $k)); if ($Shots) { Shot 'docs-cross' }
    Press 1082 (Row 0)
    Check 'its cross closes one' { (Editors) -eq 3 }
    if ($Shots) { Shot 'docs-closed' }
    Click ([int](720 * $k)) ([int]((Row 1) * $k)) middle
    Check 'and so does the middle button, with the list still open' { (Editors) -eq 2 }
    Keys '{ESC}'; Keys 'y'; Start-Sleep -Milliseconds 400
    Press 1034 64; if ($Shots) { Shot 'docs-unsaved' }
    Press 1032 (Row 0); if ($Shots) { Shot 'docs-asks' }
    Check 'one with changes is not closed without asking' { (Editors) -eq 2 }
    Keys '{ENTER}'
    Check 'and closes when it is accepted' { (Editors) -eq 1 -and -not (Text 'main.rs').Contains('y') }
    Keys '^w'; Start-Sleep -Milliseconds 600
    Keys '{F8}'; Start-Sleep 2; if ($Shots) { Shot 'docs-icons' }
    Check 'the window is still there' { -not $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-docs: all passed'
