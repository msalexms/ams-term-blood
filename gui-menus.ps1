# Drives the real window with the right and the middle buttons of the mouse: pasting, copying and
# the menus of a terminal, a tab and a saved session. Uses a throwaway profile. Leave the keyboard
# and the mouse alone while it runs (about a minute).
#   powershell -STA -ExecutionPolicy Bypass -File gui-menus.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$state = "$root\appdata\ams-term-blood"
$config = "$root\appdata\amstech\ams-term\config"
New-Item -ItemType Directory -Force $state, $config, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", "9.9.9`n1")
[IO.File]::WriteAllText("$state\config.toml", "confirm_close = false`n")
[IO.File]::WriteAllText("$config\sessions.toml", "[[sessions]]`nid = `"a1`"`nname = `"Demo web`"`nhost = `"web.invalid`"`nusername = `"demo`"`nfolder = `"Work`"`n`n[[sessions]]`nid = `"a2`"`nname = `"Demo db`"`nhost = `"db.invalid`"`n")
# Only text can be given back, so with anything else in it the clipboard isn't touched.
$clip = [Windows.Forms.Clipboard]::GetText()
$useClip = $clip -or -not [Windows.Forms.Clipboard]::GetDataObject().GetFormats().Count
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }

# A row of an open menu, counted from 0: `$lines` is how many lines there are over it.
function Pick([int]$row, [int]$lines) { Click ($script:mx + 60 * $s) ($script:my + (6 + 13 + 26 * $row + 7 * $lines) * $s) }
function Menu([double]$x, [double]$y, [string]$name) {
    $script:mx = [int]($x * $s); $script:my = [int]($y * $s) + $top
    Click $script:mx $script:my 'right'
    if ($Shots -and $name) { Shot $name }
}
# The menu of tab `$n` when there are four, and that of Demo db in the sidebar.
# With the keyboard, for a menu that opens upwards.
function Choose([int]$row) { Keys "{DOWN $($row + 1)}{ENTER}" }
# The tabs are as wide as their names: these places are in the second and the third one.
function Tab-Menu([int]$n) { Menu (240, 440)[$n - 1] 19 }
# The field of the sidebar leaves only that session, always in the same place.
function Side-Menu {
    Click ([int](130 * $s)) ([int](104 * $s) + $top); Keys '{ESC}'
    Click ([int](130 * $s)) ([int](104 * $s) + $top); Keys '^a'; Keys 'demo db'
    # Under the terminals that are open, which the search leaves there, and its folder.
    $open = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | Where-Object Name -in 'cmd.exe', 'powershell.exe', 'pwsh.exe').Count
    Menu 140 (215 + 31 * $open)
}
function Tabs { if (Test-Path "$state\tabs.txt") { [IO.File]::ReadAllText("$state\tabs.txt") } else { '' } }
function Count-Tabs { ([regex]::Matches((Tabs), "(?m)^[01]\S*\t")).Count }
function Cmds { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='cmd.exe'").Count }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 2
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96.0
    # The pictures have the title bar of Windows, and the places below don't.
    $c = New-Object Win+RECT; [void][Win]::GetClientRect($app.MainWindowHandle, [ref]$c)
    $w = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$w)
    $side = [int](($w.R - $w.L - $c.R) / 2); $top = ($w.B - $w.T) - $c.B - $side
    if ($Shots) { Shot 'menus-home'; "scale $s top $top side $side client $($c.R)x$($c.B)" }
    Keys '^t'; Start-Sleep 2
    Keys '{ESC}'; Keys '{ESC}'
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1
    $mid = [double]($c.R / $s * 0.6); $low = [double]($c.B / $s * 0.5)

    if ($useClip) {
        [Windows.Forms.Clipboard]::SetText('echo one>right.txt')
        Click ([int]($mid * $s)) ([int]($low * $s) + $top) 'right'; Keys '{ENTER}'
        Check 'the right button pastes' { Test-Path "$root\home\right.txt" }
        # The first line of the terminal: some letters of it are selected with the left button.
        $y = [int](93 * $s) + $top
        Drag ([int](348 * $s)) $y ([int](430 * $s)) $y
        Click ([int]($mid * $s)) ([int]($low * $s) + $top) 'right'
        Check 'with a selection it copies' { 'Microsoft Windows'.Contains([Windows.Forms.Clipboard]::GetText()) -and [Windows.Forms.Clipboard]::GetText() }
    }
    Click ([int]($mid * $s)) ([int]($low * $s) + $top) 'right' -Shift
    if ($Shots) { Shot 'menus-terminal' }
    $before = Cmds
    Keys '{DOWN 5}{ENTER}'
    Check 'with Shift it opens the menu, and the keyboard chooses: split right' { (Cmds) -eq $before + 1 }
    if ($Shots) { Shot 'menus-split' }

    Palette 'New Tab: Command'; Palette 'New Tab: Command'
    if ($Shots) { Shot 'menus-tabs'; if (Tabs) { [IO.File]::WriteAllText("$Shots\tabs.txt", (Tabs)) } }
    # Four tabs: the pictures are 8 to the right and 31 down from the places used here.
    Tab-Menu 1; Pick 1 0; Fill 'renamed'; Keys '{ENTER}'
    Check 'a tab is renamed from its menu' { (Tabs) -match "`trenamed`t" }
    if ($Shots) { Shot 'menus-renamed' }
    $before = Cmds
    Tab-Menu 2; Keys '{ESC}'
    Click ([int](432 * $s)) ([int](19 * $s)) 'middle'
    Check 'the middle button closes a tab' { (Cmds) -eq $before - 1 -and (Count-Tabs) -eq 3 }
    $before = Count-Tabs
    Tab-Menu 2; Pick 0 0
    Check 'a tab is duplicated' { (Count-Tabs) -eq $before + 1 }

    # The mouse over the tabs. The first one is at 54, and the third in the middle of the bar.
    $before = Tabs
    Drag ([int](432 * $s)) ([int](19 * $s)) ([int](52 * $s)) ([int](19 * $s))
    if ($Shots) { Shot 'tabs-sorted' }
    Check 'a tab is dragged to the start' { (Tabs) -ne $before -and (Count-Tabs) -eq ([regex]::Matches($before, '(?m)^[01]\S*\t')).Count }
    $before = Count-Tabs
    Drag ([int](92 * $s)) ([int](19 * $s)) ([int](282 * $s)) ([int](19 * $s))
    if ($Shots) { Shot 'tabs-joined' }
    Check 'and into another one they are joined' { (Count-Tabs) -eq $before - 1 }

    # The saved sessions of the sidebar: Demo db, and Demo web in the folder Work.
    function Session([string]$name) { $all = Read-Config 'sessions.toml'; ($all -split '\[\[sessions\]\]') -match "name = `"$name`"" -join '' }
    Side-Menu; if ($Shots) { Shot 'menus-session' }
    Choose 4
    Check 'a session is pinned' { (Session 'Demo db') -match 'favorite = true' }
    Side-Menu; Choose 7; if ($Shots) { Shot 'menus-colors' }
    Choose 4
    Check 'it gets a colour' { (Session 'Demo db') -match 'color = 4' }
    Side-Menu; Choose 8; Choose 0
    Check 'it goes to a folder' { (Session 'Demo db') -match 'folder = "Work"' }
    if ($Shots) { Shot 'menus-folder' }
    Check 'and the other session is as it was' { (Session 'Demo web') -match 'username = "demo"' -and (Session 'Demo web') -notmatch 'color' }

    # The sidebar is made wider by its edge, and goes to the other side.
    function State-Config { [IO.File]::ReadAllText("$state\config.toml") }
    $before = Tabs
    Drag ([int](321 * $s)) ([int](300 * $s)) ([int](381 * $s)) ([int](300 * $s))
    Check 'the edge of the sidebar is dragged' { (Tabs) -ne $before -and (Tabs) -match 'h:2[67]\d\tp:@sessions' }
    if ($Shots) { Shot 'panels-wide' }
    # By its top it goes to the other side, and comes back.
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $far = $r.R - $r.L
    Drag ([int](172 * $s)) ([int](43 * $s)) ($far - [int](72 * $s)) ([int](320 * $s))
    Check 'the sidebar is taken to the other side' { (Tabs) -match '(?m)^1\S*\t.*p:cmd\S*.*\tp:@sessions' }
    if ($Shots) { Shot 'panels-taken' }
    Drag ($far - [int](172 * $s)) ([int](43 * $s)) ([int](112 * $s)) ([int](320 * $s))
    Check 'and brought back' { (Tabs) -match '(?m)^1\S*\t.*p:@sessions\S*.*\tp:cmd' }
    Palette 'Sidebar on the Right'
    if ($Shots) { Shot 'panels-settings' }
    Keys '{ESC}'
    Palette 'Ambient backdrop'; Press 782 362; Wheel ([int](600 * $s)) ([int](460 * $s)) -3
    if ($Shots) { Shot 'glows' }
    Drag ([int](548 * $s)) ([int](441 * $s)) ([int](722 * $s)) ([int](500 * $s))
    Check 'a glow of the backdrop is dragged' { (State-Config) -match 'backdrop = "#[0-9a-f]{6} #[0-9a-f]{6}@(49|50|51),(49|50|51),' }
    Wheel ([int](600 * $s)) ([int](460 * $s)) -3; if ($Shots) { Shot 'glows-lower' }; Press 466 516; Wheel ([int](600 * $s)) ([int](460 * $s)) -2; if ($Shots) { Shot 'glows-inks' }; Press 458 470
    Check 'and its colour is picked' { (State-Config) -match 'backdrop = "#[0-9a-f]{6} #f[0-9a-f]{5}@' }
    if ($Shots) { Shot 'glows-changed' }
    Keys '{ESC}'
    [IO.File]::WriteAllText("$state\config.toml", "confirm_close = false`nsidebar_right = true`n"); Start-Sleep -Seconds 1
    if ($Shots) { Shot 'panels-right' }
    Palette 'Toggle Sidebar'
    Check 'a closed sidebar is remembered' { (State-Config) -match 'sidebar = false' }

    Palette 'Home'; Keys 'demo'
    if ($Shots) { Shot 'menus-sessions' }
    Keys '{ESC}'
    foreach ($pack in 'soft', 'win2k_classic', 'iso_beos', 'indie_aseprite', 'pc98_hardware', 'crt_dither', 'anomaly_editorial') {
        [IO.File]::WriteAllText("$state\config.toml", "confirm_close = false`nicons = `"$pack`"`n"); Start-Sleep -Seconds 1
        if ($Shots) { Shot "icons-$pack" }
    }
}
finally {
    if ($clip) { [Windows.Forms.Clipboard]::SetText($clip) } elseif ($useClip) { [Windows.Forms.Clipboard]::Clear() }
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-menus: all passed'
