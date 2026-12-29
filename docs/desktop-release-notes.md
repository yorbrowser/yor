Yor 1.0.4, for Linux and Windows, on x86-64: Back and Forward that survive a restart, error pages of Yor's own with a game in them, and some forty small things that weren't as in Cra yet.

| System | File | Install |
|---|---|---|
| Windows 10 and 11 | `Yor-Setup-….exe` | open it; Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway |
| Debian, Ubuntu, Mint | `.deb` | `sudo apt install ./yor-browser_*.deb` |
| Fedora, openSUSE | `.rpm` | `sudo dnf install ./yor-browser-*.rpm` |
| Arch, Manjaro | `.pkg.tar.zst` | `sudo pacman -U yor-browser-*.pkg.tar.zst`; it asks to take `cra-browser` away: yes |
| Others | `.AppImage` | make it executable, then open it |
| Without installing for everyone | `yor-linux-x64.tar.zst` | unpack it and run `yor/install.sh` |

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the `.deb`, `.rpm` and Arch packages on a click, with your password.

New in this one:

- **Back and Forward** still go where they went after a restart, or once a tab was unloaded. Duplicate Tab copies the page with its history, and a split made from a pinned tab goes on with its live page.
- **Settings, the import and Little Windows** open at their own size when Yor's window is maximized.
- **Error and warning pages** have Yor's look. Without a connection there is a stacking game: press Space.
- **The tab list** stays where you scrolled it. It moves to a tab only when it opens, and to one opened behind the page. A folder that closes hides its tabs before the rows under it slide up.
- **Command bar.** It comes and goes at once.
- **Air Traffic Control** also holds for the tabs a page opens by itself.
- **Closing.** Clear asks "Leave site?" first when the open page has something unsaved, and Ctrl+W on a favorite Split View is about all its panes.
- **Peeks** open dark in the dark, and a permission their page asked for is still asked once they are a tab.
- **Typing** Japanese, Chinese or Korean: Enter and Escape stay the input method's while a word is being composed.
- **Favorites.** One in a colour of its own keeps it, and one shared across spaces can move to another profile.
- chrome://history no longer offers to sync with Google, which only Chrome can do.

[What 1.0.3 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.3).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
