# Drives the real window: the pictures, documents, audio and video that are shown instead of edited.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-viewers.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots, [string]$Files = "$PSScriptRoot\fixtures\shown")
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
try {
    Copy-Item "$Files\*" "$root\home"
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    if ($Shots) { Shot 'start' }
    Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    function Editors { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count }
    # How many different points two pictures of the window have, looking at one of every 8.
    function Differ([string]$a, [string]$b) {
        $x = [Drawing.Bitmap]::FromFile("$Shots\$a.png"); $y = [Drawing.Bitmap]::FromFile("$Shots\$b.png"); $n = 0
        try { for ($i = [int](700 * $s); $i -lt $x.Width - 40; $i += 8) { for ($j = [int](120 * $s); $j -lt $x.Height - 20; $j += 8) { if ([Math]::Abs($x.GetPixel($i, $j).R - $y.GetPixel($i, $j).R) + [Math]::Abs($x.GetPixel($i, $j).G - $y.GetPixel($i, $j).G) + [Math]::Abs($x.GetPixel($i, $j).B - $y.GetPixel($i, $j).B) -gt 6) { $n++ } } } } finally { $x.Dispose(); $y.Dispose() }
        $n
    }
    function Show([string]$name, [int]$wait = 1500) { Palette 'Edit File'; Answer-Dialog "$root\home\$name"; Start-Sleep -Milliseconds $wait; Shot ($name -replace '\W', '-') }
    foreach ($name in 'many.ico', 'pages.tif', 'two.pdf') { Show $name }
    Keys '{+}'; Keys '{+}'; Start-Sleep -Milliseconds 700; Shot 'pdf-large'
    Check 'a document gets larger' { (Differ 'two-pdf' 'pdf-large') -gt 50 }
    Keys '{END}'; Start-Sleep -Milliseconds 700; Shot 'pdf-end'
    Check 'and goes to its end' { (Differ 'pdf-end' 'pdf-large') -gt 50 }
    Keys '0'; Keys '{HOME}'; Start-Sleep -Milliseconds 700; Shot 'pdf-back'
    Check 'and back to where it was' { (Differ 'pdf-back' 'two-pdf') -eq 0 }
    Show 'locked.pdf'
    Show 'two.mp4' 1200; Start-Sleep -Milliseconds 300; Shot 'video-later'
    Check 'a video waits to be played' { (Differ 'two-mp4' 'video-later') -eq 0 }
    Keys ' '; Shot 'video-plays'
    Check 'and plays with Space' { (Differ 'video-plays' 'video-later') -gt 0 }
    Keys ' '; Start-Sleep -Milliseconds 500; Shot 'video-paused'; Start-Sleep -Milliseconds 500; Shot 'video-still'
    Check 'a video that is paused stays still' { (Differ 'video-paused' 'video-still') -eq 0 }
    Keys '{RIGHT}'; Start-Sleep -Milliseconds 700; Shot 'video-end'
    Show 'tone.wav'; Keys ' '
    Check 'all of them are open' { (Editors) -eq 6 }
    Check 'the program is still there' { -not $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-viewers: all passed'
