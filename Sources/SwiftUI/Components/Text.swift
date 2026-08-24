public struct Text: PrimitiveView {
    let content: String

    public init(_ key: LocalizedStringKey) { self.content = key.value }
    public init<S: StringProtocol>(_ string: S) { self.content = String(string) }
    public init(verbatim: String) { self.content = verbatim }

    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        let font = env.resolvedFont
        let lines = TextMetrics.wrap(content, font: font,
                                     maxWidth: proposal.width ?? .infinity,
                                     limit: env.lineLimit)
        let width = lines.reduce(0.0) { max($0, TextMetrics.width($1, font: font)) }
        return CGSize(width: width, height: font.lineHeight * CGFloat(lines.count))
    }

    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        let font = env.resolvedFont
        let lines = TextMetrics.wrap(content, font: font, maxWidth: bounds.width, limit: env.lineLimit)
        var y = bounds.minY
        for line in lines {
            ctx.text(line,
                     in: CGRect(x: bounds.minX, y: y, width: bounds.width, height: font.lineHeight),
                     font: font, color: env.foregroundStyle, align: env.multilineTextAlignment)
            y += font.lineHeight
        }
    }
}
