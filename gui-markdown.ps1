# Drives the real window with a Markdown file: it opens as it looks, its boxes are ticked, its links are
# followed, and its text is one key away.
# Uses a throwaway profile. Leave the keyboard alone while it runs (less than a minute).
#   powershell -ExecutionPolicy Bypass -File gui-markdown.ps1
param([string]$Exe = "$PSScriptRoot\ams-term.exe", [string]$Shots)
$ErrorActionPreference = 'Stop'
$Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\gui-lib.ps1"

$root = Join-Path $env:TEMP ("ams-term-gui-" + [guid]::NewGuid().ToString('N'))
$config = "$root\appdata\ams-term-blood"
New-Item -ItemType Directory -Force $config, "$root\home\docs", "$root\local" | Out-Null
[IO.File]::WriteAllText("$config\welcomed", "9.9.9`n1")
$old = @{ APPDATA = $env:APPDATA; USERPROFILE = $env:USERPROFILE; LOCALAPPDATA = $env:LOCALAPPDATA; SHELL = $env:SHELL }
function Text([string]$file) { if (Test-Path $file) { [IO.File]::ReadAllText($file) } else { '' } }
function Editors { @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($app.Id) AND Name='ams-term-edit.exe'").Count }
$readme = "$root\home\docs\readme.md"
$source = @'
- [ ] Tick this box
- [x] And this one is done

[Another file](../other%20one.md) and [the end](#the-end), with **bold**, *italic*, ***both***, `code`, ~~gone~~, <mark>marked</mark>, H<sub>2</sub>O and x<sup>2</sup>.

# The guide

> [!NOTE]
> Quotes have a bar of their colour.

| Name | How many | What for |
|:-----|:--------:|---------:|
| One | 1 | to **begin** |
| Two | 22 | to go on with a longer text that needs several lines in its cell |
| Three | 333 | to end |

```rust
/// Says hello.
fn main() { println!("hello, this is a line that is much longer than the room there is for it, so that it has to be moved to be read"); }
```

<details><summary>More about it</summary>

What was folded.

</details>

![The icon](icon.png)

1. First
2. Second
   - inside

---

## Long part

'@
1..60 | ForEach-Object { $source += "Paragraph $_ of the long part, with enough words in it to need more than one line in a narrow window.`n`n" }
$source += "## The end`n`nThat was all.`n"

try {
    [IO.File]::WriteAllText($readme, $source.Replace("`r`n", "`n"))
    [IO.File]::WriteAllText("$root\home\other one.md", "# Another file`n`nIt was opened from a link.`n")
    Copy-Item "$PSScriptRoot\assets\icon-256.png" "$root\home\docs\icon.png"
    $env:APPDATA = "$root\appdata"; $env:USERPROFILE = "$root\home"; $env:LOCALAPPDATA = "$root\local"; $env:SHELL = $null
    try { $app = Start-Process $Exe -ArgumentList '--cols', '100' -PassThru -WorkingDirectory "$root\home" }
    finally { foreach ($k in $old.Keys) { Set-Item "env:$k" $old[$k] } }
    for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; $app.Refresh(); if ($app.MainWindowHandle -ne 0) { break } }
    Start-Sleep -Seconds 3
    Keys '^t'; Start-Sleep 2
    Palette 'New Tab: Command'; Start-Sleep -Seconds 1
    $s = [Win]::GetDpiForWindow($app.MainWindowHandle) / 96
    function At([int]$x, [int]$y) { Click ([int]($x * $s)) ([int]($y * $s)) }

    Palette 'Edit Beside'; Answer-Dialog $readme; Start-Sleep -Seconds 2
    Check 'the file is open' { (Editors) -eq 1 }
    if ($Shots) { Shot 'rendered' }
    # The box is ticked in the editor too, where it can be undone.
    At 840 120; Start-Sleep -Milliseconds 700; if ($Shots) { Shot 'ticked' }
    Keys '^s'
    Check 'a click ticks the box in the file' { (Text $readme) -match '^- \[x\] Tick this box\n- \[x\] And' }
    Keys '^z'; Start-Sleep -Milliseconds 400; Keys '^s'
    Check 'and Ctrl+Z clears it' { (Text $readme) -match '^- \[ \] Tick this box\n- \[x\] And' }
    # Selecting, with the mouse and the keys.
    Set-Clipboard 'none'; Double ([int](894 * $s)) ([int](144 * $s)); Keys '^c'
    Check 'two clicks take a word' { (Get-Clipboard) -eq 'this' }
    Drag ([int](851 * $s)) ([int](120 * $s)) ([int](902 * $s)) ([int](144 * $s)); if ($Shots) { Shot 'selected' }; Keys '^c'
    Check 'dragging selects from one paragraph to another' { (Get-Clipboard -Raw) -match '^Tick this box\r?\nAnd this$' }
    Keys '^a'; Keys '^c'
    Check 'Ctrl+A takes all of it' { (Get-Clipboard -Raw) -match '^Tick this box' -and (Get-Clipboard -Raw) -match 'That was all\.$' }
    Hover ([int](953 * $s)) ([int](175 * $s)); if ($Shots) { Shot 'link' }
    At 953 175; Start-Sleep -Milliseconds 500; if ($Shots) { Shot 'end' }
    Keys '{HOME}'; Keys '{PGDN}'; Start-Sleep 1; if ($Shots) { Shot 'page-2' }
    Keys '{HOME}'; Wheel ([int](1000 * $s)) ([int](300 * $s)) -5
    Hover ([int](900 * $s)) ([int](186 * $s)); if ($Shots) { Shot 'code' }
    Set-Clipboard 'none'; At 1200 182
    Check 'the button of a piece of code copies it' { (Get-Clipboard -Raw) -match '^/// Says hello\.\r?\nfn main' }
    At 894 243; if ($Shots) { Start-Sleep 1; Shot 'unfolded' }
    # The text, at the same place, and back.
    Keys '^+v'; if ($Shots) { Start-Sleep 1; Shot 'text' }
    Keys '^{HOME}'; Keys 'x'; Keys '^+v'; Start-Sleep 1; if ($Shots) { Shot 'unsaved' }
    Check 'what is not saved is rendered as well' { ((Get-ChildItem "$root\local\ams-term-blood" -Filter 'mirror-*' | ForEach-Object { Text $_.FullName }) -join '') -match '^\d+\nx- \[ \] Tick' }
    Keys '^z'; Start-Sleep -Milliseconds 500; Keys '{HOME}'
    At 861 175; Start-Sleep -Seconds 2; if ($Shots) { Shot 'other' }
    Check 'a link opens the file beside it' { (Editors) -eq 2 }
    Keys '^w'; Start-Sleep 1
    # The text and how it looks, side by side.
    At 1195 64; if ($Shots) { Shot 'menu' }; Keys '{DOWN 2}{ENTER}'; Start-Sleep -Seconds 2
    Check 'the text and its look go side by side' { (Editors) -eq 2 }
    Palette 'Focus Left'; Keys '^{HOME}'; Keys 'Live '; Start-Sleep -Milliseconds 600; if ($Shots) { Shot 'side' }
    Keys '^z'
    Palette 'Open Markdown Rendered'; if ($Shots) { Shot 'setting' }; Keys '{ESC}'
    Check 'the window is still there' { -not $app.HasExited }
}
finally {
    if ($app -and -not $app.HasExited) { Stop-Process -Id $app.Id -Force }
    Start-Sleep -Seconds 1
    Remove-Item -Recurse -Force $root -ErrorAction SilentlyContinue
}
if ($script:failed) { Write-Host "$script:failed check(s) failed" -ForegroundColor Red; exit 1 }
Write-Host 'gui-markdown: all passed'
