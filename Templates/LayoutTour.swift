// order: 20
// name: Layout Tour
// blurb: coloured blocks that show how a stack, a spacer and a frame argue about size.
// teaches: VStack, HStack, ZStack, Spacer, .frame, alignment, .layoutPriority, .fixedSize, .padding
import SwiftUI

struct ContentView: View {
    @State private var stretch = false
    @State private var prioritise = false
    @State private var pin: Alignment = .topLeading

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Layout Tour").font(.largeTitle).bold()
                spacerSection
                frameSection
                alignmentSection
                prioritySection
                fixedSizeSection
                zstackSection
            }
            .padding(20)
        }
    }

    // MARK: - Spacer

    private var spacerSection: some View {
        section("1. Spacer",
                "A Spacer takes every point left over, so the two blocks are pushed apart. It is flexible only along the stack's axis -- inside an HStack it has no height of its own.") {
            HStack(spacing: 0) {
                block("leading", .blue)
                Spacer()
                block("trailing", .indigo)
            }
            .padding(8)
            .background(Color.gray.opacity(0.15))
            .cornerRadius(10)
        }
    }

    // MARK: - frame

    private var frameSection: some View {
        section("2. .frame",
                "A fixed .frame(width:height:) proposes exactly that size downwards. .frame(maxWidth: .infinity) instead passes the parent's proposal on, which is what makes a view stretch.") {
            VStack(alignment: .leading, spacing: 10) {
                block(".frame(width: 140)", .teal, width: 140)
                block(stretch ? ".frame(maxWidth: .infinity)" : ".frame(width: 140)", .green,
                      width: stretch ? nil : 140)
                    .frame(maxWidth: stretch ? .infinity : nil, alignment: .leading)
                Toggle("Stretch the green block", isOn: $stretch).font(.subheadline)
            }
        }
    }

    // MARK: - alignment

    private var alignmentSection: some View {
        section("3. Alignment",
                "Alignment appears twice: on the stack, deciding how children of different sizes line up across its axis, and on a .frame, deciding where a small child sits in a big box.") {
            VStack(alignment: .leading, spacing: 12) {
                Text("HStack(alignment: .bottom)").font(.caption2).foregroundStyle(.secondary)
                HStack(alignment: .bottom, spacing: 8) {
                    block("64", .purple, width: 60, height: 64)
                    block("32", .purple, width: 60, height: 32)
                    block("48", .purple, width: 60, height: 48)
                }

                Text(".frame(height: 90, alignment: …) -- tap the box").font(.caption2).foregroundStyle(.secondary)
                block("me", .orange, width: 70)
                    .frame(maxWidth: .infinity, minHeight: 90, alignment: pin)
                    .background(Color.orange.opacity(0.15))
                    .cornerRadius(10)
                    .onTapGesture { pin = pin == .topLeading ? .bottomTrailing : .topLeading }
            }
        }
    }

    // MARK: - layoutPriority

    private var prioritySection: some View {
        section("4. .layoutPriority",
                "When an HStack cannot fit everything it shares the shortfall out. A higher layout priority is served first, so the marked label keeps its full width and the other one wraps.") {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text("A long label that wants room")
                        .layoutPriority(prioritise ? 1 : 0)
                        .padding(6)
                        .background(Color.blue.opacity(0.18))
                    Text("and another one just as greedy")
                        .padding(6)
                        .background(Color.red.opacity(0.18))
                }
                .frame(width: 300, alignment: .leading)

                Toggle("Give the blue label priority", isOn: $prioritise).font(.subheadline)
            }
        }
    }

    // MARK: - fixedSize

    private var fixedSizeSection: some View {
        section("5. .fixedSize",
                "Both boxes are 150pt wide. .fixedSize(horizontal:) tells the child to ignore the proposal and report its ideal width instead, so the text refuses to wrap and spills out.") {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("wraps").font(.caption2).foregroundStyle(.secondary)
                    Text("proposal respected")
                        .padding(6)
                        .background(Color.mint.opacity(0.3))
                        .frame(width: 150, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("fixedSize").font(.caption2).foregroundStyle(.secondary)
                    Text("proposal ignored")
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(6)
                        .background(Color.pink.opacity(0.3))
                        .frame(width: 150, alignment: .leading)
                }
            }
        }
    }

    // MARK: - ZStack

    private var zstackSection: some View {
        section("6. ZStack",
                "A ZStack sizes itself to its largest child and aligns the rest against it -- no negotiation over space, only over position.") {
            ZStack(alignment: .bottomTrailing) {
                block("back", .indigo, width: 200, height: 100)
                block("front", .yellow, width: 90, height: 44)
            }
        }
    }

    // MARK: - Building blocks

    private func section<Content: View>(_ title: String, _ note: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text(title).font(.headline)
            Text(note).font(.caption).foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func block(_ title: String, _ color: Color,
                       width: CGFloat? = nil, height: CGFloat = 44) -> some View {
        Text(title)
            .font(.caption)
            .lineLimit(1)
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(width: width, height: height)
            .background(color)
            .cornerRadius(8)
    }
}
