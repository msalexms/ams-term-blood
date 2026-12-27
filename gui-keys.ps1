# Drives the real window: it starts as the Rust ams-term was left, with its look and its shortcuts.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-keys.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home\docs", "$root\home\Desktop", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Open-App {
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $script:app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 2
}
function Shells([string]$name) { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='$name'").Count }
function Lines([string]$file) { if (Test-Path $file) { @(Get-Content $file).Count } else { 0 } }
function Text([string]$file) { if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { '' } }
function Tabs { if (Test-Path "$config\tabs.txt") { [IO.File]::ReadAllText("$config\tabs.txt") } else { '' } }

# The clipboard is given back at the end; with something that isn't text in it, it is not used.
$clip = [Windows.Forms.Clipboard]::GetText()
$useClip = $clip -or -not [Windows.Forms.Clipboard]::GetDataObject().GetFormats().Count

try {
    $rust = "$root\appdata\amstech\ams-term\config"
    New-Item -ItemType Directory -Force $rust | Out-Null
    [IO.File]::WriteAllText("$rust\settings.toml", "theme = `"gruvbox_retro`"`nfont_size = 15.0`nbackdrop_style = `"ember`"`ndock_mode = `"top`"`nexplorer_density = `"comfortable`"`n[keybindings]`n`"tab.duplicate`" = `"F4`"`n`"tab.9`" = `"`"`n")
    [IO.File]::WriteAllText("$root\home\notes.txt", "one`n")
    Open-App
    Keys '^t'; Start-Sleep 2
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    if ($Shots) { Shot 'keys-look' }
    Keys '^k'; Keys 'New Tab: Command'; Keys '{ENTER}'
    Check 'Ctrl+K opens the commands' { (Shells 'cmd.exe') -eq 1 }
    Keys '{F4}'
    Check 'a shortcut changed in the Rust program works here' { (Shells 'cmd.exe') -eq 2 }
    Keys '^w'
    Check 'Ctrl+W closes the terminal' { (Shells 'cmd.exe') -eq 1 }
    $before = Shells 'powershell.exe'
    Keys '^t'
    Check 'Ctrl+T opens a tab' { (Shells 'powershell.exe') -eq $before + 1 }
    Keys '^w'; Keys '^+h'
    if ($Shots) { Shot 'keys-home' }
    Keys '{ESC}'
    if ($useClip) {
        [Windows.Forms.Clipboard]::SetText('echo pasted>pasted.txt')
        Palette 'New Tab: Command'; Start-Sleep -Seconds 1
        Keys '^v'; Keys '{ENTER}'
        Check 'Ctrl+V pastes' { Test-Path "$root\home\pasted.txt" }
        Keys 'cls & echo copiedword{ENTER}'
        Click (350 * $s) (99 * $s); Start-Sleep -Milliseconds 700
        foreach ($n in 1, 2) { [Win]::mouse_event(2, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 40; [Win]::mouse_event(4, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 80 }
        Start-Sleep -Milliseconds 300
        if ($Shots) { Shot 'keys-selected' }
        Keys '^c'
        Check 'Ctrl+C copies what is selected' { [Windows.Forms.Clipboard]::GetText().Trim() -eq 'copiedword' }
        Keys 'ping -n 60 127.0.0.1 >nul{ENTER}'; Keys '^c'; Keys 'echo back>back.txt{ENTER}'
        Check 'and with nothing selected it stops the program' { Test-Path "$root\home\back.txt" }
    } else { Write-Host 'skip  copying and pasting: the clipboard has something that is not text' }
    Keys '^+j'
    Check 'the first change keeps all that came from the Rust program' {
        $c = Read-Config 'config.toml'
        $c -match 'theme = "AMS Gruvbox' -and $c -match 'backdrop = "ember"' -and $c -match 'dock = "rail"' -and $c -match 'files_roomy = true' -and $c -match 'f4 = "duplicate_tab"'
    }
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1
    $before = Shells 'cmd.exe'
    Palette 'Layout: Grid'; Start-Sleep -Seconds 1
    if ($Shots) { Shot 'keys-grid'; Copy-Item "$config\tabs.txt" $Shots }
    Check 'four terminals in a grid' { (Shells 'cmd.exe') -eq $before + 3 -and (Tabs) -match "[hv]:500[^`n]*[hv]:500[^`n]*[hv]:500" }
    Check 'the window is still there' { -not $app.HasExited }
}
finally {
    if ($clip) { [Windows.Forms.Clipboard]::SetText($clip) }
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-keys: all passed'
