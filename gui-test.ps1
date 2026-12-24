# Drives the real ams-term.exe window with the keyboard and checks the results on disk.
# Uses a throwaway profile, so your sessions, snippets and files are not touched.
#   powershell -ExecutionPolicy Bypass -File gui-test.ps1
# Leave the keyboard alone while it runs (about two minutes). It stops if the window loses focus.
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Exe)) { throw "build first: $Exe not found" }
$Exe = (Resolve-Path $Exe).Path
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
}
"@

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"
New-Item -ItemType Directory -Force $config, "$root\home\docs", "$root\local" | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)
[IO.File]::WriteAllText("$config\sessions.toml", "[[sessions]]`nid = `"a1`"`nname = `"Demo web`"`nhost = `"web.invalid`"`nusername = `"demo`"`n`n[[sessions]]`nid = `"a2`"`nname = `"Demo db`"`nhost = `"db.invalid`"`n", $utf8)
[IO.File]::WriteAllText("$root\home\docs\nota.txt", "hola`n", $utf8)
[IO.File]::WriteAllText("$root\home\docs\otra.txt", "dos`n", $utf8)
New-Item -ItemType Directory -Force "$root\home\.ssh", "$root\home\Downloads" | Out-Null
# The port comes from an included file, through a wildcard.
[IO.File]::WriteAllText("$root\home\.ssh\bastion.port", "Port 2022`n", $utf8)
[IO.File]::WriteAllText("$root\home\.ssh\config", "Host bastion`n  HostName bastion.invalid`n  User ops`n  Include *.port`n  IdentityFile ~/.ssh/id_test`nHost *`n  Compression yes`n", $utf8)
# Agent access is off by default; this run turns it on to check it.
New-Item -ItemType Directory -Force "$root\appdata\ams-term-blood" | Out-Null
[IO.File]::WriteAllText("$root\appdata\ams-term-blood\agent-mode", 'full', $utf8)

$savedText = if ([Windows.Forms.Clipboard]::ContainsText()) { [Windows.Forms.Clipboard]::GetText() }
$savedImage = if ([Windows.Forms.Clipboard]::ContainsImage()) { [Windows.Forms.Clipboard]::GetImage() }

$script:failed = 0
function Check([string]$what, [scriptblock]$ok) {
    for ($i = 0; $i -lt 40; $i++) { if (& $ok) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 150 }
    Write-Host "FAIL  $what" -ForegroundColor Red; $script:failed++
    if ($Shots) { Shot "fail$($script:failed)"; Copy-Item "$config\*.toml" $Shots }
}
function Shot([string]$name) {
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
    $dc = $g.GetHdc(); [void][Win]::PrintWindow($app.MainWindowHandle, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
    $b.Save("$Shots\$name.png"); $b.Dispose()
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
function Read-Config([string]$name) { if (Test-Path "$config\$name") { [IO.File]::ReadAllText("$config\$name") } else { '' } }
function Title { $app.Refresh(); $app.MainWindowTitle }
function Child([string]$name) { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='$name'").Count -gt 0 }

$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"
    $env:SHELL = $null   # Set by Git Bash; it would replace the default shell.
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    # PowerShell 7 when it is on PATH, else Windows PowerShell.
    Check 'the window opens with a shell' { -not $app.HasExited -and ((Child 'pwsh.exe') -or (Child 'powershell.exe')) }

    # A new user is greeted once; Enter goes on to Home.
    Check 'the first run is noted' { Test-Path "$root\appdata\ams-term-blood\welcomed" }
    Keys '{ENTER}'

    # The app starts on Home: typing filters, Enter opens.
    Keys 'command'; Keys '{ENTER}'
    Check 'Home opens the shell typed for' { (Child 'cmd.exe') -and (Title) -eq 'Command Prompt' }

    # Agents: loopback API with the token from runtime.json.
    $runtimeFile = "$root\appdata\ams-term-blood\runtime.json"
    Check 'agent access publishes runtime.json' { Test-Path $runtimeFile }
    $runtime = Get-Content -Raw $runtimeFile | ConvertFrom-Json
    $api = "http://127.0.0.1:$($runtime.port)"
    $auth = @{ Authorization = "Bearer $($runtime.token)" }
    function Status([scriptblock]$call) { try { & $call | Out-Null; 200 } catch { [int]$_.Exception.Response.StatusCode } }
    Check 'the API refuses a call without the token' { (Status { Invoke-RestMethod "$api/api/v1/sessions" -TimeoutSec 5 }) -eq 401 }
    $list = Invoke-RestMethod "$api/api/v1/sessions" -Headers $auth -TimeoutSec 5
    $sessions = @($list | ForEach-Object { $_ })
    Check 'an agent sees the open terminals and their shells' { $sessions.Count -eq 2 -and $sessions[1].shell_type -eq 'cmd' }
    $id = $sessions[1].id
    $body = @{ text = 'echo from-agent> agent.txt'; keys = @() } | ConvertTo-Json -Compress
    Invoke-RestMethod "$api/api/v1/sessions/$id/input" -Method Post -Headers $auth -ContentType 'application/json' -Body $body -TimeoutSec 5 | Out-Null
    Invoke-RestMethod "$api/api/v1/sessions/$id/input" -Method Post -Headers $auth -ContentType 'application/json' -Body '{"keys":["enter"]}' -TimeoutSec 5 | Out-Null
    Check 'an agent can type into a terminal' { Test-Path "$root\home\agent.txt" }
    Check 'an agent can read the screen' { (Invoke-RestMethod "$api/api/v1/sessions/$id/screen" -Headers $auth -TimeoutSec 5 | ConvertTo-Json -Depth 5) -match 'from-agent' }

    Check 'an agent can read the output history' { $o = Invoke-RestMethod "$api/api/v1/sessions/$id/output?since=0" -Headers $auth -TimeoutSec 5; $o.text -match 'from-agent' -and $o.next_seq -gt 0 }

    function Api([string]$method, [string]$path, $data) {
        $extra = if ($null -ne $data) { @{ ContentType = 'application/json'; Body = ($data | ConvertTo-Json -Compress) } } else { @{} }
        Invoke-RestMethod "$api/api/v1$path" -Method $method -Headers $auth -TimeoutSec 40 @extra
    }
    $r = Api Post "/sessions/$id/exec" @{ command = 'echo uno& ver >nul& cmd /c exit 7'; timeout_ms = 15000 }
    Check 'exec in cmd returns the output and exit code' { $r.output -match 'uno' -and $r.exit_code -eq 7 -and -not $r.timed_out }
    $opened = Api Post '/sessions/local' @{ shell = 'powershell'; title = 'From agent'; cwd = "$root\home\docs" }
    Check 'an agent can open a shell in a folder' { $opened.id -and (Title) -eq 'From agent' }
    $r = Api Post "/sessions/$($opened.id)/exec" @{ command = '(Get-Location).Path; 6*7'; timeout_ms = 30000 }
    Check 'exec in PowerShell returns the output' { $r.output -match '42' -and $r.output -match 'docs' -and $r.exit_code -eq 0 }
    $r = Api Post "/sessions/$($opened.id)/exec" @{ command = 'Start-Sleep 5'; timeout_ms = 1000 }
    Check 'exec reports a timeout' { $r.timed_out }
    Api Post "/sessions/$id/input" @{ text = "ping -n 3 127.0.0.1 >nul & echo listo-%OS%`r" } | Out-Null
    $r = Api Post "/sessions/$id/wait" @{ pattern = 'listo-Windows_NT'; timeout_ms = 15000 }
    Check 'wait returns when the text appears' { $r.matched -and -not $r.timed_out }
    Check 'an unknown shell is refused' { (Status { Api Post '/sessions/local' @{ shell = 'nope' } }) -ge 400 }
    Api Delete "/sessions/$($opened.id)" | Out-Null
    Check 'an agent can close a terminal' { @(Api Get '/sessions' | ForEach-Object { $_ } | Where-Object id -eq $opened.id).Count -eq 0 }

    # Edit a file: pick it from the list, type, save, close.
    Set-Clipboard 'not a path'
    Palette 'Edit File'
    Keys 'docs'; Keys '{ENTER}'; Keys 'nota'; Keys '{ENTER}'
    Check 'the picker opens the file in the editor' { (Child 'ams-term-edit.exe') -and (Title) -like '*nota.txt' }
    Keys '{END} mundo'; Keys '^s'
    Check 'saving writes the file' { [IO.File]::ReadAllText("$root\home\docs\nota.txt") -eq "hola mundo`n" }
    Keys '^q'
    Check 'Ctrl+Q closes the editor' { -not (Child 'ams-term-edit.exe') }

    Set-Clipboard "$root\home\docs\otra.txt"
    Palette 'Edit File'
    Check 'a path on the clipboard opens at once' { (Title) -like '*otra.txt' }
    Keys '^q'

    # The editor in half of the terminal: the tab stays, and Ctrl+Q gives the space back.
    $open = @(Api Get '/sessions' | ForEach-Object { $_ }).Count
    Palette 'Edit Beside'
    Check 'the editor opens beside the terminal' { (Child 'ams-term-edit.exe') -and @(Api Get '/sessions' | ForEach-Object { $_ }).Count -eq $open + 1 }
    Keys '{END}!'; Keys '^s'
    Check 'the editor beside saves' { [IO.File]::ReadAllText("$root\home\docs\otra.txt") -match '!' }
    Keys '^q'
    Check 'closing it leaves the terminal' { -not (Child 'ams-term-edit.exe') -and @(Api Get '/sessions' | ForEach-Object { $_ }).Count -eq $open }

    # Manage saved sessions. Row 0 of each list is its header.
    # In a form, Enter is the first button and Ctrl+Enter the second: save without connecting.
    Set-Clipboard 'not an address'
    Palette 'Manage Saved'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{ENTER}'; Fill 'Web renamed'; Keys '^{ENTER}'
    Check 'rename' { (Read-Config 'sessions.toml') -match 'name = "Web renamed"' }

    Palette 'Manage Saved'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{ENTER}'
    Keys '{TAB 3}'; Fill 'moved.invalid'; Keys '{TAB}'; Fill 'ana'; Keys '{TAB}'; Fill '99999'; Keys '^{ENTER}'
    Check 'a port that does not exist is not saved' { (Read-Config 'sessions.toml') -notmatch '99999|moved' }
    Fill '2200'; Keys '^{ENTER}'
    Check 'change address' { $t = Read-Config 'sessions.toml'; $t -match 'host = "moved.invalid"' -and $t -match 'port = 2200' -and $t -match 'username = "ana"' }

    Palette 'Manage Saved'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'favorite' { (Read-Config 'sessions.toml') -match 'favorite = true' }

    Set-Clipboard 'root@new.invalid:2222'
    Palette 'New Session'; Keys '^{ENTER}'
    Check 'a new session, filled from the clipboard' { $t = Read-Config 'sessions.toml'; $t -match 'host = "new.invalid"' -and $t -match 'name = "root@new.invalid"' -and $t -match 'port = 2222' }
    Palette 'New Session'; Fill 'given.up'; Keys '{ESC}'
    Check 'Esc saves nothing' { (Read-Config 'sessions.toml') -notmatch 'given\.up' }

    # "Demo db" is not a favorite, so it is listed after the renamed one.
    Palette 'Manage Saved'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{DOWN}{DOWN}{ENTER}'; Keys '{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'deleting and answering No keeps the session' { (Read-Config 'sessions.toml') -match 'db\.invalid' }
    Palette 'Manage Saved'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{DOWN}{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'delete with confirmation' { (Read-Config 'sessions.toml') -notmatch 'db\.invalid' }
    Check 'a backup of sessions.toml is kept' { Test-Path "$config\sessions.toml.bak" }

    Set-Clipboard 'Get-ChildItem -Force'
    Palette 'New Snippet'; Keys '{ENTER}'
    Check 'save a snippet, keeping the built-in ones' { $t = Read-Config 'snippets.toml'; $t -match 'Get-ChildItem -Force' -and ([regex]::Matches($t, '\[\[snippets\]\]')).Count -gt 1 }

    # Manage snippets: the one just saved is the last of eleven.
    $last = '{DOWN 11}{ENTER}'
    Palette 'Manage Snippets'; Keys $last; Keys '{DOWN}{ENTER}'; Fill 'Listar todo'; Keys '{ENTER}'
    Check 'rename a snippet' { (Read-Config 'snippets.toml') -match 'name = "Listar todo"' }
    Palette 'Manage Snippets'; Keys $last; Keys '{DOWN}{ENTER}'; Keys '{TAB}'; Fill 'Get-Date'; Keys '{ENTER}'
    Check 'change the command of a snippet' { $t = Read-Config 'snippets.toml'; $t -match 'command = "Get-Date"' -and $t -notmatch 'Get-ChildItem -Force' }
    Palette 'Manage Snippets'; Keys $last; Keys '{DOWN 3}{ENTER}'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'delete a snippet' { $t = Read-Config 'snippets.toml'; $t -notmatch 'Listar todo' -and ([regex]::Matches($t, '\[\[snippets\]\]')).Count -eq 10 }

    # Sessions in and out.
    Palette 'Import Hosts'; Keys '{ESC}'
    Check 'import the hosts of ~/.ssh/config' { $t = Read-Config 'sessions.toml'; $t -match 'name = "bastion"' -and $t -match 'port = 2022' -and $t -match 'folder = "SSH Config"' -and $t -match 'id_test' }
    Palette 'Export Sessions'; Keys '{ESC}'
    $export = "$root\home\Downloads\ams-term-sessions.json"
    Check 'export the sessions' { (Test-Path $export) -and ((Get-Content -Raw $export | ConvertFrom-Json).sessions.name -contains 'bastion') }
    [IO.File]::WriteAllText("$root\home\docs\other.json", '[{"name":"From file","host":"file.invalid","port":2201,"username":"eva"}]', $utf8)
    Set-Clipboard 'not a path'
    Palette 'Import Sessions'; Keys 'docs'; Keys '{ENTER}'; Keys 'other'; Keys '{ENTER}'; Keys '{ESC}'
    Check 'import a sessions file' { $t = Read-Config 'sessions.toml'; $t -match 'name = "From file"' -and $t -match 'port = 2201' }
    $before = Read-Config 'sessions.toml'
    Set-Clipboard $export
    Palette 'Import Sessions'; Keys '{ESC}'
    Check 'importing the same sessions again adds nothing' { (Read-Config 'sessions.toml') -eq $before }

    # The copy made on starting has the two sessions of the beginning.
    Check 'starting makes a backup of the day' { @(Get-ChildItem "$config\backups" -Directory).Count -eq 1 }
    $before = Read-Config 'sessions.toml'
    Palette 'Restore a Backup'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'answering No restores nothing' { (Read-Config 'sessions.toml') -eq $before }
    Palette 'Restore a Backup'; Keys '{DOWN}{ENTER}'; Keys '{DOWN}{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'restoring brings the sessions back and keeps the current file' { (Read-Config 'sessions.toml') -match 'Demo db' -and (Test-Path "$config\sessions.toml.before-restore") }

    # AI Hub, then an assistant driving a terminal through the MCP server.
    Palette 'AI Hub'; Keys '{DOWN 4}{ENTER}'; Keys '{ESC}'
    Check 'the AI Hub copies the Claude Code setup' { (Get-Clipboard -Raw | ConvertFrom-Json).mcpServers.'ams-term'.command -eq "$(Split-Path $Exe)\ams-term-mcp.exe" }
    function Mcp([string]$tool, $arguments) {
        $call = @{ jsonrpc = '2.0'; id = 1; method = 'tools/call'; params = @{ name = $tool; arguments = $arguments } } | ConvertTo-Json -Compress -Depth 6
        $env:APPDATA = "$root\appdata"
        try { ($call | & "$(Split-Path $Exe)\ams-term-mcp.exe" | Out-String | ConvertFrom-Json).result } finally { $env:APPDATA = $old.APPDATA }
    }
    $r = Mcp 'open_local_session' @{ shell = 'cmd'; title = 'From MCP' }
    $mcpId = ($r.content[0].text | ConvertFrom-Json).id
    Check 'MCP opens a terminal' { -not $r.isError -and $mcpId }
    $r = Mcp 'run_command' @{ session_id = $mcpId; command = 'echo via-mcp' }
    Check 'MCP runs a command' { -not $r.isError -and $r.content[0].text -match 'via-mcp' }
    $r = Mcp 'read_screen' @{ session_id = $mcpId }
    Check 'MCP reads the screen' { -not $r.isError -and $r.content[0].text -match 'via-mcp' }
    Check 'MCP refuses a session that is not saved' { (Mcp 'open_ssh_session' @{ saved_id = 'nope' }).isError }
    $r = Mcp 'open_ssh_session' @{ saved_id = 'a1'; title = 'Saved by MCP' }
    Check 'MCP opens a saved SSH session' { -not $r.isError -and (Title) -eq 'Saved by MCP' }
    Palette 'AI Hub'; Keys '{DOWN 2}{ENTER}'; Keys '{ESC}'
    $r = Mcp 'send_input' @{ session_id = $mcpId; text = 'echo no' }
    Check 'read only access refuses changing remote files' { $x = Mcp 'sftp_delete' @{ saved_id = 'a1'; path = '/x' }; $x.isError -and $x.content[0].text -match 'not allowed' }
    Check 'read only access refuses typing' { $r.isError -and -not (Mcp 'read_screen' @{ session_id = $mcpId }).isError }
    Palette 'AI Hub'; Keys '{DOWN}{ENTER}'; Keys '{ESC}'
    Check 'turning access off closes the API' { -not (Test-Path $runtimeFile) -and (Mcp 'list_sessions' @{}).isError }

    Palette 'Random Backdrop'
    Check 'a random backdrop is kept in the settings' { (Get-Content -Raw "$root\appdata\ams-term-blood\config.toml") -match 'backdrop = "#[0-9a-f]{6} #' }
    # A tunnel: the server does not exist, so this checks the command and not the connection.
    Set-Clipboard 'nonsense'
    Palette 'Open SSH Tunnel'; Keys '{ENTER}'
    Check 'a tunnel without ports is not opened' { (Title) -notlike 'Tunnel*' }
    Fill '18080'; Keys '{TAB}'; Fill 'db.lan'; Keys '{TAB}'; Fill '5432'; Keys '{ENTER}'
    Check 'a tunnel opens in its own tab' { (Title) -like 'Tunnel 18080 > db.lan:5432*' }

    # A server that accepts, says nothing and hangs up.
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0); $listener.Start()
    try {
        $port = $listener.LocalEndpoint.Port
        function Dialed([int]$seconds) {
            for ($i = 0; $i -lt $seconds * 5; $i++) { if ($listener.Pending()) { return $true }; Start-Sleep -Milliseconds 200 }
            $false
        }
        Set-Clipboard "demo@127.0.0.1:$port"
        Palette 'New Session'; Keys '{ENTER}'
        $first = if (Dialed 10) { $listener.AcceptTcpClient() }
        Check 'Save and connect dials the server' { $first }
        # It never let anyone in, so there is nothing to bring back; ssh-test.ps1 drops a real session.
        if ($first) { $first.Close() }
        Start-Sleep -Seconds 4
        Check 'a connection that never got in is not retried' { -not $listener.Pending() }
        Keys 'r'
        $byHand = if (Dialed 5) { $listener.AcceptTcpClient() }
        Check 'R connects again at once' { $byHand }
        if ($byHand) { $byHand.Close() }
        Start-Sleep -Seconds 1
        Keys '{ENTER}'
    } finally { $listener.Stop() }

    # Local shells open in their own tab, named after the list entry.
    Palette 'New Tab: Command'
    Check 'Command Prompt opens' { (Child 'cmd.exe') -and (Title) -eq 'Command Prompt' }
    Keys 'echo marker> made.txt{ENTER}'
    Check 'typing reaches the shell' { @(Get-ChildItem "$root" -Recurse -Filter made.txt).Count -eq 1 }

    # A snippet that asks for a value before it is run.
    Set-Clipboard 'echo {{word:hola}}> asked.txt'
    Palette 'New Snippet'; Fill 'Pregunta'; Keys '{TAB 4}'; Keys ' '; Keys '{ENTER}'
    Palette 'Pregunta'; Fill 'adios'; Keys '{ENTER}'
    Check 'a snippet asks for its values and runs' { $f = @(Get-ChildItem "$root" -Recurse -Filter asked.txt); $f.Count -eq 1 -and (Get-Content -Raw $f[0].FullName) -match 'adios' }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    if ($savedImage) { [Windows.Forms.Clipboard]::SetImage($savedImage) }
    elseif ($savedText) { [Windows.Forms.Clipboard]::SetText($savedText) }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui: all passed'
