# Drives the real window: typing in all the panes, recording a terminal and the tabs of the last time.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-panes.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home\docs", "$root\home\Desktop", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Open-App {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $script:app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 2
}
function Shells([string]$name) { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='$name'").Count }
function Lines([string]$file) { if (Test-Path $file) { @(Get-Content $file).Count } else { 0 } }
function Text([string]$file) { if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { '' } }
function Tabs { if (Test-Path "$config\tabs.txt") { [IO.File]::ReadAllText("$config\tabs.txt") } else { '' } }

try {
    Open-App
    Keys '{ESC}'; Keys '{ESC}'
    if ((Title) -notmatch 'PowerShell|pwsh') { Write-Host "      started as: $(Title)" }
    Palette 'New Tab: Command'
    Palette 'Split Right'
    Check 'a second terminal beside the first' { (Shells 'cmd.exe') + (Shells 'powershell.exe') + (Shells 'pwsh.exe') -ge 3 }

    # The first pane to run it makes one folder and the other, finding it there, makes the second: two
    # shells of the same kind cannot write in one file at once.
    Palette 'Type in All Panes'
    if ($Shots) { Shot 'typing-in-all' }
    Keys "cmd /c `"md $root\both1 || md $root\both2`"{ENTER}"
    Check 'what is typed goes to both panes' { (Test-Path "$root\both1") -and (Test-Path "$root\both2") }
    Palette 'Leave This Pane Out'
    if ($Shots) { Shot 'skipped' }
    Palette 'Type in All Panes'
    Keys "cmd /c `"echo one>> $root\one.txt`"{ENTER}"; Start-Sleep -Seconds 1
    Check 'turned off, only the pane with the focus gets it' { (Lines "$root\one.txt") -eq 1 }

    # New keys for a command, from Settings: the search leaves one row and the mouse presses its button.
    Palette 'Keyboard Shortcuts'
    Keys 'broadcast'; Keys '{ESC}'; Keys 'random backdrop'
    if ($Shots) { Shot 'shortcuts' }
    Press 878 232; Keys '^%b'
    Check 'new keys are written in the configuration' { (Read-Config 'config.toml') -match '"ctrl\+alt\+b" = "random_backdrop"' }
    if ($Shots) { Shot 'shortcuts-set' }
    Keys '{ESC}'; Keys '{ESC}'; Keys '^%b'
    Check 'and they work at once' { (Read-Config 'config.toml') -match 'backdrop = "#' }
    Palette 'Keyboard Shortcuts'; Keys 'random backdrop'; Press 779 232
    Check 'the original keys come back' { (Read-Config 'config.toml') -notmatch 'random_backdrop' }
    Keys '{ESC}'; Keys '{ESC}'

    foreach ($place in 'hidden', 'floating', 'top', 'rail') {
        Palette 'Move the Buttons'
        if ($Shots) { Shot "buttons-$place" }
        Check "the buttons go to: $place" { (Read-Config 'config.toml') -match "dock = `"$place`"" }
        if ($place -ne 'floating') { continue }
        # The floating bar goes where it is dragged, also from a button, and that is no click.
        $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
        $c = New-Object Win+RECT; [void][Win]::GetClientRect($app.MainWindowHandle, [ref]$c); $w = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$w)
        $side = ($w.R - $w.L - $c.R) / 2; $middle = $side + $c.R / 2; $low = $w.B - $w.T - $side - 31 * $k
        [void][Win]::SetCursorPos($w.L + $middle - 20 * $k, $w.T + $low); Start-Sleep -Milliseconds 600
        if ($Shots) { Shot 'dock-swell' }
        Drag ($middle - 119 * $k) $low ($middle - 160 * $k) ($low - 250 * $k)
        if ($Shots) { Shot 'dock-dragged' }
        $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
        Wheel ([int](($r.R - $r.L) - 80 * $k)) ([int](($r.B - $r.T) - 16 * $k)) 1
        Check 'the wheel over the size at the foot changes that of the terminals' { (Read-Config 'config.toml') -match '(?m)^font_size = 15' }
        if ($Shots) { Shot 'letters-foot' }
        Check 'the floating bar is dragged and its place kept' { $t = Read-Config 'config.toml'; $t -match '(?m)^dock_y = 0\.[456]' -and $t -match '(?m)^dock_x = 0\.4' -and $t -notmatch '(?m)^sidebar = false' }
        Click ($middle - 160 * $k) ($low - 250 * $k)
        Check 'and its buttons work there' { (Read-Config 'config.toml') -match '(?m)^sidebar = false' }
        Click ($middle - 160 * $k) ($low - 250 * $k)
        [void][Win]::SetCursorPos($w.L + $middle - 184 * $k, $w.T + $low - 250 * $k); Start-Sleep -Milliseconds 500
        for ($i = 0; $i -lt 2; $i++) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60 }
        Start-Sleep -Milliseconds 500
        Check 'pressed twice it goes back' { (Read-Config 'config.toml') -match '(?m)^dock_y = 0(\.0+)?\s*$' }
    }

    Palette 'Record This Terminal'; Answer-Dialog "$root\rec.log"
    Check 'the recording has its header' { (Test-Path "$root\rec.log") -and (Text "$root\rec.log") -match '# AMS Term session log' }
    if ($Shots) { Shot 'recording' }
    Keys 'echo recorded-line{ENTER}'
    Check 'the output is recorded without control sequences' { $t = Text "$root\rec.log"; $t -match '(?m)^recorded-line' -and $t -notmatch "\x1b" }
    if ($Shots -and (Test-Path "$root\rec.log")) { Copy-Item "$root\rec.log" "$Shots\rec.log" }
    Palette 'Record This Terminal'
    Keys 'echo not-in-it{ENTER}'; Start-Sleep -Seconds 1
    Check 'stopping the recording stops it' { (Text "$root\rec.log") -notmatch 'not-in-it' }

    Palette 'Save the Output'; Answer-Dialog "$root\saved.log"
    Check 'everything printed is saved' { (Test-Path "$root\saved.log") -and (Text "$root\saved.log") -match 'not-in-it' }

    Check 'the tabs are written as they change' { (Tabs) -match "`th:500`t" -and (Tabs) -match 'p:cmd\|' }
    $before = Tabs
    Stop-Process -Id $app.Id -Force; Start-Sleep -Seconds 1
    Open-App
    Check 'the tabs and the split come back' { (Tabs) -eq $before -and (Shells 'cmd.exe') -ge 1 }
    if ($Shots) { Shot 'restored' }
    Keys "cmd /c `"echo back> $root\back.txt`"{ENTER}"
    Check 'and their terminals work' { (Lines "$root\back.txt") -eq 1 }

    # The header of a pane, by its right end: pointing at the dots shows the buttons.
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    $right = $r.R - $r.L - 12 * $s; $low = $r.B - $r.T - 12 * $s; $head = 55 * $s
    $n = Shells 'cmd.exe'
    [void][Win]::SetCursorPos($r.L + $right - 18 * $s, $r.T + $head); Start-Sleep -Milliseconds 500
    if ($Shots) { Shot 'header-open' }
    Click ($right - 40 * $s) $head
    Check 'a button of its header splits a pane' { (Shells 'cmd.exe') -eq $n + 1 }
    $before = Tabs
    Drag (372 * $s) $head ($right - 100 * $s) ($low - 20 * $s)
    if ($Shots) { Shot 'header-dragged' }
    Check 'by its header a pane goes to another place' { (Tabs) -ne $before }

    # The files in the editor come back with the tabs, a picture too.
    [IO.File]::WriteAllText("$root\home\kept.txt", "kept`n"); Copy-Item "$PSScriptRoot\assets\icon-256.png" "$root\home\kept.png"
    foreach ($name in 'kept.txt', 'kept.png') { Set-Clipboard "$root\home\$name"; Palette 'Edit File'; Start-Sleep -Seconds 1 }
    Check 'the open files are written with the tabs' { (Tabs) -match 'p:edit\|.*kept\.txt' -and (Tabs) -match 'p:edit\|.*kept\.png' }
    $before = Tabs
    Stop-Process -Id $app.Id -Force; Start-Sleep -Seconds 1
    Open-App
    Check 'and open again' { (Tabs) -eq $before -and (Shells 'ams-term-edit.exe') -eq 2 }
    if ($Shots) { Shot 'files-back' }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-panes: all passed'
