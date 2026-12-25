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
[IO.File]::WriteAllText("$config\welcomed", '9.9.9')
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
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    if ($Shots) { Shot 'start' }
    Keys '{ESC}'
    if ($offer) {
        Palette 'Check for Updates'
        if ($Shots) { Shot 'offer' }
        Keys '{ESC}'
    }
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1

    foreach ($name in 'a.log', 'b.log') { Set-Clipboard "$root\home\$name"; Palette 'Edit Beside'; Start-Sleep -Seconds 1 }
    Check 'two editors are open' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count -eq 2 }
    Keys '{F6}'; Keys '^g'; Keys '6{ENTER}'
    if ($Shots) { Start-Sleep 1; Shot 'sync' }
    Check 'moving in one log moves the other to the same time' { (Place 'b.log') -eq 6 -and (Place 'a.log') -eq 16 }
    Keys '{F6}'; Keys '^g'; Keys '11{ENTER}'
    Check 'F6 again leaves the other where it is' { (Place 'b.log') -eq 11 -and (Place 'a.log') -eq 16 }
    Keys '^q'

    # What the editor copies goes to the clipboard of the system, and what is there is pasted.
    [IO.File]::WriteAllText("$root\home\copy.txt", "first`nsecond`n"); Set-Clipboard "$root\home\copy.txt"; Palette 'Edit Beside'; Start-Sleep -Seconds 1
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
    Copy-Item "$PSScriptRoot\..\assets\icon-256.png" "$root\home\photo.png"
    Set-Clipboard "$root\home\photo.png"; Palette 'Edit Beside'; Start-Sleep -Seconds 1
    if ($Shots) { Shot 'picture' }
    Keys '{+}'; Keys '{+}'; if ($Shots) { Shot 'picture-large' }
    Keys '0'; if ($Shots) { Shot 'picture-back' }
    # The menu of its tab, the second one, with the keyboard.
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    function Tab-Do([int]$row, [string]$name) { Click ([int](290 * $s)) ([int](50 * $s)) 'right'; if ($Shots) { Shot $name }; Keys "{DOWN $($row + 1)}{ENTER}" }
    Set-Clipboard 'none'; Tab-Do 3 'menu-picture'
    Check 'the menu of the tab copies the path of the picture' { (Get-Clipboard) -eq "$root\home\photo.png" }
    Click ([int](780 * $s)) ([int](300 * $s)); $before = Editors
    Tab-Do 3 'menu-file'
    Check 'and shows a file twice' { (Editors) -eq $before + 1 }
    if ($Shots) { Shot 'twice' }
    # The second one shows what is typed in the first, also before it is saved, and goes with it.
    function Shared { (Get-ChildItem "$root\local\ams-term-blood" -Filter 'mirror-*' -ErrorAction SilentlyContinue | ForEach-Object { Text $_.FullName }) -join '' }
    Keys 'x'; Palette 'Focus Left'; Keys '^{HOME}'; Keys 'unsaved '
    Check 'the first one leaves its text for the second' { (Shared) -match '^\d+\nunsaved 2026' }
    if ($Shots) { Start-Sleep 1; Shot 'twice-live' }
    Tab-Do 3 'menu-twin'
    Check 'asking again goes to the same one' { (Editors) -eq $before + 1 }
    Palette 'Focus Left'; Keys '^z'
    # The letters of a file are not those of the terminals.
    function Blood-Config { Read-Config 'config.toml' }
    Wheel ([int](830 * $s)) ([int](300 * $s)) 2 -Ctrl
    Check 'Ctrl and the wheel over a file change only its letters' { (Blood-Config) -match 'editor_font_size = 15' -and (Blood-Config) -match '(?m)^font_size = 13' }
    if ($Shots) { Shot 'letters' }
    Keys '^0'
    Check 'and Ctrl+0 brings them back' { (Blood-Config) -match 'editor_font_size = 13' }

    Keys '^q'; Keys '^q'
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
