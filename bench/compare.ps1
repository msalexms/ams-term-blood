# Takes the same pictures of the Rust and the Blood ams-term, to see where they are not alike. Only on
# a computer to throw away, as bench.ps1. Each scene: a name, keys, and places to press in each one.
#   powershell -ExecutionPolicy Bypass -File compare.ps1 -Rust rust.exe -Blood blood.exe -Out DIR
param([string]$Rust, [string]$Blood, [string]$Out, [string]$Only = '')
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'only on a computer to throw away' }
$Shots = $Out; New-Item -ItemType Directory -Force $Out | Out-Null; $Shots = (Resolve-Path $Out).Path
. "$PSScriptRoot\..\gui-lib.ps1"
Add-Type 'using System;using System.Runtime.InteropServices;public static class Mv{[DllImport("user32.dll")]public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int t,bool r);}'
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { "resolution: $_" }
$work = 'C:\demo'; New-Item -ItemType Directory -Force "$work\src" | Out-Null
$e = [char]27
[IO.File]::WriteAllText("$work\colours.txt", ((@("Plain text: the quick brown fox jumps over the lazy dog 0123456789", "$e[1mBold text$e[0m $e[3mItalic text$e[0m $e[4mUnderlined$e[0m $e[2mDim text$e[0m $e[9mStruck$e[0m", (-join (0..7 | ForEach-Object { "$e[3$($_)mcolour$_ $e[0m" })), (-join (0..7 | ForEach-Object { "$e[9$($_)mbright$_ $e[0m" })), 'il1I| O0 o B8 S5 {}[]() <= => != -> :: /* */ "quoted" ''single'' `tick` ~ @ # $ % & ^') -join "`r`n") + "`r`n"))
[IO.File]::WriteAllText("$work\src\main.rs", "// A comment about what this does`nuse std::io;`n`n/// Adds two numbers.`nfn add(a: i32, b: i32) -> i32 {`n    let total = a + b; // the sum`n    println!(`"total {}`", total);`n    total`n}`n`nfn main() -> io::Result<()> {`n    add(2, 40);`n    Ok(())`n}`n")
[IO.File]::WriteAllText("$work\README.md", "# Title`n`nSome text with **bold**, *italic* and ``code``.`n`n## Second`n`n- one`n- two`n`n| a | b |`n| --- | --- |`n| 1 | 2 |`n`n> A quote`n")
[IO.File]::WriteAllBytes("$work\data.bin", [byte[]](0..255))
$pic = New-Object Drawing.Bitmap 320, 200; $g = [Drawing.Graphics]::FromImage($pic); $g.Clear('DarkRed'); $g.FillEllipse([Drawing.Brushes]::Orange, 80, 40, 160, 120); $g.Dispose(); $pic.Save("$work\pic.png"); $pic.Dispose()
$sessions = ''; $n = 0
foreach ($s in @('web-01', 'web.example.com', 'Production'), @('db-01', 'db.example.com', 'Production'), @('staging', 'staging.example.com', 'Lab')) { $n++; $sessions += "[[sessions]]`nid = `"s$n`"`nname = `"$($s[0])`"`nhost = `"$($s[1])`"`nport = 22`nprotocol = `"ssh`"`nusername = `"deploy`"`nfolder = `"$($s[2])`"`n`n" }
# A shortcut held as long as a hand holds it: a program that draws slowly misses the quick ones of SendKeys.
function Hold([string]$combo) {
    Focus
    $codes = foreach ($part in $combo.Split('+')) { switch ($part) { 'ctrl' { 0x11 } 'shift' { 0x10 } 'alt' { 0x12 } default { [int][Enum]::Parse([Windows.Forms.Keys], $part, $true) } } }
    foreach ($c in $codes) { [Win]::keybd_event([byte]$c, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 120 }
    Start-Sleep -Milliseconds 300
    foreach ($c in ($codes | Sort-Object -Descending)) { [Win]::keybd_event([byte]$c, 0, 2, [IntPtr]::Zero); Start-Sleep -Milliseconds 120 }
}
$scenes = Get-Content -Raw "$PSScriptRoot\compare.json" | ConvertFrom-Json
foreach ($k in 'Rust', 'Blood') {
    foreach ($d in "$env:APPDATA\amstech", "$env:APPDATA\ams-term-blood") { if (Test-Path $d) { Remove-Item -Recurse -Force $d } }
    $theirs = "$env:APPDATA\amstech\ams-term\config"; $ours = "$env:APPDATA\ams-term-blood"; New-Item -ItemType Directory -Force $theirs, $ours | Out-Null
    [IO.File]::WriteAllText("$theirs\settings.toml", "backdrop_style = `"solid`"`nonboarded = true`ntour_seen = 99`nlast_seen_version = `"$env:RUST_VERSION`"`nrestore_tabs = true`nagent_enabled = false`n[[workspace]]`nkind = `"local`"`nshell = `"cmd`"`n")
    [IO.File]::WriteAllText("$theirs\sessions.toml", $sessions)
    [IO.File]::WriteAllText("$ours\welcomed", "9.9.9`n1"); [IO.File]::WriteAllText("$ours\tabs.txt", "1`t0`t`tp:cmd|`n")
    $env:PROMPT = '$P$G'
    $app = Start-Process $(if ($k -eq 'Rust') { $Rust } else { $Blood }) -PassThru -WorkingDirectory $work
    for ($i = 0; $i -lt 150; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep 5; [void][Mv]::MoveWindow($app.MainWindowHandle, 60, 40, 1360, 860, $true); Start-Sleep 2
    function Step($step) {
        if ($step.hold) { Hold $step.hold; Start-Sleep -Milliseconds $(if ($k -eq 'Rust') { 3000 } else { 600 }) }
        elseif ($step -is [string]) { if ($step -match '^wait (\d+)$') { Start-Sleep ([int]$Matches[1]) } else { Keys $step }; if ($k -eq 'Rust') { Start-Sleep 2 } }
        else { $at = $step.at; Click $at[0] $at[1] $(if ($step.button) { $step.button } else { 'left' }) -Shift:([bool]$step.shift); if ($step.double) { Click $at[0] $at[1] }; Start-Sleep -Milliseconds $(if ($k -eq 'Rust') { 3500 } else { 600 }) }
    }
    foreach ($s in $scenes) {
        if ($Only -and $s.name -notmatch $Only) { continue }
        try {
            foreach ($step in $s.steps) { Step $step }
        } catch { "$k $($s.name): $_" }
        $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
        $b = New-Object Drawing.Bitmap 1360, 860; $g = [Drawing.Graphics]::FromImage($b); $g.CopyFromScreen($r.L, $r.T, 0, 0, $b.Size); $g.Dispose()
        $b.Save("$Out\$($s.name)-$k.png"); $b.Dispose()
        foreach ($step in $s.after) { try { Step $step } catch { } }
        if ($app.HasExited) { "$k ended in $($s.name)"; break }
    }
    Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    if (-not $app.HasExited) { Stop-Process -Id $app.Id -Force }; Start-Sleep 1
}
