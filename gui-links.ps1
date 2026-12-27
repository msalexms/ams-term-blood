# Drives the real window: a path clicked in a terminal opens in the editor, and the settings are found by name.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-links.ps1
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
    [IO.File]::WriteAllText("$root\home\notes.txt", "one`ntwo`nthree`nfour`n")
    [IO.File]::WriteAllBytes("$root\home\data.bin", [byte[]](1, 0, 2, 0))
    Open-App
    Keys '^t'; Start-Sleep 2
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    # Clicks the first line of the terminal with Ctrl held.
    function Follow { Focus; [Win]::keybd_event(0x11, 0, 0, [IntPtr]::Zero); try { Click (370 * $s) (97 * $s) } finally { [Win]::keybd_event(0x11, 0, 2, [IntPtr]::Zero) }; Start-Sleep -Seconds 1 }
    function Editors { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'") }

    Palette 'New Tab: Command'; Start-Sleep -Seconds 1
    Keys "cls & echo $root\home\notes.txt:3{ENTER}"
    if ($Shots) { Shot 'link' }
    Follow
    Check 'a clicked path opens in the editor, on its line' { @(Editors).Count -eq 1 -and @(Editors)[0].CommandLine -match '\+3' }
    Keys 'x'; Keys '^s'
    if ($Shots) { Shot 'link-editor' }
    Check 'and typing goes to that line' { (Text "$root\home\notes.txt") -eq "one`ntwo`nxthree`nfour`n" }
    Click (846 * $s) (97 * $s); Keys 'y'; Keys '^s'
    Check 'the mouse places the cursor in the editor' { (Text "$root\home\notes.txt") -eq "yone`ntwo`nxthree`nfour`n" }
    Keys '^q'
    Check 'closing it goes back to the terminal' { @(Editors).Count -eq 0 }
    Check 'where the file was left is remembered' { (Read-Config 'editor-places.txt') -match "^1`t.*notes\.txt" }

    Keys 'cls & echo notes.txt:2{ENTER}'; Follow
    if ($Shots) { Shot 'link-relative' }
    Check 'a relative path starts at the folder of the terminal' { @(Editors).Count -eq 1 -and @(Editors)[0].CommandLine -match '\+2' }
    Keys '^q'
    Keys "cls & echo $root\home\missing.txt{ENTER}"; Follow
    if ($Shots) { Shot 'link-missing' }
    Check 'a path that is not there opens nothing' { @(Editors).Count -eq 0 }
    Keys "cls & echo $root\home\notes.txt{ENTER}"; Follow
    Check 'a path without its line opens as well' { @(Editors).Count -eq 1 -and @(Editors)[0].CommandLine -match 'notes\.txt' }
    Keys '^q'

    Focus; Drop-File "$root\home\notes.txt" (492 * $s) (269 * $s); Start-Sleep -Milliseconds 700
    if ($Shots) { Shot 'dropped-asks' }
    # Upload, Open or Cancel: the second one.
    Click (715 * $s) (394 * $s); Start-Sleep -Milliseconds 700
    if ($Shots) { Shot 'dropped-here' }
    Check 'a dropped file opens in the editor' { @(Editors).Count -eq 1 -and @(Editors)[0].CommandLine -match 'notes\.txt' }
    Focus; Keys '^q'

    Palette 'caret'
    if ($Shots) { Shot 'setting' }
    Keys '{ESC}'; Palette 'transparency'
    if ($Shots) { Shot 'setting-below' }
    Keys '{ESC}'
    Check 'the window is still there' { -not $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-links: all passed'
