# Every test of the Blood port in one command: the app, each library, the editor end to end,
# the MCP server, a release build and the real window.
#   powershell -ExecutionPolicy Bypass -File test-all.ps1            # everything
#   powershell -ExecutionPolicy Bypass -File test-all.ps1 -NoGui     # without taking the keyboard
#   ... -Built                   # skip the unit tests and the build: check the programs already here
#   ... -Python path\to\python.exe   # with asyncssh: also the app against a real SSH server
param([switch]$NoGui, [switch]$Built, [string]$Python = 'python', [string]$Toolchain = "$env:USERPROFILE\blood-port")
$ErrorActionPreference = 'Continue'
$libs = (Resolve-Path "$PSScriptRoot\..\..\blood-libs").Path
$results = @()
function Add-Result([string]$name, [bool]$ok, [string]$detail) {
    $script:results += [pscustomobject]@{ Result = $(if ($ok) { 'ok' } else { 'FAIL' }); Test = $name; Detail = $detail }
    Write-Host ("{0,-5} {1}  {2}" -f $script:results[-1].Result, $name, $detail)
}
# blood's summary line: passed, failed and refused (did not compile) must all be read.
function Add-Blood([string]$name, $output) {
    $line = $output | Select-String -Pattern '^ok .*passed=|passed=\d+ failed=\d+' | Select-Object -Last 1
    if ("$line" -match 'passed=(\d+) failed=(\d+) skipped=\d+ refused=(\d+)') {
        $ok = [int]$Matches[1] -gt 0 -and [int]$Matches[2] -eq 0 -and [int]$Matches[3] -eq 0
        Add-Result $name $ok "passed=$($Matches[1]) failed=$($Matches[2]) refused=$($Matches[3])"
    } else { Add-Result $name $false 'no test summary' }
}
function Run([string]$script, [string[]]$rest) { & powershell -NoProfile -ExecutionPolicy Bypass -File $script @rest 2>&1 | ForEach-Object { "$_" } }

if (-not $Built) {
Add-Blood 'app' (Run "$PSScriptRoot\build.ps1" @('-Test'))
Add-Blood 'mcp server' (Run "$PSScriptRoot\build.ps1" @('-TestMcp'))
foreach ($lib in Get-ChildItem $libs -Directory | Where-Object Name -like 'blood-*') {
    Push-Location $lib.FullName
    Add-Blood $lib.Name (Run "$Toolchain\blood.ps1" @('test'))
    Pop-Location
}
}

. "$Toolchain\env.ps1" 2>$null
$env:BLOOD_STD_STORE = "$Toolchain\blood\std-store"
$e2e = Run "$libs\blood-edit\e2e.ps1" @('-Blood', "$Toolchain\blood\blood.exe")
Add-Result 'editor end to end' ("$($e2e | Select-Object -Last 1)" -eq 'e2e: all passed') "$($e2e | Select-Object -Last 1)"

$log = if (-not $Built) { Run "$PSScriptRoot\build.ps1" @() }
$fresh = Test-Path "$PSScriptRoot\ams-term.exe"
Add-Result 'release build' ($fresh -and -not ($log | Select-String -Pattern '^error|rejected|refused')) ''

# Installs into a throwaway folder beside this script, never in your Start menu.
$place = "$PSScriptRoot\.install-test"; $local = $env:LOCALAPPDATA
New-Item -ItemType Directory -Force "$place\menu" | Out-Null
$env:LOCALAPPDATA = $place
[void](Run "$PSScriptRoot\install.ps1" @('-Menu', "$place\menu"))
[void](Run "$PSScriptRoot\install.ps1" @('-Menu', "$place\menu"))
$to = "$place\Programs\ams-term-blood"
$same = -not ('ams-term.exe', 'ams-term-mcp.exe', 'ams-term-ssh.exe', 'ams-term-edit.exe' | Where-Object { -not (Test-Path "$to\$_") -or (Get-FileHash "$to\$_").Hash -ne (Get-FileHash "$PSScriptRoot\$_").Hash })
$goes = "$((New-Object -ComObject WScript.Shell).CreateShortcut("$place\menu\ams-term (Blood).lnk").TargetPath)" -eq "$to\ams-term.exe"
$says = if ($same) { & "$to\ams-term.exe" --version | Out-String }
[void](Run "$PSScriptRoot\install.ps1" @('-Uninstall', '-Menu', "$place\menu"))
$env:LOCALAPPDATA = $local
$gone = -not (Test-Path $to) -and -not (Get-ChildItem "$place\menu")
Remove-Item -Recurse -Force $place
Add-Result 'installer' ($same -and $goes -and $says -match 'ams-term' -and $gone) "files=$same shortcut=$goes runs=$($says -match 'ams-term') uninstall=$gone"

$fake = Join-Path $env:TEMP ("ams-term-mcp-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force "$fake\amstech\ams-term\config" | Out-Null
[IO.File]::WriteAllText("$fake\amstech\ams-term\config\sessions.toml", "[[sessions]]`nid = `"a1`"`nname = `"Demo mcp`"`nhost = `"h.invalid`"`n")
$real = $env:APPDATA; $env:APPDATA = $fake
$reply = @(
    '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}',
    '{"jsonrpc":"2.0","method":"notifications/initialized"}',
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"list_saved_sessions","arguments":{}}}'
) | & "$PSScriptRoot\ams-term-mcp.exe" | Out-String
$env:APPDATA = $real
Remove-Item -Recurse -Force $fake
Add-Result 'mcp server over stdin' ($reply -match 'Demo mcp') ''

if (-not $NoGui) {
    $gui = Run "$PSScriptRoot\gui-test.ps1" @()
    $gui | ForEach-Object { Write-Host "      $_" }
    Add-Result 'window' ($gui -contains 'gui: all passed') "$(@($gui -match '^ok ').Count) checks"
    $panes = Run "$PSScriptRoot\gui-panes.ps1" @()
    $panes | ForEach-Object { Write-Host "      $_" }
    Add-Result 'panes, recording and last tabs' ($panes -contains 'gui-panes: all passed') "$(@($panes -match '^ok ').Count) checks"
    $keys = Run "$PSScriptRoot\gui-keys.ps1" @()
    $keys | ForEach-Object { Write-Host "      $_" }
    Add-Result 'shortcuts and settings of the Rust program' ($keys -contains 'gui-keys: all passed') "$(@($keys -match '^ok ').Count) checks"
    $links = Run "$PSScriptRoot\gui-links.ps1" @()
    $links | ForEach-Object { Write-Host "      $_" }
    Add-Result 'clicked paths and settings by name' ($links -contains 'gui-links: all passed') "$(@($links -match '^ok ').Count) checks"
    $docs = Run "$PSScriptRoot\gui-docs.ps1" @()
    Add-Result 'the list of open files' ($docs -contains 'gui-docs: all passed') "$(@($docs -match '^ok ').Count) checks"
    $menus = Run "$PSScriptRoot\gui-menus.ps1" @()
    Add-Result 'right and middle buttons, and icons' ($menus -contains 'gui-menus: all passed') "$(@($menus -match '^ok ').Count) checks"
    $typing = Run "$PSScriptRoot\gui-typing.ps1" @()
    Add-Result 'suggestions of commands' ($typing -contains 'gui-typing: all passed') "$(@($typing -match '^ok ').Count) checks"
    $folders = Run "$PSScriptRoot\gui-folders.ps1" @()
    Add-Result 'folders of sessions and connections that fail' ($folders -contains 'gui-folders: all passed') "$(@($folders -match '^ok ').Count) checks"
    $side = Run "$PSScriptRoot\gui-side.ps1" @()
    Add-Result 'snippets, tunnels and AI Hub' ($side -contains 'gui-side: all passed') "$(@($side -match '^ok ').Count) checks"
    $window = Run "$PSScriptRoot\gui-window.ps1" @()
    Add-Result 'the window without its title bar' ($window -contains 'gui-window: all passed') "$(@($window -match '^ok ').Count) checks"
    $editor = Run "$PSScriptRoot\gui-editor.ps1" @()
    Add-Result 'logs together and editor settings' ($editor -contains 'gui-editor: all passed') "$(@($editor -match '^ok ').Count) checks"
    & $Python -c 'import asyncssh' 2>$null
    if ($LASTEXITCODE -eq 0) {
        $ssh = Run "$PSScriptRoot\ssh-test\ssh-test.ps1" @('-Python', $Python)
        $ssh | ForEach-Object { Write-Host "      $_" }
        Add-Result 'real ssh server' ($ssh -contains 'ssh: all passed') "$(@($ssh -match '^ok ').Count) checks"
    } else { Write-Host 'skip  real ssh server  (pip install asyncssh, or -Python)' }
}

$bad = @($results | Where-Object Result -eq 'FAIL').Count
if ($bad) { Write-Host "$bad failed" -ForegroundColor Red; exit 1 }
Write-Host 'all passed'
