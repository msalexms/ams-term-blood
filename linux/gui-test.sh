#!/usr/bin/env bash
# Drives the real window on a virtual screen, with a throwaway profile. About a minute.
#   linux/gui-test.sh ./ams-term SHOTS
# Needs xvfb, openbox, xdotool, xclip, imagemagick, openssh-server and a Vulkan driver (mesa-vulkan-drivers has one that needs no card).
set -u
exe=$(realpath "$1"); shots=$(realpath -m "$2"); mkdir -p "$shots"
root=$(mktemp -d); mkdir -p "$root/home" "$root/run"; chmod 700 "$root/run"
failed=0
unset WAYLAND_DISPLAY
export DISPLAY=:97 HOME=$root/home XDG_CONFIG_HOME=$root/home/.config XDG_DATA_HOME=$root/home/.local/share XDG_RUNTIME_DIR=$root/run SHELL=/bin/bash
Xvfb $DISPLAY -screen 0 1280x800x24 >/dev/null 2>&1 & xvfb=$!
sleep 1; openbox >/dev/null 2>&1 & wm=$!
trap 'kill $app $sshd $wm $xvfb 2>/dev/null; rm -rf "$root"' EXIT
app= sshd=

# A server of this same user, with keys to throw away.
port=20222; server=$root/server; config=$XDG_CONFIG_HOME/ams-term; mkdir -p "$server" "$config"; chmod 700 "$server"
ssh-keygen -q -t ed25519 -N '' -f "$server/host"; ssh-keygen -q -t ed25519 -N '' -f "$server/id"
cat > "$server/config" <<EOF
Port $port
ListenAddress 127.0.0.1
HostKey $server/host
AuthorizedKeysFile $server/id.pub
StrictModes no
PasswordAuthentication no
UsePAM no
PidFile none
Subsystem sftp internal-sftp
EOF
/usr/sbin/sshd -D -e -f "$server/config" 2>"$shots/sshd.log" & sshd=$!
cat > "$config/sessions.toml" <<EOF
[[sessions]]
id = "r1"
name = "Real"
host = "127.0.0.1"
port = $port
username = "$(id -un)"
auth_method = "key_file"
key_path = '$server/id'
EOF
printf 'uno\n' > "$HOME/note.txt"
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
keys Escape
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

printf %s "$HOME/note.txt" | xclip -selection clipboard
palette 'Edit File'; sleep 2
keys End; typed ' dos'; keys ctrl+s; shot editor
check 'the editor opens the path on the clipboard and saves' grep -qx 'uno dos' "$HOME/note.txt"
keys ctrl+q

palette 'SSH: Real'; sleep 2; shot trust
check 'a new server is not trusted by itself' sh -c "! grep -qs '127.0.0.1:$port' '$config/known_hosts.toml'"
keys ctrl+Return; sleep 2
check 'its key is trusted on purpose' grep -qs "127.0.0.1:$port" "$config/known_hosts.toml"
typed "env > $root/ssh.txt"; keys Return
check 'a terminal of the server' grep -qs "^SSH_CONNECTION=127.0.0.1 .* $port" "$root/ssh.txt"
shot ssh
palette 'Files: Real'; sleep 2; shot files
# The menu of the panel, its first row. The folder is made where the server starts: the real home of this user.
made=$(getent passwd "$(id -u)" | cut -d: -f6)/ams-term-gui-$$
xdotool mousemove 1147 200 click 1; sleep .6; xdotool mousemove 920 285 click 1; sleep .6; typed "$(basename "$made")"; shot new-folder; keys Return
check 'the file panel makes a folder on the server' test -d "$made"
rmdir "$made" 2>/dev/null
check 'it is still running' kill -0 $app
find "$HOME" -type f | sed "s|$HOME|~|" > "$shots/files.txt"
[ $failed = 0 ] && echo 'all passed' || { echo "$failed check(s) failed"; tail -30 "$shots/app.log"; exit 1; }
