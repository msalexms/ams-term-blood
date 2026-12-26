# Measures the installed Rust and Blood ams-term in the same way, one after the other, on a computer
# to throw away: it writes in the PowerShell profile, so don't run it on yours.
#   powershell -ExecutionPolicy Bypass -File bench.ps1 -Rust rust.exe -Blood blood.exe -Out DIR
param([string]$Rust, [string]$Blood, [string]$Out, [int]$Starts = 15, [int]$Loads = 4)
$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'only on a computer to throw away' }
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -ReferencedAssemblies System.Drawing @"
using System; using System.Collections.Generic; using System.Drawing; using System.Runtime.InteropServices;
public static class Look {
  delegate bool Each(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Each e, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
  struct R { public int l, t, r, b; }
  [DllImport("user32.dll")] static extern bool MoveWindow(IntPtr h, int x, int y, int w, int d, bool paint);
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint what, uint x, uint y, uint data, IntPtr more);
  static IntPtr last;
  public static bool InFront() { return GetForegroundWindow() == last; }
  // The same place and size for both, and the keyboard.
  public static void Front() { MoveWindow(last, 100, 60, 1400, 900, true); SetForegroundWindow(last); System.Threading.Thread.Sleep(300); SetCursorPos(1300, 800); mouse_event(2, 0, 0, 0, IntPtr.Zero); mouse_event(4, 0, 0, 0, IntPtr.Zero); }
  // The window of the program that a person would see: programs have others, tiny or see-through.
  public static Rectangle Window(int pid) {
    Rectangle got = Rectangle.Empty;
    EnumWindows((h, l) => { int p; GetWindowThreadProcessId(h, out p); R r;
      if (p == pid && IsWindowVisible(h) && GetWindowRect(h, out r) && r.r - r.l > 500 && r.b - r.t > 300) { last = h; got = Rectangle.FromLTRB(r.l, r.t, r.r, r.b); return false; }
      return true; }, IntPtr.Zero);
    return got;
  }
  // The strip with the tabs has something drawn: the light letters over the dark bar.
  public static bool Painted(Rectangle w) {
    using (var m = new Bitmap(320, 40)) using (var g = Graphics.FromImage(m)) {
      g.CopyFromScreen(w.Left + 12, w.Top + 200, 0, 0, m.Size);
      int dark = 0, light = 0;
      for (int y = 0; y < 40; y++) for (int x = 0; x < 320; x++) { int v = (int)(m.GetPixel(x, y).GetBrightness() * 255); if (v < 60) dark++; else if (v > 110) light++; }
      return dark > 7000 && light > 12;
    }
  }
}
"@
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path; $files = "$Out\files"; New-Item -ItemType Directory -Force $files | Out-Null

# What is written to the terminal.
$line = 'The quick brown fox jumps over the lazy dog 0123456789 and runs away through the long grass again.'
$e = [char]27
$colours = -join (0..11 | ForEach-Object { "$e[3$($_ % 8)mword$($_)$e[1;4$(($_ + 3) % 8)m$_$e[0m " })
$other = -join ('El niño comió piñas en Mérida ', [char]0x2500, [char]0x2502, [char]0x2514, ' ', [char]0x65E5, [char]0x672C, [char]0x8A9E, ' ', [char]0x0416, [char]0x0423, [char]0x041A)
$utf8 = New-Object Text.UTF8Encoding($false)
foreach ($one in @(('plain', $line, 5), ('colours', $colours, 3), ('unicode', $other, 2))) {
    $size = $utf8.GetByteCount($one[1]) + 2; $n = [int]($one[2] * 1MB / $size)
    $w = New-Object IO.StreamWriter("$files\$($one[0]).txt", $false, $utf8); for ($i = 0; $i -lt $n; $i++) { $w.WriteLine($one[1]) }; $w.Close()
}

# The shell of both runs this by itself when it is ready.
$profileFile = (& powershell.exe -NoProfile -Command '$PROFILE').Trim()
New-Item -ItemType Directory -Force (Split-Path $profileFile) | Out-Null
@'
if ($env:BENCH_RUN) {
    [IO.File]::WriteAllText("$env:BENCH_RUN.ready", "$([DateTime]::UtcNow.Ticks) $([Console]::WindowWidth)x$([Console]::WindowHeight)")
    if ($env:BENCH_LOAD) {
        while (-not (Test-Path "$env:BENCH_RUN.go")) { Start-Sleep -Milliseconds 50 }
        [IO.File]::WriteAllText("$env:BENCH_RUN.grid", "$([Console]::WindowWidth)x$([Console]::WindowHeight)")
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
        foreach ($f in 'plain', 'colours', 'unicode') {
            $s = [Diagnostics.Stopwatch]::StartNew(); cmd /c type "$env:BENCH_LOAD\$f.txt"; [IO.File]::AppendAllText("$env:BENCH_RUN.times", "$f $($s.ElapsedMilliseconds)`n")
        }
        [IO.File]::WriteAllText("$env:BENCH_RUN.done", '')
    }
}
'@ | Set-Content -Encoding utf8 $profileFile
# Both with Windows PowerShell.
$env:PATH = (($env:PATH -split ';') | Where-Object { $_ -notmatch 'PowerShell\\7' }) -join ';'
$n = 0
$still = if ($env:RUST_STILL -eq "true") { "backdrop_style = `"solid`"`n" } else { "" }
# Every start is the second one of a new user: the welcome of each one is already seen. Blood opens
# PowerShell by itself; Rust since 0.7 only if it was open the last time.
function Clear-Config {
    foreach ($d in "$env:APPDATA\amstech", "$env:APPDATA\ams-term-blood") { if (Test-Path $d) { Remove-Item -Recurse -Force $d } }
    New-Item -ItemType Directory -Force "$env:APPDATA\amstech\ams-term\config", "$env:APPDATA\ams-term-blood" | Out-Null
    [IO.File]::WriteAllText("$env:APPDATA\amstech\ams-term\config\settings.toml", $still + "onboarded = true`ntour_seen = 99`nlast_seen_version = `"$env:RUST_VERSION`"`nrestore_tabs = true`n[[workspace]]`nkind = `"local`"`nshell = `"powershell`"`n")
    [IO.File]::WriteAllText("$env:APPDATA\ams-term-blood\welcomed", "ams-term (Blood) $env:BLOOD_VERSION`n1")
}
try { Set-DisplayResolution -Width 1920 -Height 1080 -Force } catch { "resolution: $_" }
function Wait-File([string]$file, [int]$seconds) { $s = [Diagnostics.Stopwatch]::StartNew(); while (-not (Test-Path $file)) { if ($s.Elapsed.TotalSeconds -gt $seconds) { return $false }; Start-Sleep -Milliseconds 10 }; $true }
function Shot([string]$name) {
    $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($m)
    $g.CopyFromScreen(0, 0, 0, 0, $m.Size); $m.Save("$Out\$name.png"); $g.Dispose(); $m.Dispose()
}
function Open-App([string]$exe, [string]$load) {
    $script:n++; $env:BENCH_RUN = "$Out\run$n"; $env:BENCH_LOAD = $load
    Clear-Config
    $t = [DateTime]::UtcNow.Ticks
    $p = Start-Process $exe -PassThru -WorkingDirectory $env:USERPROFILE
    $window = 0; $painted = 0
    while (-not $painted) {
        if ($p.HasExited) { throw "$exe ended with $($p.ExitCode)" }
        $w = [Look]::Window($p.Id); $now = ([DateTime]::UtcNow.Ticks - $t) / 10000
        if (-not $w.IsEmpty) { if (-not $window) { $window = $now }; if ([Look]::Painted($w)) { $painted = ([DateTime]::UtcNow.Ticks - $t) / 10000 } }
        if ($now -gt 30000) { Shot "unpainted$n"; $painted = $now }
        Start-Sleep -Milliseconds 5
    }
    if (-not (Wait-File "$env:BENCH_RUN.ready" 60)) { Shot "failed$n"; Get-CimInstance Win32_Process | Where-Object { $_.ProcessId -eq $p.Id -or $_.ParentProcessId -eq $p.Id } | ForEach-Object { "TREE $($_.ProcessId) $($_.CommandLine) $($_.UserModeTime / 10000) ms" } | Out-Host; throw "$exe has no shell" }
    Start-Sleep -Milliseconds 30
    $said = [IO.File]::ReadAllText("$env:BENCH_RUN.ready") -split ' '
    @{ p = $p; run = $env:BENCH_RUN; window = $window; painted = $painted; shell = ([long]$said[0] - $t) / 10000; size = $said[1] }
}
# The terminal in view, as Blood opens on its home screen: Esc goes to the terminal, and does nothing in a shell.
# A click at its foot gives it the keyboard, and what is measured doesn't count unless it has it.
function Show-Terminal { [Look]::Front(); Start-Sleep -Milliseconds 1500; [Windows.Forms.SendKeys]::SendWait('{ESC}') }
function Test-Front([string]$k) { if (-not [Look]::InFront()) { Shot "behind$n"; Row $k 'not in front' 1 } }
function Close-App($a) {
    Get-CimInstance Win32_Process -Filter "ParentProcessId=$($a.p.Id)" | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Stop-Process -Id $a.p.Id -Force -ErrorAction SilentlyContinue; $a.p.WaitForExit(); Start-Sleep -Milliseconds 700
}
$rows = @(); $apps = [ordered]@{ Rust = $Rust; Blood = $Blood }
function Row($app, $what, $value) { $script:rows += [pscustomobject]@{ app = $app; what = $what; value = [math]::Round($value, 1) } }

# What was open would be seen through a window without paint.
(New-Object -ComObject Shell.Application).MinimizeAll(); Start-Sleep 2
# The first start of each one, that makes its files, doesn't count.
foreach ($k in $apps.Keys) { $a = Open-App $apps[$k]; Start-Sleep 6; Shot "first-$k"; Row $k 'first window ms' $a.window; Close-App $a }
for ($i = 0; $i -lt $Starts; $i++) {
    foreach ($k in $(if ($i % 2) { 'Blood', 'Rust' } else { 'Rust', 'Blood' })) { $a = Open-App $apps[$k]; Row $k 'window ms' $a.window; Row $k 'painted ms' $a.painted; Row $k 'shell ms' $a.shell; Close-App $a }
}
for ($i = 0; $i -lt 3; $i++) {
    foreach ($k in $apps.Keys) {
        $a = Open-App $apps[$k]; Show-Terminal; Start-Sleep 8; $p = $a.p; $p.Refresh(); $cpu = $p.TotalProcessorTime.TotalMilliseconds
        Start-Sleep 10; $p.Refresh(); Test-Front $k
        Row $k 'idle cpu ms per s' (($p.TotalProcessorTime.TotalMilliseconds - $cpu) / 10)
        Row $k 'idle working set MB' ($p.WorkingSet64 / 1MB); Row $k 'idle private MB' ($p.PrivateMemorySize64 / 1MB)
        if ($i -eq 0) { Shot "idle-$k"; "$k $($a.size)" | Add-Content "$Out\sizes.txt" }
        Close-App $a
    }
}
for ($i = 0; $i -lt $Loads; $i++) {
    foreach ($k in $(if ($i % 2) { 'Blood', 'Rust' } else { 'Rust', 'Blood' })) {
        $a = Open-App $apps[$k] $files; Show-Terminal; Start-Sleep 5; $a.p.Refresh(); $cpu = $a.p.TotalProcessorTime.TotalMilliseconds
        [IO.File]::WriteAllText("$($a.run).go", '')
        if ($i -eq 0) { Start-Sleep -Milliseconds 700; Shot "loading-$k" }; Test-Front $k
        if (-not (Wait-File "$($a.run).done" 120)) { Shot "slow-$k$i"; Row $k 'load not finished' 1; Close-App $a; continue }
        Start-Sleep 1; $a.p.Refresh()
        if ($i -eq 0) { "$k loads at $([IO.File]::ReadAllText("$($a.run).grid"))" | Add-Content "$Out\sizes.txt" }
        foreach ($t in [IO.File]::ReadAllLines("$($a.run).times")) { $w = $t -split ' '; Row $k "$($w[0]) ms" ([double]$w[1]) }
        Row $k 'load cpu ms' ($a.p.TotalProcessorTime.TotalMilliseconds - $cpu); Row $k 'after load private MB' ($a.p.PrivateMemorySize64 / 1MB)
        if ($i -eq 0) { Shot "loaded-$k" }
        Close-App $a
    }
}
$rows | Export-Csv -NoTypeInformation "$Out\rows.csv"
Get-Content "$Out\sizes.txt"
foreach ($g in ($rows | Group-Object what)) {
    foreach ($k in $apps.Keys) {
        $v = @($g.Group | Where-Object app -eq $k | ForEach-Object value | Sort-Object); if (-not $v) { continue }
        $m = if ($v.Count % 2) { $v[($v.Count - 1) / 2] } else { ($v[$v.Count / 2 - 1] + $v[$v.Count / 2]) / 2 }
        'RESULT {0,-24} {1,-6} median {2,9:n1}  min {3,9:n1}  max {4,9:n1}  n {5}' -f $g.Name, $k, $m, $v[0], $v[-1], $v.Count
    }
}
Remove-Item -Recurse $files
