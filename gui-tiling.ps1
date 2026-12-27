# Drives the real window: panes taken by their header to every kind of place, and the lines between them.
# Uses a throwaway profile. Leave the mouse alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-tiling.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
[IO.File]::WriteAllText("$root\home\one.txt", "one`n"); [IO.File]::WriteAllText("$root\home\two.txt", "two`n")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Tabs { if (Test-Path "$config\tabs.txt") { [IO.File]::ReadAllText("$config\tabs.txt") } else { '' } }
# The splits of the first tab, such as h:500, and how many tabs there are.
function Splits { ([regex]::Matches((Tabs), '\bt?([hv]:\d+)') | ForEach-Object { $_.Groups[1].Value }) -join ' ' }
# Holds the button from a place to another; $look runs before letting go.
function Carry([double]$x, [double]$y, [double]$toX, [double]$toY, [scriptblock]$look) {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    [void][Win]::SetCursorPos($r.L + $x * $k, $r.T + $y * $k); Start-Sleep -Milliseconds 150; [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero)
    for ($i = 1; $i -le 8; $i++) { Start-Sleep -Milliseconds 30; [void][Win]::SetCursorPos($r.L + ($x + ($toX - $x) * $i / 8) * $k, $r.T + ($y + ($toY - $y) * $i / 8) * $k) }
    Start-Sleep -Milliseconds 250
    if ($look) { & $look }
    [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 500
}

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($n in $old.Keys) { Set-Item "env:$n" $old[$n] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 2
    $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command'
    Palette 'Toggle Sidebar'
    Palette 'Split Right'
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $w = ($r.R - $r.L) / $k; $h = ($r.B - $r.T) / $k; $mid = $w / 2; $head = 56; $line = (58 + $w - 12) / 2
    if ($Shots) { Hover ($mid * 0.5 * $k) ($head * $k); Shot 'head' }
    Check 'two panes, side by side' { (Tabs) -match 'h:500' }

    # Over its own place nothing changes, and a held pane is let go with Esc.
    $before = Splits
    Carry ($mid * 0.5) $head ($mid * 0.5) ($h * 0.5) { Shot 'stays' }
    Check 'let go over itself, it stays' { (Splits) -eq $before }
    Carry ($mid * 0.5) $head ($mid * 1.5) ($h * 0.75) { [Windows.Forms.SendKeys]::SendWait('{ESC}'); Start-Sleep -Milliseconds 300 }
    Check 'Esc lets it go' { (Splits) -eq $before }

    Carry ($mid * 0.5) $head ($mid * 1.5) ($h * 0.8) { Shot 'split-bottom' }
    Check 'to the lower part of the other one' { (Tabs) -match 'v:500' -and (Tabs) -notmatch 'h:500' }
    Carry ($mid) $head ($mid) ($h * 0.5 + 200) { Shot 'swap-or-split' }
    Palette 'Layout: Two Columns'
    Palette 'Split Down'
    Check 'three panes' { (Tabs) -match 'h:500' -and (Tabs) -match 'v:500' }
    Carry ($mid * 0.5) $head ($w - 20) ($h * 0.5) { Shot 'whole-right' }
    Check 'to a whole side of the window' { (Tabs) -match 'h:660' }
    Carry ($w - 120) $head ($mid) 20 { Shot 'new-tab' }
    Check 'to the tabs, as another one' { (Tabs) -notmatch 'h:660' }
    Keys '^w'

    # The line between two: it doesn't jump, and pressed twice both get the same.
    Palette 'New Tab: Command'; Palette 'Split Right'
    if ($Shots) { Hover ($line * $k) ($h * 0.5 * $k); Shot 'line' }
    Carry ($line + 5) ($h * 0.5) ($line - 150) ($h * 0.5)
    Check 'a line is dragged' { (Tabs) -match 'h:3\d\d' }
    Double ([int](($line - 154) * $k)) ([int]($h * 0.5 * $k))
    Check 'pressed twice, it goes back to the middle' { (Tabs) -notmatch 'h:3\d\d' }

    # A file out of its editor.
    foreach ($name in 'one.txt', 'two.txt') { Palette 'Edit File'; Answer-Dialog "$root\home\$name"; Start-Sleep -Seconds 1 }
    if ($Shots) { Shot 'files' }
    # The editor is a tile at the right of the terminals; its first file starts a little after its edge.
    $edge = 58 + ($w - 70) / 2
    Carry ($edge + 60) $head ($w - 60) ($h * 0.5) { Shot 'file-out' }
    Check 'a file goes out of its editor to a place' { (Tabs) -match 'p:@side' -and (Tabs) -match 'd\t1\t1\t[^\n]*\.txt' }
    if ($Shots) { Shot 'files-apart' }
    Palette 'File to the Other Editor'
    Check 'and to the files of the other editor' { (Tabs) -notmatch 'd\t1' -and (Tabs) -match 'one\.txt' -and (Tabs) -match 'two\.txt' }
    # From the editor at full width the terminals come back, for the file to go among them.
    Keys '{F7}'; Start-Sleep 1
    if ($Shots) { Shot 'whole' }
    Check 'the editor takes all the room' { (Tabs) -match '(?m)^w$' }
    Carry 130 $head ($w - 60) ($h * 0.6) { Shot 'out-of-whole' }
    Check 'and a file goes out of it among the terminals' { (Tabs) -notmatch '(?m)^w$' -and (Tabs) -match 'p:@side' }
}
finally {
    [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-tiling: all passed'
