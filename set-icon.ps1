# Puts an .ico inside a built .exe as its icon (resource 1): Blood 0.0.19 has no way to do it.
#   set-icon.ps1 -Exe ams-term.exe -Icon icon.ico
param([Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Icon)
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
Assert-Native ([Native.Res]::EndUpdateResource($h, $false))
