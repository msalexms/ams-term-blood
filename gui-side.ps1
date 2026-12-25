# Drives the panels of the sidebar in the real window: snippets, tunnels and the AI Hub.
# Uses a throwaway profile. Leave the mouse alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-side.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, $state, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", '9.9.9')
[IO.File]::WriteAllText("$config\sessions.toml", "[[sessions]]`nid = `"a1`"`nname = `"Demo`"`nhost = `"h.invalid`"`nport = 22`nprotocol = `"ssh`"`n")
[IO.File]::WriteAllText("$config\snippets.toml", @"
[[snippets]]
id = "s1"
name = "Mark"
category = "Files"
command = "md $($root.Replace('\', '\\'))\\one || md $($root.Replace('\', '\\'))\\two"
send_enter = true
description = ""

[[snippets]]
id = "s2"
name = "Where"
category = "Shell"
command = "cd"
send_enter = false
description = "the folder"
"@)
$port = & { $l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0); $l.Start(); $l.LocalEndpoint.Port; $l.Stop() }
[IO.File]::WriteAllText("$config\settings.toml", "agent_port = $port`nagent_token = `"0123456789abcdef0123456789abcdef`"`n")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$clip = Get-Clipboard -Raw
# Whether the MCP server lets in: 200, 401 or nothing.
function Knock([string]$token) {
    $headers = @{ Accept = 'application/json, text/event-stream' }; if ($token) { $headers.Authorization = "Bearer $token" }
    try { [int](Invoke-WebRequest "http://127.0.0.1:$port/mcp" -Method Post -ContentType 'application/json' -Headers $headers -Body '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"list_sessions","arguments":{}}}' -UseBasicParsing -TimeoutSec 5).StatusCode }
    catch { if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 } }
}

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '{ESC}'
    Palette 'New Tab: Command'; Start-Sleep 1; Keys '^+d'; Start-Sleep 2
    # Points of the window: the rows of the panels don't depend on its size.
    Keys '^+s'; if ($Shots) { Shot 'snippets' }
    Press 179 179
    Check 'a snippet runs in the terminal in front' { (Test-Path "$root\one") -and -not (Test-Path "$root\two") }
    Remove-Item "$root\one"; Press 200 179
    Check 'and in all the panes' { (Test-Path "$root\one") -and (Test-Path "$root\two") }
    Press 184 121; Press 221 179; if ($Shots) { Shot 'snippet-edit' }; Fill 'Folder'; Keys '{TAB}'; Fill 'chdir'; Keys '{ENTER}'
    Check 'a group is chosen and its snippet edited' { $t = Read-Config 'snippets.toml'; $t -match 'name = "Folder"' -and $t -match 'command = "chdir"' -and $t -match 'name = "Mark"' }
    Press 84 121; Press 150 89; Keys 'mark'; if ($Shots) { Shot 'snippets-found' }
    Press 242 179; Keys '{DOWN 2}{ENTER}'; Keys '{ESC}'
    Check 'the one found is deleted' { $t = Read-Config 'snippets.toml'; $t -match 'name = "Folder"' -and $t -notmatch 'name = "Mark"' }

    Keys '^+a'; Press 163 176
    Check 'reading is let in from the AI Hub' { [IO.File]::ReadAllText("$state\agent-mode") -eq 'read-only' }
    Check 'the MCP server wants the token' { (Knock '') -eq 401 -and (Knock '0123456789abcdef0123456789abcdef') -eq 200 }
    if ($Shots) { Start-Sleep 1; Shot 'hub-calls' }
    Press 170 234; Check 'the token is copied whole' { (Get-Clipboard -Raw).Trim() -eq '0123456789abcdef0123456789abcdef' }
    Press 185 289; Press 228 324; if ($Shots) { Shot 'hub-cursor' }
    Check 'and so is the setup of an assistant' { $e = (Get-Clipboard -Raw | ConvertFrom-Json).mcpServers.'ams-term'; $e.url -eq "http://127.0.0.1:$port/mcp" -and $e.headers.Authorization -eq 'Bearer 0123456789abcdef0123456789abcdef' }
    Press 76 205
    Check 'the token can be left out, as in the Rust program' { (Read-Config 'settings.toml') -match 'agent_require_token = false' -and (Knock '') -eq 200 }
    Press 229 176
    Check 'and everything paused' { (Knock '') -eq 0 }
    if ($Shots) { Shot 'hub-paused' }

    Keys '^+u'; Press 163 94; if ($Shots) { Shot 'tunnel-form' }
    Fill '18080'; Keys '{TAB}'; Fill 'db.lan'; Keys '{TAB}'; Fill '5432'; Keys '{ENTER}'
    Check 'a tunnel is opened from its panel' { (Title) -like 'Tunnel 18080 > db.lan:5432*' }
    if ($Shots) { Shot 'tunnel-open' }
    Keys '^+u'
    Check 'the same keys hide the panel' { [IO.File]::ReadAllText("$state\config.toml") -match 'sidebar = false' }
    Keys '^+b'; if ($Shots) { Shot 'sessions' }
    Check 'and others show the sessions' { [IO.File]::ReadAllText("$state\config.toml") -match 'sidebar = true' }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    if ($clip) { Set-Clipboard $clip }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-side: all passed'
