<p align="center"><img src="docs/logo.png" width="128" alt="scrap logo"></p>

# scrap

<p align="center">
  <a href="https://github.com/Anubhavdxt/scrap/releases/latest"><img src="https://img.shields.io/github/v/release/Anubhavdxt/scrap?label=release" alt="Latest release"></a>
  <a href="https://github.com/Anubhavdxt/scrap/actions/workflows/ci.yml"><img src="https://github.com/Anubhavdxt/scrap/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-blue" alt="macOS 14 or later">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Anubhavdxt/scrap" alt="MIT license"></a>
</p>

A free, open-source scratchpad that lives in your Mac's menu bar. A fixed set of pads (7 by default), plain Markdown files, keyboard-first, themeable. Inspired by Tot, with no paid tier.

<p align="center"><img src="docs/demo.gif" width="640" alt="Typing a note in scrap, then searching every pad"></p>

    brew tap Anubhavdxt/scrap https://github.com/Anubhavdxt/scrap && brew install scrap && scrap link

- **Plain files:** pads are `1.md` … `N.md` in a folder you choose, iCloud Drive by default. No account, no lock-in, nothing to export
- **Tabs and search:** a tab for each pad, titled by the `# heading` on its first line (double-click a tab to rename it); switch with `⌘1`–`⌘9` or `⌃1`–`⌃9`; search every pad with `⌘K`, or only the open one with `⌘F` (a typo still finds the word)
- **Live Markdown:** styled as you type, and the `#`, `**` and backticks hide away from the line you're editing (a `---` divider becomes a line). 10 themes in dark and light (Squint, the default, has the plain macOS window colours), per-language colours in code blocks, and colour codes like `#0352BF` shown as chips
- **Raw view:** `⌥⌘R`, or the eye at the top right, shows the same colours with every mark visible
- **Narrow column:** the arrows beside the eye keep the text to a column in the middle of a wide window, like a Notion page
- **Light:** a native Swift app with no web view and no Electron, roughly 25–60 MB of memory and no CPU when idle
- **Bullets and tasks:** `- [ ]` tasks and smart bullets (○ ● □ ■ ▷ ▶ ☆ ★ and more, plus your own) flip between open and done when you click them
- **Menu bar, Dock or both:** a popover, or a resizable window you can pin above other windows
- **CLI:** `scrap add "buy milk"`, `pbpaste | scrap add -p 2`, `scrap show 2`, `scrap list`
- **Sync-safe:** if sync leaves a conflicting copy of a pad, both versions are kept

Requires macOS 14 or later.

<p align="center">
  <img src="docs/screenshot-hero.png" width="32%" alt="The Squint theme, dark: tabs titled by their headings, tasks and a code block">
  <img src="docs/screenshot-search.png" width="32%" alt="Search across all pads, with a typo">
  <img src="docs/screenshot-light.png" width="32%" alt="The Squint theme, light">
</p>

## Install

### Homebrew

    brew tap Anubhavdxt/scrap https://github.com/Anubhavdxt/scrap
    brew install scrap
    scrap link
    open -a Scrap

`scrap link` links the app into `/Applications`. It only ever replaces its own link, never a real `Scrap.app`. To remove everything, run `scrap uninstall`: it takes the link out and then runs `brew uninstall scrap` (your pads stay where they are). `scrap unlink` alone only removes the link.

Nothing is compiled on your Mac, so neither Xcode nor the Command Line Tools are needed (`brew install --HEAD scrap` builds from source with just the Command Line Tools). Homebrew installs the universal (Apple silicon and Intel) build that GitHub Actions makes from the tagged source when a release is published; Homebrew doesn't quarantine what it downloads, so there is no Gatekeeper warning. The build carries a provenance attestation: for a copy downloaded from the Releases page, `gh attestation verify scrap-<version>-macos.tar.gz --repo Anubhavdxt/scrap` checks it came from this repo's workflow. (The app isn't notarized, so the first time you open that copy macOS asks for confirmation: System Settings > Privacy & Security > Open Anyway. Homebrew installs don't ask.)

### From source

    git clone https://github.com/Anubhavdxt/scrap.git
    cd scrap && make install

Building from source needs only the Xcode Command Line Tools (`xcode-select --install`). `make install` puts `Scrap.app` in `/Applications` and the CLI at `/usr/local/bin/scrap`. `make uninstall` removes both.

## Use

| | |
|---|---|
| Show or hide | `⌃⌥Space` (changeable in Settings) |
| Open on top (window) | none until you set one in Settings |
| Search all pads · this pad · pad 1–9 | `⌘K` · `⌘F` · `⌘1` – `⌘9` (or `⌃1` – `⌃9`) |
| Previous · next pad | `⌘[` · `⌘]` (or `⌃⇧Tab` · `⌃Tab`) |
| Clear pad | `⇧⌘⌫` |
| Bold · italic · strikethrough · code | `⌘B` · `⌘I` · `⇧⌘X` · `⌘E` |
| Divider · make a task, then check it | `⌃-` · `⌘↩` |
| Raw or rendered | `⌥⌘R` |
| Rename a tab | double-click it |
| Font size | `⌘+` · `⌘−` · `⌘0` |
| Full screen (window) | `⌃⌘F` |
| Settings | `⌘,` |

A few things worth knowing:

- Return continues a list (an empty item ends it) and keeps indentation; Tab and Shift-Tab indent.
- Click a smart bullet or a task circle to flip it; ⌘Return does it from the keyboard.
- A tab's title is the `# Title` line at the top of its pad's file. Double-click a tab (or right-click it) to rename it, which rewrites that line; editing the line renames the tab, and a pad without one shows its number. Files keep their `1.md` … `N.md` names.
- URLs and `[text](url)` links are underlined; ⌘-click opens them.
- You can scroll past the end of a pad until its last line is at the top of the window, as in VS Code.
- Drag the popover by its top bar to turn it into a window; the pin then keeps the window above others, and the × brings back the dropdown. Double-click the window's top bar to make it fill the screen (apart from the menu bar and Dock); double-click again to put it back.
- A second shortcut, "Open on top" in Settings (not set until you record one), opens the window above other windows until you next hide it, without changing "Keep above other windows".
- Settings covers the shortcuts, pad count and folder, theme, fonts, line height, window size (in columns × rows), what shows in the menu bar and Dock, and launch at login.

## Configuration

Optional `~/.config/scrap/config.json`, shared by the app and the CLI:

    { "folder": "~/notes", "pads": 7 }

`scrap add` puts text in the last empty pad, or appends to the last pad if none is empty. Use `-p N` to pick one.

## Links

`scrap://` links open a pad or add text, so other tools can talk to scrap:

    scrap://open?pad=3
    scrap://add?text=buy%20milk&pad=3      (pad is optional: it goes where `scrap add` would put it)

- Percent-encode the text (a space is `%20`, a newline `%0A`); a `+` is a plain plus. The limit is 20 KB.
- A link can never read a pad back, and an addition is announced at the bottom of the window. Turn it off in Settings > General.
- A browser bookmarklet that sends the page to scrap:

      javascript:location.href='scrap://add?text='+encodeURIComponent(document.title+'\n'+location.href)

- In Shortcuts, use *Open URL* with a `scrap://` link, or *Run Shell Script* with `scrap add "…"`.

## Development

    swift build
    swift test
    make app && open build/Scrap.app
    make icons   # regenerate the logo assets from scripts/make_icon.swift
    make demo    # regenerate the README screenshots and GIF (needs Pillow)
    make dist    # the universal release build the Homebrew formula installs

Work happens on feature branches and is squash-merged by pull request. See [CONTRIBUTING.md](CONTRIBUTING.md) and [TODO.md](TODO.md).

## Feedback and stars

scrap is free, and stays free. If it's useful to you, a ⭐ on the repo helps other people find it. Bugs and ideas are welcome in [Issues](https://github.com/Anubhavdxt/scrap/issues) and [Discussions](https://github.com/Anubhavdxt/scrap/discussions).

## License

MIT
