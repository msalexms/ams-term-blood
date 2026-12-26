#!/usr/bin/env bash
# Installs ams-term (Blood) for the current user, with its entry in the menu.
# It has its own folder and name, so it can be beside the Rust ams-term. No administrator rights needed.
#   ./install.sh [FOLDER WITH THE PROGRAMS]     by default this folder, or the one of build.py
#   ./install.sh --uninstall                    settings stay
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
dir=$HOME/.local/lib/ams-term-blood
link=$HOME/.local/bin/ams-term-blood
entry=$data/applications/ams-term-blood.desktop
icon=$data/icons/hicolor/scalable/apps/ams-term-blood.svg
programs="ams-term ams-term-ssh ams-term-mcp ams-term-edit"

if [ "${1:-}" = --uninstall ]; then
  for name in $programs libwgpu_native.so OpenMono-Regular.ttf ams-term-oblique.ttf; do rm -f "$dir/$name"; done
  rmdir "$dir" 2>/dev/null || true
  [ -L "$link" ] && rm "$link"
  rm -f "$entry" "$icon"
  echo 'ams-term (Blood) removed.'
  exit
fi

from=${1:-$here}
[ -n "${1:-}" ] || [ -x "$from/ams-term" ] || from=$here/..
for name in $programs; do [ -x "$from/$name" ] || { echo "Not found: $from/$name. Run build.py first." >&2; exit 1; }; done
mkdir -p "$dir" "$(dirname "$link")" "$(dirname "$entry")" "$(dirname "$icon")"
for name in $programs; do install -m 755 "$from/$name" "$dir/$name"; done
# The published package has its own.
[ -e "$from/libwgpu_native.so" ] && install -m 644 "$from/libwgpu_native.so" "$dir/"
[ -e "$from/OpenMono-Regular.ttf" ] && install -m 644 "$from/OpenMono-Regular.ttf" "$dir/"
[ -e "$from/ams-term-oblique.ttf" ] && install -m 644 "$from/ams-term-oblique.ttf" "$dir/"
install -m 644 "$here/ams-term-blood.svg" "$icon"
if [ ! -e "$link" ] || [ -L "$link" ]; then ln -sfn "$dir/ams-term" "$link"; fi
cat > "$entry" <<EOF
[Desktop Entry]
Type=Application
Name=ams-term (Blood)
Comment=Terminal and SSH sessions
Exec="$dir/ams-term"
Icon=ams-term-blood
Categories=System;TerminalEmulator;
Terminal=false
EOF
echo "Installed to $dir"
missing=$(ldd "$dir/ams-term" 2>/dev/null | sed -n 's/^\s*\(\S*\) => not found.*/\1/p')
if [ -n "$missing" ]; then
  echo "These libraries are missing; install them with your package manager:" $missing >&2
  exit 1
fi
