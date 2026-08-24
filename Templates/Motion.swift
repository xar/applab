// order: 50
// name: Motion
// blurb: Tap Run and watch seven dots race the same distance under seven different curves.
// teaches: withAnimation, animation(_:value:), offset, opacity, spring
import SwiftUI

struct Lane: Identifiable {
    let id: Int
    let caption: String
    let animation: Animation
    let color: Color
}

struct ContentView: View {
    @State private var expanded = false
    @State private var moved = false

    private let travel: CGFloat = 221

    private let lanes = [
        Lane(id: 0, caption: "linear",    animation: .linear(duration: 0.6),    color: .gray),
        Lane(id: 1, caption: "easeIn",    animation: .easeIn(duration: 0.6),    color: .orange),
        Lane(id: 2, caption: "easeOut",   animation: .easeOut(duration: 0.6),   color: .teal),
        Lane(id: 3, caption: "easeInOut", animation: .easeInOut(duration: 0.6), color: .blue),
        Lane(id: 4, caption: "spring",    animation: .spring(response: 0.45, dampingFraction: 0.55), color: .purple),
        Lane(id: 5, caption: "0.2s",      animation: .easeInOut(duration: 0.2), color: .indigo),
        Lane(id: 6, caption: "1.4s",      animation: .easeInOut(duration: 1.4), color: .pink),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            card
            Divider()
            raceHeader
            track
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Motion").font(.largeTitle).bold()
            Text("Two ways to reach the timeline: a transaction around the state change, or a curve attached to a view.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    // MARK: - withAnimation
    //
    // The fade is deliberately the first animated value in the file. Animated
    // `opacity` and animated `offset` currently share one key space in the
    // shim, so a fade constructed after an offset collides with it and snaps
    // instead of tweening. Until that is fixed, fades go above slides.

    /// `withAnimation` opens a transaction around the mutation itself, so
    /// everything the closure touches -- here a fade and a slide -- rides the
    /// same spring without either view naming an animation.
    ///
    /// The card keeps a fixed height on purpose: only `offset` and `opacity`
    /// are sampled from the timeline, so a frame that changed size would jump
    /// to its new value while everything else tweened.
    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("withAnimation").font(.headline)
                Spacer()
                Text(expanded ? "tap to collapse" : "tap to expand")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("One closure, one spring -- the fade and the slide below both ride it.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Capsule()
                    .fill(Color.accentColor)
                    .frame(width: 150, height: 10)
            }
            .opacity(expanded ? 1 : 0)
            .offset(y: expanded ? 0 : 18)

            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 170, maxHeight: 170, alignment: .topLeading)
        .background(Color(red: 0.96, green: 0.96, blue: 0.98))
        .onTapGesture {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { expanded.toggle() }
        }
    }

    // MARK: - Curve comparison

    private var raceHeader: some View {
        HStack {
            Text("animation(_:value:)").font(.headline)
            Spacer()
            Button(moved ? "Send back" : "Run") { moved.toggle() }
                .font(.headline)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    /// One `moved` toggle, seven timelines: the curve travels with the view
    /// rather than with the event, which is what makes the comparison possible
    /// at all -- a single `withAnimation` could only pick one of these.
    private var track: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(lanes) { lane in
                HStack(spacing: 12) {
                    Text(lane.caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(width: 64, alignment: .leading)
                    dot(for: lane)
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private func dot(for lane: Lane) -> some View {
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color(red: 0.91, green: 0.91, blue: 0.93))
                .frame(width: travel + 24, height: 6)
            Circle()
                .fill(lane.color)
                .frame(width: 24, height: 24)
                .offset(x: moved ? travel : 0)
                .animation(lane.animation, value: moved)
        }
        .frame(width: travel + 24, height: 24)
    }
}
