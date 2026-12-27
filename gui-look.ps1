# Drives the real window: the space around commands and the colours of what they print.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-look.ps1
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
$clip = Get-Clipboard -Raw
[IO.File]::WriteAllText("$home_\a.json", "{`"name`": `"zebra`", `"legs`": 4}`r`n2026-01-01 12:00:00 ERROR code=5`r`n")

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command Prompt'; Start-Sleep -Seconds 2
    Keys 'cls{ENTER}'; Keys 'type a.json{ENTER}'; Start-Sleep 1; Shot 'full'
    function Twice([int]$x, [int]$y) {
        Focus; $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
        [void][Win]::SetCursorPos($r.L + $x * $k, $r.T + $y * $k); Start-Sleep -Milliseconds 700
        foreach ($i in 1, 2) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60 }
        Start-Sleep -Milliseconds 300; Set-Clipboard '-'; Keys '^+c'; "$(Get-Clipboard -Raw)".Trim()
    }
    $word = Twice 455 149; Shot 'word'
    Check 'the pointer finds a word below the space' { $word -eq 'zebra' }
    Palette 'Settings: Space Around Commands'; Shot 'settings'; Keys '{ESC}'
}
finally {
    if ($clip) { Set-Clipboard $clip }
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-look: all passed'
