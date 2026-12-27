# Drives the real window: only what changes is drawn, and nothing of what there was may be left behind.
# Uses a throwaway profile. Leave the mouse and the keyboard alone while it runs (about a minute).
#   powershell -ExecutionPolicy Bypass -File gui-drawn.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"
[void][Win]::SetProcessDPIAware()

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"; $shared = "$root\appdata\amstech\ams-term\config"; $home_ = "$root\home"
New-Item -ItemType Directory -Force $config, $home_, "$root\local", $shared | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
$clip = Get-Clipboard -Raw
[IO.File]::WriteAllText("$config\config.toml", "cursor_blink = false`ncursor_smooth = false`n")

try {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = $home_; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory $home_ }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Focus; Keys '^t'; Start-Sleep 2
    Add-Type 'using System;using System.Runtime.InteropServices;public static class Mv{[DllImport("user32.dll")]public static extern bool MoveWindow(IntPtr h,int x,int y,int w,int t,bool r);}'
    function Picture([string]$name) {
        $h = $app.MainWindowHandle; $r = New-Object Win+RECT; [void][Win]::GetWindowRect($h, [ref]$r)
        $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
        $dc = $g.GetHdc(); [void][Win]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
        if ($Shots) { $b.Save("$Shots\$name.png") }
        $d = $b.LockBits((New-Object Drawing.Rectangle 0, 0, $b.Width, $b.Height), 'ReadOnly', 'Format32bppArgb')
        $bytes = New-Object byte[] ($d.Stride * $b.Height); [Runtime.InteropServices.Marshal]::Copy($d.Scan0, $bytes, 0, $bytes.Length); $b.UnlockBits($d); $b.Dispose(); , $bytes
    }
    # The window as it is against itself drawn again whole, which is what another size does.
    function Whole([string]$what) {
        Start-Sleep -Milliseconds 900; $a = Picture "$what-1"
        $h = $app.MainWindowHandle; $r = New-Object Win+RECT; [void][Win]::GetWindowRect($h, [ref]$r); $w = $r.R - $r.L; $t = $r.B - $r.T
        [void][Mv]::MoveWindow($h, $r.L, $r.T, $w + 2, $t, $true); Start-Sleep -Milliseconds 700; [void][Mv]::MoveWindow($h, $r.L, $r.T, $w, $t, $true); Start-Sleep -Milliseconds 1100
        $b = Picture "$what-2"
        $n = [Pixels]::Other($a, $b); Write-Host "$what $n"
        Check "nothing is left behind: $what" { $n -lt 40 }
    }
    Add-Type 'public static class Pixels{public static int Other(byte[] a,byte[] b){if(a.Length!=b.Length)return 99999999;int n=0;for(int i=0;i<a.Length;i+=4){int d=System.Math.Abs(a[i]-b[i])+System.Math.Abs(a[i+1]-b[i+1])+System.Math.Abs(a[i+2]-b[i+2]);if(d>12)n++;}return n;}}'
    Hover 700 12
    Whole 'home'
    Keys 'web'; Whole 'typed'; Keys '{BACKSPACE 3}'; Whole 'rubbed out'
    Palette 'New Tab: Command Prompt'; Start-Sleep -Seconds 2; Hover 700 12; Whole 'terminal'
    Keys 'some letters'; Whole 'letters'; Keys '{BACKSPACE 7}'; Whole 'fewer letters'; Keys '{ESC}'
    Keys 'for /l {%}i in {(}1,1,90{)} do @echo line {%}i{ENTER}'; Start-Sleep 2; Whole 'many lines'
    Wheel 700 300 5; Hover 700 12; Whole 'scrolled'; Keys '{ENTER}'; Whole 'back at the end'
    Palette 'SSH Tunnels Panel'; Hover 700 12; Whole 'panel'; Palette 'Snippets Panel'; Hover 700 12; Whole 'another panel'
    Palette 'Split Right'; Start-Sleep 2; Hover 700 12; Whole 'two panes'; Keys 'abc'; Whole 'letters in a pane'
    Press 1100 300; Start-Sleep 1; Hover 700 12; Whole 'the other pane'
    Click 700 300 'right'; Start-Sleep 1; Keys '{ESC}'; Hover 700 12; Whole 'after a menu'
    Palette 'Open Settings'; Start-Sleep 1; Hover 700 12; Whole 'settings'; Wheel 700 400 3; Hover 700 12; Whole 'settings lower'; Keys '{ESC}'; Hover 700 12; Whole 'after settings'
    Palette 'New Tab: Command Prompt'; Start-Sleep 2; Hover 700 12; Whole 'third tab'; Keys '^w'; Start-Sleep 1; Hover 700 12; Whole 'tab closed'
}
finally {
    if ($clip) { Set-Clipboard $clip }
    if ($app -and -not $app.HasExited) { Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }; Stop-Process -Id $app.Id -Force }
    Start-Sleep -Milliseconds 500; Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-drawn: all passed'
