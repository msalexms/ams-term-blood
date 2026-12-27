# What the tests of the window share: the keyboard, the pictures and the checks. $app is the program.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("kernel32.dll")] public static extern bool SetConsoleCtrlHandler(IntPtr h, bool ignore);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
  [DllImport("user32.dll", EntryPoint="GetWindowLongPtrW")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how);
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int n);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
}
"@

# Ctrl+C reaches the programs of the terminals also when this was started by one that ignores it.
[void][Win]::SetConsoleCtrlHandler([IntPtr]::Zero, $false)
$script:failed = 0
function Check([string]$what, [scriptblock]$ok) {
    for ($i = 0; $i -lt 60; $i++) { $now = try { & $ok } catch [IO.IOException] { $false }  # A file still being written.
        if ($now) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 150 }
    Write-Host "FAIL  $what" -ForegroundColor Red; $script:failed++
    if ($Shots) { Shot "fail$($script:failed)"; Copy-Item "$config\*.toml" $Shots }
}
function Shot([string]$name, [IntPtr]$h = $app.MainWindowHandle) {
    if (-not $Shots) { return }
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($h, [ref]$r)
    $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
    $dc = $g.GetHdc(); [void][Win]::PrintWindow($h, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
    $b.Save("$Shots\$name.png"); $b.Dispose()
}
function Focus {
    $app.Refresh(); $h = $app.MainWindowHandle
    if ([Win]::GetForegroundWindow() -ne $h) {
        [Win]::keybd_event(0x12, 0, 0, [IntPtr]::Zero); [void][Win]::SetForegroundWindow($h); [Win]::keybd_event(0x12, 0, 2, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 300
    }
    if ([Win]::GetForegroundWindow() -ne $h) { throw 'the test window lost focus; stopped without typing' }
}
function Keys([string]$text) { Focus; [Windows.Forms.SendKeys]::SendWait($text); Start-Sleep -Milliseconds 700 }
# Writes over the field with the focus, and in the next one after a Tab.
function Fill([string]$text) { Keys '{END}{BACKSPACE 60}'; if ($text) { Keys ($text -replace '([+^%~(){}\[\]])', '{$1}') } }
# Presses a button of the mouse at a place of the window, counted as in its pictures.
function Click([int]$x, [int]$y, [string]$button = 'left', [switch]$Shift) {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    [void][Win]::SetCursorPos($r.L + $x, $r.T + $y); Start-Sleep -Milliseconds 150
    $down = @{ left = 2; right = 8; middle = 32 }[$button]
    if ($Shift) { [Win]::keybd_event(0x10, 0, 0, [IntPtr]::Zero) }
    [Win]::mouse_event($down, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60; [Win]::mouse_event($down * 2, 0, 0, 0, [IntPtr]::Zero)
    if ($Shift) { Start-Sleep -Milliseconds 60; [Win]::keybd_event(0x10, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 500
}
# In points of the window, whatever the scale of the screen.
function Press([int]$x, [int]$y) { $k = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96; Click ([int]($x * $k)) ([int]($y * $k)) }
# Two quick clicks, and only the pointer.
function Double([int]$x, [int]$y) {
    Click $x $y; Start-Sleep -Milliseconds 300
    foreach ($i in 1..2) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60 }
    Start-Sleep -Milliseconds 400
}
function Hover([int]$x, [int]$y) {
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    foreach ($i in 1, 0) { [void][Win]::SetCursorPos($r.L + $x + $i, $r.T + $y); Start-Sleep -Milliseconds 300 }
}

# Turns the wheel over a place, a step upwards or downwards.
function Wheel([int]$x, [int]$y, [int]$steps, [switch]$Ctrl) {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    [void][Win]::SetCursorPos($r.L + $x, $r.T + $y); Start-Sleep -Milliseconds 200
    if ($Ctrl) { [Win]::keybd_event(0x11, 0, 0, [IntPtr]::Zero) }
    for ($i = 0; $i -lt [math]::Abs($steps); $i++) { [Win]::mouse_event(0x800, 0, 0, [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]([math]::Sign($steps) * 120)), 0), [IntPtr]::Zero); Start-Sleep -Milliseconds 150 }
    if ($Ctrl) { [Win]::keybd_event(0x11, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 400
}
# Goes from a place to another with the left button down.
function Drag([int]$x, [int]$y, [int]$toX, [int]$toY) {
    Focus
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    [void][Win]::SetCursorPos($r.L + $x, $r.T + $y); Start-Sleep -Milliseconds 100; [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero)
    for ($i = 1; $i -le 8; $i++) { Start-Sleep -Milliseconds 40; [void][Win]::SetCursorPos($r.L + $x + ($toX - $x) * $i / 8, $r.T + $y + ($toY - $y) * $i / 8) }
    Start-Sleep -Milliseconds 100; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 400
}
function Palette([string]$command) {
    Focus
    foreach ($k in 0x11, 0x4B) { [Win]::keybd_event($k, 0, 0, [IntPtr]::Zero) }
    foreach ($k in 0x4B, 0x11) { [Win]::keybd_event($k, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 600
    Keys $command; Keys '{ENTER}'
}
function Read-Config([string]$name) { if (Test-Path "$config\$name") { [IO.File]::ReadAllText("$config\$name") } else { '' } }
function Title { $app.Refresh(); $app.MainWindowTitle }
function Child([string]$name) { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='$name'").Count -gt 0 }
# Writes `$path` in the window of the system that asks for a file, once it is in front.
function Answer-Dialog([string]$path, [switch]$Folder) {
    for ($i = 0; $i -lt 60; $i++) {
        $h = [Win]::GetForegroundWindow(); $class = New-Object Text.StringBuilder 64; $owner = 0
        [void][Win]::GetClassNameW($h, $class, 64); [void][Win]::GetWindowThreadProcessId($h, [ref]$owner)
        if ($owner -eq $app.Id -and "$class" -eq '#32770') {
            Start-Sleep -Milliseconds 700
            [Windows.Forms.SendKeys]::SendWait('^a' + ($path -replace '([+^%~(){}\[\]])', '{$1}'))
            Start-Sleep -Milliseconds 700
            if ($Shots) { Shot 'dialog' $h }
            # For a folder, Enter only goes into it: its button is the one that chooses.
            [Windows.Forms.SendKeys]::SendWait($(if ($Folder) { '{TAB}{ENTER}' } else { '{ENTER}' }))
            # Slow to open, it can lose the first keys: it is answered again until it closes.
            for ($w = 0; $w -lt 15 -and [Win]::GetForegroundWindow() -eq $h; $w++) { Start-Sleep -Milliseconds 200 }
            if ([Win]::GetForegroundWindow() -eq $app.MainWindowHandle) { return }
            if ($Shots) { Shot 'dialog-after' ([Win]::GetForegroundWindow()) }
            if ([Win]::GetForegroundWindow() -ne $h) { [Windows.Forms.SendKeys]::SendWait('{ENTER}'); Start-Sleep -Milliseconds 400 }
            continue
        }
        Start-Sleep -Milliseconds 150
    }
    Write-Host '      the window to choose a file did not come to the front'
}
# Drags a file with the mouse, as from the Explorer, and lets it go at a place of the window. What
# is dragged is a small window of another process in the corner of the screen.
function Drop-File([string]$path, [int]$x, [int]$y) {
    $source = "Add-Type -AssemblyName System.Windows.Forms, System.Drawing; `$f = New-Object Windows.Forms.Form -Property @{ FormBorderStyle = 'None'; TopMost = `$true; ShowInTaskbar = `$false; StartPosition = 'Manual'; Left = 0; Top = 0; Width = 60; Height = 60; BackColor = 'Orange' }; `$f.Add_MouseDown({ `$d = New-Object Windows.Forms.DataObject; `$l = New-Object Collections.Specialized.StringCollection; [void]`$l.Add('$($path.Replace("'", "''"))'); `$d.SetFileDropList(`$l); [void]`$f.DoDragDrop(`$d, 'Copy'); `$f.Close() }); [void]`$f.ShowDialog()"
    $from = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-EncodedCommand', ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($source)))
    try {
        Start-Sleep -Seconds 3
        $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
        [void][Win]::SetCursorPos(30, 30); Start-Sleep -Milliseconds 200
        [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 300
        # A drag starts when the mouse moves.
        for ($i = 1; $i -le 10; $i++) { [void][Win]::SetCursorPos(30 + ($r.L + $x - 30) * $i / 10, 30 + ($r.T + $y - 30) * $i / 10); [Win]::mouse_event(1, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60 }
        Start-Sleep -Milliseconds 300
    } finally { [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero) }
    Start-Sleep -Seconds 1
    if (-not $from.HasExited) { Stop-Process -Id $from.Id -Force }
}
