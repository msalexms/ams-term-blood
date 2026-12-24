# The app against a real SSH server that server.py starts on this computer (loopback only, keys
# thrown away): terminal, file panel with the mouse, editing on the server, tunnel, MCP, and a server that goes away.
# Nothing reaches your ~/.ssh or your sessions. Needs Python with asyncssh.
#   powershell -ExecutionPolicy Bypass -File ssh-test.ps1 -Python path\to\python.exe
# Leave the keyboard and the mouse alone while it runs (about two minutes).
param([string]$Python = 'python', [string]$Exe = "$PSScriptRoot\..\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
}
"@
[void][Win]::SetProcessDPIAware()
$utf8 = New-Object Text.UTF8Encoding($false)
$root = Join-Path $env:TEMP ("ams-term-ssh-" + [guid]::NewGuid().ToString('N'))
$run = "$root\server"; $remote = "$run\root"; $config = "$root\appdata\amstech\ams-term\config"
New-Item -ItemType Directory -Force $config, "$root\home\Downloads", "$root\local", "$root\appdata\ams-term-blood", "$remote\docs" | Out-Null
[IO.File]::WriteAllText("$remote\hola.txt", "uno`n", $utf8)
[IO.File]::WriteAllText("$remote\docs\dentro.txt", "dentro`n", $utf8)
[IO.File]::WriteAllText("$root\appdata\ams-term-blood\agent-mode", 'full', $utf8)
[IO.File]::WriteAllText("$root\appdata\ams-term-blood\welcomed", '1', $utf8)

function Start-Server {
    Remove-Item "$run\ready" -ErrorAction SilentlyContinue
    $script:server = Start-Process $Python -ArgumentList "`"$PSScriptRoot\server.py`"", "`"$run`"" -PassThru -WindowStyle Hidden -RedirectStandardError "$root\server.txt"
    for ($i = 0; $i -lt 100 -and -not (Test-Path "$run\ready"); $i++) { Start-Sleep -Milliseconds 200 }
    if (-not (Test-Path "$run\ready")) { throw "the test server did not start: $(Get-Content -Raw "$root\server.txt")" }
}
# A venv's python starts another one, so the whole tree goes.
function Stop-Server { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($server.Id)" | Where-Object Name -like 'python*' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue }

$script:failed = 0
function Check([string]$what, [scriptblock]$ok) {
    for ($i = 0; $i -lt 60; $i++) { if (& $ok) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 150 }
    Write-Host "FAIL  $what" -ForegroundColor Red; $script:failed++
    Shot "fail$($script:failed)"
}
function Focus {
    $app.Refresh(); $h = $app.MainWindowHandle
    if ([Win]::GetForegroundWindow() -ne $h) {
        [Win]::keybd_event(0x12, 0, 0, [IntPtr]::Zero); [void][Win]::SetForegroundWindow($h); [Win]::keybd_event(0x12, 0, 2, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 300
    }
    if ([Win]::GetForegroundWindow() -ne $h) { throw 'the test window lost focus; stopped without typing' }
}
function Keys([string]$text) { Focus; [Windows.Forms.SendKeys]::SendWait($text); Start-Sleep -Milliseconds 700 }
# Writes over the field with the focus, and in the next one after a Tab.
function Fill([string]$text) { Keys '{END}{BACKSPACE 60}'; if ($text) { Keys ($text -replace '([+^%~(){}\[\]])', '{$1}') } }
function Palette([string]$command) {
    Focus
    foreach ($k in 0x11, 0x10, 0x50) { [Win]::keybd_event($k, 0, 0, [IntPtr]::Zero) }
    foreach ($k in 0x50, 0x10, 0x11) { [Win]::keybd_event($k, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 600
    Keys $command; Keys '{ENTER}'
}
function Shot([string]$name) {
    if (-not $Shots) { return }
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
    $dc = $g.GetHdc(); [void][Win]::PrintWindow($app.MainWindowHandle, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
    $b.Save("$Shots\$name.png"); $b.Dispose()
}
# Clicks a row of the file panel. The panel starts lower when there is a tab bar.
function Row([int]$n, [switch]$Tabs) {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    $y = 80 + 28 * $n; if ($Tabs) { $y += 38 }
    [void][Win]::SetCursorPos($r.R - 230 * $s, $r.T + $y * $s); Start-Sleep -Milliseconds 150
    [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero)
    Start-Sleep -Milliseconds 900
}
# The row of a name in the listing of the server's top folder: folders first, both by name.
function RowOf([string]$name) {
    $all = @(Get-ChildItem $remote -Directory | Sort-Object Name) + @(Get-ChildItem $remote -File | Sort-Object Name)
    2 + [array]::IndexOf(@($all.Name), $name)
}
function Typed { if (Test-Path "$run\typed.txt") { [IO.File]::ReadAllText("$run\typed.txt") } else { '' } }
function Title { $app.Refresh(); $app.MainWindowTitle }

$savedText = if ([Windows.Forms.Clipboard]::ContainsText()) { [Windows.Forms.Clipboard]::GetText() }
$mouse = [Windows.Forms.Cursor]::Position
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$known = "$env:USERPROFILE\.ssh\known_hosts"
$knownBefore = if (Test-Path $known) { (Get-FileHash $known).Hash }
try {
    Start-Server
    $port = Get-Content "$run\port"
    [IO.File]::WriteAllText("$config\sessions.toml", "[[sessions]]`nid = `"r1`"`nname = `"Real`"`nhost = `"127.0.0.1`"`nport = $port`nusername = `"demo`"`nauth_method = `"key_file`"`nkey_path = '$run\id'`n`n[[sessions]]`nid = `"r2`"`nname = `"Clave`"`nhost = `"127.0.0.1`"`nport = $port`nusername = `"clave`"`nauth_method = `"password`"`n", $utf8)
    $line = (Get-Content "$run\known_hosts" -TotalCount 1) -split ' ', 2
    [IO.File]::WriteAllText("$config\known_hosts.toml", "`"127.0.0.1:$port`" = `"$($line[1].Trim())`"`n", $utf8)
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3; Keys '{ESC}'

    # The file panel, with the mouse.
    Palette 'Files: Real'; Shot 'connecting'; Start-Sleep -Seconds 2; Shot 'panel'
    Row 0; Row 2; Shot 'new-folder'; Fill 'nueva'; Keys '{ENTER}'
    Check 'the panel makes a folder' { Test-Path "$remote\nueva" }
    [IO.File]::WriteAllText("$root\home\subir.txt", ("linea`n" * 100000), $utf8)
    Set-Clipboard "$root\home\subir.txt"
    Row 0; Row 1; Keys '{ENTER}'
    Check 'the panel uploads a file' { (Test-Path "$remote\subir.txt") -and (Get-Item "$remote\subir.txt").Length -eq 600000 }
    Start-Sleep -Seconds 1; Shot 'uploaded'
    Row (RowOf 'subir.txt'); Row 2
    Check 'the panel downloads a file' { (Test-Path "$root\home\Downloads\subir.txt") -and (Get-FileHash "$root\home\Downloads\subir.txt").Hash -eq (Get-FileHash "$root\home\subir.txt").Hash }
    Start-Sleep -Seconds 1
    Row (RowOf 'subir.txt'); Row 3; Fill 'otro.txt'; Keys '{ENTER}'
    Check 'the panel renames a file' { (Test-Path "$remote\otro.txt") -and -not (Test-Path "$remote\subir.txt") }
    Row (RowOf 'otro.txt'); Row 4; Row 1
    Check 'delete asks first' { Test-Path "$remote\otro.txt" }
    Palette 'Files: Real'; Start-Sleep -Seconds 2
    Row (RowOf 'otro.txt'); Row 4; Row 2
    Check 'the panel deletes a file' { -not (Test-Path "$remote\otro.txt") }

    # Editing a file of the server.
    Palette 'Files: Real'; Start-Sleep -Seconds 2
    Row (RowOf 'hola.txt'); Row 1; Start-Sleep -Seconds 1; Shot 'editing'
    Keys '{END} dos'; Keys '^s'
    Check 'saving in the editor changes the file on the server' { [IO.File]::ReadAllText("$remote\hola.txt") -eq "uno dos`n" }
    [IO.File]::WriteAllText("$remote\hola.txt", "de otra persona`n", $utf8)
    Keys '!'; Keys '^s'; Start-Sleep -Seconds 3; Shot 'conflict'
    Check "somebody else's change is not overwritten at once" { [IO.File]::ReadAllText("$remote\hola.txt") -eq "de otra persona`n" }
    Keys '?'; Keys '^s'
    Check 'and saving again does' { [IO.File]::ReadAllText("$remote\hola.txt") -eq "uno dos!?`n" }
    Keys '^q'

    # Through the MCP server, as an assistant would.
    function Mcp([string]$tool, $arguments) {
        $call = @{ jsonrpc = '2.0'; id = 1; method = 'tools/call'; params = @{ name = $tool; arguments = $arguments } } | ConvertTo-Json -Compress -Depth 6
        $env:APPDATA = "$root\appdata"
        try { ($call | & (Join-Path (Split-Path $Exe) 'ams-term-mcp.exe') | Out-String | ConvertFrom-Json).result } finally { $env:APPDATA = $old.APPDATA }
    }
    Check 'MCP lists a folder' { (Mcp 'sftp_list' @{ saved_id = 'r1'; path = '/' }).content[0].text -match 'docs/' }
    Check 'MCP reads a file' { (Mcp 'sftp_read' @{ saved_id = 'r1'; path = '/docs/dentro.txt' }).content[0].text -match 'dentro' }
    [void](Mcp 'sftp_write' @{ saved_id = 'r1'; path = '/docs/ia.txt'; content = 'de la IA' })
    Check 'MCP writes a file' { [IO.File]::ReadAllText("$remote\docs\ia.txt") -eq 'de la IA' }
    Check 'MCP does not replace a file unasked' { (Mcp 'sftp_write' @{ saved_id = 'r1'; path = '/docs/ia.txt'; content = 'x' }).isError }
    [void](Mcp 'sftp_upload' @{ saved_id = 'r1'; local_path = "$root\home\subir.txt"; remote_path = '/docs/mcp.txt' })
    Check 'MCP uploads' { (Test-Path "$remote\docs\mcp.txt") -and (Get-Item "$remote\docs\mcp.txt").Length -eq 600000 }
    [void](Mcp 'sftp_download' @{ saved_id = 'r1'; remote_path = '/docs/mcp.txt'; local_path = "$root\home\bajado.txt" })
    Check 'MCP downloads' { (Test-Path "$root\home\bajado.txt") -and (Get-Item "$root\home\bajado.txt").Length -eq 600000 }
    [void](Mcp 'sftp_mkdir' @{ saved_id = 'r1'; path = '/docs/dir' })
    Check 'MCP makes a folder' { Test-Path "$remote\docs\dir" }
    [void](Mcp 'sftp_delete' @{ saved_id = 'r1'; path = '/docs/dir'; is_dir = $true }); [void](Mcp 'sftp_delete' @{ saved_id = 'r1'; path = '/docs/mcp.txt' })
    Check 'MCP deletes' { -not (Test-Path "$remote\docs\dir") -and -not (Test-Path "$remote\docs\mcp.txt") }

    # A tunnel that carries something.
    $web = Get-Content "$run\web"
    $l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0); $l.Start(); $free = $l.LocalEndpoint.Port; $l.Stop()
    Set-Clipboard "${free}:localhost:$web"
    Palette 'Open SSH Tunnel'; Shot 'tunnel'; Keys '{ENTER}'
    Check 'a page answers through the tunnel' { try { (Invoke-WebRequest "http://127.0.0.1:$free/" -UseBasicParsing -TimeoutSec 3).Content -eq 'via tunnel!' } catch { $false } }

    $held = [Net.Sockets.TcpClient]::new('127.0.0.1', $free)
    Check 'the tab counts the open connections' { (Title) -like '(1) Tunnel*' }
    $held.Close()
    Check 'and forgets the closed ones' { (Title) -like 'Tunnel*' }

    # The terminal.
    Palette 'SSH: Real'
    Keys 'echo desde la app{ENTER}'
    Check 'typing reaches the server' { (Typed) -match 'echo desde la app' }
    # Only a connection that lasted is opened again by itself.
    Start-Sleep -Seconds 31
    Stop-Server; Start-Sleep -Seconds 1; Shot 'dropped'; Start-Server; Start-Sleep -Seconds 9
    Keys 'echo de vuelta{ENTER}'
    Check 'the session comes back when the server does' { (Typed) -match 'echo de vuelta' }
    Shot 'back'
    $r = Mcp 'open_ssh_session' @{ saved_id = 'r1'; title = 'Por MCP' }
    $id = ($r.content[0].text | ConvertFrom-Json).id
    [void](Mcp 'wait_for_output' @{ session_id = $id; text = 'ready'; timeout_ms = 8000 })
    [void](Mcp 'send_input' @{ session_id = $id; text = 'echo de un asistente' }); [void](Mcp 'send_keys' @{ session_id = $id; keys = @('enter') })
    Check 'an assistant types in an SSH session' { (Typed) -match 'echo de un asistente' }
    Shot 'terminal'
    Palette 'SSH: Clave'; Start-Sleep -Seconds 3
    Keys 'mala{ENTER}'; Start-Sleep -Seconds 3; Keys 'prueba123{ENTER}'; Start-Sleep -Seconds 2
    Keys 'echo con clave{ENTER}'
    Check 'a password is typed in the terminal, also after a wrong one' { (Typed) -match 'echo con clave' }
    Check 'and it is written nowhere' { -not (Get-ChildItem "$root\appdata", "$root\local", "$root\home" -Recurse -File | Select-String -SimpleMatch 'prueba123' -List -ErrorAction SilentlyContinue) }
    Shot 'password'

    # A session made in its form, with its password kept by Windows under an id of its own.
    Set-Clipboard "clave@127.0.0.1:$port"
    Palette 'New Session'; Keys '{TAB 3}'; Keys '{RIGHT}'; Keys '{TAB}'; Fill 'prueba123'; Shot 'session-form'
    Keys '{ENTER}'; Start-Sleep -Seconds 3; Keys 'echo guardada{ENTER}'
    Check 'a saved password logs in by itself' { (Typed) -match 'echo guardada' }

    # The key of a server is asked about again once it is forgotten.
    Palette 'Trusted Servers'; Shot 'trusted'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'a trusted server is forgotten' { [IO.File]::ReadAllText("$config\known_hosts.toml") -notmatch "127\.0\.0\.1:$port" }
    Palette 'SSH: Real'; Start-Sleep -Seconds 2; Shot 'trust'
    Keys '{ENTER}'; Start-Sleep -Seconds 1
    Check 'Enter alone does not trust a server' { [IO.File]::ReadAllText("$config\known_hosts.toml") -notmatch "127\.0\.0\.1:$port" }
    Keys '^{ENTER}'
    Check 'its key is trusted on purpose' { [IO.File]::ReadAllText("$config\known_hosts.toml") -match "127\.0\.0\.1:$port" }
    Start-Sleep -Seconds 2; Keys 'echo de confianza{ENTER}'
    Check 'and the session goes on' { (Typed) -match 'echo de confianza' }

    $knownAfter = if (Test-Path $known) { (Get-FileHash $known).Hash }
    Check 'your known_hosts was not touched' { $knownAfter -eq $knownBefore }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    if ($server) { Stop-Server }
    # The password saved by the form, and only it: its session is in this profile.
    if (Test-Path "$config\sessions.toml") {
        foreach ($m in [regex]::Matches([IO.File]::ReadAllText("$config\sessions.toml"), 'id = "(bl\d+)"')) { [void](& (Join-Path (Split-Path $Exe) 'ams-term-ssh.exe') secret delete $m.Groups[1].Value) }
    }
    [Windows.Forms.Cursor]::Position = $mouse
    if ($savedText) { [Windows.Forms.Clipboard]::SetText($savedText) }
    Start-Sleep -Milliseconds 500
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { "ssh: $script:failed check(s) failed"; exit 1 }
'ssh: all passed'
