// order: 10
// name: Counter
// blurb: a number you can push up and down -- the smallest thing that is really a SwiftUI app.
// teaches: @State, Button, VStack, HStack, .font, .foregroundStyle, .padding
import SwiftUI

struct ContentView: View {
    // @State is the whole trick: mutate it and the body runs again.
    @State private var count = 0

    var body: some View {
        VStack(spacing: 32) {
            Text("Counter")
                .font(.largeTitle)
                .bold()

            readout
            buttons

            Button("Reset") { count = 0 }
                .font(.body)
                .foregroundStyle(.secondary)
                .disabled(count == 0)

            Spacer()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var readout: some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.system(size: 72, weight: .bold))
                .foregroundStyle(count < 0 ? .red : .primary)
            Text(count == 1 ? "tap" : "taps")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var buttons: some View {
        HStack(spacing: 16) {
            circleButton("minus") { count -= 1 }
            circleButton("plus") { count += 1 }
        }
    }

    // Pulling a repeated piece into a small function keeps `body` readable --
    // exactly the same habit as on the real SwiftUI.
    private func circleButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(Color.blue)
                .clipShape(Circle())
        }
    }
}
