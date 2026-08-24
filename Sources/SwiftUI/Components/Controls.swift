// Shape 3 wherever possible: Button, Toggle, Label and Stepper add no kernel
// surface at all. Slider, TextField and ProgressView are shape 2 leaves only
// because they need their own resolved width, which no composite can see
// without `GeometryReader` (not implemented -- a T0 compile error today).

public struct Button<Label: View>: View {
    @Environment(\.tint) private var tint
    @Environment(\.isEnabled) private var isEnabled

    let action: () -> Void
    let label: Label

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    public var body: some View {
        label
            .foregroundStyle(isEnabled ? tint : tint.opacity(0.35))
            .onTapGesture(perform: action)
    }
}

extension Button where Label == Text {
    public init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) {
        self.init(action: action) { Text(titleKey) }
    }
    public init<S: StringProtocol>(_ title: S, action: @escaping () -> Void) {
        self.init(action: action) { Text(title) }
    }
}

public struct Toggle<Label: View>: View {
    @Binding var isOn: Bool
    let label: Label

    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self._isOn = isOn
        self.label = label()
    }

    public var body: some View {
        HStack(spacing: 8) {
            label
            Spacer(minLength: 8)
            Capsule()
                .fill(isOn ? Color.green : Color(233, 233, 235))
                .frame(width: 51, height: 31)
                .overlay(alignment: .leading) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 27, height: 27)
                        .padding(2)
                        .offset(x: isOn ? 20 : 0)
                }
                .onTapGesture { withAnimation(.spring(response: 0.3)) { isOn.toggle() } }
        }
    }
}

extension Toggle where Label == Text {
    public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(titleKey) }
    }
    public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { Text(title) }
    }
}

public struct Label<Title: View, Icon: View>: View {
    let title: Title
    let icon: Icon

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title(); self.icon = icon()
    }

    public var body: some View {
        HStack(spacing: 6) {
            icon
            title
        }
    }
}

extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, systemImage: String) {
        self.init(title: { Text(titleKey) }, icon: { Image(systemName: systemImage) })
    }
    public init<S: StringProtocol>(_ title: S, systemImage: String) {
        self.init(title: { Text(title) }, icon: { Image(systemName: systemImage) })
    }
}

public struct Stepper<Label: View>: View {
    let label: Label
    let onIncrement: () -> Void
    let onDecrement: () -> Void

    public init(onIncrement: @escaping () -> Void, onDecrement: @escaping () -> Void,
                @ViewBuilder label: () -> Label) {
        self.label = label(); self.onIncrement = onIncrement; self.onDecrement = onDecrement
    }

    public var body: some View {
        HStack(spacing: 8) {
            label
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                Image(systemName: "minus")
                    .frame(width: 45, height: 32)
                    .onTapGesture(perform: onDecrement)
                Divider().frame(width: 1, height: 20)
                Image(systemName: "plus")
                    .frame(width: 45, height: 32)
                    .onTapGesture(perform: onIncrement)
            }
            .background(Color(233, 233, 235))
            .cornerRadius(8)
        }
    }
}

extension Stepper where Label == Text {
    public init(_ titleKey: LocalizedStringKey, value: Binding<Int>, in range: ClosedRange<Int> = Int.min...Int.max, step: Int = 1) {
        self.init(onIncrement: { value.wrappedValue = min(range.upperBound, value.wrappedValue + step) },
                  onDecrement: { value.wrappedValue = max(range.lowerBound, value.wrappedValue - step) },
                  label: { Text(titleKey) })
    }
}

public struct Slider: PrimitiveView {
    @Binding var value: Double
    let bounds: ClosedRange<Double>
    @Environment(\.tint) private var tint
    @Environment(\.isEnabled) private var isEnabled

    public init(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1) {
        self._value = value
        self.bounds = bounds
    }
    public init(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1, step: Double) {
        self.init(value: value, in: bounds)
    }

    private static let thumb: CGFloat = 27
    private static let track: CGFloat = 4

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        CGSize(width: proposal.width ?? 200, height: Slider.thumb)
    }

    public func render(in rect: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        let span = bounds.upperBound - bounds.lowerBound
        let fraction = span > 0 ? (value - bounds.lowerBound) / span : 0
        let travel = max(0, rect.width - Slider.thumb)
        let thumbX = rect.minX + travel * min(1, max(0, fraction))

        let trackRect = CGRect(x: rect.minX, y: rect.midY - Slider.track / 2,
                               width: rect.width, height: Slider.track)
        ctx.fill(trackRect, color: Color(120, 120, 128, 0.16), cornerRadius: Slider.track / 2)
        ctx.fill(CGRect(x: rect.minX, y: trackRect.minY,
                        width: thumbX + Slider.thumb / 2 - rect.minX, height: Slider.track),
                 color: env.isEnabled ? env.tint : .gray, cornerRadius: Slider.track / 2)
        ctx.fillEllipse(CGRect(x: thumbX, y: rect.midY - Slider.thumb / 2,
                               width: Slider.thumb, height: Slider.thumb), color: .white)

        guard env.isEnabled else { return }
        let lower = bounds.lowerBound
        let binding = _value
        ctx.register(HitRegion(rect: rect, onDrag: { drag, _ in
            let t = travel > 0 ? (drag.location.x - rect.minX - Slider.thumb / 2) / travel : 0
            binding.wrappedValue = lower + span * min(1, max(0, t))
        }))
    }
}

public struct ProgressView: PrimitiveView {
    let fraction: Double?
    @Environment(\.tint) private var tint

    public init() { self.fraction = nil }
    public init(value: Double?, total: Double = 1.0) {
        self.fraction = value.map { total > 0 ? $0 / total : 0 }
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        CGSize(width: proposal.width ?? 200, height: 4)
    }

    public func render(in rect: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        ctx.fill(rect, color: Color(120, 120, 128, 0.16), cornerRadius: rect.height / 2)
        // An indeterminate spinner needs a continuous animation source; until
        // that exists it renders at one third rather than pretending to spin.
        let f = min(1, max(0, fraction ?? 0.33))
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width * f, height: rect.height),
                 color: env.tint, cornerRadius: rect.height / 2)
    }
}

public struct TextField<Label: View>: PrimitiveView {
    @Binding var text: String
    let placeholder: String

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        CGSize(width: proposal.width ?? 200, height: env.resolvedFont.lineHeight + 8)
    }

    public func render(in rect: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        // The native-overlay escape hatch: the browser owns caret, selection,
        // IME and the on-screen keyboard. TextEditor, VideoPlayer and Map will
        // all reuse this exact primitive.
        let binding = _text
        ctx.nativeOverlay(OverlaySlot(
            id: OverlayRegistry.next(),
            rect: rect,
            text: text,
            placeholder: placeholder,
            font: env.resolvedFont,
            color: env.foregroundStyle,
            commit: { binding.wrappedValue = $0 }))
    }
}

extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>) {
        self._text = text
        self.placeholder = titleKey.value
    }
    public init<S: StringProtocol>(_ title: S, text: Binding<String>) {
        self._text = text
        self.placeholder = String(title)
    }
}
