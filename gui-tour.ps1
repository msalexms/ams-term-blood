# Drives the real window: the guided tour, the note with what is new and the page About of Settings.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-tour.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\amstech\ams-term\config"; $state = "$root\appdata\ams-term-blood"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $state, $home_, "$root\local" | Out-Null
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Seen { if (Test-Path "$state\welcomed") { (Get-Content "$state\welcomed") -join '/' } else { '' } }
function Open-App {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $script:app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 2
}
function Close-App {
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500
}

try {
    Open-App
    Shot 'tour-0'
    # The page, and how long to wait for the best moment of its scene.
    $waits = @(0, 5.2, 4.6, 1.2, 2.8, 2.2, 5.9, 4.4, 0.6, 0.5)
    foreach ($page in 1..9) {
        Keys '{RIGHT}'
        if ($page -eq 1) { Keys '^+d' }
        if ($page -eq 4) { Start-Sleep -Milliseconds 2300; Shot 'tour-4-code'; Start-Sleep -Milliseconds 3400 } else { Start-Sleep -Milliseconds ([int]([math]::Max(0, $waits[$page] - 0.7) * 1000)) }
        Shot "tour-$page"
        if ($page -eq 8) {
            $rect = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$rect)
            $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
            $w = ($rect.R - $rect.L) / $k; $h = ($rect.B - $rect.T) / $k
            Press ([int]($w / 2)) ([int]($h / 2 - 100)); Start-Sleep 1; Shot 'tour-theme'
            Check 'a theme of the tour is used at once' { (Get-ChildItem $root -Recurse -Filter 'config.toml' | Get-Content -Raw) -match 'theme\s*=\s*"AMS ' }
        }
    }
    Check 'it is not noted until it is accepted' { (Seen) -eq '' }
    Keys '{ENTER}'
    Check 'and then it is' { (Seen) -match '^ams-term \(Blood\) [\d.]+/1' }
    Check 'the shortcuts were only practice' { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | Where-Object { $_.Name -match 'pwsh|powershell' }).Count -le 1 }
    Palette 'About'; Start-Sleep 1; Keys '{ESC}'
    Palette 'Settings: Guided Tour'; Start-Sleep 1; Shot 'about'; Keys '{ESC}'
    Close-App

    # After an update, the news.
    [IO.File]::WriteAllText("$state\welcomed", "ams-term (Blood) 0.1.0`n1")
    Open-App
    Shot 'news'
    Keys '{ENTER}'
    Check 'the news are shown once' { (Seen) -match '^ams-term \(Blood\) (?!0\.1\.0)[\d.]+/1' }
}
finally { Close-App; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue }
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-tour: all passed'
