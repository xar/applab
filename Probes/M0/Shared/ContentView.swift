import SwiftUI

struct ContentView: View {
    @State private var count = 0

    var body: some View {
        VStack(spacing: 12) {
            Text("Hello, world!")
                .font(.title)
                .foregroundStyle(.blue)

            Text("Count: \(count)")
                .font(.body)

            Button("Increment") {
                count += 1
            }
        }
        .frame(maxWidth: .infinity)
    }
}
