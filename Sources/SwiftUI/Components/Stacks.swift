// Shape 1 of the extension contract: a `Layout` conformance and nothing else.
// The kernel does not know these types exist.

public struct VStack<Content: View>: LayoutView {
    let alignment: HorizontalAlignment
    let spacing: CGFloat
    let content: Content

    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil,
                @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing ?? 8
        self.content = content()
    }

    public var layoutContent: any View { content }
    public func modifyChildEnvironment(_ env: inout EnvironmentValues) { env.layoutAxis = .vertical }

    private func extents(_ proposal: ProposedViewSize, _ subviews: LayoutSubviews) -> (heights: [CGFloat], width: CGFloat) {
        guard !subviews.isEmpty else { return ([], 0) }
        let w = proposal.width
        let natural = subviews.map { $0.sizeThatFits(ProposedViewSize(width: w, height: nil)) }
        let width = natural.reduce(0.0) { max($0, $1.width) }
        let ideals = natural.map(\.height)
        let gaps = spacing * CGFloat(subviews.count - 1)

        guard let ph = proposal.height, ph.isFinite else { return (ideals, width) }
        let available = max(0, ph - gaps)
        if abs(available - ideals.reduce(0, +)) < 0.01 { return (ideals, width) }

        let flexes = subviews.enumerated().map { i, s in
            Flex(minExtent: s.sizeThatFits(ProposedViewSize(width: w, height: 0)).height,
                 maxExtent: s.sizeThatFits(ProposedViewSize(width: w, height: .infinity)).height,
                 index: i, priority: s.priority)
        }
        return (StackMath.distribute(available: available, flexes: flexes), width)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let (heights, width) = extents(proposal, subviews)
        let gaps = spacing * CGFloat(subviews.count - 1)
        return CGSize(width: width, height: heights.reduce(0, +) + gaps)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews) {
        let (heights, _) = extents(ProposedViewSize(bounds.size), subviews)
        var y = bounds.minY
        for (i, s) in subviews.enumerated() {
            let h = heights[i]
            let childWidth = s.sizeThatFits(ProposedViewSize(width: bounds.width, height: h)).width
            let x = bounds.minX + alignment.offset(in: bounds.width) - alignment.offset(in: childWidth)
            s.place(in: CGRect(x: x, y: y, width: childWidth, height: h))
            y += h + spacing
        }
    }
}

public struct HStack<Content: View>: LayoutView {
    let alignment: VerticalAlignment
    let spacing: CGFloat
    let content: Content

    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
                @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing ?? 8
        self.content = content()
    }

    public var layoutContent: any View { content }
    public func modifyChildEnvironment(_ env: inout EnvironmentValues) { env.layoutAxis = .horizontal }

    private func extents(_ proposal: ProposedViewSize, _ subviews: LayoutSubviews) -> (widths: [CGFloat], height: CGFloat) {
        guard !subviews.isEmpty else { return ([], 0) }
        let h = proposal.height
        let natural = subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: h)) }
        let height = natural.reduce(0.0) { max($0, $1.height) }
        let ideals = natural.map(\.width)
        let gaps = spacing * CGFloat(subviews.count - 1)

        guard let pw = proposal.width, pw.isFinite else { return (ideals, height) }
        let available = max(0, pw - gaps)
        if abs(available - ideals.reduce(0, +)) < 0.01 { return (ideals, height) }

        let flexes = subviews.enumerated().map { i, s in
            Flex(minExtent: s.sizeThatFits(ProposedViewSize(width: 0, height: h)).width,
                 maxExtent: s.sizeThatFits(ProposedViewSize(width: .infinity, height: h)).width,
                 index: i, priority: s.priority)
        }
        return (StackMath.distribute(available: available, flexes: flexes), height)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let (widths, height) = extents(proposal, subviews)
        let gaps = spacing * CGFloat(subviews.count - 1)
        return CGSize(width: widths.reduce(0, +) + gaps, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews) {
        let (widths, _) = extents(ProposedViewSize(bounds.size), subviews)
        var x = bounds.minX
        for (i, s) in subviews.enumerated() {
            let w = widths[i]
            let childHeight = s.sizeThatFits(ProposedViewSize(width: w, height: bounds.height)).height
            let y = bounds.minY + alignment.offset(in: bounds.height) - alignment.offset(in: childHeight)
            s.place(in: CGRect(x: x, y: y, width: w, height: childHeight))
            x += w + spacing
        }
    }
}

public struct ZStack<Content: View>: LayoutView {
    let alignment: Alignment
    let content: Content

    public init(alignment: Alignment = .center, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }

    public var layoutContent: any View { content }
    public func modifyChildEnvironment(_ env: inout EnvironmentValues) { env.layoutAxis = nil }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize {
        subviews.reduce(CGSize.zero) { acc, s in
            let size = s.sizeThatFits(proposal)
            return CGSize(width: max(acc.width, size.width), height: max(acc.height, size.height))
        }
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews) {
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(bounds.size))
            let o = alignment.origin(child: size, in: bounds.size)
            s.place(in: CGRect(x: bounds.minX + o.x, y: bounds.minY + o.y,
                               width: size.width, height: size.height))
        }
    }
}
