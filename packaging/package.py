"""Makes what users download, and publishes it.

    python package.py pack [--out DIR] [--programs DIR]   the installer on Windows, the .tar.gz on Linux
    python package.py publish [--out DIR]                 a release with both, on the public repository

`pack` builds the programs unless --programs says where they already are. The version is the one in
app/args.blood and its notes are its section of CHANGELOG.md. `publish` needs `gh` with a session.
Windows needs Inno Setup 6 (winget install JRSoftware.InnoSetup) and Linux needs patchelf.
"""
import argparse
import hashlib
import io
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOP = os.path.dirname(HERE)
ROOT = os.environ.get("BLOOD_PORT_ROOT") or os.path.expanduser("~/blood-port")
REPOSITORY = "msalexms/ams-term-blood"
WINDOWS = os.name == "nt"
PROGRAMS = [name + (".exe" if WINDOWS else "") for name in ("ams-term", "ams-term-ssh", "ams-term-mcp", "ams-term-edit")]


def read(path):
    with open(path, encoding="utf8") as f:
        return f.read()


def version():
    return re.search(r'VERSION_TRIPLE: str = "([^"]+)"', read(os.path.join(TOP, "app", "args.blood"))).group(1)


def notes(wanted):
    found = re.search(rf"^## {re.escape(wanted)}\b[^\n]*\n(.*?)(?=^## |\Z)", read(os.path.join(TOP, "CHANGELOG.md")), re.M | re.S)
    if not found:
        sys.exit(f"CHANGELOG.md has no section for {wanted}")
    return found.group(1).strip() + "\n"


def names(wanted):
    return f"ams-term-blood-{wanted}-setup-x64.exe", f"ams-term-blood-{wanted}-linux-x86_64.tar.gz"


def check(folder, wanted):
    """The programs are this version and don't tell where they were built."""
    for name in PROGRAMS:
        with open(os.path.join(folder, name), "rb") as f:
            data = f.read().lower()
        home = os.path.expanduser("~").lower()
        for place in {home, home.replace("\\", "/")}:
            if place.encode() in data or place.encode("utf-16le") in data:
                sys.exit(f"{name} has the path of your home folder inside")
    said = subprocess.run([os.path.join(folder, PROGRAMS[0]), "--version"], capture_output=True, text=True).stdout.strip()
    if not said.endswith(" " + wanted):
        sys.exit(f"the program says that it is {said!r}, not {wanted}")


def licenses(folder):
    os.makedirs(folder)
    blood = os.path.join(ROOT, "blood")
    for source, name in [(os.path.join(TOP, "app", "LICENSE-blood"), "blood-LICENSE.txt"),
                         (os.path.join(blood, "THIRD-PARTY-NOTICES.md"), "blood-THIRD-PARTY-NOTICES.md"),
                         (os.path.join(blood, "UNICODE-LICENSE.txt"), "UNICODE-LICENSE.txt"),
                         (os.path.join(HERE, "licenses", "OpenMono-OFL.txt"), "OpenMono-OFL.txt"),
                         (os.path.join(HERE, "licenses", "ams-term-Oblique.txt"), "ams-term-Oblique.txt"),
                         (os.path.join(HERE, "licenses", "ams-term-MIT.txt"), "ams-term-MIT.txt")]:
        shutil.copyfile(source, os.path.join(folder, name))
    if not WINDOWS:
        shutil.copyfile(os.path.join(HERE, "licenses", "wgpu-native-MIT.txt"), os.path.join(folder, "wgpu-native-MIT.txt"))


def pack_windows(programs, stage, out, wanted):
    places = [os.path.join(os.environ.get(v, ""), *rest) for v, rest in
              [("LOCALAPPDATA", ("Programs", "Inno Setup 6")), ("ProgramFiles(x86)", ("Inno Setup 6",)), ("ProgramFiles", ("Inno Setup 6",))]]
    compiler = next((p for p in (os.path.join(d, "ISCC.exe") for d in places) if os.path.exists(p)), None) or shutil.which("iscc")
    if not compiler:
        sys.exit("Inno Setup 6 was not found")
    target = names(wanted)[0]
    subprocess.run([compiler, "/Qp", f"/DVersion={wanted}", f"/DPrograms={programs}", f"/DLicenses={os.path.join(stage, 'licenses')}",
                    f"/O{out}", f"/F{target[:-4]}", os.path.join(HERE, "ams-term-blood.iss")], check=True)
    return os.path.join(out, target)


def pack_linux(programs, stage, out, wanted):
    for name in PROGRAMS:
        shutil.copy(os.path.join(programs, name), stage)
    # Hardly any distribution has it, so it goes with the program, that looks for it beside.
    shutil.copy("/usr/local/lib/libwgpu_native.so", stage)
    subprocess.run(["patchelf", "--set-rpath", "$ORIGIN", os.path.join(stage, "ams-term")], check=True)
    shutil.copy(os.path.join(TOP, "assets", "OpenMono-Regular.ttf"), stage)
    shutil.copy(os.path.join(TOP, "assets", "ams-term-oblique.ttf"), stage)
    for name in ("install.sh", "ams-term-blood.svg"):
        shutil.copy(os.path.join(TOP, "linux", name), stage)
    target = names(wanted)[1]
    path = os.path.join(out, target)

    def plain(entry):
        entry.uid = entry.gid = 0
        entry.uname = entry.gname = ""
        entry.mode = 0o755 if entry.isdir() or entry.mode & 0o100 else 0o644
        return entry
    with tarfile.open(path, "w:gz") as tar:
        tar.add(stage, arcname=f"ams-term-blood-{wanted}", filter=plain)
    return path


def pack(out, programs):
    wanted = version()
    notes(wanted)
    os.makedirs(out, exist_ok=True)
    with tempfile.TemporaryDirectory() as temporary:
        if not programs:
            programs = os.path.join(temporary, "programs")
            subprocess.run([sys.executable, "-I", os.path.join(TOP, "build.py"), "build", "--out", programs], check=True)
        programs = os.path.abspath(programs)
        check(programs, wanted)
        stage = os.path.join(temporary, "stage")
        os.makedirs(stage)
        licenses(os.path.join(stage, "licenses"))
        path = (pack_windows if WINDOWS else pack_linux)(programs, stage, out, wanted)
    print(f"{path}  {os.path.getsize(path) / 1e6:.1f} MB")


def publish(out):
    wanted = version()
    files = [os.path.join(out, name) for name in names(wanted)]
    for path in files:
        if not os.path.exists(path):
            sys.exit(f"{path} is missing: `pack` makes it on its own system")
    sums = os.path.join(out, "SHA256SUMS")
    with open(sums, "w", encoding="ascii", newline="\n") as f:
        for path in files:
            with open(path, "rb") as data:
                f.write(f"{hashlib.sha256(data.read()).hexdigest()}  {os.path.basename(path)}\n")
    text = os.path.join(out, "notes.md")
    with io.open(text, "w", encoding="utf8", newline="\n") as f:
        f.write(notes(wanted))
    # `gh` refuses a version that is already published.
    subprocess.run(["gh", "release", "create", f"v{wanted}", "-R", REPOSITORY, "--title", f"ams-term (Blood) {wanted}, made with Blood 0.0.26",
                    "--notes-file", text, *files, sums], check=True)


def main():
    options = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    options.add_argument("what", choices=["pack", "publish"])
    options.add_argument("--out", default=os.path.join(TOP, "dist"))
    options.add_argument("--programs", help="a folder with the programs already built")
    args = options.parse_args()
    out = os.path.abspath(args.out)
    if args.what == "pack":
        pack(out, args.programs)
    else:
        publish(out)


main()
