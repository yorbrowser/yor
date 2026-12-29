Yor 1.0.2, for Linux and Windows, on x86-64: a cleaner command bar, video that stays where you want it, and Cra's changes up to December 29.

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

- **The command bar.** Links that only send you on to another page, like the ones in emails, are no longer suggested. Return opens the address it completed. A site can be kept out of the suggestions: Site Control Center ▸ ⋯ ▸ Never Suggest.
- **New tabs on the Home Page** follow your Air Traffic Control routes, for an address you type and for the cards.
- **Video.** When you minimize Yor, a video can now stay in its tab instead of popping out: turn off "Also when you minimize the window" in Settings ▸ Tabs & Links ▸ Behavior. The small window shows up at once on Linux. The player's card stays between two songs.
- **Translation.** The address says "Translating…" while a page is being translated, and the page's menu can bring the original back.
- **Updates.** An automatic update no longer restarts Yor over a form you haven't sent, or right after a download.
- **Looks.** Corners reaches every shape in the sidebar. A favorite in Split View can have its own icon. Dialogs can take your space's color, if you turn it on in Settings.
- **Extensions.** A popup you drag stays where you left it, whether it opened under its button or from a shortcut. The ones of a container rest when it has no page open. A plugin can be updated from its ZIP.
- **Print preview** has its right size again.
- **Agents.** The page in front of you no longer shrinks while an agent takes its picture.
- **Small things.** A double click in an address takes one part of the site's name. History deleted for a time in the past leaves Yor's too.

[What 1.0.1 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.1).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
