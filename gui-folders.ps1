# Drives the real window: the folders of the saved sessions, and the form of a new one.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-folders.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $state, $home_, "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", "9.9.9`n1")
[IO.File]::WriteAllText("$config\sessions.toml", @'
folders = ["Attic"]

[[sessions]]
id = "a"
name = "db"
host = "db.invalid"
port = 22
username = "ana"
folder = ""

[[sessions]]
id = "b"
name = "web"
host = "web.invalid"
port = 22
username = "ana"
folder = "West"
'@)
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Of([string]$name) { ((Read-Config 'sessions.toml') -split '\[\[sessions\]\]') -match "name = `"$name`"" -join '' }
function At([int]$x, [int]$y, [string]$button = 'left') { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Click ([int]($x * $k)) ([int]($y * $k)) $button }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    # A shell more or less in this computer moves the rows by 31.
    $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; $top = 223 + 31 * $(if (Test-Path "$env:ProgramFiles\Git\bin\bash.exe") { 4 } else { 3 })
    if ($Shots) { Shot 'folders' }
    Drag ([int](140 * $k)) ([int](($top + 59) * $k)) ([int](140 * $k)) ([int]($top * $k))
    Check 'a session is dragged to an empty folder' { (Of 'db') -match 'folder = "Attic"' }
    if ($Shots) { Shot 'folders-moved' }
    At 120 $top
    Check 'a folder is folded, and remembered' { (Read-Config 'settings.toml') -match 'collapsed_session_folders = \["Attic"\]' }
    if ($Shots) { Shot 'folders-folded' }
    At 120 $top
    Check 'and opened again' { (Read-Config 'settings.toml') -match 'collapsed_session_folders = \[\]' }
    At 295 $top
    Keys 'eva{@}new.invalid:2222'; if ($Shots) { Shot 'form' }
    Keys '{TAB}'; if ($Shots) { Shot 'form-split' }
    Keys '^{ENTER}'
    Check 'its button makes a session in it, and what is pasted goes to its fields' { $t = Of 'eva@new.invalid'; $t -match 'folder = "Attic"' -and $t -match 'host = "new.invalid"' -and $t -match 'port = 2222' }
    At 120 $top 'right'; if ($Shots) { Shot 'folders-menu' }
    Keys '{DOWN}{ENTER}'
    Check 'a folder is removed, and its sessions stay' { $t = Read-Config 'sessions.toml'; $t -notmatch 'Attic' -and (Of 'db') -and $t -match 'folder = "West"' }
    $listener = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback, 0); $listener.Start(); $port = $listener.LocalEndpoint.Port
    function Dialed { for ($i = 0; $i -lt 60; $i++) { if ($listener.Pending()) { $listener.AcceptTcpClient().Close(); return $true }; Start-Sleep -Milliseconds 200 }; $false }
    # Nobody answers at port 1.
    Palette 'New Session'; Keys 'eva{@}127.0.0.1:1'; Keys '{ENTER}'; Start-Sleep -Seconds 5
    if ($Shots) { Shot 'failed' }
    Press 762 579; if ($Shots) { Shot 'failed-edit' }
    Keys '+{TAB 3}'; Fill "$port"; Keys '{ENTER}'
    Check 'a session that could not connect is edited, and it tries again' { Dialed }
    Check 'its change is saved' { (Of 'eva@127.0.0.1') -match "port = $port" }
    if ($Shots) { Start-Sleep -Seconds 2; Shot 'failed-again' }
    $listener.Stop()
    Palette 'New Session'; Keys '+{TAB}{RIGHT}'; if ($Shots) { Shot 'form-local' }
    Keys '{RIGHT}'; if ($Shots) { Shot 'form-wsl' }
    Keys '{ESC}'
}
finally {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-folders: all passed'
