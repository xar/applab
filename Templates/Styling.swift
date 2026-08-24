// order: 60
// name: Styling
// blurb: A live reference sheet for looks -- drag the radius slider, pick an accent, and watch shapes, backgrounds, clipping and text restyle themselves.
// teaches: Color, RoundedRectangle, .background, .overlay, .clipShape, .cornerRadius, .opacity, .font
import SwiftUI

struct Swatch: Identifiable {
    let id: Int
    let name: String
    let color: Color
}

struct ContentView: View {
    @State private var radius: Double = 18
    @State private var accent = Color.blue
    @State private var faded = false

    // The iOS system palette, the same values Color.blue and friends carry.
    private let palette: [Swatch] = [
        Swatch(id: 0, name: "red", color: .red),
        Swatch(id: 1, name: "orange", color: .orange),
        Swatch(id: 2, name: "yellow", color: .yellow),
        Swatch(id: 3, name: "green", color: .green),
        Swatch(id: 4, name: "mint", color: .mint),
        Swatch(id: 5, name: "teal", color: .teal),
        Swatch(id: 6, name: "blue", color: .blue),
        Swatch(id: 7, name: "indigo", color: .indigo),
        Swatch(id: 8, name: "purple", color: .purple),
        Swatch(id: 9, name: "pink", color: .pink),
        Swatch(id: 10, name: "brown", color: .brown),
        Swatch(id: 11, name: "gray", color: .gray),
    ]

    private var cornerRadius: CGFloat { CGFloat(radius) }

    var body: some View {
        VStack(spacing: 0) {
            controls
            Divider()
            sheet
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(red: 0.95, green: 0.95, blue: 0.97))
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Styling").font(.largeTitle).bold()
                Spacer()
                Text("radius \(Int(radius))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Slider(value: $radius, in: 0...44)
            paletteRow
            Toggle("Fade the sheet", isOn: $faded).font(.subheadline)
        }
        .padding(20)
        .background(Color.white)
    }

    private var paletteRow: some View {
        VStack(spacing: 8) {
            swatchRow(Array(palette[0..<6]))
            swatchRow(Array(palette[6..<12]))
        }
    }

    private func swatchRow(_ row: [Swatch]) -> some View {
        HStack(spacing: 8) {
            ForEach(row) { swatch in
                RoundedRectangle(cornerRadius: cornerRadius * 0.4)
                    .fill(swatch.color)
                    .frame(height: 38)
                    .frame(maxWidth: .infinity)
                    // A selected chip gets a ring drawn *on top* of the fill.
                    .overlay(alignment: .center) {
                        if swatch.color == accent {
                            Image(systemName: "checkmark")
                                .font(.headline)
                                .foregroundStyle(.white)
                        }
                    }
                    .onTapGesture { accent = swatch.color }
            }
        }
    }

    // MARK: - The sheet

    private var sheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                shapesSection
                layeringSection
                clippingSection
                opacitySection
                symbolsSection
                typeSection
            }
            .padding(20)
            .opacity(faded ? 0.35 : 1)
        }
        .frame(maxHeight: .infinity)
    }

    private func section<Content: View>(_ title: String, _ note: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            Text(note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .cornerRadius(cornerRadius)
    }

    private var shapesSection: some View {
        section("Shapes", "Five primitives, each with .fill. Only RoundedRectangle takes a radius.") {
            HStack(spacing: 10) {
                Rectangle().fill(accent).frame(height: 56)
                RoundedRectangle(cornerRadius: cornerRadius).fill(accent).frame(height: 56)
                Capsule().fill(accent).frame(height: 56)
                Circle().fill(accent).frame(height: 56)
                Ellipse().fill(accent).frame(height: 56)
            }
        }
    }

    private var layeringSection: some View {
        section("background vs overlay", "Order matters: .background paints the rect as it is at that point in the chain.") {
            VStack(alignment: .leading, spacing: 12) {
                // Padding first, so the background covers text *and* padding.
                Text("padding, then background")
                    .font(.subheadline)
                    .padding(12)
                    .background(accent.opacity(0.25))
                    .cornerRadius(cornerRadius * 0.5)

                // Background first: it hugs the text, and the padding lands
                // outside it. This is the one people get wrong.
                Text("background, then padding")
                    .font(.subheadline)
                    .background(accent.opacity(0.25))
                    .padding(12)

                Text("overlay sits on top")
                    .font(.subheadline)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.92, green: 0.92, blue: 0.94))
                    .overlay(alignment: .trailing) {
                        Image(systemName: "chevron.right")
                            .foregroundStyle(accent)
                            .padding(.trailing, 12)
                    }
                    .cornerRadius(cornerRadius * 0.5)
            }
        }
    }

    private var clippingSection: some View {
        section("clipShape and cornerRadius", ".cornerRadius(r) is just .clipShape(RoundedRectangle(cornerRadius: r)).") {
            HStack(spacing: 12) {
                // clipShape takes any of the shapes, and cornerRadius is the
                // shorthand for the middle one.
                clipSample("Capsule", Capsule())
                clipSample("cornerRadius", RoundedRectangle(cornerRadius: cornerRadius))
                clipSample("Rectangle", Rectangle())
            }
        }
    }

    private func clipSample(_ title: String, _ shape: some Shape) -> some View {
        VStack(spacing: 6) {
            stripes
                .frame(height: 68)
                .clipShape(shape)
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
    }

    // Content that visibly bleeds past its bounds unless something clips it.
    private var stripes: some View {
        HStack(spacing: 0) {
            ForEach(0..<6) { i in
                accent.opacity(i % 2 == 0 ? 1 : 0.45)
            }
        }
    }

    private var opacitySection: some View {
        section("opacity", "Opacity applies to a whole subtree, so overlapping layers blend.") {
            ZStack {
                Circle().fill(accent).frame(width: 74, height: 74).offset(x: -26)
                Circle().fill(Color.orange).frame(width: 74, height: 74)
                Circle().fill(Color.mint).frame(width: 74, height: 74).offset(x: 26)
            }
            .opacity(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 84)
        }
    }

    private var symbolsSection: some View {
        section("Image(systemName:)", "Symbols follow .font for size and .foregroundStyle for colour.") {
            HStack(spacing: 16) {
                ForEach(["star.fill", "heart.fill", "bell", "gear", "house", "clock", "person"], id: \.self) { name in
                    Image(systemName: name)
                        .font(.title3)
                        .foregroundStyle(accent)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var typeSection: some View {
        section("Text", "Text styles carry a size and a weight; .bold() overrides only the weight.") {
            VStack(alignment: .leading, spacing: 8) {
                Text("largeTitle").font(.largeTitle)
                Text("title2 bold").font(.title2).bold()
                Text("headline").font(.headline).foregroundStyle(accent)
                Text("body").font(.body)
                Text("footnote, secondary").font(.footnote).foregroundStyle(.secondary)

                Text("lineLimit(2) truncates a long run of text instead of letting it push the layout around forever.")
                    .font(.caption)
                    .lineLimit(2)
                    .foregroundStyle(.secondary)

                Text("multilineTextAlignment(.center) centres every wrapped line")
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(accent.opacity(0.12))
                    .cornerRadius(cornerRadius * 0.5)
            }
        }
    }
}
