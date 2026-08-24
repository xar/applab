/// Every modifier in the library is `ModifiedContent` plus one `ViewDecorator`.
/// Adding a modifier means adding a decorator struct and one `View` extension
/// method -- no kernel change, ever.
public struct ModifiedContent<Content: View, Decorator: ViewDecorator>: DecoratedView {
    let content: Content
    let dec: Decorator
    init(content: Content, decorator: Decorator) { self.content = content; self.dec = decorator }
    public var decorator: any ViewDecorator { dec }
    public var decoratedContent: any View { content }
}

// MARK: - Environment writers (cost nothing at layout time)

struct _FontDecorator: ViewDecorator {
    let font: Font?
    func modifyEnvironment(_ env: inout EnvironmentValues) { if let font { env.font = font } }
}

struct _FontWeightDecorator: ViewDecorator {
    let weight: Font.Weight
    func modifyEnvironment(_ env: inout EnvironmentValues) { env.fontWeight = weight }
}

struct _ForegroundDecorator: ViewDecorator {
    let color: Color
    func modifyEnvironment(_ env: inout EnvironmentValues) { env.foregroundStyle = color }
}

struct _TintDecorator: ViewDecorator {
    let color: Color
    func modifyEnvironment(_ env: inout EnvironmentValues) { env.tint = color }
}

struct _DisabledDecorator: ViewDecorator {
    let disabled: Bool
    func modifyEnvironment(_ env: inout EnvironmentValues) { if disabled { env.isEnabled = false } }
}

struct _LineLimitDecorator: ViewDecorator {
    let limit: Int?
    func modifyEnvironment(_ env: inout EnvironmentValues) { env.lineLimit = limit }
}

struct _TextAlignDecorator: ViewDecorator {
    let alignment: HorizontalAlignment
    func modifyEnvironment(_ env: inout EnvironmentValues) { env.multilineTextAlignment = alignment }
}

// MARK: - Geometry

struct _PaddingDecorator: ViewDecorator {
    let insets: EdgeInsets

    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        let inner = ProposedViewSize(
            width: proposal.width.map { max(0, $0 - insets.horizontal) },
            height: proposal.height.map { max(0, $0 - insets.vertical) })
        let size = child.sizeThatFits(inner)
        return CGSize(width: size.width + insets.horizontal, height: size.height + insets.vertical)
    }

    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        child.place(in: bounds.insetBy(insets))
    }
}

struct _FrameDecorator: ViewDecorator {
    var minWidth: CGFloat?, idealWidth: CGFloat?, maxWidth: CGFloat?
    var minHeight: CGFloat?, idealHeight: CGFloat?, maxHeight: CGFloat?
    var alignment: Alignment

    private func resolve(_ proposal: ProposedViewSize, _ child: LayoutSubview) -> (outer: CGSize, inner: CGSize) {
        // The frame proposes its own resolved size downwards, which is what
        // makes `.frame(maxWidth: .infinity)` stretch a child rather than just
        // padding around it.
        var w = idealWidth ?? proposal.width
        if let maxWidth { w = maxWidth == .infinity ? (proposal.width ?? w) : min(w ?? maxWidth, maxWidth) }
        if let minWidth { w = max(w ?? minWidth, minWidth) }
        var h = idealHeight ?? proposal.height
        if let maxHeight { h = maxHeight == .infinity ? (proposal.height ?? h) : min(h ?? maxHeight, maxHeight) }
        if let minHeight { h = max(h ?? minHeight, minHeight) }

        let inner = child.sizeThatFits(ProposedViewSize(width: w, height: h))
        var outer = inner
        if idealWidth != nil || minWidth != nil || maxWidth != nil { outer.width = w ?? inner.width }
        if idealHeight != nil || minHeight != nil || maxHeight != nil { outer.height = h ?? inner.height }
        if let minWidth { outer.width = max(outer.width, minWidth) }
        if let minHeight { outer.height = max(outer.height, minHeight) }
        return (outer, inner)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        resolve(proposal, child).outer
    }

    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        let (_, inner) = resolve(ProposedViewSize(bounds.size), child)
        let o = alignment.origin(child: inner, in: bounds.size)
        child.place(in: CGRect(x: bounds.minX + o.x, y: bounds.minY + o.y,
                               width: inner.width, height: inner.height))
    }
}

struct _FixedSizeDecorator: ViewDecorator {
    let horizontal: Bool, vertical: Bool
    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        child.sizeThatFits(ProposedViewSize(width: horizontal ? nil : proposal.width,
                                            height: vertical ? nil : proposal.height))
    }
}

struct _PriorityDecorator: ViewDecorator {
    let value: Double
    var priorityDelta: Double? { value }
}

struct _OffsetDecorator: ViewDecorator {
    let key: Int
    let x: CGFloat, y: CGFloat
    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        let dx = AnimationTimeline.value(for: key, slot: 0, target: x)
        let dy = AnimationTimeline.value(for: key, slot: 1, target: y)
        child.place(in: bounds.offsetBy(dx: dx, dy: dy))
    }
}

// MARK: - Painting

struct _BackgroundDecorator: ViewDecorator {
    let background: any View
    let alignment: Alignment

    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        // The background is resolved and laid out into the child's own frame,
        // which is why `.background(Color.red)` fills exactly the padded rect.
        let nodes = resolve(background, env: env)
        let node = Node(.layout(_FillLayout(alignment: alignment), nodes), env: env)
        node.frame = bounds
        node.placeChildren()
        node.paint(into: &ctx)
        child(&ctx)
    }
}

struct _OverlayDecorator: ViewDecorator {
    let overlay: any View
    let alignment: Alignment

    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        child(&ctx)
        let nodes = resolve(overlay, env: env)
        let node = Node(.layout(_FillLayout(alignment: alignment), nodes), env: env)
        node.frame = bounds
        node.placeChildren()
        node.paint(into: &ctx)
    }
}

struct _FillLayout: Layout {
    let alignment: Alignment
    func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews) {
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(bounds.size))
            let o = alignment.origin(child: size, in: bounds.size)
            s.place(in: CGRect(x: bounds.minX + o.x, y: bounds.minY + o.y,
                               width: size.width, height: size.height))
        }
    }
}

struct _OpacityDecorator: ViewDecorator {
    let key: Int
    let value: Double
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        ctx.pushOpacity(AnimationTimeline.value(for: key, slot: 0, target: value))
        child(&ctx)
        ctx.pop()
    }
}

struct _ClipShapeDecorator: ViewDecorator {
    let shape: any Shape
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        shape.clip(in: bounds, into: &ctx)
        child(&ctx)
        ctx.pop()
    }
}

struct _IgnoreSafeAreaDecorator: ViewDecorator {
    let edges: Edge.Set

    private func expanded(_ rect: CGRect) -> CGRect {
        let s = Runtime.safeArea
        let top = edges.contains(.top) ? s.top : 0
        let leading = edges.contains(.leading) ? s.leading : 0
        let bottom = edges.contains(.bottom) ? s.bottom : 0
        let trailing = edges.contains(.trailing) ? s.trailing : 0
        return CGRect(x: rect.minX - leading, y: rect.minY - top,
                      width: rect.width + leading + trailing,
                      height: rect.height + top + bottom)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        // Report the inset size upward so the parent's layout is unchanged;
        // only placement escapes.
        _ = child.sizeThatFits(proposal)
        return proposal.replacingUnspecifiedDimensions()
    }
    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        child.place(in: expanded(bounds))
    }
}

// MARK: - Interaction

struct _TapDecorator: ViewDecorator {
    let action: () -> Void
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        // Registered BEFORE the child so that a nested tap target -- a button
        // inside a tappable row -- registers later and therefore wins the
        // reverse-order hit walk. Siblings still resolve by paint order.
        if env.isEnabled { ctx.register(HitRegion(rect: bounds, onTap: action)) }
        child(&ctx)
    }
}

struct _DragDecorator: ViewDecorator {
    let gesture: DragGesture
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        if env.isEnabled {
            ctx.register(HitRegion(rect: bounds, onDrag: { value, phase in
                switch phase {
                case .began, .changed: gesture.onChanged?(value)
                case .ended: gesture.onEnded?(value)
                }
            }))
        }
        child(&ctx)
    }
}

struct _AnimationDecorator: ViewDecorator {
    let animation: Animation?

    private func withTransaction<T>(_ body: () -> T) -> T {
        let saved = AnimationTimeline.transaction
        AnimationTimeline.transaction = animation
        defer { AnimationTimeline.transaction = saved }
        return body()
    }
    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        withTransaction { child.sizeThatFits(proposal) }
    }
    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        withTransaction { child.place(in: bounds) }
    }
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        let saved = AnimationTimeline.transaction
        AnimationTimeline.transaction = animation
        child(&ctx)
        AnimationTimeline.transaction = saved
    }
}

// MARK: - View extensions
//
// Signatures must match Apple's exactly. A convenience Apple does not have is
// how every export breaks.

extension View {
    public func font(_ font: Font?) -> some View {
        ModifiedContent(content: self, decorator: _FontDecorator(font: font))
    }
    public func fontWeight(_ weight: Font.Weight?) -> some View {
        ModifiedContent(content: self, decorator: _FontWeightDecorator(weight: weight ?? .regular))
    }
    public func bold(_ isActive: Bool = true) -> some View {
        ModifiedContent(content: self, decorator: _FontWeightDecorator(weight: isActive ? .bold : .regular))
    }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> some View {
        ModifiedContent(content: self, decorator: _ForegroundDecorator(color: style as? Color ?? .primary))
    }
    public func foregroundColor(_ color: Color?) -> some View {
        ModifiedContent(content: self, decorator: _ForegroundDecorator(color: color ?? .primary))
    }
    public func tint<S: ShapeStyle>(_ style: S) -> some View {
        ModifiedContent(content: self, decorator: _TintDecorator(color: style as? Color ?? .accentColor))
    }
    public func disabled(_ disabled: Bool) -> some View {
        ModifiedContent(content: self, decorator: _DisabledDecorator(disabled: disabled))
    }
    public func lineLimit(_ number: Int?) -> some View {
        ModifiedContent(content: self, decorator: _LineLimitDecorator(limit: number))
    }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> some View {
        ModifiedContent(content: self, decorator: _TextAlignDecorator(alignment: alignment.horizontal))
    }

    public func padding(_ insets: EdgeInsets) -> some View {
        ModifiedContent(content: self, decorator: _PaddingDecorator(insets: insets))
    }
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> some View {
        let l = length ?? 16
        return ModifiedContent(content: self, decorator: _PaddingDecorator(insets: EdgeInsets(
            top: edges.contains(.top) ? l : 0,
            leading: edges.contains(.leading) ? l : 0,
            bottom: edges.contains(.bottom) ? l : 0,
            trailing: edges.contains(.trailing) ? l : 0)))
    }
    public func padding(_ length: CGFloat) -> some View {
        padding(.all, length)
    }

    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View {
        ModifiedContent(content: self, decorator: _FrameDecorator(
            minWidth: width, idealWidth: width, maxWidth: width,
            minHeight: height, idealHeight: height, maxHeight: height, alignment: alignment))
    }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil,
                      minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil,
                      alignment: Alignment = .center) -> some View {
        ModifiedContent(content: self, decorator: _FrameDecorator(
            minWidth: minWidth, idealWidth: idealWidth, maxWidth: maxWidth,
            minHeight: minHeight, idealHeight: idealHeight, maxHeight: maxHeight, alignment: alignment))
    }
    public func fixedSize(horizontal: Bool = true, vertical: Bool = true) -> some View {
        ModifiedContent(content: self, decorator: _FixedSizeDecorator(horizontal: horizontal, vertical: vertical))
    }
    public func layoutPriority(_ value: Double) -> some View {
        ModifiedContent(content: self, decorator: _PriorityDecorator(value: value))
    }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        ModifiedContent(content: self, decorator: _OffsetDecorator(key: AnimKey.next(), x: x, y: y))
    }
    public func offset(_ size: CGSize) -> some View {
        offset(x: size.width, y: size.height)
    }

    public func background<V: View>(_ background: V, alignment: Alignment = .center) -> some View {
        ModifiedContent(content: self, decorator: _BackgroundDecorator(background: background, alignment: alignment))
    }
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        ModifiedContent(content: self, decorator: _BackgroundDecorator(background: content(), alignment: alignment))
    }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View {
        ModifiedContent(content: self, decorator: _OverlayDecorator(overlay: content(), alignment: alignment))
    }
    public func opacity(_ opacity: Double) -> some View {
        ModifiedContent(content: self, decorator: _OpacityDecorator(key: AnimKey.next(), value: opacity))
    }
    public func clipShape<S: Shape>(_ shape: S) -> some View {
        ModifiedContent(content: self, decorator: _ClipShapeDecorator(shape: shape))
    }
    public func cornerRadius(_ radius: CGFloat) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius))
    }

    public func ignoresSafeArea(_ regions: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View {
        ModifiedContent(content: self, decorator: _IgnoreSafeAreaDecorator(edges: edges))
    }

    public func onTapGesture(count: Int = 1, perform action: @escaping () -> Void) -> some View {
        ModifiedContent(content: self, decorator: _TapDecorator(action: action))
    }
    public func gesture(_ gesture: DragGesture) -> some View {
        ModifiedContent(content: self, decorator: _DragDecorator(gesture: gesture))
    }
    public func animation(_ animation: Animation?, value: some Equatable) -> some View {
        ModifiedContent(content: self, decorator: _AnimationDecorator(animation: animation))
    }
}

public struct SafeAreaRegions: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let container = SafeAreaRegions(rawValue: 1 << 0)
    public static let keyboard = SafeAreaRegions(rawValue: 1 << 1)
    public static let all: SafeAreaRegions = [.container, .keyboard]
}

public struct TextAlignment: Equatable, Sendable {
    let horizontal: HorizontalAlignment
    public static let leading = TextAlignment(horizontal: .leading)
    public static let center = TextAlignment(horizontal: .center)
    public static let trailing = TextAlignment(horizontal: .trailing)
}

/// Per-pass keys for animatable modifier values. Same ordinal scheme as
/// `@State`, and reset by the same `beginPass`.
enum AnimKey {
    nonisolated(unsafe) private static var cursor = 0
    static func reset() { cursor = 0 }
    static func next() -> Int { cursor += 1; return cursor }
}
