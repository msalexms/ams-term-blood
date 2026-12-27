# Drives the real window: what is typed in a terminal and what helps with it.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-typing.ps1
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
$typed = "$shared\command_history.txt"
function Remembered { if (Test-Path $typed) { [IO.File]::ReadAllText($typed) } else { '' } }
function There([string]$name) { for ($i = 0; $i -lt 20; $i++) { if (Test-Path "$home_\$name") { Remove-Item "$home_\$name"; return $true }; Start-Sleep -Milliseconds 150 }; $false }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command Prompt'; Start-Sleep -Seconds 2
    Keys 'echo one> one.txt{ENTER}'
    Check 'a command that is entered runs' { There 'one.txt' }
    Check 'and is remembered with its place' { (Remembered) -eq "cmd:local`techo one> one.txt`n" }
    Keys 'echo o'; Shot 'suggested'
    Keys '{RIGHT}{ENTER}'
    Check 'the right arrow takes the suggestion' { There 'one.txt' }
    Keys 'echo o'; Keys '{TAB}{ENTER}'
    Check 'and so does Tab' { There 'one.txt' }
    Keys 'echo o'; Keys '{ENTER}'
    Check 'which is not taken without asking' { -not (Test-Path "$home_\one.txt") }
    Keys 'echo x> TOKEN.txt{ENTER}'; Keys ' echo y> y.txt{ENTER}'
    Check 'what may be a secret or starts with a space runs' { (There 'TOKEN.txt') -and (There 'y.txt') }
    Check 'but is not remembered' { (Remembered) -notmatch 'TOKEN|y\.txt' }
    Palette 'Settings: Remembered Commands'; Shot 'settings'; Keys '{ESC}'
}
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-typing: all passed'
