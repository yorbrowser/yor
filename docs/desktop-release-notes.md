Yor 1.0.6, for Linux and Windows, on x86-64: the icon has its white outline, and beta versions for who wants them.

New in this one:

- **The icon's outline.** The Y has its white outline again, with the thin violet line that keeps it visible on light task bars, and so does the one on the new tab page.
- **Beta versions.** Settings ▸ System ▸ About ▸ Updates has a switch for them, off until you turn it on. 1.1.0 will come there first; everyone else stays on 1.0.
- **Linux repositories.** Add Yor's [repository](https://yorbrowser.com/download#packages) for apt, dnf, zypper or pacman once, and new versions come with your system's updates.

[What 1.0.5 brought](https://github.com/yorbrowser/yor/releases/tag/desktop-v1.0.5): a new icon, tabs that tidy themselves, folders that become spaces, and Split Views with one key.

Known gaps: the Windows installer isn't signed, there is no ARM version, there are no AI features, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on both; Disney+ is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).

## Install

### Windows 10 and 11

Open `Yor-Setup-….exe` below. Windows warns about an unknown publisher, as it isn't signed: More info ▸ Run anyway. Or `winget install YorBrowser.Yor`, which can be a few days behind.

### Linux

Add Yor's repository once, and new versions come with your system's updates.

Debian, Ubuntu, Mint:

```
sudo curl -fsSo /etc/apt/sources.list.d/yor.sources https://packages.yorbrowser.com/apt/yor.sources
sudo apt update && sudo apt install yor-browser
```

Fedora:

```
sudo curl -fsSo /etc/yum.repos.d/yor.repo https://packages.yorbrowser.com/rpm/yor.repo
sudo dnf install yor-browser
```

openSUSE:

```
sudo curl -fsSo /etc/zypp/repos.d/yor.repo https://packages.yorbrowser.com/rpm/yor.repo
sudo zypper install yor-browser
```

Arch, Manjaro:

```
curl -fsS https://packages.yorbrowser.com/yor.asc | sudo pacman-key --add -
sudo pacman-key --lsign-key 96943AFB28639A326D091321D624D49C121E1A14
curl -fsS https://packages.yorbrowser.com/arch/yor.conf | sudo tee -a /etc/pacman.conf
sudo pacman -Syu yor-browser
```

Another distribution: take the `.AppImage` below, made executable, or `yor-linux-x64.tar.zst`, unpacked, then `yor/install.sh`. The `.deb`, `.rpm` and `.pkg.tar.zst` are there too, for who prefers a file.

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the repositories bring it with your system's updates; a `.deb`, `.rpm` or Arch package downloaded by hand takes a click and your password.
