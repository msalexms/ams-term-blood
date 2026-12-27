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
[IO.File]::WriteAllText("$state\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Of([string]$name) { ((Read-Config 'sessions.toml') -split '\[\[sessions\]\]') -match "name = `"$name`"" -join '' }
function At([int]$x, [int]$y, [string]$button = 'left') { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Click ([int]($x * $k)) ([int]($y * $k)) $button }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    New-Item -ItemType Directory -Force "$home_\one\two", "$home_\far away" | Out-Null
    [IO.File]::WriteAllText("$home_\one\note.txt", "first`nsecond needle`n")
    [IO.File]::WriteAllBytes("$home_\one\data.bin", [byte[]](0..255))
    [void][Win]::SetCursorPos(0, 0)
    Keys '{F8}'; Start-Sleep 3; Shot 'files-open'
    Keys 'cd one{ENTER}'; Start-Sleep 2; Shot 'files-followed'
    # Its rows: "two", data.bin and note.txt.
    Press 950 285; Start-Sleep 2; Keys 'zz^s'; Start-Sleep 1; Shot 'files-text'
    Check 'the panel follows the terminal, and a file of it is opened and saved itself' { (Get-Content -Raw "$home_\one\note.txt").StartsWith('zz') }
    Press 950 259; Start-Sleep 2; Shot 'files-bytes'
    Keys '^w'; Keys '^w'; Start-Sleep 1
    Keys '{F8}'; Start-Sleep 1

    # Each tab has its own panels. `tabs.txt` says them for each one: s, the sidebar, and f, the files.
    function Panels { (Get-Content "$state\tabs.txt" -ErrorAction SilentlyContinue | Where-Object { $_ -match '^[01]' } | ForEach-Object { $_.Substring(0, 3) }) -join ' ' }
    Keys '{F8}'; Start-Sleep 1; Palette 'New Tab: Command'; Start-Sleep 2
    Check 'a new tab takes the panels that are open' { (Panels) -eq '0sf 1sf' }
    Keys '{F8}'; Palette 'Toggle Sidebar'; Start-Sleep 2; Shot 'panels-none'
    Check 'closing them is only for that tab' { (Panels) -eq '0sf 1--' }
    Press 100 19; Start-Sleep 2; Shot 'panels-back'
    Check 'the other one shows its own again' { (Panels) -eq '1sf 0--' }
    Press 260 19; Start-Sleep 2
    Check 'and this one stays without them' { (Panels) -eq '0sf 1--' }
    Palette 'Toggle Sidebar'; Keys '^w'; Keys '{ENTER}'; Start-Sleep 1

    # The commands of the shell lose the part that is selected.
    Start-Sleep 1; Keys 'cd \{ENTER}'; Start-Sleep 1; Keys 'cls{ENTER}'; Start-Sleep 1
    Keys 'echo keep gone > $env:USERPROFILE\er.txt'
    $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    [void][Win]::SetCursorPos($r.L + [int](463 * $k), $r.T + [int](97 * $k)); Start-Sleep -Milliseconds 700
    foreach ($i in 1, 2) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60 }
    Start-Sleep -Milliseconds 400; Shot 'files-word'
    Keys '{BACKSPACE}'; Start-Sleep -Milliseconds 500; Shot 'files-erased'; Keys '{ENTER}'
    Check 'Backspace erases the selected part of the command' { $said = Get-Content -Raw "$home_\er.txt" -ErrorAction SilentlyContinue; $said -match 'keep' -and $said -notmatch 'gone' }

    # Resting on an icon says what it does.
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    [void][Win]::SetCursorPos($r.L + [int](23 * $k), $r.T + [int](98 * $k)); Start-Sleep -Milliseconds 100; [void][Win]::SetCursorPos($r.L + [int](24 * $k), $r.T + [int](99 * $k)); Start-Sleep 1; Shot 'files-hint'
    }
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-files: all passed'
