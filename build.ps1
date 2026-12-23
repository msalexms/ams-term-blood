# Builds ams-term (Blood). The app has to be compiled inside a Blood 0.0.19 checkout: as an
# external dependency, Blood refuses its own UI packages' C sources on Windows.
# Usage: .\build.ps1 [-Test | -TestMcp] [-Out path\to\ams-term.exe]
param([switch]$Test, [switch]$TestMcp, [string]$Out = "$PSScriptRoot\ams-term.exe")
# A normal build also produces ams-term-mcp.exe beside it.
$ErrorActionPreference = 'Stop'
$root = if ($env:BLOOD_PORT_ROOT) { $env:BLOOD_PORT_ROOT } else { "$env:USERPROFILE\blood-port" }
$repo = "$root\blood"
$cmd = if ($Test) { @('test', 'apps/amsterm') } elseif ($TestMcp) { @('test', 'apps/amstermmcp') } else { @('build', 'amsterm.main', '-o', $Out) }

# The app, then each library it uses, taken from its own repository.
$libs = if ($env:BLOOD_LIBS) { $env:BLOOD_LIBS } else { "$PSScriptRoot\..\..\blood-libs" }
$sources = @{ 'apps\amsterm' = "$PSScriptRoot\app"; 'apps\amstermmcp' = "$PSScriptRoot\mcp"; 'apps\edit' = "$libs\blood-edit" }
foreach ($name in @('winshells', 'sessions', 'snippets', 'sftp', 'mcp', 'settings', 'editor', 'highlight', 'agent', 'termstream', 'tunnel', 'backup', 'logtime', 'sessionwatch', 'filesearch', 'backdrop')) {
    $sources["pkg\$name"] = "$libs\blood-$name"
}
foreach ($entry in $sources.GetEnumerator()) {
    $dst = "$repo\$($entry.Key)"
    if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
    Copy-Item -Recurse $entry.Value $dst
    Remove-Item -Recurse -Force "$dst\.git", "$dst\.blood", "$dst\package.lock" -ErrorAction SilentlyContinue
    # Inside the checkout the standard packages are siblings, not external dependencies.
    $manifest = "$dst\package.blood"
    (Get-Content -Raw $manifest) -replace ', source: \.Blood', '' -replace ', source: \.Git \{[^}]*\}', '' | Set-Content -NoNewline -Encoding ascii $manifest
}

. "$root\env.ps1"
# The tests write under TMPDIR and fall back to /tmp, which Windows lacks.
if (-not $env:TMPDIR) { $env:TMPDIR = [IO.Path]::GetTempPath().TrimEnd('\') }
$env:BLOOD_STD_STORE = "$repo\std-store"
Push-Location $repo
try {
    $ErrorActionPreference = 'Continue'
    & "$repo\blood.exe" @cmd 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    # The MCP server goes next to the app.
    if (-not $Test -and -not $TestMcp -and $code -eq 0) {
        $mcp = Join-Path (Split-Path -Parent $Out) 'ams-term-mcp.exe'
        & "$repo\blood.exe" build amstermmcp.main -o $mcp 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    }
    # And the terminal editor, which the app opens in a tab.
    if (-not $Test -and -not $TestMcp -and $code -eq 0) {
        $editor = Join-Path (Split-Path -Parent $Out) 'ams-term-edit.exe'
        & "$repo\blood.exe" build edit.main -o $editor 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
    }
    if (-not $Test -and -not $TestMcp -and $code -eq 0) {
        & "$PSScriptRoot\set-icon.ps1" -Exe $Out -Icon "$PSScriptRoot\icon.ico"
    }
} finally { Pop-Location }
exit $code
