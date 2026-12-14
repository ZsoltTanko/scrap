<p align="center"><img src="docs/logo.png" width="128" alt="scrap logo"></p>

# scrap

A scratchpad that lives in the Mac's menu bar: a fixed set of pads (7 by default), each a plain Markdown file with a tab of its own. A native Swift app for macOS 14 or later.

It started as a fork of [Anubhavdxt/scrap](https://github.com/Anubhavdxt/scrap) and has since gone its own way.

<p align="center"><img src="docs/demo.gif" width="640" alt="Typing a note in scrap, then searching every pad"></p>

- **Plain files:** pads are `1.md` … `N.md` in a folder you choose, iCloud Drive by default. No account, nothing to export
- **Tabs:** a tab for each pad, titled by the `# heading` on its first line (double-click a tab to rename it); switch with `⌘1`–`⌘9` or `⌃1`–`⌃9`
- **Search:** every pad with `⌘K`, or only the open one with `⌘F`; a typo still finds the word
- **Live Markdown:** styled as you type, and the `#`, `**` and backticks hide away from the line you're editing (a `---` divider becomes a line). Code blocks are coloured per language, and colour codes like `#0352BF` get a colour chip
- **Raw view:** `⌥⌘R`, or the eye at the top right, shows the same colours with every mark visible
- **Narrow column:** the arrows beside the eye keep the text to a column in the middle of a wide window
- **Bullets and tasks:** `- [ ]` tasks and smart bullets (○ ● □ ■ ▷ ▶ ☆ ★ and more, plus your own) flip between open and done when you click them
- **Themes:** 10 themes in dark and light (Squint, the default, has the plain macOS window colours), an optional see-through background, and alternate Dock icons
- **Menu bar, Dock or both:** a popover, or a resizable window you can pin above other windows or make full screen
- **Sync-safe:** if sync leaves a conflicting copy of a pad, both versions are kept
- **Light:** no web view and no Electron, roughly 25–60 MB of memory and no CPU when idle

<p align="center">
  <img src="docs/screenshot-hero.png" width="32%" alt="The Squint theme, dark: tabs titled by their headings, tasks and a code block">
  <img src="docs/screenshot-search.png" width="32%" alt="Search across all pads, with a typo">
  <img src="docs/screenshot-light.png" width="32%" alt="The Squint theme, light">
</p>

## Build and install

Building needs only the Xcode Command Line Tools (`xcode-select --install`). From a clone of this repository:

    make install

That builds `Scrap.app` and copies it into `/Applications`; `make uninstall` removes it. Your pads are never touched.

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

## Development

    swift build
    swift test
    make app && open build/Scrap.app
    make icons   # regenerate the logo assets from scripts/make_icon.swift

[docs/QA.md](docs/QA.md) is a checklist for what the tests can't see.

Don't use SwiftUI's `@State`: on the macOS 27 SDK it is a macro that only Xcode can expand, and the app must build with just the Command Line Tools. Use `@Local` instead (same behaviour; `Sources/ScrapApp/LocalState.swift`). A test enforces this, and `scripts/check-clt.sh` checks that the app builds with only the Command Line Tools.

## License

MIT
