// order: 80
// name: Roadmap
// blurb: A small real app -- list, selection, progress and text entry together.
// teaches: ScrollView, ForEach, Identifiable, ProgressView, TextField, disabled
import SwiftUI

struct Milestone: Identifiable {
    let id: Int
    var title: String
    var done: Bool
}

struct ContentView: View {
    @State private var items = [
        Milestone(id: 0, title: "Validate module shadowing", done: true),
        Milestone(id: 1, title: "Round-trip build to Xcode", done: true),
        Milestone(id: 2, title: "Layout negotiation", done: true),
        Milestone(id: 3, title: "Hit testing and gestures", done: true),
        Milestone(id: 4, title: "Lazy layout and identity", done: false),
        Milestone(id: 5, title: "Presentation layers", done: false),
        Milestone(id: 6, title: "Component grind, forever", done: false),
    ]
    @State private var draft = ""
    @State private var compact = false

    private var remaining: Int { items.filter { !$0.done }.count }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
            Divider()
            composer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Roadmap").font(.largeTitle).bold()
                Spacer()
                Text("\(remaining) left").font(.subheadline).foregroundStyle(.secondary)
            }
            ProgressView(value: Double(items.count - remaining), total: Double(items.count))
            Toggle("Compact rows", isOn: $compact).font(.subheadline)
        }
        .padding(20)
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(items) { item in
                    row(item)
                    Divider()
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func row(_ item: Milestone) -> some View {
        HStack(spacing: 12) {
            Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(item.done ? .green : .gray)
            Text(item.title)
                .foregroundStyle(item.done ? .secondary : .primary)
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, compact ? 8 : 14)
        .background(item.done ? Color(red: 0.96, green: 0.98, blue: 0.96) : .white)
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.2)) { toggle(item.id) }
        }
    }

    private var composer: some View {
        HStack(spacing: 12) {
            TextField("Add a milestone", text: $draft)
            Button("Add") {
                guard !draft.isEmpty else { return }
                items.append(Milestone(id: (items.map(\.id).max() ?? 0) + 1, title: draft, done: false))
                draft = ""
            }
            .bold()
            .disabled(draft.isEmpty)
        }
        .padding(20)
    }

    private func toggle(_ id: Int) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items[i].done.toggle()
    }
}
