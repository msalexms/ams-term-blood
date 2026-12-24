# ams-term (Blood)

A terminal and SSH manager for Windows and Linux, written in [Blood](https://github.com/anomalyco/blood). This repository only has the downloads.

**[Download the latest version](https://github.com/msalexms/ams-term-blood-releases/releases/latest)**

> [!WARNING]
> This is a preview. Blood is pre-alpha and its cryptography has not been audited: do not rely on it for servers that matter.

- Tabs, split panes, saved sessions, snippets, themes and a command palette (Ctrl+K)
- SSH, SFTP and tunnels with its own client, no OpenSSH underneath
- File panel for servers, with editing of remote files
- Text editor and viewer of huge logs
- MCP server, so that AI assistants can use your terminals if you allow it

## Windows

Windows 10 1809 or later, 64 bits. Run `ams-term-blood-VERSION-setup-x64.exe`; it needs no administrator rights. The installer is not signed, so Windows may warn you about it.

## Linux

64-bit Intel or AMD, glibc 2.39 or later (Ubuntu 24.04, Debian 13, Fedora 40) and a Vulkan driver.

```sh
tar -xzf ams-term-blood-*-linux-x86_64.tar.gz
ams-term-blood-*/install.sh        # for your user; --uninstall removes it
```

It adds an entry to the menu and the command `ams-term-blood`.

## Check a download

`SHA256SUMS` is next to the files of each version:

```sh
sha256sum --check --ignore-missing SHA256SUMS
```

## Updates

The program asks GitHub whether there is a newer version when it starts, and sends nothing about you. You can turn it off in Settings, Behavior.

## Libraries

What it is made of is published as separate Blood libraries, among them [blood-ssh](https://github.com/msalexms/blood-ssh), [blood-sftp](https://github.com/msalexms/blood-sftp) and [blood-mcp](https://github.com/msalexms/blood-mcp).

## License

MIT. The licenses of what it includes come with the program, in `licenses`.
