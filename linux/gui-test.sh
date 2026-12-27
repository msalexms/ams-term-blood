#!/usr/bin/env bash
# Drives the real window on a virtual screen, with a throwaway profile. About a minute.
#   linux/gui-test.sh ./ams-term SHOTS
# Needs xvfb, openbox, xdotool, xclip, imagemagick, openssh-server, x11-utils, xauth and a Vulkan driver (mesa-vulkan-drivers has one that needs no card).
# With gnome-keyring, dbus and sudo without a password it also saves the password of a server: it
# makes a user for that, and takes it away at the end.
set -u
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] || [ -z "${AMS_TERM_BUS:-}" ]; then
  command -v dbus-run-session >/dev/null && AMS_TERM_BUS=1 exec dbus-run-session -- bash "$0" "$@"
fi
exe=$(realpath "$1"); shots=$(realpath -m "$2"); mkdir -p "$shots"
root=$(mktemp -d); mkdir -p "$root/home" "$root/run"; chmod 700 "$root/run"
failed=0
unset WAYLAND_DISPLAY
export DISPLAY=:97 HOME=$root/home XDG_CONFIG_HOME=$root/home/.config XDG_DATA_HOME=$root/home/.local/share XDG_RUNTIME_DIR=$root/run SHELL=/bin/bash
Xvfb $DISPLAY -screen 0 1280x800x24 >/dev/null 2>&1 & xvfb=$!
sleep 1; openbox >/dev/null 2>&1 & wm=$!
app= sshd= locked= user=
end() {
  kill $app $sshd $wm $xvfb 2>/dev/null
  [ -n "$locked" ] && sudo kill "$(sudo cat "$root/locked.pid")"
  [ -n "$user" ] && sudo userdel -r "$user" 2>/dev/null
  sudo -n rm -rf "$root" 2>/dev/null || rm -rf "$root"
}
trap end EXIT

# A server of this same user, with keys to throw away.
port=20222; server=$root/server; config=$XDG_CONFIG_HOME/ams-term; mkdir -p "$server" "$config"; chmod 700 "$server"
mkdir -p "$config-blood"; printf '9.9.9\n1' > "$config-blood/welcomed"  # Without the tour of the first time.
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
X11Forwarding yes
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

[[sessions]]
id = "r3"
name = "Drawing"
host = "127.0.0.1"
port = $port
username = "$(id -un)"
auth_method = "key_file"
key_path = '$server/id'
x11_forwarding = true
EOF
# Another one that asks for the password of a user made for this.
if command -v gnome-keyring-daemon >/dev/null && sudo -n true 2>/dev/null; then
  printf test | gnome-keyring-daemon --unlock --components=secrets >/dev/null
  user=amsterm$$ secret=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
  sudo useradd -m -s /bin/bash "$user" && echo "$user:$secret" | sudo chpasswd
  sed -e 's/^Port .*/Port 20223/' -e 's/^PasswordAuthentication .*/PasswordAuthentication yes/' -e 's/^UsePAM .*/UsePAM yes/' -e "s|^PidFile .*|PidFile $root/locked.pid|" \
    -e '/^AuthorizedKeysFile/d' "$server/config" > "$server/locked"
  sudo mkdir -p /run/sshd; sudo /usr/sbin/sshd -f "$server/locked" -E "$root/locked.log" && locked=1
  printf '\n[[sessions]]\nid = "r2"\nname = "Locked"\nhost = "127.0.0.1"\nport = 20223\nusername = "%s"\nauth_method = "password"\n' "$user" >> "$config/sessions.toml"
fi
printf 'uno\n' > "$HOME/note.txt"
mkdir "$root/bin"; printf '#!/bin/sh\necho "$1" >> %s\n' "$root/outside.txt" > "$root/bin/xdg-open"; chmod +x "$root/bin/xdg-open"; export PATH=$root/bin:$PATH
check() { # NAME COMMAND... : up to ten seconds
  local name=$1; shift
  for _ in $(seq 40); do if "$@" >/dev/null 2>&1; then echo "ok    $name"; return; fi; sleep .25; done
  echo "FAIL  $name"; failed=$((failed + 1)); shot "fail$failed"
}
shot() { import -window root "$shots/$1.png" || true; }
keys() { xdotool key --clearmodifiers --delay 60 "$@"; sleep .4; }
typed() { xdotool type --delay 25 -- "$1"; sleep .3; }
over() { # X Y ACTION... : in the window, wherever it is
  local x=$1 y=$2; shift 2; xdotool mousemove --window "$(xdotool search --onlyvisible --pid $app | tail -1)" "$x" "$y" "$@"
}
place() { xdotool getwindowgeometry --shell "$(xdotool search --onlyvisible --pid $app | tail -1)" | grep -E '^(X|Y|WIDTH|HEIGHT)=' | cut -d= -f2 | tr '\n' ' '; }
palette() { keys ctrl+k; typed "$1"; keys Return; }
# The window of the desktop to choose files: the real one is seen and closed once; then this answers for it.
real=$(command -v zenity)
cat > "$root/bin/zenity" <<EOF
#!/bin/sh
[ -s "$root/pick" ] || exec "$real" "\$@"
echo "\$@" >> "$root/asked.txt"; cat "$root/pick"; rm "$root/pick"
EOF
chmod +x "$root/bin/zenity"
choose() { echo "$2" > "$root/pick"; palette "$1"; sleep 2; } # ACTION PATH
start() {
  (cd "$HOME" && exec "$exe" "${@:2}") >"$shots/app.log" 2>&1 & app=$!
  check "$1" xdotool search --onlyvisible --pid $app
  sleep 2; xdotool search --onlyvisible --pid $app windowfocus --sync 2>/dev/null
}

start 'the window opens'
read -r x y w h <<< "$(place)"
check "no bigger than the screen ($w x $h)" test "$w" -gt 1200 -a "$w" -le 1280 -a "$h" -gt 700 -a "$h" -le 800
shot whole; kill $app; wait $app 2>/dev/null
start 'and with the columns that it is given' --cols 100
shot start
keys Escape; keys ctrl+t; sleep 1
typed 'echo typed > ~/typed.txt'; keys Return
check 'the shell runs what is typed' grep -q typed "$HOME/typed.txt"
keys ctrl+t; typed 'tty > ~/second.txt'; keys Return
check 'a second tab' test -s "$HOME/second.txt"
palette 'Split Right'; typed 'tty > ~/third.txt'; keys Return
check 'a split' test -s "$HOME/third.txt"
check 'each with its own terminal' sh -c '! cmp -s ~/second.txt ~/third.txt'
shot split
keys ctrl+k; shot palette; keys Escape
keys ctrl+comma; sleep 1; shot settings; keys Escape; sleep 2

# The bar at the top is the title bar: it moves the window, and has its buttons.
read -r x y w h <<< "$(place)"
over 800 19 sleep .1 mousedown 1 sleep .1; for _ in 1 2 3 4 5; do xdotool mousemove_relative --sync -- -8 6 sleep .05; done; xdotool mouseup 1; sleep .5
check 'the bar moves the window' test "$(place)" = "$((x - 40)) $((y + 30)) $w $h "
over $((w - 69)) 19 click 1; sleep 1; shot maximized
check 'its button maximizes it' test "$(place)" = "0 0 1280 800 "
over 800 19 click --repeat 2 --delay 80 1; sleep 1
check 'and two clicks put it back' test "$(place)" = "$((x - 40)) $((y + 30)) $w $h "

# The right button: over the terminal it pastes, and with Shift, and over a tab, it opens a menu.
printf 'echo right > ~/right.txt' | xclip -selection clipboard
over 812 476 click 3; sleep 2; shot pasted; keys Return
check 'the right button pastes' grep -q right "$HOME/right.txt"
before=$(pgrep -c -P $app)
over 812 316 keydown shift click 3 keyup shift; sleep 1; shot menu
keys Down Down Down Down Down Return; sleep 1
check 'its menu splits the terminal' sh -c "[ \$(pgrep -c -P $app) -gt $before ]"

palette 'Edit File'
check 'the window to choose files opens' pgrep -x zenity
sleep 2; shot chooser; keys Escape; sleep 1
check 'and closes with nothing chosen' sh -c '! pgrep -x zenity'
choose 'Edit File' "$HOME/note.txt"
check 'it is asked for several files' grep -q -- '--file-selection --title=Open file --multiple' "$root/asked.txt"
keys End; typed ' dos'; keys ctrl+s; shot editor
check 'the editor opens the file that is chosen and saves' grep -qx 'uno dos' "$HOME/note.txt"
keys ctrl+w; sleep 1

# What only Windows shows goes to the program of the system, which here is one that takes note.
mkdir "$HOME/kinds"
for f in app.log main.rs settings.toml notes.txt a.csv report.pdf a.zip data.db data.json movie.mp4 photo.png program run.sh song.mp3 Dockerfile .gitignore README.md id_ed25519; do echo one > "$HOME/kinds/$f"; done
cp "$HOME"/kinds/{report.pdf,app.log,main.rs,notes.txt} "$HOME"
choose 'Edit File' "$HOME/report.pdf"
check 'a PDF opens with the program of the system' grep -qx "$HOME/report.pdf" "$root/outside.txt"
for f in app.log main.rs notes.txt; do choose 'Edit File' "$HOME/$f"; done
keys F8; sleep 2; shot kinds
kill $app; wait $app 2>/dev/null
rm -rf "$config-blood"; mkdir -p "$config-blood"; printf '9.9.9\n1' > "$config-blood/welcomed"
start 'a window with nothing left from before' --cols 100

if [ -n "$locked" ]; then
  # The password is written in the form of the session, and then nothing asks for it.
  # The field of the sidebar leaves only that session.
  over 150 104 click 1; sleep .5; typed locked; sleep .5
  over 142 177 click 3; sleep 1; shot session-menu
  keys Down Down Down Down Down Down Return; sleep 1
  keys shift+Tab; typed "$secret"; shot session-form; keys Return; sleep 2
  keys ctrl+Return; sleep 2; shot locked
  check 'the password is in the keyring' sh -c "[ \"\$(secret-tool lookup service ams-term username r2)\" = '$secret' ]"
  typed 'id -un > ~/in.txt'; keys Return
  check 'and the server is entered with it' sudo grep -qx "$user" "/home/$user/in.txt"
  shot locked-in
fi

palette 'SSH: Real'; sleep 2; shot trust
check 'a new server is not trusted by itself' sh -c "! grep -qs '127.0.0.1:$port' '$config/known_hosts.toml'"
keys ctrl+Return; sleep 2
check 'its key is trusted on purpose' grep -qs "127.0.0.1:$port" "$config/known_hosts.toml"
typed "env > $root/ssh.txt"; keys Return
check 'a terminal of the server' grep -qs "^SSH_CONNECTION=127.0.0.1 .* $port" "$root/ssh.txt"
shot ssh
if command -v xdpyinfo >/dev/null && command -v xauth >/dev/null; then
  # A program of the server, on the display of this computer.
  palette 'SSH: Drawing'; sleep 2
  typed "echo \$DISPLAY > $root/where.txt; xdpyinfo > $root/x11.txt"; keys Return
  check 'the server gets a display of its own' grep -q '^localhost:1' "$root/where.txt"
  check 'a program of the server draws here' grep -q 'dimensions: *1280x800' "$root/x11.txt"
  shot x11
  if ! grep -q 'dimensions: *1280x800' "$root/x11.txt"; then
    # What our client does, for whoever reads this.
    command -v strace >/dev/null || sudo -n apt-get install -y strace >/dev/null 2>&1
    { sleep 4; echo "timeout 5 xdpyinfo | head -3"; sleep 7; echo exit; } | timeout 20 strace -f -s 60 -e trace=network,read,write,epoll_ctl,close,fcntl -o "$shots/x11.strace" \
      script -qc "$(dirname "$exe")/ams-term-ssh shell r3" /dev/null > "$shots/x11.out" 2>&1
  fi
fi
palette 'Files: Real'; sleep 2; shot files
# The first line of the menu of the button New. The folder is made where the server starts: the real home of this user.
made=$(getent passwd "$(id -u)" | cut -d: -f6)/ams-term-gui-$$
over 1076 135 click 1; sleep .6; keys Down Return; sleep .6; typed "$(basename "$made")"; shot new-folder; keys Return
check 'the file panel makes a folder on the server' test -d "$made"
rmdir "$made" 2>/dev/null
check 'it is still running' kill -0 $app
find "$HOME" -type f | sed "s|$HOME|~|" > "$shots/files.txt"
[ $failed = 0 ] && echo 'all passed' || { echo "$failed check(s) failed"; tail -30 "$shots/app.log"; exit 1; }
