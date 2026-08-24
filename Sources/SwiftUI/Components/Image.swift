/// SF Symbols are licensed for Apple platforms only and are never shipped to
/// the browser. The host substitutes a freely licensed glyph, and paints a
/// loud placeholder for any name it has no substitute for.
public struct Image: PrimitiveView {
    let systemName: String

    public init(systemName: String) { self.systemName = systemName }

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        let side = (env.resolvedFont.size * 1.15).rounded()
        return CGSize(width: side, height: side)
    }

    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        ctx.symbol(systemName, in: bounds, color: env.foregroundStyle)
    }
}
