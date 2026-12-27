# Drives what is about AI agents in the real window: the AI Hub, a call and a job opened from it, and
# the page of Settings. Uses a throwaway profile. Leave the mouse alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-agents.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, $state, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$state\welcomed", "9.9.9`n1")
$key = '0123456789abcdef0123456789abcdef'
$port = & { $l = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0); $l.Start(); $l.LocalEndpoint.Port; $l.Stop() }
[IO.File]::WriteAllText("$config\settings.toml", "agent_port = $port`nagent_token = `"$key`"`n")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$clip = Get-Clipboard -Raw
# What a tool answers, or the number of the error.
function Ask([string]$tool, [hashtable]$with = @{}, [string]$token = $key, [int]$at = $port) {
    $headers = @{ Accept = 'application/json, text/event-stream' }; if ($token) { $headers.Authorization = "Bearer $token" }
    $body = @{ jsonrpc = '2.0'; id = 1; method = 'tools/call'; params = @{ name = $tool; arguments = $with } } | ConvertTo-Json -Depth 6 -Compress
    try { (Invoke-WebRequest "http://127.0.0.1:$at/mcp" -Method Post -ContentType 'application/json' -Headers $headers -Body $body -UseBasicParsing -TimeoutSec 15).Content }
    catch { if ($_.Exception.Response) { "$([int]$_.Exception.Response.StatusCode)" } else { '0' } }
}
function Said([string]$tool, [hashtable]$with = @{}) { (Ask $tool $with | ConvertFrom-Json).result.content[0].text }

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command'; Start-Sleep 1
    Keys '^+a'; Shot 'quiet'
    Check 'agents may do everything until the user says otherwise' { (Ask 'list_sessions') -match '"isError":false' }
    $id = ((Said 'list_sessions') | ConvertFrom-Json)[0].id
    [void](Ask 'run_command' @{ session_id = $id; command = 'echo one' })
    [void](Ask 'close_session' @{ session_id = 't999'; password = 'hidden-word' })
    Start-Sleep 1; Shot 'hub'
    Press 150 178; Start-Sleep 1; Set-Clipboard '-'; Press 951 256; Start-Sleep 1; Shot 'call'
    $sent = "$(Get-Clipboard -Raw)"; Keys '{ESC}'
    Check 'a call opens with what was asked, and copies it' { $sent -match '"session_id": "t999"' }
    Check 'its password is not shown' { $sent -match 'password' -and $sent -notmatch 'hidden-word' }
    Press 282 104; Start-Sleep 1; Press 150 218; Start-Sleep 1; Shot 'issues'
    Set-Clipboard '-'; Press 951 256; Start-Sleep 1; $sent = "$(Get-Clipboard -Raw)"; Keys '{ESC}'
    Check 'the issues leave out what went well' { $sent -eq '-' }
    Press 282 104

    Palette 'Settings: What Agents'; Start-Sleep 1; Shot 'page'
    Press 963 317; Start-Sleep 1
    Check 'paused, everything is refused' { (Ask 'list_sessions') -match '"isError":true|^4' }
    Press 898 317; Start-Sleep 1
    Check 'read only, they look and change nothing' { (Ask 'list_sessions') -match '"isError":false' -and (Ask 'open_local_session') -match '"isError":true|^4' }
    Press 838 317; Start-Sleep 1
    Check 'and works again with full access' { (Ask 'list_sessions') -match '"isError":false' }
    Check 'nobody needs the token until it is asked for' { (Ask 'list_sessions' @{} '') -match '"isError":false' }
    Press 975 383; Start-Sleep 1; Shot 'token'
    Check 'the MCP server wants the token' { (Ask 'list_sessions' @{} '') -eq '401' -and (Ask 'list_sessions') -match '"isError":false' }
    Set-Clipboard '-'; Press 948 428; Start-Sleep 1
    Check 'the token is copied' { "$(Get-Clipboard -Raw)".Trim() -eq $key }
    Press 975 383; Start-Sleep 1
    Check 'the token can be left out, as in the Rust program' { [IO.File]::ReadAllText("$config\settings.toml") -match 'agent_require_token = false' -and (Ask 'list_sessions' @{} '') -match '"isError":false' }
    Press 975 155; Start-Sleep 1
    Check 'the server can be turned off' { (Ask 'list_sessions') -eq '0' }
    Press 975 155; Start-Sleep 1
    Check 'and on' { (Ask 'list_sessions') -match '"isError":false' }
    $r = New-Object Win+RECT; [void][Win]::GetClientRect($app.MainWindowHandle, [ref]$r)
    Wheel ([int]($r.R / 2 + 60)) ([int]($r.B / 2)) -3; Start-Sleep 1; Shot 'clients'
    Press 974 399; Start-Sleep 1
    Check 'the setup of an assistant is copied' { $e = (Get-Clipboard -Raw | ConvertFrom-Json).mcpServers.'ams-term'; $e.command -match 'ams-term-mcp\.exe$' }
    Wheel ([int]($r.R / 2 + 60)) ([int]($r.B / 2)) -9; Start-Sleep 1; Shot 'groups'; Press 975 263; Start-Sleep 1; Shot 'tools'
    Check 'a group of tools can be turned off' { (Ask 'list_sessions') -match '"isError":true|"error"' }
    Press 975 263; Start-Sleep 1
    Check 'and on again' { (Ask 'list_sessions') -match '"isError":false' }
    Keys '{ESC}'

    $job = (Said 'exec_command' @{ session_id = $id; command = 'echo first; ping -n 90 127.0.0.1'; timeout_ms = 1500 } | ConvertFrom-Json).job_id
    Check 'a long command goes on as a job' { $job }
    Start-Sleep 1; Shot 'job'
    Press 150 178; Start-Sleep 1; Shot 'job-open'; Press 854 460; Start-Sleep 1
    Check 'and is stopped from its window' { (Said 'read_job' @{ job_id = $job }) -match 'stopped|cancel|killed' }
    Keys '{ESC}'
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    if ($clip) { Set-Clipboard $clip }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { "$($script:failed) failed"; exit 1 }
'all good'
