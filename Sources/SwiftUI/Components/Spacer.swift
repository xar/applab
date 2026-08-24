/// Takes whatever it is offered along the stack axis and nothing when starved,
/// which is the entire definition of flexibility the stacks measure against.
public struct Spacer: PrimitiveView {
    let minLength: CGFloat
    public init(minLength: CGFloat? = nil) { self.minLength = minLength ?? 0 }

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        // Flexible only along the enclosing stack's axis. Reporting flexibility
        // on the cross axis would make every stack containing a Spacer look
        // infinitely stretchy to its own parent.
        let major = { (p: CGFloat?) in max(self.minLength, p ?? self.minLength) }
        switch env.layoutAxis {
        case .horizontal: return CGSize(width: major(proposal.width), height: 0)
        case .vertical:   return CGSize(width: 0, height: major(proposal.height))
        case nil:         return CGSize(width: major(proposal.width), height: major(proposal.height))
        }
    }
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {}
}

public struct Divider: PrimitiveView {
    public init() {}
    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        env.layoutAxis == .horizontal
            ? CGSize(width: 1, height: proposal.height ?? 0)
            : CGSize(width: proposal.width ?? 0, height: 1)
    }
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        ctx.hairline(bounds, color: Color(198, 198, 200))
    }
}
