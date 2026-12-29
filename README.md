<p align="center"><img src=".github/header.svg" alt="ams-term-blood: terminals, SSH, files and a code editor in one window. Written in Blood" width="100%"></p>

# ams-term (Blood)

[![linux](https://github.com/msalexms/ams-term-blood/actions/workflows/linux.yml/badge.svg?branch=main)](https://github.com/msalexms/ams-term-blood/actions/workflows/linux.yml) [![Release](https://img.shields.io/github/v/release/msalexms/ams-term-blood?color=d3202f)](https://github.com/msalexms/ams-term-blood/releases/latest) ![Blood 0.0.26](https://img.shields.io/badge/Blood-0.0.26-d3202f) ![Platforms: Windows, Linux](https://img.shields.io/badge/platform-Windows%20%7C%20Linux-grey) [![Licence: MIT](https://img.shields.io/badge/licence-MIT-grey)](LICENSE)

**One window for your terminals, SSH servers, files and code.** It is the same app as
[ams-term](https://github.com/msalexms/ams-term), which is made in Rust, written again in
[Blood](https://github.com/anomalyco/blood). Everything that others may want is a
[library of its own](https://github.com/msalexms/blood-libs).

**[Download the latest version](https://github.com/msalexms/ams-term-blood/releases/latest)** for Windows or Linux.

<p align="center"><img src="assets/screenshot.png" alt="Two terminals, the editor and the file panel in one window" width="100%"></p>

> [!WARNING]
> This is a preview. Blood is pre-alpha and its cryptography has not been audited: do not rely on it for servers that matter.

## What it does

- **Terminals**: tabs and panes that you drag to where you want them, themes, a command palette (Ctrl+K), typing in several panes at once, recording, and everything back in its place the next time.
- **SSH**: its own client, written from the RFCs, with no OpenSSH underneath. Saved sessions, tunnels, jump hosts, passwords in the keyring of the system, and reconnection.
- **Files**: a panel for your computer and your servers over SFTP. Copy, move and edit remote files, whole folders too.
- **Editor**: code with colours, Markdown as it looks, pictures, tables, and logs of several gigabytes without loading them. PDF, audio and video on Windows.
- **AI tools**: an MCP server, so that an assistant can use your terminals. It is off until you allow it, for reading only or for everything.

## Rust and Blood, measured

### On a PC with a graphics card

| | Rust 0.7.1 | Blood 0.7.5 |
| --- | --- | --- |
| Window on the screen | 447 ms | **320 ms** |
| First picture of the window | 518 ms | **395 ms** |
| Ready to type | 723 ms | **615 ms** |
| From a key to the screen | 60 ms | **49 ms** |
| Printing 5 MB of plain text | 3.1 s | 2.9 s |
| Printing 3 MB in colours | 1.9 s | 1.9 s |
| Printing 2 MB of Unicode | 1.2 s | 1.1 s |
| Printing 1 MB of short lines | 2.0 s | 2.0 s |
| Processor time to print those 11 MB | 1.2 s | 1.2 s |
| Memory, just opened | 164 MB | **138 MB** |
| Memory, after printing | 201 MB | **157 MB** |
| Processor when idle | **0.0 % of a core** | 0.3 % of a core |
| Processor when minimized | **0.0 % of a core** | 1.8 % of a core |

Medians of one run on one desktop PC: Windows 11, 6 cores, 15 launches, 5 loads and 60 keys for each app. What is within 5 %
is a tie and is not in bold. Both print text equally fast here; Blood starts a little sooner and uses less memory, and Rust
uses less processor when nothing happens.

### On a server without a graphics card

There the processor has to draw the window too, and the difference is large. Do not expect these ratios on a normal PC.

| | Rust 0.7.1 | Blood 0.7.5 |
| --- | --- | --- |
| Window on the screen | 238 ms | **81 ms** |
| First picture of the window | 762 ms | **322 ms** |
| Ready to type | 871 ms | **662 ms** |
| Printing 5 MB of plain text | 47.2 s | **6.9 s** |
| Printing 3 MB in colours | 28.6 s | **4.4 s** |
| Printing 2 MB of Unicode | 20.7 s | **2.2 s** |
| Printing 1 MB of short lines | 38.9 s | **3.2 s** |
| Processor time to print those 11 MB | 491 s | **10 s** |
| From a key to the screen, AMD EPYC 7763 | 1,839 ms | **272 ms** |
| From a key to the screen, Intel Xeon 8573C | **176 ms** | 250 ms |
| Memory, just opened | 86 MB | **64 MB** |
| Memory, after printing | 121 MB | **84 MB** |
| Program file | 28.4 MB | **12.9 MB** |
| Installer | 11.5 MB | **8.5 MB** |
| Processor when idle | **0.0 % of a core** | 0.5 % of a core |
| Processor when minimized | **0.0 % of a core** | 0.4 % of a core |

Medians of three runs, 45 launches and 12 loads of each app, on a clean Windows Server 2025 with 4 cores and no graphics
card. Both were installed from their releases and open a window of the same size, and the Rust one had its moving backdrop
still, its best case: with it moving, as it comes, it takes more than one core when idle.

The processor matters. Two runs were on an AMD EPYC 7763 and one on an Intel Xeon 8573C. On the Intel one Rust shows a key
sooner, the first picture is a tie (278 ms and 275 ms) and Blood is ready 1.1 times sooner, against 1.4 to 1.5 on the AMD
one. Printing plain text was 6.7 to 7.5 times as fast in all three. On the AMD one, 136 of the 240 keys pressed in Rust did not
show within the 2 seconds that the test waits, and are not in its median.

When minimized, Blood had 5 tabs open and Rust one: the test could not open more in it.

On a machine with 2 cores Blood 0.7.2 printed plain text 3.3 times as fast as Rust and not 7.

[`bench/bench.ps1`](bench/bench.ps1) measures them and the [`bench` workflow](.github/workflows/bench.yml) runs it.

## Install

**Windows** 10 1809 or later, 64 bits: run `ams-term-blood-VERSION-setup-x64.exe`. It needs no administrator rights. It is not signed, so Windows may warn you about it.

**Linux**, 64-bit Intel or AMD, with glibc 2.39 or later (Ubuntu 24.04, Debian 13, Fedora 40) and a Vulkan driver. Choosing files uses `zenity` or `kdialog`, whichever your desktop has:

```sh
tar -xzf ams-term-blood-*-linux-x86_64.tar.gz
ams-term-blood-*/install.sh        # for your user; --uninstall removes it
```

`SHA256SUMS` is next to the files of each version: `sha256sum --check --ignore-missing SHA256SUMS`.

It lives beside the Rust version without touching it, and starts with its sessions, snippets and settings.
When it starts it asks GitHub whether there is a newer version, and sends nothing about you; Settings, About turns that off.

## Build

On Ubuntu 24.04 or later:

```sh
linux/setup.sh                                          # packages, clang, wgpu-native, Blood 0.0.26 and the libraries
export BLOOD_CC=clang-19 BLOOD_LIBS=~/blood-port/libs
python3 build.py                                        # the four programs, in this folder
linux/install.sh                                        # for your user, with an entry in the menu
```

On Windows you need a copy of Blood 0.0.26, already built, in `%USERPROFILE%\blood-port\blood` (or under
`BLOOD_PORT_ROOT`), an `env.ps1` beside it that puts LLVM and the Visual Studio tools in `PATH`, and the
[libraries](https://github.com/msalexms/blood-libs) in one folder, that `BLOOD_LIBS` names:

```powershell
.\build.ps1          # ams-term.exe and the other three
.\build.ps1 -Test    # the tests of the app
.\install.ps1        # for your user, in the Start menu; -Uninstall removes it
```

## What is where

| Folder | What it has |
| --- | --- |
| `app/` | The window. It began as `apps/bterm` of Blood (MIT, see `app/LICENSE-blood`) |
| `ssh/` | `ams-term-ssh`: the SSH client: terminal, files, commands and tunnels |
| `mcp/` | `ams-term-mcp`: the MCP server over stdio. The app also serves it over HTTP |
| `packaging/` | The Windows installer, the Linux package and how a version is published |
| `bench/` | The measurements against the Rust version |
| `gui-*.ps1`, `linux/gui-test.sh`, `ssh-test/` | Tests that drive the real window, with a throwaway profile and SSH server |

The editor is [blood-edit](https://github.com/msalexms/blood-edit), a program of its own.

## Tests

`test-all.ps1` runs everything on Windows: the app, the libraries, the editor, the MCP server and the window; `-NoGui` leaves the
keyboard alone. GitHub Actions builds the app on Linux with each change and drives it on a virtual screen, against a real `sshd`.

## AI tools

**AI Hub** copies the setup for Claude Code, OpenCode or Cursor and shows the last things that agents did. With access on, the app
listens on `127.0.0.1` only and always asks for the token in `mcp.json`, in its settings folder: treat it as a password, since
with full access whoever has it can write in your terminals. An assistant sees the names, users and hosts of your sessions and,
if you let it read terminals, all that is on the screen. It never gets saved keys or passwords.

## Publish a version

1. Change `VERSION_TRIPLE` and `VERSION` in `app/args.blood` and add its section to `CHANGELOG.md`: those are the notes that people read.
2. On Windows, `python packaging/package.py pack` leaves the installer in `dist/`. It needs Inno Setup 6.
3. Run the `package` workflow, which makes and tests the Linux package, and download its `.tar.gz` to `dist/`.
4. `python packaging/package.py publish` publishes both, with their SHA-256 sums.

## Licence

MIT. The licences of what it includes come with the program, in `licenses`.
