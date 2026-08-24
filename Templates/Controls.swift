// order: 30
// name: Controls
// blurb: every interactive control there is, wired to real state, with its value shown next to it.
// teaches: Button, Toggle, Slider, Stepper, TextField, ProgressView, Label, Divider, .disabled, .tint
import SwiftUI

struct ContentView: View {
    @State private var taps = 0
    @State private var notify = true
    @State private var volume = 0.4
    @State private var servings = 2
    @State private var name = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                buttonRow
                toggleRow
                sliderRow
                stepperRow
                textFieldRow
                progressRow
                labelRow
            }
            .padding(20)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Controls").font(.largeTitle).bold()
            Text("Everything below is live. Poke it and watch the value on the right.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom, 20)
    }

    // MARK: - Rows

    private var buttonRow: some View {
        row("Button", value: "\(taps)") {
            HStack(spacing: 12) {
                Button("Tap me") { taps += 1 }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.12))
                    .cornerRadius(10)
                // A disabled button dims through the environment, so the label
                // fades and the tap region is never registered at all.
                Button("Undo") { taps -= 1 }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.gray.opacity(0.12))
                    .cornerRadius(10)
                    .disabled(taps == 0)
                Spacer()
            }
        }
    }

    private var toggleRow: some View {
        row("Toggle", value: notify ? "on" : "off") {
            Toggle("Notifications", isOn: $notify)
        }
    }

    private var sliderRow: some View {
        row("Slider", value: percent(volume)) {
            Slider(value: $volume, in: 0...1)
                .tint(.orange)
        }
    }

    private var stepperRow: some View {
        row("Stepper", value: "\(servings)") {
            Stepper("Servings", value: $servings, in: 1...12)
        }
    }

    private var textFieldRow: some View {
        row("TextField", value: name.isEmpty ? "empty" : "\(name.count) chars") {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Your name", text: $name)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.gray.opacity(0.12))
                    .cornerRadius(8)
                Text(name.isEmpty ? "Hello, stranger." : "Hello, \(name).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var progressRow: some View {
        row("ProgressView", value: percent(volume)) {
            // Driven by the slider above, so it is obvious that two views can
            // read the same piece of state.
            ProgressView(value: volume)
                .tint(.green)
        }
    }

    private var labelRow: some View {
        row("Label", value: "static") {
            VStack(alignment: .leading, spacing: 10) {
                Label("Alerts are \(notify ? "on" : "off")", systemImage: notify ? "bell" : "xmark.circle.fill")
                    .foregroundStyle(notify ? .blue : .secondary)
                Label("\(taps) taps recorded", systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Building blocks

    /// Every row is a titled band with the control on the left and its current
    /// value pinned to the right, so state changes are impossible to miss.
    private func row<Content: View>(_ title: String, value: String,
                                    @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer(minLength: 12)
                Text(value)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.blue.opacity(0.12))
                    .cornerRadius(6)
            }
            content()
            Divider()
        }
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func percent(_ v: Double) -> String { "\(Int((v * 100).rounded()))%" }
}
