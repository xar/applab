struct _ScrollDecorator: ViewDecorator {
    let axes: Axis.Set
    let offset: Box<CGFloat>

    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        // A scroll view takes the space it is offered; its content does not
        // influence it. That is what makes the viewport a layout input.
        let natural = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? natural.width,
                      height: proposal.height ?? natural.height)
    }

    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        let content = child.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
        let maxOffset = max(0, content.height - bounds.height)
        offset.value = min(max(0, offset.value), maxOffset)
        child.place(in: CGRect(x: bounds.minX, y: bounds.minY - offset.value,
                               width: bounds.width, height: content.height))
    }

    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) {
        ctx.pushClip(bounds)
        // Registered before the content so that a control inside the scroll
        // view still wins the drag: later registrations are hit-tested first.
        let box = offset
        ctx.register(HitRegion(rect: bounds,
            onDrag: { value, _ in
                box.value -= value.velocity.height
                Runtime.invalidate()
            },
            onScroll: { _, dy in
                box.value += dy
                Runtime.invalidate()
                return true
            }))
        child(&ctx)
        ctx.pop()
    }
}

public struct ScrollView<Content: View>: DecoratedView {
    let content: Content
    let dec: _ScrollDecorator

    public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true,
                @ViewBuilder content: () -> Content) {
        self.content = content()
        // DEBT: clamp + direct tracking only. Rubber-banding and deceleration
        // land as a kernel upgrade that every scrolling component inherits.
        self.dec = _ScrollDecorator(axes: axes, offset: StateStore.bindInternal(CGFloat(0)))
    }

    public var decorator: any ViewDecorator { dec }
    public var decoratedContent: any View { content }
}

/// DEBT (T2): lays out eagerly. Viewport-aware culling is the M4 kernel change;
/// the public surface will not move when it lands.
public struct LazyVStack<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let content: Content

    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
                @ViewBuilder content: () -> Content) {
        self.alignment = alignment; self.spacing = spacing; self.content = content()
    }

    public var body: some View {
        VStack(alignment: alignment, spacing: spacing) { content }
    }
}
