public protocol View {
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
}

extension Never: View {
    public typealias Body = Never
    public var body: Never { fatalError("Never has no body") }
}

// MARK: - The three shapes a component may take
//
// 1. Layout container -> conforms to `Layout` (see Layout.swift)
// 2. Leaf             -> conforms to `PrimitiveView`
// 3. Composite        -> plain `View` with a body, no kernel surface at all
//
// Plus one kernel-owned role components never implement directly:
// `ViewDecorator`, which backs every modifier.

/// A leaf: measures itself and emits draw commands. No children.
public protocol PrimitiveView: View where Body == Never {
    func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext)
}

extension PrimitiveView {
    public var body: Never { fatalError("\(Self.self) is a primitive view") }
}

/// Wraps exactly one child and may change its size, position or painting.
/// Every `ViewModifier`-shaped thing in the library is one of these.
public protocol ViewDecorator {
    /// Applied once at resolve time to the whole subtree.
    /// MUST be declared here, not only in the extension: members that exist
    /// solely in a protocol extension are dispatched statically and would be
    /// skipped for every conformer reached through `any ViewDecorator`.
    func modifyEnvironment(_ env: inout EnvironmentValues)
    /// Layout priority contributed to the enclosing stack.
    var priorityDelta: Double? { get }
    func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize
    func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues)
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void)
}

extension ViewDecorator {
    public func modifyEnvironment(_ env: inout EnvironmentValues) {}
    public var priorityDelta: Double? { nil }
    public func sizeThatFits(_ proposal: ProposedViewSize, child: LayoutSubview, env: EnvironmentValues) -> CGSize {
        child.sizeThatFits(proposal)
    }
    public func place(child: LayoutSubview, in bounds: CGRect, env: EnvironmentValues) {
        child.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                       child: (inout RenderContext) -> Void) {
        child(&ctx)
    }
}

// MARK: - Structural views

public struct EmptyView: View {
    public init() {}
    public var body: Never { fatalError() }
}

public struct TupleView<T>: View {
    let children: [any View]
    init(children: [any View]) { self.children = children }
    public var body: Never { fatalError() }
}

public struct AnyView: View {
    let erased: any View
    public init<V: View>(_ view: V) { self.erased = view }
    public init<V: View>(erasing view: V) { self.erased = view }
    public var body: Never { fatalError() }
}

public struct Group<Content: View>: View {
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: Never { fatalError() }
}

extension Optional: View where Wrapped: View {
    public var body: Never { fatalError() }
}

public struct _ConditionalContent<TrueContent: View, FalseContent: View>: View {
    enum Storage { case first(TrueContent), second(FalseContent) }
    let storage: Storage
    public var body: Never { fatalError() }
}

/// Views that contribute zero or more children in place of themselves, with no
/// geometry of their own. The kernel flattens these during resolve.
protocol StructuralView {
    var structuralChildren: [any View] { get }
}

extension EmptyView: StructuralView { var structuralChildren: [any View] { [] } }
extension TupleView: StructuralView { var structuralChildren: [any View] { children } }
extension AnyView: StructuralView { var structuralChildren: [any View] { [erased] } }
extension Group: StructuralView { var structuralChildren: [any View] { [content] } }
extension Optional: StructuralView where Wrapped: View {
    var structuralChildren: [any View] { self.map { [$0] } ?? [] }
}
extension _ConditionalContent: StructuralView {
    var structuralChildren: [any View] {
        switch storage {
        case .first(let v): return [v]
        case .second(let v): return [v]
        }
    }
}
