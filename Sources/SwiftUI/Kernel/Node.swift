// The render tree. Three node roles, no knowledge of any component type.
// If a `switch` over component types ever appears in this file, the wires are
// wrong -- see the kernel/library contract in the spec.

final class Node {
    enum Content {
        case primitive(any PrimitiveView)
        case layout(any Layout, [Node])
        case decorated(any ViewDecorator, Node)
    }

    let content: Content
    let env: EnvironmentValues
    var frame: CGRect = .zero
    var layoutPriority: Double = 0

    // Stacks probe each child at least twice (starved and unbounded) before
    // placing it, so memoising by proposal turns an O(2^depth) walk into a
    // linear one. This is the single most important perf property of the pass.
    private var cacheKeys: [ProposedViewSize] = []
    private var cacheVals: [CGSize] = []

    init(_ content: Content, env: EnvironmentValues) {
        self.content = content
        self.env = env
    }

    var children: [Node] {
        switch content {
        case .primitive: return []
        case .layout(_, let kids): return kids
        case .decorated(_, let kid): return [kid]
        }
    }

    func measure(_ proposal: ProposedViewSize) -> CGSize {
        for (i, k) in cacheKeys.enumerated() where k == proposal { return cacheVals[i] }
        let size: CGSize
        switch content {
        case .primitive(let p):
            size = p.sizeThatFits(proposal, env: env)
        case .layout(let l, let kids):
            size = l.sizeThatFits(proposal: proposal, subviews: kids.map(LayoutSubview.init))
        case .decorated(let d, let kid):
            size = d.sizeThatFits(proposal, child: LayoutSubview(node: kid), env: env)
        }
        cacheKeys.append(proposal)
        cacheVals.append(size)
        return size
    }

    func placeChildren() {
        switch content {
        case .primitive:
            break
        case .layout(let l, let kids):
            l.placeSubviews(in: frame, proposal: ProposedViewSize(frame.size),
                            subviews: kids.map(LayoutSubview.init))
        case .decorated(let d, let kid):
            d.place(child: LayoutSubview(node: kid), in: frame, env: env)
        }
    }

    func paint(into ctx: inout RenderContext) {
        switch content {
        case .primitive(let p):
            p.render(in: frame, env: env, into: &ctx)
        case .layout(_, let kids):
            for k in kids { k.paint(into: &ctx) }
        case .decorated(let d, let kid):
            d.render(in: frame, env: env, into: &ctx) { inner in
                kid.paint(into: &inner)
            }
        }
    }
}

// MARK: - Resolve
//
// Turns a view tree into a render tree, evaluating bodies and flattening
// structural views. Environment writes happen here, not during layout, which
// is why `.font` on a container costs nothing at measure time.

/// Components that are layout containers: shape 1 of the extension contract.
public protocol LayoutView: View, Layout {
    var layoutContent: any View { get }
    var layoutPriorityValue: Double { get }
    /// Values a container publishes to its own children -- the stack axis, for
    /// instance, which is how `Spacer` and `Divider` learn which way to grow
    /// without the kernel knowing either type exists.
    func modifyChildEnvironment(_ env: inout EnvironmentValues)
}
extension LayoutView {
    public var body: Never { fatalError("\(Self.self) is a layout view") }
    public var layoutPriorityValue: Double { 0 }
    public func modifyChildEnvironment(_ env: inout EnvironmentValues) {}
}

/// Modifiers: the kernel-owned role behind everything in `View+Modifiers`.
public protocol DecoratedView: View {
    var decorator: any ViewDecorator { get }
    var decoratedContent: any View { get }
}
extension DecoratedView {
    public var body: Never { fatalError("\(Self.self) is a decorated view") }
}

func resolve(_ view: any View, env: EnvironmentValues) -> [Node] {
    resolveOpened(view, env: env)
}

private func resolveOpened<V: View>(_ view: V, env: EnvironmentValues) -> [Node] {
    if let s = view as? StructuralView {
        return s.structuralChildren.flatMap { resolve($0, env: env) }
    }
    if let p = view as? any PrimitiveView {
        return [Node(.primitive(p), env: env)]
    }
    if let l = view as? any LayoutView {
        var childEnv = env
        l.modifyChildEnvironment(&childEnv)
        let kids = resolve(l.layoutContent, env: childEnv)
        let n = Node(.layout(l, kids), env: env)
        n.layoutPriority = l.layoutPriorityValue
        return [n]
    }
    if let d = view as? any DecoratedView {
        let dec = d.decorator
        var childEnv = env
        dec.modifyEnvironment(&childEnv)
        return resolve(d.decoratedContent, env: childEnv).map { kid in
            let n = Node(.decorated(dec, kid), env: childEnv)
            n.layoutPriority = dec.priorityDelta ?? kid.layoutPriority
            return n
        }
    }
    // `@Environment` reads this while the body below is being evaluated.
    Runtime.resolvingEnvironment = env
    let body = view.body
    return resolve(body, env: env)
}
