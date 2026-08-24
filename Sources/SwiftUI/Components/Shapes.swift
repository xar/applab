/// DEBT: Apple's `Shape` requires `path(in:)`. We deliberately do not offer
/// `Path`, so a user-authored Shape fails to compile (T0) rather than
/// rendering as a silent no-op.
public protocol Shape: PrimitiveView {
    func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext)
    func clip(in rect: CGRect, into ctx: inout RenderContext)
}

extension Shape {
    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 10, height: 10))
    }
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        draw(in: bounds, color: env.foregroundStyle, into: &ctx)
    }
    public func fill<S: ShapeStyle>(_ style: S) -> some View {
        ModifiedContent(content: self, decorator: _ForegroundDecorator(color: style as? Color ?? .primary))
    }
}

public struct Rectangle: Shape {
    public init() {}
    public func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext) {
        ctx.fill(rect, color: color)
    }
    public func clip(in rect: CGRect, into ctx: inout RenderContext) { ctx.pushClip(rect) }
}

public struct RoundedRectangle: Shape {
    public var cornerRadius: CGFloat
    public init(cornerRadius: CGFloat) { self.cornerRadius = cornerRadius }
    public init(cornerRadius: CGFloat, style: RoundedCornerStyle) { self.cornerRadius = cornerRadius }
    public func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext) {
        ctx.fill(rect, color: color, cornerRadius: cornerRadius)
    }
    public func clip(in rect: CGRect, into ctx: inout RenderContext) {
        ctx.pushClip(rect, cornerRadius: cornerRadius)
    }
}

public enum RoundedCornerStyle: Sendable { case circular, continuous }

public struct Capsule: Shape {
    public init() {}
    public init(style: RoundedCornerStyle) {}
    public func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext) {
        ctx.fill(rect, color: color, cornerRadius: min(rect.width, rect.height) / 2)
    }
    public func clip(in rect: CGRect, into ctx: inout RenderContext) {
        ctx.pushClip(rect, cornerRadius: min(rect.width, rect.height) / 2)
    }
}

public struct Circle: Shape {
    public init() {}
    public func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext) {
        let d = min(rect.width, rect.height)
        ctx.fillEllipse(CGRect(x: rect.midX - d / 2, y: rect.midY - d / 2, width: d, height: d), color: color)
    }
    public func clip(in rect: CGRect, into ctx: inout RenderContext) {
        ctx.pushClip(rect, cornerRadius: min(rect.width, rect.height) / 2)
    }
}

public struct Ellipse: Shape {
    public init() {}
    public func draw(in rect: CGRect, color: Color, into ctx: inout RenderContext) {
        ctx.fillEllipse(rect, color: color)
    }
    public func clip(in rect: CGRect, into ctx: inout RenderContext) {
        ctx.pushClip(rect, cornerRadius: min(rect.width, rect.height) / 2)
    }
}

// Color is usable as a view: a rectangle that fills whatever it is proposed.
extension Color: PrimitiveView {
    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 10, height: 10))
    }
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext) {
        ctx.fill(bounds, color: self)
    }
}
