// The render host. Owns the pass, the event dispatch and the invalidation flag.

struct _RootLayout: Layout {
    let safeArea: EdgeInsets

    func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews) {
        // Content is laid out inside the safe area, so a notch, Dynamic Island
        // or home indicator never overlaps it. `.ignoresSafeArea()` expands a
        // subtree back out to the full viewport.
        let safe = bounds.insetBy(safeArea)
        let inner = ProposedViewSize(safe.size)
        for s in subviews {
            let size = s.sizeThatFits(inner)
            s.place(in: CGRect(x: safe.minX + (safe.width - size.width) / 2,
                               y: safe.minY + (safe.height - size.height) / 2,
                               width: size.width, height: size.height))
        }
    }
}

public enum Runtime {
    nonisolated(unsafe) static var rootProvider: (() -> any View)?
    nonisolated(unsafe) public static var viewport = CGSize(width: 393, height: 852)
    /// Set by the host per device. Zero until it does, which is the honest
    /// default for an unknown surface.
    nonisolated(unsafe) public static var safeArea = EdgeInsets.zero
    nonisolated(unsafe) static var context = RenderContext()
    nonisolated(unsafe) static var resultBytes: [UInt8] = []
    nonisolated(unsafe) static var needsDisplay = true
    nonisolated(unsafe) static var resolvingEnvironment = EnvironmentValues()
    nonisolated(unsafe) static var activeDrag: HitRegion?
    nonisolated(unsafe) static var dragStart = CGPoint.zero
    nonisolated(unsafe) static var lastDragPoint = CGPoint.zero

    public static func invalidate() { needsDisplay = true }

    // MARK: Pass

    static func render(width: CGFloat, height: CGFloat) {
        viewport = CGSize(width: width, height: height)
        guard let rootProvider else {
            resultBytes = Array("{\"w\":0,\"h\":0,\"ops\":[]}".utf8)
            return
        }

        StateStore.beginPass()
        AnimKey.reset()
        OverlayRegistry.beginPass()
        AnimationTimeline.transaction = AnimationTimeline.pending

        var env = EnvironmentValues()
        env.safeAreaInsets = safeArea
        resolvingEnvironment = env
        let children = resolve(rootProvider(), env: env)
        let root = Node(.layout(_RootLayout(safeArea: safeArea), children), env: env)
        root.frame = CGRect(origin: .zero, size: viewport)
        root.placeChildren()

        var ctx = RenderContext()
        ctx.fill(CGRect(origin: .zero, size: viewport), color: .white)
        root.paint(into: &ctx)

        AnimationTimeline.pending = nil
        AnimationTimeline.transaction = nil
        context = ctx
        resultBytes = Array(ctx.json(viewport: viewport).utf8)
        needsDisplay = false
    }

    // MARK: Events
    //
    // Regions are registered during paint, so later registrations are on top.
    // Every lookup walks backwards, which makes z-order and hit order agree by
    // construction rather than by bookkeeping.

    static func tap(x: CGFloat, y: CGFloat) -> Bool {
        let p = CGPoint(x: x, y: y)
        for region in context.hits.reversed() where region.onTap != nil && region.rect.contains(p) {
            region.onTap?()
            return needsDisplay
        }
        return false
    }

    static func drag(x: CGFloat, y: CGFloat, phase: GesturePhase) -> Bool {
        let p = CGPoint(x: x, y: y)
        switch phase {
        case .began:
            dragStart = p
            lastDragPoint = p
            activeDrag = context.hits.reversed().first { $0.onDrag != nil && $0.rect.contains(p) }
        case .changed, .ended:
            break
        }
        guard let region = activeDrag else { return false }
        let value = DragValue(time: AnimationTimeline.now,
                              location: p,
                              startLocation: dragStart,
                              velocity: CGSize(width: p.x - lastDragPoint.x, height: p.y - lastDragPoint.y))
        lastDragPoint = p
        region.onDrag?(value, phase)
        if phase == .ended { activeDrag = nil }
        return needsDisplay
    }

    static func scroll(dx: CGFloat, dy: CGFloat) -> Bool {
        // DEBT: the ABI gives no pointer position for wheel events, so this
        // targets the topmost scrollable region rather than the one under the
        // cursor. Correct for a single scroll view; wrong for nested ones.
        for region in context.hits.reversed() where region.onScroll != nil {
            if region.onScroll?(dx, dy) == true { return true }
        }
        return false
    }

    static func setText(id: Int, value: String) -> Bool {
        for slot in context.overlays where slot.id == id {
            slot.commit(value)
            return needsDisplay
        }
        return false
    }

    static func tick(timeMs: Double) -> Bool {
        AnimationTimeline.now = timeMs / 1000
        return AnimationTimeline.isAnimating || needsDisplay
    }
}

/// Stable ids for native DOM overlays across passes.
enum OverlayRegistry {
    nonisolated(unsafe) private static var cursor = 0
    static func beginPass() { cursor = 0 }
    static func next() -> Int { cursor += 1; return cursor }
}
