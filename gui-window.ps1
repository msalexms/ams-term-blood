# Drives the real window by its own bar: moving it, maximizing it, resizing it, its buttons, and
# what shows through it.
# Uses a throwaway profile. Leave the mouse alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-window.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Place { $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $r }
function State { switch ([Win]::GetWindowLongPtr($app.MainWindowHandle, -16).ToInt64() -band 0x21000000) { 0x1000000 { 'maximized' } 0x20000000 { 'minimized' } default { 'normal' } } }
function Double-Click([int]$x, [int]$y) {
    Focus; $r = Place; [void][Win]::SetCursorPos($r.L + $x, $r.T + $y); Start-Sleep -Milliseconds 700
    for ($i = 0; $i -lt 2; $i++) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 80 }
    Start-Sleep -Milliseconds 700
}
# What the screen shows, with a wall of stripes behind so that nothing of the user is in the picture.
function Screen([string]$name) {
    if (-not $Shots) { return }
    $r = Place; $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
    $g.CopyFromScreen($r.L, $r.T, 0, 0, $b.Size); $g.Dispose(); $b.Save("$Shots\$name.png"); $b.Dispose()
}
$wall = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-EncodedCommand', ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes(@'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$f = New-Object Windows.Forms.Form -Property @{ FormBorderStyle = 'None'; WindowState = 'Maximized'; ShowInTaskbar = $false }
$f.Add_Paint({ param($s, $e) for ($x = 0; $x -lt $f.Width; $x += 160) { $e.Graphics.FillRectangle([Drawing.Brushes]::Gold, $x, 0, 80, $f.Height); $e.Graphics.FillRectangle([Drawing.Brushes]::RoyalBlue, $x + 80, 0, 80, $f.Height) } })
[void]$f.ShowDialog()
'@)))
Start-Sleep -Seconds 3

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    $c = New-Object Win+RECT
    Check 'the window has no title bar of the system' { [void][Win]::GetClientRect($app.MainWindowHandle, [ref]$c); $r = Place; $c.B -eq $r.B - $r.T -and $c.R -eq $r.R - $r.L }
    Check 'it opens at the size of the Rust program, or at what fits' { $r = Place; $d = [Windows.Forms.Screen]::FromHandle($app.MainWindowHandle).WorkingArea; [math]::Abs($r.R - $r.L - [math]::Min(1360 * $s, $d.Width)) -le 4 -and [math]::Abs($r.B - $r.T - [math]::Min(860 * $s, $d.Height)) -le 4 }
    Check 'nor a console of its own behind' { -not (Get-Process | Where-Object MainWindowTitle -like "*$([IO.Path]::GetFileName($Exe))*") }
    Screen 'window'
    $was = Place; $w = $was.R - $was.L; $h = $was.B - $was.T
    $free = [int](900 * $s); $bar = [int](18 * $s); $button = [int](46 * $s)
    Drag $free $bar ($free + 90) ($bar + 40)
    Check 'the empty part of the bar moves it' { $r = Place; [math]::Abs($r.L - $was.L - 90) -le 4 -and [math]::Abs($r.T - $was.T - 40) -le 4 }
    Drag ($w - 2) ([int]($h / 2)) ($w + 78) ([int]($h / 2))
    Check 'and an edge makes it wider' { $r = Place; [math]::Abs($r.R - $r.L - $w - 80) -le 4 }
    $w = (Place).R - (Place).L
    Double-Click $free $bar
    Check 'a double click on the bar maximizes it' { (State) -eq 'maximized' }
    Screen 'maximized'
    # A maximized window starts out of the screen; its inside, where the screen does.
    $r = Place; $over = -$r.T
    Click ($r.R - $r.L - $over - [int](1.5 * $button)) ($over + $bar)
    Check 'its second button puts it back' { (State) -eq 'normal' }
    Click ($w - [int](1.5 * $button)) $bar
    Check 'and maximizes it' { (State) -eq 'maximized' }
    Double-Click ($free + $over) ($over + $bar)
    Click ($w - [int](2.5 * $button)) $bar
    Check 'the first one minimizes it' { (State) -eq 'minimized' }
    [void][Win]::ShowWindow($app.MainWindowHandle, 9); Start-Sleep -Seconds 1
    Check 'and it comes back' { (State) -eq 'normal' }
    # The caret moves for some seconds after typing: not in a window that nobody sees. When all are
    # minimized at once (Win+M) this one isn't told that it lost the keyboard; before 0.7.6 it went on, some 400 ms.
    Keys 'w'; (New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep -Milliseconds 500
    $app.Refresh(); $before = $app.TotalProcessorTime.TotalMilliseconds; Start-Sleep -Seconds 4; $app.Refresh()
    $spent = $app.TotalProcessorTime.TotalMilliseconds - $before
    Check "minimized it draws nothing ($([int]$spent) ms in 4 s)" { $spent -lt 150 }
    [void][Win]::ShowWindow($app.MainWindowHandle, 9); Start-Sleep -Seconds 1; Screen 'back'; Keys '{BACKSPACE}'
    Palette 'New Tab: Command'; Start-Sleep 1
    Click ($w - [int](0.5 * $button)) $bar; Start-Sleep 1
    if (-not $app.HasExited) { Screen 'close' }
    if (-not $app.HasExited) { Keys '{ENTER}' }
    Check 'the last one closes it' { $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    if (-not $wall.HasExited) { Stop-Process -Id $wall.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-window: all passed'
