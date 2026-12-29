Yor 1.0.3, for Linux and Windows, on x86-64: updates that go in on Windows while an agent is connected, and incognito windows with the right extensions.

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

- **Updates on Windows.** An update no longer fails with "couldn't be installed" when an agent such as Claude Code is connected to Yor, or when a program you opened from Yor is still running. If it failed for you, 1.0.3 goes in by itself.
- **Incognito windows** belong to their space's profile, so the extensions you allow in incognito there run (PR #5, @JTCHE).
- **Title bar delay.** When the title bar hides, you choose how long the pointer rests at the top before it comes out, from 0 to 500 ms: Settings ▸ Design ▸ Pages (PR #6, @JTCHE).

[What 1.0.2 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.2).

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on Linux; on Windows, and Disney+ on both, it is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).
