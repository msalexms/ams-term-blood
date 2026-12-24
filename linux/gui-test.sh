#!/usr/bin/env bash
# Drives the real window on a virtual screen, with a throwaway profile. About a minute.
#   linux/gui-test.sh ./ams-term SHOTS
# Needs xvfb, openbox, xdotool, imagemagick and a Vulkan driver (mesa-vulkan-drivers has one that needs no card).
set -u
exe=$(realpath "$1"); shots=$(realpath -m "$2"); mkdir -p "$shots"
root=$(mktemp -d); mkdir -p "$root/home" "$root/run"; chmod 700 "$root/run"
failed=0
unset WAYLAND_DISPLAY
export DISPLAY=:97 HOME=$root/home XDG_CONFIG_HOME=$root/home/.config XDG_DATA_HOME=$root/home/.local/share XDG_RUNTIME_DIR=$root/run SHELL=/bin/bash
Xvfb $DISPLAY -screen 0 1280x800x24 >/dev/null 2>&1 & xvfb=$!
sleep 1; openbox >/dev/null 2>&1 & wm=$!
trap 'kill $app $wm $xvfb 2>/dev/null' EXIT
app=
check() { # NAME COMMAND... : up to ten seconds
  local name=$1; shift
  for _ in $(seq 40); do if "$@" >/dev/null 2>&1; then echo "ok    $name"; return; fi; sleep .25; done
  echo "FAIL  $name"; failed=$((failed + 1)); shot "fail$failed"
}
shot() { import -window root "$shots/$1.png" || true; }
keys() { xdotool key --clearmodifiers --delay 60 "$@"; sleep .4; }
typed() { xdotool type --delay 25 -- "$1"; sleep .3; }
palette() { keys ctrl+k; typed "$1"; keys Return; }
start() {
  (cd "$HOME" && exec "$exe") >"$shots/app.log" 2>&1 & app=$!
  check "$1" xdotool search --onlyvisible --pid $app
  sleep 2; xdotool search --onlyvisible --pid $app windowfocus --sync 2>/dev/null
}

start 'the window opens'
shot start
keys Escape; keys Escape
typed 'echo typed > ~/typed.txt'; keys Return
check 'the shell runs what is typed' grep -q typed "$HOME/typed.txt"
keys ctrl+t; typed 'tty > ~/second.txt'; keys Return
check 'a second tab' test -s "$HOME/second.txt"
palette 'Split Right'; typed 'tty > ~/third.txt'; keys Return
check 'a split' test -s "$HOME/third.txt"
check 'each with its own terminal' sh -c '! cmp -s ~/second.txt ~/third.txt'
shot split
keys ctrl+k; shot palette; keys Escape
keys ctrl+comma; shot settings; keys Escape; keys Escape
check 'it is still running' kill -0 $app
find "$HOME" -type f | sed "s|$HOME|~|" > "$shots/files.txt"
[ $failed = 0 ] && echo 'all passed' || { echo "$failed check(s) failed"; tail -30 "$shots/app.log"; exit 1; }
