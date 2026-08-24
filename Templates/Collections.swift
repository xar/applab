// order: 40
// name: Collections
// blurb: Two dozen rows you can filter, select, tick off and delete -- with all three ForEach forms on screen at once.
// teaches: ForEach, Identifiable, ScrollView, selection, mutation
import SwiftUI

struct Entry: Identifiable {
    let id: Int
    var title: String
    var tag: String
    var done: Bool
}

struct ContentView: View {
    @State private var entries = ContentView.seed()
    @State private var selection: Int?
    @State private var filter: String?
    @State private var nextID = 24

    private let tags = ["Kernel", "Layout", "Docs"]

    // Derived state, not stored state: the filtered list is recomputed from
    // `entries` every pass, so a mutation anywhere shows up everywhere.
    private var visible: [Entry] {
        guard let filter else { return entries }
        return entries.filter { $0.tag == filter }
    }
    private var doneCount: Int { entries.filter(\.done).count }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
            Divider()
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Collections").font(.largeTitle).bold()
                Spacer()
                Text("\(entries.count) rows").font(.subheadline).foregroundStyle(.secondary)
            }
            Text(summary).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            progressStrip
            chips
        }
        .padding(20)
    }

    private var summary: String {
        let shown = visible.count == entries.count ? "all" : "\(visible.count) of \(entries.count)"
        guard let selection, let entry = entries.first(where: { $0.id == selection }) else {
            return "\(doneCount) done, showing \(shown) -- tap a title to select"
        }
        return "\(doneCount) done, showing \(shown) -- selected: \(entry.title)"
    }

    /// `ForEach(0..<n)` -- the range form. No identity to supply, so it suits
    /// fixed-length decoration like this progress ladder.
    private var progressStrip: some View {
        let filled = entries.isEmpty ? 0 : Int((Double(doneCount) / Double(entries.count) * 12).rounded())
        return HStack(spacing: 3) {
            ForEach(0..<12) { i in
                RoundedRectangle(cornerRadius: 3)
                    .fill(i < filled ? Color.green : Color(red: 0.90, green: 0.90, blue: 0.92))
                    .frame(width: 26, height: 8)
            }
        }
    }

    /// `ForEach(_:id:)` -- the plain-array form. `String` is Hashable but not
    /// Identifiable, so the key path does the identifying.
    private var chips: some View {
        HStack(spacing: 8) {
            chip("All", active: filter == nil) { filter = nil }
            ForEach(tags, id: \.self) { tag in
                chip(tag, active: filter == tag) { filter = tag }
            }
            Spacer(minLength: 0)
        }
    }

    private func chip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(active ? Color.white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(active ? Color.accentColor : Color(red: 0.93, green: 0.93, blue: 0.95))
            .cornerRadius(14)
            .onTapGesture(perform: action)
    }

    // MARK: - List

    /// `ForEach(_:)` over an Identifiable model -- the form you want for
    /// anything mutable, because identity survives insertion and deletion.
    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(visible) { entry in
                    row(entry)
                    Divider()
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func row(_ entry: Entry) -> some View {
        // Three separate tap targets side by side, never nested: hit testing
        // picks the last region registered, so an inner button loses to the
        // enclosing row. Lay them out as siblings and each one keeps its tap.
        HStack(spacing: 12) {
            Image(systemName: entry.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(entry.done ? .green : .gray)
                .frame(width: 32, height: 44)
                .onTapGesture { toggle(entry.id) }

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .foregroundStyle(entry.done ? .secondary : .primary)
                    .lineLimit(1)
                Text(entry.tag).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onTapGesture { selection = (selection == entry.id) ? nil : entry.id }

            Image(systemName: "trash")
                .foregroundStyle(.red)
                .frame(width: 44, height: 44)
                .onTapGesture { remove(entry.id) }
        }
        .padding(.horizontal, 16)
        .background(entry.id == selection ? Color(red: 0.90, green: 0.94, blue: 1.0) : .white)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 16) {
            Button("Add row") { add() }.bold()
            Button("Tick all") { for i in entries.indices { entries[i].done = true } }
            Spacer()
            Button("Reset") {
                entries = ContentView.seed()
                nextID = 24
                selection = nil
                filter = nil
            }
            .foregroundStyle(.red)
        }
        .font(.subheadline)
        .padding(20)
    }

    // MARK: - Mutation

    private func add() {
        let tag = filter ?? tags[nextID % tags.count]
        entries.insert(Entry(id: nextID, title: "New entry \(nextID)", tag: tag, done: false), at: 0)
        selection = nextID
        nextID += 1
    }

    private func toggle(_ id: Int) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.easeOut(duration: 0.2)) { entries[i].done.toggle() }
    }

    private func remove(_ id: Int) {
        entries.removeAll { $0.id == id }
        if selection == id { selection = nil }
    }

    private static func seed() -> [Entry] {
        let titles = [
            "Module shadowing", "Round-trip to Xcode", "Layout negotiation", "Hit testing",
            "Drag gestures", "Scroll clamping", "Lazy identity", "Text metrics cache",
            "Display-list diffing", "Native overlays", "Animation timeline", "Spring curves",
            "Environment reads", "State ordinals", "Frame resolution", "Stack flex math",
            "Symbol substitution", "Clip stack", "Opacity groups", "Corner radii",
            "Coverage manifest", "Template gallery", "Wasm ABI docs", "Bench harness",
        ]
        let tags = ["Kernel", "Layout", "Docs"]
        return titles.enumerated().map { i, title in
            Entry(id: i, title: title, tag: tags[i % 3], done: i % 4 == 0)
        }
    }
}
