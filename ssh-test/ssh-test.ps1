# The app against a real SSH server that server.py starts on this computer (loopback only, keys
# thrown away): terminal, file panel with the mouse, editing on the server, tunnel, MCP, and a server that goes away.
# Nothing reaches your ~/.ssh or your sessions. Needs Python with asyncssh.
#   powershell -ExecutionPolicy Bypass -File ssh-test.ps1 -Python path\to\python.exe
# -Links checks only the paths clicked in the terminal.
# Leave the keyboard and the mouse alone while it runs (about two minutes).
param([string]$Python = 'python', [string]$Exe = "$PSScriptRoot\..\ams-term.exe", [string]$Shots, [switch]$Links)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\..\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()
$utf8 = New-Object Text.UTF8Encoding($false)
$root = Join-Path $env:TEMP ("ams-term-ssh-" + [guid]::NewGuid().ToString('N'))
$run = "$root\server"; $remote = "$run\root"; $config = "$root\appdata\amstech\ams-term\config"
New-Item -ItemType Directory -Force $config, "$root\home\Downloads", "$root\home\bajadas", "$root\home\otras", "$root\home\Desktop", "$root\local", "$root\appdata\ams-term-blood", "$remote\docs" | Out-Null
[IO.File]::WriteAllText("$remote\hola.txt", "uno`n", $utf8)
[IO.File]::WriteAllText("$remote\docs\dentro.txt", "dentro`n", $utf8)
[IO.File]::WriteAllText("$root\appdata\ams-term-blood\agent-mode", 'full', $utf8)
[IO.File]::WriteAllText("$root\appdata\ams-term-blood\welcomed", "1`n1", $utf8)

function Start-Server {
    Remove-Item "$run\ready" -ErrorAction SilentlyContinue
    $script:server = Start-Process $Python -ArgumentList "`"$PSScriptRoot\server.py`"", "`"$run`"" -PassThru -WindowStyle Hidden -RedirectStandardError "$root\server.txt"
    for ($i = 0; $i -lt 100 -and -not (Test-Path "$run\ready"); $i++) { Start-Sleep -Milliseconds 200 }
    if (-not (Test-Path "$run\ready")) { throw "the test server did not start: $(Get-Content -Raw "$root\server.txt")" }
}
# A venv's python starts another one, so the whole tree goes.
function Stop-Server { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($server.Id)" | Where-Object Name -like 'python*' | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }; Stop-Process -Id $server.Id -Force -ErrorAction SilentlyContinue }
# Clicks the file panel, `$right` and `$y` points from its top right corner.
function Panel([double]$right, [double]$y, [string]$button = 'left') {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    Click ($r.R - $r.L - ($right + 12) * $s) (($y + 38) * $s) $button; Start-Sleep -Milliseconds 400
}
# A row, counted after what is over the list; `-Menu` presses it with the right button.
function Row([int]$n, [switch]$Menu) { Panel 200 (195 + 26 * $n) $(if ($Menu) { 'right' } else { 'left' }) }
# What is over the list: the buttons and the titles of the columns.
function Tool([string]$name) { $at = @{ reload = 25, 62; back = 335, 97; places = 250, 97; new = 192, 97; filter = 218, 133; search = 63, 133; options = 27, 133; name = 293, 170; size = 80, 170 }[$name]; Panel $at[0] $at[1] }
# A line of the open menu, counted without its titles.
function Pick([int]$n) { Keys "{DOWN $n}{ENTER}" }
# A button of the question under the list: 1 deletes a file, 2 doesn't, 3 deletes a folder with what it has, 4 moves a file.
function Answer([int]$n) {
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    Panel (0, 220, 161, 125, 134)[$n] (($r.B - $r.T) / $s - 38 - (0, 67, 67, 100, 100)[$n])
}
# The row of a name in the listing of a folder of the server: folders first, both by name. Listing
# again takes away what the panel was saying above.
function RowOf([string]$name, [string]$in = '') {
    Tool 'reload'
    $all = @(Get-ChildItem "$remote\$in" -Directory | Sort-Object Name) + @(Get-ChildItem "$remote\$in" -File | Sort-Object Name)
    [array]::IndexOf(@($all.Name), $name)
}
# `Follow live changes`, in the menu of the editor: what can't be done now doesn't count.
function Follow { Panel 431 26; Shot 'more'; Pick 2; Start-Sleep -Seconds 1 }
function Typed { if (Test-Path "$run\typed.txt") { $(try { [IO.File]::ReadAllText("$run\typed.txt") } catch [IO.IOException] { '' }) } else { '' } }

# A path of the server, clicked on the fourth line, where it was typed.
function Test-Link([double]$row = 184) {
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    [IO.File]::WriteAllText("$remote\docs\enlace.txt", "uno`ndos`n", $utf8)
    Keys '/docs/enlace.txt:2{ENTER}'; Shot 'link'
    Focus; [Win]::keybd_event(0x11, 0, 0, [IntPtr]::Zero); try { Click (322 * $s) ($row * $s) } finally { [Win]::keybd_event(0x11, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Seconds 3; Keys 'x'; Keys '^s'; Shot 'link-editor'
    Check 'a clicked path of the server is edited there' { [IO.File]::ReadAllText("$remote\docs\enlace.txt") -eq "uno`nxdos`n" }
    Keys '^q'
    # Dropped on the panel, at the right, a file goes to the folder it shows.
    [IO.File]::WriteAllText("$root\home\soltado $([char]0xF1).txt", "soltado", $utf8)
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    Focus; Drop-File "$root\home\soltado $([char]0xF1).txt" ($r.R - $r.L - 150 * $s) (400 * $s); Shot 'dropped-there'
    Check 'a file dropped on the panel is uploaded' { @(Get-ChildItem $remote -Recurse -Filter 'soltado*').Count -eq 1 }
    function script:Servers { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-ssh.exe'" | Where-Object CommandLine -match 'shell"? "?r1').Count }
    $before = Servers
    Click (392 * $s) (269 * $s); Keys '^+d'; Start-Sleep -Seconds 1; Shot 'split-there'
    Check 'half of a terminal of the server is on the server too' { $before -ge 1 -and (Servers) -eq $before + 1 }
    # The field of the sidebar with one session left goes to the terminal that it has open.
    $before = Servers
    Palette 'New Tab: Command'; Click (132 * $s) (104 * $s); Keys 'real'; Shot 'side-find'; Keys '{ENTER}'
    Check 'the sidebar goes to the terminal that is open' { (Title) -like 'Real*' -and (Servers) -eq $before }
}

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
    if ($Links) {
        Palette 'SSH: Real'; Start-Sleep -Seconds 3; Keys 'echo desde la app{ENTER}'
        Test-Link 149
        if ($script:failed) { 'ssh links: failed' } else { 'ssh links: passed' }
        return
    }

    # The file panel, with the mouse.
    Palette 'Files: Real'; Shot 'connecting'; Start-Sleep -Seconds 2; Shot 'panel'
    Tool 'new'; Shot 'new'; Pick 1; Shot 'new-folder'; Fill 'nueva'; Keys '{ENTER}'
    Check 'the panel makes a folder' { Test-Path "$remote\nueva" }
    [IO.File]::WriteAllText("$root\home\subir.txt", ("linea`n" * 100000), $utf8)
    Tool 'new'; Pick 3; Answer-Dialog "$root\home\subir.txt"
    Check 'the panel uploads a file' { (Test-Path "$remote\subir.txt") -and (Get-Item "$remote\subir.txt").Length -eq 600000 }
    Start-Sleep -Seconds 1; Shot 'uploaded'
    Row (RowOf 'subir.txt') -Menu; Shot 'file-menu'; Pick 3; Answer-Dialog "$root\home\bajadas" -Folder
    Check 'the panel downloads a file' { (Test-Path "$root\home\bajadas\subir.txt") -and (Get-FileHash "$root\home\bajadas\subir.txt").Hash -eq (Get-FileHash "$root\home\subir.txt").Hash }
    Start-Sleep -Seconds 1
    Row (RowOf 'subir.txt') -Menu; Pick 8; Fill 'otro.txt'; Keys '{ENTER}'
    Check 'the panel renames a file' { (Test-Path "$remote\otro.txt") -and -not (Test-Path "$remote\subir.txt") }
    Row (RowOf 'otro.txt') -Menu; Pick 6
    Check 'the panel duplicates a file' { (Test-Path "$remote\otro copy.txt") -and (Get-Item "$remote\otro copy.txt").Length -eq 600000 }
    Start-Sleep -Seconds 1
    # Cut, and pasted inside a folder from the menu of the folder.
    Row (RowOf 'otro copy.txt') -Menu; Pick 4; Shot 'cut'; Row (RowOf 'nueva') -Menu; Shot 'folder-menu'; Pick 6
    Check 'cutting and pasting moves a file' { (Test-Path "$remote\nueva\otro copy.txt") -and -not (Test-Path "$remote\otro copy.txt") }
    Start-Sleep -Seconds 1
    # A folder comes down with what it has.
    Row (RowOf 'nueva') -Menu; Pick 3; Answer-Dialog "$root\home\otras" -Folder
    Check 'the panel downloads a folder' { Test-Path "$root\home\otras\nueva\otro copy.txt" }
    Start-Sleep -Seconds 1
    Row (RowOf 'nueva') -Menu; Pick 12; Shot 'delete-folder'; Answer 3
    Check 'the panel deletes a folder with what it has' { -not (Test-Path "$remote\nueva") }
    Row (RowOf 'docs') -Menu; Pick 2; Row (RowOf 'docs'); Shot 'docs'; Tool 'back'; Tool 'places'; Shot 'places'; Keys '{ESC}'
    Check 'a folder is kept in the bookmarks' { (Test-Path "$root\appdata\ams-term-blood\files.txt") -and [IO.File]::ReadAllText("$root\appdata\ams-term-blood\files.txt") -match '/docs' }
    # The panel has the keyboard after a click in it: Supr asks as well.
    Row (RowOf 'otro.txt') -Menu; Pick 12; Shot 'delete-file'; Answer 2
    Check 'delete asks first' { Test-Path "$remote\otro.txt" }
    Tool 'filter'; Keys 'OTRO'; Shot 'filter'; Keys '{DOWN}{DEL}'; Shot 'delete-key'; Answer 1
    Tool 'filter'; Keys '{ESC}'
    Check 'the panel deletes a file' { -not (Test-Path "$remote\otro.txt") }

    # What is dragged onto a folder goes there after a yes. The titles sort the list.
    [IO.File]::WriteAllText("$remote\arrastrado.txt", 'aqui', $utf8); $n = RowOf 'arrastrado.txt'
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r); $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    $x = $r.R - $r.L - 250 * $s; Drag $x ((233 + 26 * $n) * $s) $x (233 * $s); Shot 'drag-asks'; Answer 4
    Check 'a file dragged onto a folder moves there' { (Test-Path "$remote\docs\arrastrado.txt") -and -not (Test-Path "$remote\arrastrado.txt") }
    Tool 'size'; Shot 'by-size'
    Check 'the titles of the columns sort' { [IO.File]::ReadAllText("$root\appdata\ams-term-blood\files.txt").StartsWith("*`tsize`t1") }
    Tool 'name'; Tool 'options'; Shot 'options'; Keys '{ESC}'

    Tool 'search'; Fill "it's"; Shot 'search'; Keys '{ENTER}'
    Check 'the server is asked to search' { (Test-Path "$run\command.txt") -and [IO.File]::ReadAllText("$run\command.txt").Contains("grep -nIF -e 'it'\''s'") }
    Start-Sleep -Seconds 1; Shot 'found'; Row 3; Start-Sleep -Seconds 1; Shot 'found-file'; Keys '^q'; Panel 39 177

    # Editing a file of the server.
    Palette 'Files: Real'; Start-Sleep -Seconds 2
    Row (RowOf 'hola.txt'); Start-Sleep -Seconds 1; Shot 'editing'
    Keys '{END} dos'; Keys '^s'
    Check 'saving in the editor changes the file on the server' { [IO.File]::ReadAllText("$remote\hola.txt") -eq "uno dos`n" }
    [IO.File]::WriteAllText("$remote\hola.txt", "de otra persona`n", $utf8)
    Keys '!'; Keys '^s'; Start-Sleep -Seconds 3; Shot 'conflict'
    Check "somebody else's change is not overwritten at once" { [IO.File]::ReadAllText("$remote\hola.txt") -eq "de otra persona`n" }
    Press 698 108
    Check 'and its button writes over it' { [IO.File]::ReadAllText("$remote\hola.txt") -eq "uno dos!`n" }
    Keys '^q'

    # A log of the server is followed: what is added there shows here.
    [IO.File]::WriteAllText("$remote\vivo.log", "uno`n", $utf8)
    Row (RowOf 'vivo.log'); Start-Sleep -Seconds 1; Follow
    [IO.File]::AppendAllText("$remote\vivo.log", "dos`n", $utf8)
    Check 'what is added to a log of the server comes to the editor' { @(Get-ChildItem "$root\local" -Recurse -Filter 'vivo.log' | Where-Object { [IO.File]::ReadAllText($_.FullName) -eq "uno`ndos`n" }).Count -eq 1 }
    Start-Sleep -Seconds 2; Shot 'following'; Follow
    [IO.File]::WriteAllText("$remote\vivo.log", "cambiado`n", $utf8); Start-Sleep -Seconds 5; Shot 'read-again'
    Keys '^{HOME}'; Keys 'x'; Keys '^s'
    Check 'and one that was changed there is read again before editing' { [IO.File]::ReadAllText("$remote\vivo.log") -eq "xcambiado`n" }
    Keys '^q'; Remove-Item "$remote\vivo.log"

    # A larger one comes in the background, of one that is too large there is the end, and a picture is shown.
    $lines = "one line of a log`n" * 90000
    [IO.File]::WriteAllText("$remote\largo.log", $lines, $utf8); [IO.File]::WriteAllText("$remote\enorme.log", $lines * 3 + "last`n", $utf8)
    Copy-Item "$PSScriptRoot\..\assets\icon-256.png" "$remote\foto.png"
    Row (RowOf 'largo.log'); Shot 'coming'; Start-Sleep -Seconds 5; Shot 'large'; Keys 'x'; Keys '^s'
    Check 'a large file of the server is edited too' { (Get-Item "$remote\largo.log").Length -eq $lines.Length + 1 }
    Keys '^q'
    Row (RowOf 'enorme.log'); Start-Sleep -Seconds 3; Shot 'end-of'; Keys 'x'; Keys '^s'; Start-Sleep -Seconds 1; Keys '^q'
    Check 'the end of a huge one is edited, and the rest stays' { (Get-Item "$remote\enorme.log").Length -eq $lines.Length * 3 + 6 }
    Shot 'after-end'; Keys '{ESC}'
    Row (RowOf 'enorme.log') -Menu; Shot 'whole-menu'; Pick 3; Start-Sleep -Seconds 8; Shot 'whole'; Keys '^{HOME}'; Keys 'z'; Keys '^s'
    Check 'or all of it is brought, and only what changed goes back' { $f = Get-Item "$remote\enorme.log"; $f.Length -eq $lines.Length * 3 + 7 -and [IO.File]::ReadAllText($f.FullName).StartsWith('zone line') }
    Keys '^q'
    Row (RowOf 'foto.png'); Start-Sleep -Seconds 2; Shot 'picture-there'; Keys '^w'
    Remove-Item "$remote\largo.log", "$remote\enorme.log", "$remote\foto.png"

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
    Palette 'SSH Tunnels Panel'; Start-Sleep 2; Shot 'tunnel-panel'; Palette 'Sessions Panel'
    Check 'and forgets the closed ones' { (Title) -like 'Tunnel*' }

    # The terminal.
    Palette 'SSH: Real'
    Keys 'echo desde la app{ENTER}'
    Check 'the session remembers when it was used' { $all = [IO.File]::ReadAllText("$config\sessions.toml"); $all -match 'last_used = "20\d\d-[^"]+Z"' -and $all -match 'use_count = 1' }
    Check 'typing reaches the server' { (Typed) -match 'echo desde la app' }
    Check 'the connection of the terminal also brings how busy the server is' { $f = "$root\local\ams-term-blood\ask\load-r1.txt"; (Test-Path $f) -and [IO.File]::ReadAllText($f) -match 'L 1.25' }
    Start-Sleep -Seconds 3; Shot 'load'
    # The tunnels of its panel go over the connection of the terminal, which keeps the keyboard.
    $l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0); $l.Start(); $free = $l.LocalEndpoint.Port; $l.Stop()
    Keys '^+u'; Start-Sleep -Seconds 1; Shot 'tunnels'; Press 192 155
    Fill "$free"; Keys '{TAB}'; Fill 'localhost'; Keys '{TAB}'; Fill "$web"; Keys '{ENTER}'; Start-Sleep -Milliseconds 700; Shot 'tunnel-active'
    Check 'a tunnel of the terminal carries a page' { try { (Invoke-WebRequest "http://127.0.0.1:$free/" -UseBasicParsing -TimeoutSec 3).Content -eq 'via tunnel!' } catch { $false } }
    Check 'it opens no tab and asks for no connection' { (Title) -like 'Real*' -and @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-ssh.exe'" | Where-Object CommandLine -match ' tunnel ').Count -eq 1 }
    $held = [Net.Sockets.TcpClient]::new('127.0.0.1', $free); Start-Sleep -Seconds 1; Shot 'tunnel-held'
    # The port in use can't be opened again.
    Press 192 155; Keys '{ENTER}'; Start-Sleep -Milliseconds 900; Shot 'tunnel-refused'
    Press 227 308; Start-Sleep -Milliseconds 900; Shot 'tunnel-stopped'
    Check 'stopped, its port and its connections close' { $gone = try { $held.GetStream().ReadTimeout = 2000; $held.GetStream().ReadByte() -lt 0 } catch { $true }; $open = try { [Net.Sockets.TcpClient]::new('127.0.0.1', $free).Close(); $true } catch { $false }; $gone -and -not $open }
    $held.Close(); Keys '^+b'; Keys 'echo tras el tunel{ENTER}'
    Check 'and the terminal goes on' { (Typed) -match 'echo tras el tunel' }
    # The second button of the rail closes the panel of files and opens it again.
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    Click (23 * $s) (98 * $s); Start-Sleep -Seconds 1; Shot 'files-closed'
    Click (23 * $s) (98 * $s); Start-Sleep -Seconds 3; Shot 'files-open'
    Test-Link
    # Only a connection that lasted is opened again by itself.
    Start-Sleep -Seconds 31
    Stop-Server; Start-Sleep -Seconds 1; Shot 'dropped'; Start-Server; Start-Sleep -Seconds 9
    Keys 'echo de vuelta{ENTER}'
    Check 'the session comes back when the server does' { (Typed) -match 'echo de vuelta' }
    Check 'both halves of it' { (Servers) -eq 2 }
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
    Palette 'New Session'; Fill "clave@127.0.0.1:$port"; Keys '{TAB 3}'; Keys '{RIGHT}'; Keys '{TAB}'; Fill 'prueba123'; Shot 'session-form'
    Keys '{ENTER}'; Start-Sleep -Seconds 3; Keys 'echo guardada{ENTER}'
    Check 'a saved password logs in by itself' { (Typed) -match 'echo guardada' }

    # What is open is gone to, and the palette doesn't lose the form that it was opened over.
    $before = Servers; Palette 'SSH: Real'; Start-Sleep -Seconds 2; Shot 'gone-to'
    Check 'the palette goes to the terminal that is open too' { (Title) -like 'Real*' -and (Servers) -eq $before }
    Palette 'New Session'; Fill 'mia@casa'; Keys '^k'; Start-Sleep -Milliseconds 500; Shot 'over-form'; Keys '{ESC}'; Start-Sleep -Milliseconds 500; Shot 'form-again'; Keys '{ESC}'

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
