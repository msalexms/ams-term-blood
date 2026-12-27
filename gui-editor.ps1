# Drives the real window: two logs that move together by time, the editor page of Settings, and the
# offer of a new version when the program is older than the published one.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-editor.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
# Two logs of the same minutes; the second starts later, so the same time is on another line.
function Write-Log([string]$file, [int]$from) {
    [IO.File]::WriteAllText($file, (($from..59 | ForEach-Object { '2026-12-17 06:{0:d2}:00 event {0}' -f $_ }) -join "`n") + "`n")
}
# The line where a file is, as the editor keeps it while it is open.
function Place([string]$name) { if ((Read-Config 'editor-places.txt') -match "(?m)^(\d+)`t.*$([regex]::Escape($name))") { [int]$Matches[1] } else { 0 } }
function Text([string]$file) { if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { '' } }
function Set-Setting([string]$key, [string]$value) {
    $kept = @((Read-Config 'config.toml') -split '\r?\n' | Where-Object { $_ -notmatch "^$key\s*=" })
    [IO.File]::WriteAllText("$config\config.toml", "$key = $value`n" + ($kept -join "`n"))
}
$offer = (& $Exe --check-update) -like 'new *'

try {
    Write-Log "$root\home\a.log" 0; Write-Log "$root\home\b.log" 10
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    if ($Shots) { Shot 'start' }
    Keys '^t'; Start-Sleep 2
    if ($offer) {
        Palette 'Check for Updates'
        if ($Shots) { Shot 'offer' }
        Keys '{ESC}'
    }
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1

    foreach ($name in 'a.log', 'b.log') { Palette 'Edit File'; Answer-Dialog "$root\home\$name"; Start-Sleep -Seconds 1 }
    Check 'two editors are open' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 2 }
    # They share a place: each has its tab over it, and the count lists them.
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    function Head([int]$x) { Click ([int]($x * $s)) ([int](64 * $s)) }
    function Typed([string]$go) { Keys '^g'; Keys "$go{ENTER}" }
    function More([int]$x, [int]$row, [string]$name) { Head $x; if ($Shots) { Shot $name }; Keys "{DOWN $row}{ENTER}" }
    if ($Shots) { Shot 'files' }
    Typed '4'; Head 876; Typed '7'
    Check 'the tab of a file brings it to the front' { (Place 'b.log') -eq 4 -and (Place 'a.log') -eq 7 }
    function Swap { Drag ([int](876 * $s)) ([int](64 * $s)) ([int](985 * $s)) ([int](64 * $s)); Start-Sleep -Milliseconds 300 }
    Swap; if ($Shots) { Shot 'files-sorted' }; Head 876; Typed '8'
    Check 'dragged, the tabs are sorted' { (Place 'b.log') -eq 8 -and (Place 'a.log') -eq 7 }
    Swap; Wheel ([int](876 * $s)) ([int](64 * $s)) 1
    Head 1084; if ($Shots) { Shot 'files-list' }; Keys '{DOWN 2}{ENTER}'; Typed '9'
    Check 'and so does the list of files' { (Place 'b.log') -eq 9 -and (Place 'a.log') -eq 7 }
    Keys '{F9}'
    if ($Shots) { Shot 'files-side' }
    More 1160 6 'more'
    Typed '6'
    if ($Shots) { Start-Sleep 1; Shot 'sync' }
    Check 'moving in one log moves the other to the same time' { (Place 'b.log') -eq 6 -and (Place 'a.log') -eq 16 }
    More 1160 6 'more-ticked'; Typed '11'
    Check 'asked again, it leaves the other where it is' { (Place 'b.log') -eq 11 -and (Place 'a.log') -eq 16 }
    Keys '{F9}'; Keys '{F6}'; Keys 'echo here> there.txt{ENTER}'
    if ($Shots) { Shot 'only-terminal' }
    Check 'F6 leaves only the terminal' { (Text "$root\home\there.txt") -match 'here' }
    Keys '{F6}'; Typed '12'
    Check 'and F6 brings the editor back' { (Place 'b.log') -eq 12 }
    # The lines with a text, in a tab of their own that goes for good when it is closed.
    function Lists { @(Get-ChildItem "$root\local\ams-term-blood\lists" -Recurse -File -ErrorAction SilentlyContinue) }
    Keys '^l'; Keys 'event 2{ENTER}'; if ($Shots) { Shot 'list' }; Start-Sleep 1
    Lists | ForEach-Object { Write-Host "      list $($_.Name): $((Text $_.FullName).Split("`n")[0])" }
    Check 'a list of lines opens in a tab of its own' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 3 -and (Lists).Name -like 'event 2 ? b.log (10)' -and (Text (Lists)[0].FullName) -match '^\s+11  2026.*event 20\n' }
    Keys '^q'; Start-Sleep -Milliseconds 600; Typed '12'
    Check 'closing it goes back to the file' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 2 -and (Place 'b.log') -eq 12 }
    Keys 'x'; Start-Sleep -Milliseconds 400
    if ($Shots) { Shot 'unsaved' }
    Head 915; if ($Shots) { Shot 'unsaved-asks' }; Keys '{ESC}'
    Check 'a file with changes is not closed without asking' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 2 }
    Head 915; Keys '{ENTER}'
    Check 'and closes when it is accepted' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 1 -and (Text "$root\home\b.log") -notmatch 'x' }
    Head 915
    Check 'the cross of a tab closes its file' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 0 }

    # What the editor copies goes to the clipboard of the system, and what is there is pasted.
    [IO.File]::WriteAllText("$root\home\copy.txt", "first`nsecond`n"); Palette 'Edit File'; Answer-Dialog "$root\home\copy.txt"; Start-Sleep -Seconds 1
    Keys '^c'
    Check 'the editor copies to the clipboard of the system' { (Get-Clipboard -Raw) -match '^first\r?\n' }
    Set-Clipboard 'pasted '; Keys '^v'; Keys '^s'
    Check 'and pastes from it' { (Text "$root\home\copy.txt") -eq "pasted first`nsecond`n" }
    Keys '^+k'; Keys '^s'
    Check 'Ctrl+Shift+K deletes the line' { (Text "$root\home\copy.txt") -eq "second`n" }
    Keys '^z'; Keys '^+z'; Keys '^z'; Keys '^s'
    Check 'undone, done again and undone' { (Text "$root\home\copy.txt") -eq "pasted first`nsecond`n" }
    Keys '^q'

    # A picture is shown, not edited, and its keys make it larger and put it back.
    function Editors { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count }
    Copy-Item "$PSScriptRoot\assets\icon-256.png" "$root\home\photo.png"
    Palette 'Edit File'; Answer-Dialog "$root\home\a.log"; Start-Sleep -Seconds 1
    Palette 'Edit File'; Answer-Dialog "$root\home\photo.png"; Start-Sleep -Seconds 1
    if ($Shots) { Shot 'picture' }
    Keys '{+}'; Keys '{+}'; if ($Shots) { Shot 'picture-large' }
    Keys '0'; if ($Shots) { Shot 'picture-back' }
    # The menu of its tab, with the keyboard.
    function Tab-Do([int]$row, [string]$name, [int]$x = 876) { Click ([int]($x * $s)) ([int](64 * $s)) 'right'; if ($Shots) { Shot $name }; Keys "{DOWN $row}{ENTER}" }
    Set-Clipboard 'none'; Tab-Do 5 'menu-picture'
    Check 'the menu of the tab copies the path of the picture' { (Get-Clipboard) -eq "$root\home\photo.png" }
    Head 989; Keys '{DOWN 1}{ENTER}'; $before = Editors
    Tab-Do 5 'menu-file'
    Check 'and shows a file twice' { (Editors) -eq $before + 1 }
    if ($Shots) { Shot 'twice' }
    # The second one shows what is typed in the first, also before it is saved, and goes with it.
    function Shared { (Get-ChildItem "$root\local\ams-term-blood" -Filter 'mirror-*' -ErrorAction SilentlyContinue | ForEach-Object { Text $_.FullName }) -join '' }
    Keys 'x'; Palette 'Focus Left'; Keys '^{HOME}'; Keys 'unsaved '
    Check 'the first one leaves its text for the second' { (Shared) -match '^\d+\nunsaved 2026' }
    if ($Shots) { Start-Sleep 1; Shot 'twice-live' }
    Tab-Do 5 'menu-twin' 700
    Check 'asking again goes to the same one' { (Editors) -eq $before + 1 }
    Palette 'Focus Left'; Keys '^z'
    # The letters of a file are not those of the terminals.
    function Blood-Config { Read-Config 'config.toml' }
    Wheel ([int](1000 * $s)) ([int](269 * $s)) 2 -Ctrl
    Check 'Ctrl and the wheel over a file change only its letters' { (Blood-Config) -match 'editor_font_size = 15' -and (Blood-Config) -match '(?m)^font_size = 14' }
    if ($Shots) { Shot 'letters' }
    Keys '^0'
    Check 'and Ctrl+0 brings them back' { (Blood-Config) -match 'editor_font_size = 13' }

    Keys '^q'; Start-Sleep -Milliseconds 600; if ((Editors) -ge $before) { Keys '^q' }
    Check 'both close together' { (Editors) -eq $before - 1 -and -not (Shared) }

    # The desktop shows through blurred, until the settings say otherwise.
    function Backdrop { $v = 0; [void][Win]::DwmGetWindowAttribute($app.MainWindowHandle, 38, [ref]$v, 4); $v }
    Check 'the window is frosted from the start' { (Backdrop) -eq 3 }
    if ($Shots) { Shot 'frosted' }
    Set-Setting 'glass' 'false'
    Check 'and stops when the settings say so' { (Backdrop) -eq 1 }

    Palette 'Wrap Long Lines'
    if ($Shots) { Shot 'editor-page' }
    Check 'a setting of the editor is found by name' { -not $app.HasExited }
    Keys '{ESC}'
    Check 'the window is still there' { -not $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-editor: all passed'
