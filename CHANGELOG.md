# Changes

## 0.7.7

- Made with Blood 0.0.26 and the versions of the libraries for it; 0.7.6 was made with Blood 0.0.23. Nothing changes in how it is used.
- It starts, opens tabs and prints in the same time as 0.7.6. It takes from 3 to 6 MB more memory and, only without a graphics card, from 14 to 45% more processor time to print a lot of text.

## 0.7.6

- Minimized, it draws nothing. When all the windows were minimized at once just after typing, the cursor went on moving for some seconds.

## 0.7.5

Closer to the Rust program in what it does, one thing after another compared with its code.

- Every panel is a tile: the sessions, the files, the editors and the terminals are dragged to any place, and each tab keeps its own.
- Closing the last terminal goes Home. It closed the window before.
- The shortcuts are those of the Rust program, F6 and F7 too, with the same page to change them.
- The first start has no terminal, and new ones start in your folder. Ctrl+T opens the PowerShell of Windows.
- Any path in a terminal opens with Ctrl and a click, not only one with its line. Links show while Ctrl is held.
- Two clicks take a whole path or address.
- When you have gone up in a terminal, a button says how many lines are below and goes back to the end.
- Several lines are pasted without asking; only a text with control characters asks. Ctrl+Backspace erases a word. Shift with Page Up and Page Down goes through what was printed.
- Shift with the arrows selects text in a terminal, and every field has a caret, a selection and the clipboard.
- The tunnels go over the connection of their terminal.
- A saved server that is open is not opened twice: the sidebar, Home and the palette go to its terminal, and once more opens another one.
- The key of a new server is asked about once, not again for its files.
- A new connection keeps the screen of the one before until the server lets it in, and so does a program that can't start again.
- The editor has the map, tables for CSV files, more in its menu, and says when a file changed on disk. Files of a server too big to bring whole come in pieces.
- Tabs scroll when they don't fit and are renamed in place.
- The palette puts first what the Rust program does.
- Names of this computer are looked for with `*` and `?`.
- Closing doesn't ask by default, and agents don't need the token unless you ask for it, both as in the Rust program.
- Code has the colours of the theme in the editor, in Markdown and in what `cat` prints, which also follows the language chosen for each kind of file.
- The search bar of a terminal keeps what was looked for last.
- The files of a server open from Home too, without a terminal.
- In Home the lists at the sides do all that they do beside a terminal: they are searched, scrolled, dragged to the other side and made wider. Home stays in sight under the palette, the settings and the forms.
- A form, or the question about the key of a server, is there again after the palette or the settings were opened over it.
- On Linux, choosing files, opening links, showing where a file is and the notices of the system work. They did nothing before. Choosing files takes `zenity` or `kdialog`.
- The window is never smaller than 900 x 600.

## 0.7.4

- A new window opens at 1360 x 860, the size of the Rust program. It was smaller. `--cols` and `--rows` still set another one.

## 0.7.3

- Panes are easier to take and to place. While you drag one by its header, the exact place that it will have is marked and named, the pane goes dim, and its name follows the pointer. Esc lets it go.
- A pane can also take a whole side of the window, by its edge, or become a tab, over the tabs.
- A file is dragged out of its editor to any place, or to another editor.
- The line between two panes shows a handle, is easier to take and no longer jumps; pressed twice, both panes get the same room.
- With an editor in front, F8 shows the files of the terminal beside it or, without one, of this computer.
- It looks as the Rust program does: its letters (OpenMono, with leaning ones for italics), its panels, menus, dialogs and colours, down to the sizes.
- Settings are the same pages with the same cards, and a field that finds any of them.
- The backdrop is red now, and an older version gets it once. The one you had is kept in `backdrop-before-0.7.3.txt`, and Settings > Appearance has the others.
- Light text on dark is drawn stronger, easier to read.
- A bar at the right of a terminal says how much is above, and is dragged.
- A colour or a folder for a session, and the shells as administrator, are in menus that open beside their row.
- The panel of the tunnels opens one by itself, with the server in front.
- The editor has a card of its own beside the terminals, with its search bar over the text and the place, the language and the encoding at its foot.
- What was done, or went wrong, is said for a moment at the bottom right.
- Only the part of the window that changes is drawn again, and a program that prints a lot takes less of the processor.
- What is typed in all the panes at once no longer goes to the editors.
- Fixed: editing or opening something whose name has letters out of ASCII could end the program.
- A new icon, to tell it apart from the Rust program.
- The code is now public, with the downloads, at github.com/msalexms/ams-term-blood. Updates are looked for there.

## 0.7.2

- The list of open files is as in the Rust program: an icon, the name and the place of each one, a mark in the one in front, and a cross to close any of them without leaving the list. The middle button closes them too.
- The icons of the files are drawn as in the Rust program, with their flat lines on whole pixels so that they are sharp.
- On Linux, PDF documents, audio and video open with the program that the system has for them.
- Security: the daily copies and the suggestions leave out more ways of writing a password; an SSH server can't slip messages in before the keys are agreed, nor get the password from a question that isn't for one; and forgetting a server keeps the others that share its line.
- AES-CTR in SSH doesn't depend on tables in memory, and is about ten times faster.
- Fixed: deleting a link to a folder of a server could delete what the folder has. A command with a comment or several lines, given by an agent, always ends. A message that is too long no longer closes the MCP server.
- Fixed in the editor: what is read-only stays so, a cell of a table with several lines is found by the search, and the end of a big file is as fast as its start.

## 0.7.1

- Made with Blood 0.0.23. Version 0.7.0 is the last one made with Blood 0.0.19.
- When nothing happens in the terminals they are looked at less often, which uses less of the processor.

## 0.7.0

It does what version 0.7.1 of the Rust program does.

- A guided tour the first time, and "What's new" and About whenever you want them.
- PDF documents, audio and video open in the editor. They use the engines of Windows, so on Linux a message says that they can't be shown. Pictures can be ICO and TIFF too.
- Markdown files are shown as they look, with links, boxes to tick, folds, tables, pictures and code.
- A file that isn't text is shown as bytes, and a text file is read and saved in the encoding you choose.
- Commands typed before are suggested in grey while you type. Tab writes the rest.
- Backspace erases the selected part of what you are typing in the shell.
- Space around each command and colours in its output, both optional.
- The files panel works with every terminal of this computer, follows its folder, and has an icon for each kind of file, bookmarks and notes when you stop over a button.
- Each tab has its own panels, and terminals open again in the folder where they were, also those of servers.
- Terminals as administrator.
- Importing the sessions of MobaXterm, a simpler session form, and folders of sessions that fold.
- Programs with windows that run on a server are shown here (X11).
- A connection that fails says why, and can be edited to try again.
- Agents have 33 tools and a window with what they have asked for. Each tool can be turned off, and what an agent runs goes to a tab of its own that you can take over.
- Light themes made again, and Aurora from the start.
- Without a graphics card, a program that prints a lot ends several times sooner, and the window rests when nothing happens: a backdrop that moves stays still there.
- It starts sooner when it opens the terminals of the last time, and uses less of the processor all the time.

## 0.6.2

- On Windows, opening the program from the Start menu or the desktop no longer opens a console window behind it.
- "What's new" says what is new, in lines that fit.

## 0.6.1

- On Linux with X11, the window has no title bar of the system either: the bar at the top moves it, maximizes it with two clicks and has its buttons, and the edges resize it. With Wayland the bar of the system stays.
- The menu of the editor says whether the editors move together by time.

## 0.6.0

- On Windows, the window has no title bar of the system: the bar at the top moves it, maximizes it with two clicks and has its buttons.
- On Windows 11, what is behind the window shows through the backdrop, blurred. "Frosted Glass" and "Background Opacity" in Settings change it.
- The files of the editor share a place, with a tab for each over it: their colour is the one of their session, and a dot says which has changes to save. The list of all of them, find, the menu with the rest and the way back to the terminal are beside the tabs. F6 goes from the terminal to the editor and back, and F9 takes the file to a second editor beside, or back.
- The tabs of the files are sorted by dragging them, and the wheel over them shows the rest.
- The lines with a text (Ctrl+L in the editor) open in a tab of their own with Ctrl+T, to look at them beside the file.
- Going to a time works in logs with long stretches without one.
- The foot of the editor is one quiet row: the place, the bookmarks, where the file is from, the indentation, the wrap and the language. What F6 and F9 did in it (move together by time, and wrap the lines) is in its menu.
- Opening a file that is already open goes to it. A file with changes is not closed without asking.
- The sidebar has four panels: sessions (Ctrl+Shift+B), snippets (Ctrl+Shift+S), tunnels (Ctrl+Shift+U) and the AI Hub (Ctrl+Shift+A). Snippets have groups, and run in one terminal or in all of them. Tunnels say their connections and how much they have carried. The AI Hub says what the agents have asked for and how to connect each program.
- The token that agents have to give can be made optional in the AI Hub.
- "Show it twice, side by side", in the menu of a file's tab, shows in the second editor what you type in the first one, also before you save it. They close together.
- The file panel shows the files of a WSL distribution. Not tried with a real one yet.
- `ams-term-mcp.exe` has the icon of the program, and Windows tells what each program is in its properties.

## 0.5.0

- The end of a file of a server of more than 4 MB can be edited. The rest stays as it is, and so does what is added to it meanwhile, as in a log.
- The files that were open in the editor open again with the rest of the tabs.
- A file that changes while it is open in the editor is read again, also when it is in a server. Ctrl+T follows a log of a server as it grows.
- A file of a server of more than 4 MB can also be opened whole, from its menu in the file panel: it comes in the background, all of it can be searched and filtered, and saving sends only the pieces that changed. Beyond 256 MB it is only to read.
- What is copied in the editor goes to the clipboard of the system, and Ctrl+V pastes from it. Ctrl+Shift+K deletes the line and Ctrl+Shift+Z does again what was undone.
- Programs can copy to the clipboard, as vim or tmux do, also from the other side of an SSH connection (OSC 52). "Clipboard Write" in Settings allows it, asks or denies it.
- The editor of the backdrop in Settings: drag the glows, and pick their colours and the one behind them.
- The commands "Show the Folder of Settings" and "Show the Folder of Backups".
- Saving again after the warning that a file changed in the server works without changing anything else.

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
