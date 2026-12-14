import AppKit
import ScrapCore
import SwiftUI

enum Appearance: String, CaseIterable, Identifiable {
    case auto, light, dark
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

/// Each pad has its own colour, repeating after seven.
enum PadColors {
    static let palette: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple, .systemPink]
    static func nsColor(for number: Int) -> NSColor { palette[(max(number, 1) - 1) % palette.count] }
    static func color(for number: Int) -> Color { Color(nsColor: nsColor(for: number)) }
}

func resolveTheme(family: String, appearance: Appearance, colorScheme: ColorScheme) -> Theme {
    let dark = appearance == .auto ? colorScheme == .dark : appearance == .dark
    return Themes.theme(family: family, dark: dark)
}

struct ContentView: View {
    /// Blur radius, in points, of the editor behind a panel that sits over it (search, Say hi, the clear confirmation).
    static let overlayBlur: CGFloat = 0.6
    @ObservedObject var model: EditorModel
    @AppStorage("themeFamily") private var family = Themes.defaultFamily
    @AppStorage("appearance") private var appearance = Appearance.auto
    @AppStorage("fontSize") private var fontSize = EditorFont.defaultSize
    @AppStorage("fontFamily") private var fontFamily = EditorFont.systemFamily
    @AppStorage("rendered") private var rendered = true
    @AppStorage("wrapLines") private var wrapLines = true
    @AppStorage("colorHighlights") private var colorHighlights = true
    @AppStorage("colorChips") private var colorChips = true
    @AppStorage("markers") private var markers = "hide"
    @AppStorage("vibrant") private var vibrant = false
    @AppStorage("customBullets") private var customBullets = ""
    @AppStorage("narrowColumn") private var narrowColumn = false
    @AppStorage("lineHeight") private var lineHeight = EditorFont.defaultLineHeight
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scrapWindowed) private var windowed

    private var overlayOpen: Bool { model.showSearch || model.showSayHi || model.showClear }

    private var theme: Theme { resolveTheme(family: family, appearance: appearance, colorScheme: colorScheme) }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(model: model, accent: Color(nsColor: NSColor(hex: theme.accent)))
                .background(Color(nsColor: NSColor(hex: theme.background)))   // solid: only the editor is see-through
            Divider()
            EditorView(text: $model.text, theme: theme, fontSize: fontSize, fontFamily: fontFamily, wrap: wrapLines,
                       colorHighlights: colorHighlights, colorChips: colorChips, markers: markers, rendered: rendered,
                       selection: $model.selection, customBullets: customBullets,
                       vibrant: vibrant, blur: overlayOpen ? Self.overlayBlur : 0, narrowColumn: narrowColumn,
                       lineHeight: lineHeight)
                .overlay(alignment: .bottom) { NoticeBanner(error: model.error, notice: model.notice) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A touch of blur on what is behind the search panel, so it reads as the thing in front.
        .blur(radius: overlayOpen ? Self.overlayBlur : 0)
        .animation(.easeOut(duration: 0.15), value: overlayOpen)
        // In a window the content runs under the (empty, transparent) title strip, so the top bar is the only bar.
        .ignoresSafeArea(.container, edges: windowed ? .top : [])
        .background { if vibrant { VibrantBackdrop() } }
        .background { shortcuts }
        .overlay { overlays }
        .onChange(of: model.showSearch) { _, open in if !open { refocus() } }
        .onChange(of: model.showClear) { _, open in if !open { refocus() } }
        .onChange(of: model.showSayHi) { _, open in if !open { refocus() } }
    }

    private func refocus() {
        DispatchQueue.main.async {
            guard !model.showSayHi else { return }
            NotificationCenter.default.post(name: .focusEditor, object: nil)
        }
    }

    /// Hidden buttons carry the keyboard shortcuts; the popover has no menu bar of its own.
    private var shortcuts: some View {
        Group {
            Button("Search All Pads") { model.openSearch(allPads: true) }.keyboardShortcut("k")
            Button("Find in This Pad") { model.openSearch(allPads: false) }.keyboardShortcut("f")
            Button("Next Pad") { model.step(1) }.keyboardShortcut("]")
            Button("Previous Pad") { model.step(-1) }.keyboardShortcut("[")
            Button("Next Pad (Tab)") { model.step(1) }.keyboardShortcut(.tab, modifiers: .control)
            Button("Previous Pad (Tab)") { model.step(-1) }.keyboardShortcut(.tab, modifiers: [.control, .shift])
            ForEach(1...min(model.padCount, 9), id: \.self) { n in
                let key = KeyEquivalent(Character("\(n)"))
                Button("Pad \(n)") { model.open(number: n) }.keyboardShortcut(key, modifiers: .command)
                Button("Pad \(n) (Control)") { model.open(number: n) }.keyboardShortcut(key, modifiers: .control)
            }
            Button("Increase Font Size") { MainMenu.Actions.shared.biggerFont() }.keyboardShortcut("=")
            Button("Clear Pad") { model.showClear = true }.keyboardShortcut(.delete, modifiers: [.command, .shift])
        }
        .opacity(0)
        .allowsHitTesting(false)
    }

    @ViewBuilder private var overlays: some View {
        if model.showSayHi { SayHiView(model: model, theme: theme) }
        if model.showSearch {
            ZStack {
                Color.black.opacity(0.3).onTapGesture { model.showSearch = false }
                VStack {
                    SearchView(model: model)
                        .id(model.searchesAllPads)   // ⌘K and ⌘F each start their own search
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .shadow(radius: 8)
                        .padding(.top, TopBar.height + 6)   // just under the top bar
                    Spacer(minLength: 0)
                }
            }
        }
        if model.showClear {
            ZStack {
                Color.black.opacity(0.3).onTapGesture { model.showClear = false }
                VStack(spacing: 12) {
                    Text("Clear “\(model.title(of: model.pad.number) ?? model.pad.name)”?").font(.headline)
                    Text("This can't be undone.").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button("Cancel") { model.showClear = false }.keyboardShortcut(.cancelAction)
                        Button("Clear Pad", role: .destructive) {
                            model.clearCurrent()
                            model.showClear = false
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .padding(20)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .shadow(radius: 12)
            }
        }
    }
}

struct TopBar: View {
    /// The height of the bar.
    static let height: CGFloat = 28
    @ObservedObject var model: EditorModel
    /// The theme's accent, for the open tab.
    let accent: Color
    @Environment(\.scrapWindowed) private var windowed
    @AppStorage("iconMode") private var iconMode = IconMode.menuBar
    @AppStorage("windowFloating") private var windowFloating = false
    @AppStorage("rendered") private var rendered = true
    @AppStorage("narrowColumn") private var narrowColumn = false

    private var canAttach: Bool { iconMode != .dock }

    var body: some View {
        HStack(spacing: 10) {
            Button { NotificationCenter.default.post(name: .closePopover, object: nil) } label: {
                Image(systemName: "xmark.circle")
            }
            .help(windowed ? "Hide the window" : "Close")
            PadTabs(model: model, accent: accent)
            Spacer(minLength: 8)
            Button { model.openSearch(allPads: true) } label: {
                Image(systemName: "magnifyingglass")
            }
            .help("Search all pads (⌘K)")
            if windowed {
                // Keeps the window above other windows. (Dragging the popover's top bar is what turns it into a window.)
                // Filled while the window is on top, whether from the setting or from the "open on top" hotkey.
                let pinned = windowFloating || model.onTopUntilHidden
                Button { NotificationCenter.default.post(name: .togglePin, object: nil) } label: {
                    Image(systemName: pinned ? "pin.fill" : "pin")
                }
                .help(pinned ? "Stop keeping this window above others" : "Keep this window above other windows")
            }
            Button { NotificationCenter.default.post(name: .toggleSettings, object: nil) } label: {
                Image(systemName: "gearshape")
            }
            .background(GearAnchor())
            .help("Settings (⌘,)")
            Button { narrowColumn.toggle() } label: {
                Image(systemName: narrowColumn ? "arrow.right.and.line.vertical.and.arrow.left" : "arrow.left.and.right")
            }
            .help(narrowColumn ? "Let the text fill the width" : "Keep the text to a column in the middle")
            Button { rendered.toggle() } label: { Image(systemName: rendered ? "eye" : "eye.slash") }
                .help(rendered ? "Show raw markdown (⌥⌘R)" : "Show rendered text (⌥⌘R)")
        }
        .buttonStyle(.plain)
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .frame(height: Self.height)
        .background { if windowed { WindowDragHandle() } else if canAttach { DetachDragHandle() } }
    }
}

/// Lets the empty parts of the top bar drag the window (the window has no title bar of its own to grab), and a
/// double-click there makes the window fill the screen, apart from the menu bar and Dock (another restores it).
struct WindowDragHandle: NSViewRepresentable {
    final class DragView: NSView {
        /// The drag is started below, not by macOS: macOS would also drag on the second click of a double-click, and once
        /// the window had shrunk back from filling the screen it moved the window to keep that spot under the pointer.
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            if event.clickCount == 2 {
                if !window.styleMask.contains(.fullScreen) { window.zoom(nil) }
            } else {
                window.performDrag(with: event)
            }
        }
    }
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}
}

/// Dragging the popover by its top bar pulls it off the menu bar icon into a window, as Tot's does.
struct DetachDragHandle: NSViewRepresentable {
    final class DragView: NSView {
        private var start: NSPoint?
        private var fired = false
        override func mouseDown(with event: NSEvent) { start = NSEvent.mouseLocation; fired = false }
        override func mouseUp(with event: NSEvent) { start = nil }
        override func mouseDragged(with event: NSEvent) {
            guard !fired, let start, DetachDrag.shouldDetach(from: start, to: NSEvent.mouseLocation) else { return }
            fired = true
            NotificationCenter.default.post(name: .detachDrag, object: event)
        }
    }
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}
}

/// When a press-and-drag on the popover's top bar has gone far enough to count as pulling it off.
enum DetachDrag {
    static let distance: CGFloat = 8
    static func shouldDetach(from start: NSPoint, to current: NSPoint) -> Bool {
        hypot(current.x - start.x, current.y - start.y) >= distance
    }
}

/// The pads as tabs. A tab shows its pad's title (the `# heading` on its first line), or its number when it has none;
/// the open tab is in the theme's accent. Double-click a tab, or right-click it, to rename it.
struct PadTabs: View {
    @ObservedObject var model: EditorModel
    let accent: Color
    @Local private var hovered: Int?
    @Local private var draft = ""
    @FocusState private var fieldFocused: Bool

    /// The widest a tab grows before its title is cut short.
    static let maxTabWidth: CGFloat = 120

    var body: some View {
        HStack(spacing: 2) {
            ForEach(model.pads) { pad in
                if model.renamingTab == pad.number { field(pad.number) } else { tab(pad) }
            }
        }
        .font(.system(size: 12))
    }

    private func tab(_ pad: Pad) -> some View {
        let current = pad.number == model.pad.number
        let title = model.title(of: pad.number)
        let style: AnyShapeStyle = current ? AnyShapeStyle(accent) : (pad.isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
        return CappedWidth(max: Self.maxTabWidth) {
            Text(title ?? "\(pad.number)")
                .fontWeight(current ? .medium : .regular)
                .lineLimit(1)
                .truncationMode(.tail)
                .foregroundStyle(style)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
        }
        .background(RoundedRectangle(cornerRadius: 5).fill(current ? accent.opacity(0.15) : Color.primary.opacity(hovered == pad.number ? 0.07 : 0)))
        .contentShape(Rectangle())
        .onHover { inside in hovered = inside ? pad.number : (hovered == pad.number ? nil : hovered) }
        .onTapGesture { model.open(pad) }
        .simultaneousGesture(TapGesture(count: 2).onEnded { startRenaming(pad.number) })
        .contextMenu { Button("Rename…") { startRenaming(pad.number) } }
        .help(title.map { "\($0) (⌘\(pad.number))" } ?? "Pad \(pad.number). Double-click to give it a title")
    }

    private func field(_ number: Int) -> some View {
        TextField("Title", text: $draft)
            .textFieldStyle(.plain)
            .focused($fieldFocused)
            .onSubmit { commit(number) }
            .onExitCommand { finishRenaming() }
            .onChange(of: fieldFocused) { _, focused in if !focused { commit(number) } }
            .onAppear { DispatchQueue.main.async { fieldFocused = true } }
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .frame(width: Self.maxTabWidth)
            .background(RoundedRectangle(cornerRadius: 5).strokeBorder(accent.opacity(0.6), lineWidth: 1))
    }

    private func startRenaming(_ number: Int) {
        model.open(number: number)
        draft = model.title(of: number) ?? ""
        model.renamingTab = number
    }

    private func commit(_ number: Int) {
        guard model.renamingTab == number else { return }   // Return already saved it before the field lost focus
        model.retitle(number, to: draft)
        finishRenaming()
    }

    private func finishRenaming() {
        model.renamingTab = nil
        DispatchQueue.main.async { NotificationCenter.default.post(name: .focusEditor, object: nil) }
    }
}

/// Sizes its one view to fit its content, but never wider than `max`. (A `frame(maxWidth:)` would instead grow to
/// fill the room it is offered, so a row of tabs would share the bar out equally and cut titles short.)
struct CappedWidth: Layout {
    let max: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = Swift.min(proposal.width ?? .infinity, max)
        return subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: proposal.height)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

/// An error or a notice (a sync conflict, text added by a link), at the bottom of the editor while there is one.
struct NoticeBanner: View {
    let error: String?
    let notice: String?

    var body: some View {
        if let message = error ?? notice {
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(error == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.red))
                .lineLimit(2)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 7))
                .padding(8)
                .transition(.opacity)
        }
    }
}

/// Lets the settings popover attach to the gear button. The view registers itself when it joins a window, so the
/// anchor is always the gear of whichever editor (popover or window) is on screen.
struct GearAnchor: NSViewRepresentable {
    final class AnchorView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { SettingsAnchor.registry.register(self) }
        }
    }

    func makeNSView(context: Context) -> NSView { AnchorView() }
    func updateNSView(_ view: NSView, context: Context) {}
}
