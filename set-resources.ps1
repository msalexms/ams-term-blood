# Puts inside a built .exe its icon (resource 1) and what Windows shows in its properties: Blood
# 0.0.19 has no way to do it.
#   set-resources.ps1 -Exe ams-term.exe -Icon icon.ico -About 'What it is' -Version 1.2.3
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Icon,
    [Parameter(Mandatory)][string]$About, [Parameter(Mandatory)][version]$Version)
$ErrorActionPreference = 'Stop'
Add-Type -Namespace Native -Name Res -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern IntPtr BeginUpdateResource(string file, bool deleteOld);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool UpdateResource(IntPtr h, IntPtr type, IntPtr name, ushort lang, byte[] data, uint size);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool EndUpdateResource(IntPtr h, bool discard);
'@
function Assert-Native($ok) { if (-not $ok) { throw (New-Object ComponentModel.Win32Exception ([Runtime.InteropServices.Marshal]::GetLastWin32Error())) } }
$ico = [IO.File]::ReadAllBytes((Resolve-Path $Icon).Path)
$count = [BitConverter]::ToUInt16($ico, 4)
$h = [Native.Res]::BeginUpdateResource((Resolve-Path $Exe).Path, $false)
Assert-Native ($h -ne [IntPtr]::Zero)
# The group is the .ico's own directory with each 4-byte file offset replaced by a 2-byte id.
$group = New-Object IO.MemoryStream
$group.Write($ico, 0, 6)
for ($i = 0; $i -lt $count; $i++) {
    $entry = 6 + 16 * $i
    $size = [BitConverter]::ToUInt32($ico, $entry + 8); $at = [BitConverter]::ToUInt32($ico, $entry + 12)
    $image = New-Object byte[] $size
    [Array]::Copy($ico, $at, $image, 0, $size)
    Assert-Native ([Native.Res]::UpdateResource($h, [IntPtr]3, [IntPtr]($i + 1), 0, $image, $size))
    $group.Write($ico, $entry, 12)
    $group.Write([BitConverter]::GetBytes([uint16]($i + 1)), 0, 2)
}
$bytes = $group.ToArray()
Assert-Native ([Native.Res]::UpdateResource($h, [IntPtr]14, [IntPtr]1, 0, $bytes, $bytes.Length))

# A block of VS_VERSIONINFO: its size, the size of its value, whether that is text, its name, its
# value and the blocks inside, each part on a multiple of 4 bytes.
function New-Block([string]$name, $value, [byte[][]]$inside = @()) {
    $out = New-Object IO.MemoryStream
    $text = $value -is [string]
    [byte[]]$data = @()
    if ($text) { $data = [Text.Encoding]::Unicode.GetBytes($value + [char]0) } elseif ($value.Length) { $data = $value }
    $length = if ($text) { $data.Length / 2 } else { $data.Length }
    $head = [BitConverter]::GetBytes([uint16]0) + [BitConverter]::GetBytes([uint16]$length) + [BitConverter]::GetBytes([uint16][int]$text)
    foreach ($part in @(, [byte[]]($head + [Text.Encoding]::Unicode.GetBytes($name + [char]0))) + @(, $data) + $inside) {
        while ($out.Length % 4) { $out.WriteByte(0) }
        $out.Write($part, 0, $part.Length)
    }
    $bytes = $out.ToArray()
    [BitConverter]::GetBytes([uint16]$bytes.Length).CopyTo($bytes, 0)
    , $bytes
}
$high = [uint32]($Version.Major * 65536 + $Version.Minor); $low = [uint32]([Math]::Max($Version.Build, 0) * 65536)
$fixed = [byte[]](@([uint32]4277077181, [uint32]65536, $high, $low, $high, $low, [uint32]63, [uint32]0, [uint32]0x40004, [uint32]1, [uint32]0, [uint32]0, [uint32]0) | ForEach-Object { [BitConverter]::GetBytes($_) })
$said = [ordered]@{ ProductName = 'ams-term'; FileDescription = $About; CompanyName = 'AmsTech'; ProductVersion = "$Version"; FileVersion = "$Version" }
[byte[][]]$strings = foreach ($key in $said.Keys) { , (New-Block $key $said[$key]) }
$table = New-Block '040904b0' ([byte[]]@()) $strings
$language = New-Block 'Translation' ([byte[]](9, 4, 0xB0, 4))
$bytes = New-Block 'VS_VERSION_INFO' $fixed @((New-Block 'StringFileInfo' ([byte[]]@()) @(, $table)), (New-Block 'VarFileInfo' ([byte[]]@()) @(, $language)))
Assert-Native ([Native.Res]::UpdateResource($h, [IntPtr]16, [IntPtr]1, 0x409, $bytes, $bytes.Length))
Assert-Native ([Native.Res]::EndUpdateResource($h, $false))
