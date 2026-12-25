# Changes

## 0.5.0

- The end of a file of a server of more than 4 MB can be edited. The rest stays as it is, and so does what is added to it meanwhile, as in a log.

## 0.4.0

- Every terminal and panel is a card of its own over the backdrop, as in the Rust ams-term. The space between them is in Settings.
- With several terminals, each has a header: its state, its name and buttons to split, close or show only that one. Drag it to take the terminal to another place.
- The bar at the top has Home, a menu of shells for the new tab, the layout of the panes, how busy the server is and the search. Tabs have the colour of their session and how many panes there are in them; drag them to sort them, or over another one to join both, and press one twice to give it a name.
- The file panel has the path by folders, a filter, columns that sort, the size and date of each file and buttons to download or delete it. A click on a file edits it, its menu is in the right button, and it is moved by dragging it onto a folder. The arrows, Enter, F2 and Del work in it, and Ctrl or Shift with a click mark several.
- The sidebar has the open terminals, the pinned sessions, the last ones used and a field that searches or connects to `user@host`. A click on a session that is open goes to it. Home shows the last ones first.
- The floating bar of buttons is dragged to any place, its icons swell under the mouse, and beside it the window tells what runs, how busy the server is, what agents may do and the text size.
- The cursor of the terminals glides and blinks softly. "Smooth Cursor" in Settings turns that off.
- A terminal opened from the sidebar gets the keyboard at once.
- The whole window takes the colours of the theme, not only the terminal.
- The editor shows CSV files as tables (F4), lays out JSON (F5), comments (Ctrl+/) and moves lines (Alt+Up and Alt+Down), and changes files of more than 10 MB by parts. The line of the cursor stands out.
- Pictures open in the window, from this computer or from a server, with buttons, keys and the wheel to make them larger and move them.
- The tab of a file has a menu of its own: copy its path, show it twice side by side, close the others, or go to the terminal of its server.
- Files of a server of up to 4 MB are edited, and those of more than 1 MB come in the background. Of a larger one you see the end.
- The files in the editor have a letter size of their own. Ctrl and the wheel, or Ctrl+Plus and Ctrl+Minus, change the size of what you are on, a terminal or a file. The wheel over the size at the foot of the window works too.
- The sidebar and the file panel are taken to the other side by dragging them from the top.
- The text about the server says for how long it has been on.

## 0.3.0

- The right mouse button pastes, or copies what is selected. With Shift, or with "Right Click Pastes" off in Settings, it opens a menu. Tabs, saved sessions and the file panel have theirs too.
- The middle button closes a tab.
- Six sets of pixel icons more, and icons in the tabs, the sidebar, Home and the files.
- The sidebar and the file panel can be at either side, and get wider by dragging their edge. A closed sidebar stays closed the next time.
- Tabs can be renamed and sessions duplicated from their menus.
- Home no longer shows the terminal behind it, and the thin lines between groups are visible.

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
