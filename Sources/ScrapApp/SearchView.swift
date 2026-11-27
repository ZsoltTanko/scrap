import ScrapCore
import SwiftUI

/// ⌘K searches the text of every pad, best matches first; ⌘F only the open pad, every matching line in order.
struct SearchView: View {
    /// The panel's width.
    static let width: CGFloat = 340
    /// The size of the result text.
    static let fontSize: CGFloat = 12
    @ObservedObject var model: EditorModel
    @StateObject private var search: SearchModel
    private let allPads: Bool

    init(model: EditorModel) {
        self.model = model
        let allPads = model.searchesAllPads
        self.allPads = allPads
        _search = StateObject(wrappedValue: SearchModel(lineByLine: !allPads, pads: { model.searchTexts() }))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.secondary)
                SearchField(text: $search.query, placeholder: allPads ? "Search all pads" : "Find in this pad",
                            onMove: search.move, onSubmit: activate, onCancel: { model.showSearch = false })
                    .frame(height: 18)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            Divider()
            content
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        if search.isBlank {
            note(allPads ? "Type to search every pad" : "Type to search this pad")
        } else if search.result.hits.isEmpty {
            note("No matches")
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        if search.result.isClosest {
                            Text("Closest matches").font(.system(size: 10)).foregroundStyle(.secondary)
                                .padding(.horizontal, 10).padding(.top, 5).padding(.bottom, 1)
                        }
                        ForEach(Array(search.result.hits.enumerated()), id: \.element.id) { index, hit in
                            row(hit, selected: index == search.selection)
                                .id(hit.id)
                                .onTapGesture { search.selection = index; activate() }
                        }
                    }
                }
                .onChange(of: search.selection) { _, new in
                    if search.result.hits.indices.contains(new) { proxy.scrollTo(search.result.hits[new].id) }
                }
            }
            .frame(maxHeight: 220)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 7)
    }

    private func row(_ hit: SearchHit, selected: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if allPads {
                // Which tab the hit is in: its title, or its number.
                Text(model.title(of: hit.pad) ?? "\(hit.pad)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 56, alignment: .leading)
            }
            Text(highlighted(hit)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.system(size: Self.fontSize))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(selected ? Color.accentColor.opacity(0.25) : .clear)
        .contentShape(Rectangle())
    }

    private func highlighted(_ hit: SearchHit) -> AttributedString {
        var text = AttributedString(hit.text)
        let ns = hit.text as NSString
        for range in hit.matches where NSMaxRange(range) <= ns.length {
            guard let r = Range(range, in: hit.text), let a = AttributedString.Index(r.lowerBound, within: text),
                  let b = AttributedString.Index(r.upperBound, within: text) else { continue }
            text[a..<b].font = .system(size: Self.fontSize, weight: .bold)
            text[a..<b].backgroundColor = Color.accentColor.opacity(0.3)
        }
        return text
    }

    private func activate() {
        if let hit = search.selected { model.openResult(hit) }
    }
}
