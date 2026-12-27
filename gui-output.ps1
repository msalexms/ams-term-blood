# Drives the real window: going back over the output, looking for text, pasting lines and closing the last terminal.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-output.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"; $shared = "$root\appdata\amstech\ams-term\config"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $home_, "$root\local", $shared | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$clip = [Windows.Forms.Clipboard]::GetText()
function There([string]$name) { for ($i = 0; $i -lt 20; $i++) { if (Test-Path "$home_\$name") { Remove-Item "$home_\$name"; return $true }; Start-Sleep -Milliseconds 150 }; $false }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    # The number of the line at a height of the terminal, taken with two clicks and copied.
    function Line-At([int]$y) { [Windows.Forms.Clipboard]::Clear(); Double (372 * $s) ($y * $s); Keys '^+c'; $t = [Windows.Forms.Clipboard]::GetText().Trim(); if ($t -match '^L(\d+)$') { [int]$Matches[1] } else { -1 } }
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $w = $r.R - $r.L; $h = $r.B - $r.T

    Keys 'echo kept > kept.txt extra'; Keys '^{BACKSPACE}{ENTER}'
    Check 'Ctrl+Backspace takes a whole word away' { (Test-Path "$home_\kept.txt") -and [IO.File]::ReadAllText("$home_\kept.txt") -notmatch 'extra' }

    [Windows.Forms.Clipboard]::SetText("echo a > m1.txt`r`necho b > m2.txt`r`n"); Keys '^+v'; Shot 'pasted'
    Check 'the lines that are pasted run' { (There 'm1.txt') -and (There 'm2.txt') }

    Palette 'New Tab: Command Prompt'; Start-Sleep 2
    Keys 'for /l {%}i in {(}1,1,300{)} do @echo L{%}i{ENTER}'; Start-Sleep 2
    $last = Line-At 200; Shot 'printed'
    Keys '{ESC}'; Keys '+{PGUP}+{PGUP}'; Shot 'back'
    $back = Line-At 200
    Check "Shift+PageUp goes back over the output ($last, $back)" { $last -gt 0 -and $back -gt 0 -and $back -lt $last - 20 }
    Start-Sleep 4  # The notice of the copy goes from over it.
    Shot 'button'; Click ([int]($w - 60 * $s)) ([int]($h - 26 * $s)); Shot 'end'
    $end = Line-At 200
    Check "the button of the lines below goes to the end ($end)" { $end -eq $last }

    Keys '^f'; Keys 'L15'; Keys '{LEFT}'; Keys '2'; Shot 'find'
    Keys '^a'; Keys '^c'
    Check 'the text to look for is edited and copied as in any field' { [Windows.Forms.Clipboard]::GetText() -eq 'L125' }
    Keys '{ESC}'; Keys '^f'; Shot 'find-again'; [Windows.Forms.Clipboard]::Clear(); Keys '^a'; Keys '^c'
    Check 'the bar opens with what was looked for last' { [Windows.Forms.Clipboard]::GetText() -eq 'L125' }
    Keys '{ESC}'

    for ($i = 0; $i -lt 6 -and ((Child 'cmd.exe') -or (Child 'powershell.exe')); $i++) { Palette 'Close Tab'; Start-Sleep 1; Shot "closed$i" }
    Check 'closing the last terminal leaves the window open' { -not $app.HasExited -and -not (Child 'cmd.exe') -and -not (Child 'powershell.exe') }
    Shot 'home'
    Keys '^t'; Start-Sleep 2
    Check 'and another can be opened there' { Child 'powershell.exe' }
}
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    if ($clip) { [Windows.Forms.Clipboard]::SetText($clip) }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-output: all passed'
