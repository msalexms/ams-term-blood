# Builds ams-term (Blood) with build.py, which explains itself: python build.py --help
#   .\build.ps1 [-Test | -TestMcp | -Check | -Dev] [-Out path\to\ams-term.exe]
param([switch]$Test, [switch]$TestMcp, [switch]$Check, [switch]$Dev, [string]$Out = "$PSScriptRoot\ams-term.exe")
$words = if ($Test) { '--', 'test', 'apps/amsterm' } elseif ($TestMcp) { '--', 'test', 'apps/amstermmcp' } elseif ($Check) { 'check' } else { 'build', '--out', (Split-Path -Parent $Out) }
if ($Dev) { $words += '--dev' }
& python -I "$PSScriptRoot\build.py" @words
exit $LASTEXITCODE
