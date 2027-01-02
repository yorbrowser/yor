Yor 1.0.5, for Linux and Windows, on x86-64: a new icon, tabs that tidy themselves, folders that become spaces, and Split Views with one key.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the `.deb`, `.rpm` and Arch packages on a click, with your password.

New in this one, with everything Cra brought until 2 January, its 1.0.9 included:

- **A new icon.** The Y alone, large, with nothing behind it.
- **Tidy Tabs by itself.** Settings ▸ Tabs & Links ▸ Behavior ▸ Tidy new tabs automatically, off until you turn it on. New tabs are grouped by topic, by rules on your computer, and never while you use the sidebar.
- **Folders become spaces.** Right-click a folder ▸ Turn “…” into Space.
- **Split Views with Alt.** Hold Alt over a tab and its ✕ puts it beside the open page. In an open split it takes the tab out.
- **Pinned tabs with Ctrl.** Hold Ctrl over an open one and its − becomes an ✕ that archives it.
- **Clear Downloads** in the Library: right-click Downloads. Only the list is emptied; your files stay.
- **A tab that opened only for a download** closes by itself.
- **Sync settings** can be turned off, so a computer keeps its own while spaces and tabs still sync.
- **Peeks.** What plays in one you left has its card in the player.
- **Back** lights up as soon as a page has made history of its own.
- **Containers** have their profile's fonts and text sizes, and extensions find their data in them.
- **Dark websites** no longer shows text and dots a page had hidden.
- **Copy Link** says so once, in Yor's own look.

[What 1.0.4 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.4).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
