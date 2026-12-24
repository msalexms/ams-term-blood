"""Writes app/pixel_art.blood from the icon sheets of the Rust ams-term:
    python tools/pixel-art.py <folder with icons_atlas_*.rgba>
A sheet has 44 icons of plain RGBA one after another, and the first is the logo, which isn't used.
Each set is kept as base64 of zlib: its 43 icons of 16 pixels and then those of 32."""
import base64
import pathlib
import sys
import zlib

SETS = ["", "iso_beos_", "indie_aseprite_", "pc98_hardware_", "crt_dither_", "anomaly_editorial_"]


def sheet(folder, name, side):
    one = side * side * 4
    data = bytearray((folder / f"icons_atlas_{name}{side}.rgba").read_bytes())
    assert len(data) == 44 * one
    for i in range(0, len(data), 4):  # The colour of what isn't seen only takes room.
        if data[i + 3] == 0:
            data[i:i + 3] = b"\0\0\0"
    return bytes(data[one:])


def main():
    folder = pathlib.Path(sys.argv[1])
    out = ["/// The pixel icons of the Rust ams-term. Written by tools/pixel-art.py: don't edit it.", "namespace amsterm", ""]
    for n, name in enumerate(SETS):
        raw = sheet(folder, name, 16) + sheet(folder, name, 32)
        packed = zlib.compress(raw, 9)
        assert zlib.decompress(packed) == raw
        out += [f'priv const BT_ART_{n}: str = "{base64.b64encode(packed).decode()}"', ""]
    target = pathlib.Path(__file__).resolve().parent.parent / "app" / "pixel_art.blood"
    target.write_text("\n".join(out), encoding="ascii", newline="\n")
    print(target.stat().st_size)


main()
