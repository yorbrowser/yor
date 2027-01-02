Yor 1.1.0, beta 1, for Linux and Windows, on x86-64: Yor Max, AI with your own key or a model on your computer.

This is a beta. It comes only to those who turn on Settings ▸ System ▸ About ▸ Updates ▸ Beta versions; everyone else stays on 1.0. Turning the switch off later doesn't bring 1.0 back: Yor then waits for a newer stable version.

New in this one:

- **Yor Max.** Settings ▸ AI ▸ Max. Paste a key from Claude, OpenAI, Mistral or OpenRouter, or pick a model on your computer (Ollama, LM Studio). Nothing is sent before that, and each feature asks the first time.
- **Ask about what you see.** A question about a page from Ctrl+F or the command bar, its summary, two panes compared, a selection explained or translated, a PDF or a picture.
- **Find and open.** Answers in the command bar, Instant Links that show their list before opening, a preview of a link with Shift, and the Library searched with a sentence.
- **Tidy up.** Tabs grouped by your model, short names for pinned tabs, folders and downloads, “Where was I?” for a space, an Easel from a folder, a Boost from a sentence, and Notify Me on a condition you write.
- **What it costs.** The service bills you, and Yor shows an estimate for the month. An alert, or a limit, only if you set one.
- **Never sent.** Private windows, pages with a password field, and the sites you exclude. Your key stays in your system's keyring.
- **Also new.** Unload Other Tabs, a new icon picker, the next meeting to join as a row in the sidebar, Little Window in the space's color, picture in picture off for a site, and extensions imported with their settings.
- **Refresh's arrow** turns while you press it in the page's bar too.

Known gaps: Max was tried with made-up services, so tell us how it does with your real one. A page with a password field is refused even when that field is hidden. The Windows installer isn't signed, there is no ARM version, a space can't be locked from Yor yet, and Chromium's own speech recognition is off, as it would fetch its models from Google. Netflix plays on both; Disney+ is untried.
Tell us what breaks in the issues, or on [Discord](https://discord.gg/dT5fgt6yVk).

## Install

If you have Yor 1.0.6 or later, turn on Beta versions in Settings ▸ System ▸ About ▸ Updates.

Otherwise, take a file below: `Yor-Setup-….exe` on Windows (it isn't signed, so Windows warns: More info ▸ Run anyway), the `.deb`, `.rpm` or `.pkg.tar.zst` for your Linux, or the `.AppImage`. Yor's Linux repositories and winget only carry stable versions.

From an older version: install it over yours. Your data stays, also when Yor is uninstalled, unless you tick the uninstaller's box. To import from another browser at any time: the ⋯ menu ▸ Import from Another Browser…. Yor says when a version is out. The Windows installer's copy, the AppImage and the folder install it by themselves; the repositories bring it with your system's updates; a `.deb`, `.rpm` or Arch package downloaded by hand takes a click and your password.
