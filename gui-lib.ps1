# What the tests of the window share: the keyboard, the pictures and the checks. $app is the program.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte sc, uint f, IntPtr e);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
}
"@

$script:failed = 0
function Check([string]$what, [scriptblock]$ok) {
    for ($i = 0; $i -lt 40; $i++) { if (& $ok) { Write-Host "ok    $what"; return }; Start-Sleep -Milliseconds 150 }
    Write-Host "FAIL  $what" -ForegroundColor Red; $script:failed++
    if ($Shots) { Shot "fail$($script:failed)"; Copy-Item "$config\*.toml" $Shots }
}
function Shot([string]$name) {
    $r = New-Object Win+RECT; [void][Win]::GetWindowRect($app.MainWindowHandle, [ref]$r)
    $b = New-Object Drawing.Bitmap ($r.R - $r.L), ($r.B - $r.T); $g = [Drawing.Graphics]::FromImage($b)
    $dc = $g.GetHdc(); [void][Win]::PrintWindow($app.MainWindowHandle, $dc, 2); $g.ReleaseHdc($dc); $g.Dispose()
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
function Palette([string]$command) {
    Focus
    foreach ($k in 0x11, 0x10, 0x50) { [Win]::keybd_event($k, 0, 0, [IntPtr]::Zero) }
    foreach ($k in 0x50, 0x10, 0x11) { [Win]::keybd_event($k, 0, 2, [IntPtr]::Zero) }
    Start-Sleep -Milliseconds 600
    Keys $command; Keys '{ENTER}'
}
function Read-Config([string]$name) { if (Test-Path "$config\$name") { [IO.File]::ReadAllText("$config\$name") } else { '' } }
function Title { $app.Refresh(); $app.MainWindowTitle }
function Child([string]$name) { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='$name'").Count -gt 0 }
