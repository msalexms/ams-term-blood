# Changes

## 0.2.0

- Two logs can move together by time: open both and press F6. When you go to a line in one, the other goes to the same moment.
- Settings has a page for the editor: indentation, wrapping and what happens on save, for each kind of file.
- The editor remembers the line of a file also when its tab is closed around it.

## 0.1.0

First published version of ams-term written in [Blood](https://github.com/anomalyco/blood), for Windows and Linux. It is a preview: Blood itself is pre-alpha.

- Terminal with tabs, split panes, saved sessions, snippets, themes and a command palette (Ctrl+K).
- SSH, SFTP and tunnels with its own client: no OpenSSH underneath.
- File panel for servers, with transfers in the background and editing of remote files.
- Text editor and viewer of huge logs.
- MCP server, so that AI assistants can use your terminals if you allow it.
- Tells you when there is a newer version.

It uses the sessions, settings and passwords of the Rust ams-term if you have it, and installs beside it.
