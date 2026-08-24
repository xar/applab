public protocol Scene {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
}

extension Never: Scene {}

@resultBuilder
public struct SceneBuilder {
    public static func buildBlock<C: Scene>(_ c: C) -> C { c }
}

public struct WindowGroup<Content: View>: Scene {
    // The closure is stored, not its result: every render pass reconstructs the
    // whole view tree, which is what keeps `@State` ordinal keying consistent
    // between the first pass and every pass after it.
    let makeContent: () -> Content
    public init(@ViewBuilder content: @escaping () -> Content) { self.makeContent = content }
    public init(_ title: String, @ViewBuilder content: @escaping () -> Content) { self.makeContent = content }
    public var body: Never { fatalError() }
}

protocol RootSceneProviding {
    var makeRootView: () -> any View { get }
}
extension WindowGroup: RootSceneProviding {
    var makeRootView: () -> any View { { makeContent() } }
}

public protocol App {
    associatedtype Body: Scene
    @SceneBuilder var body: Body { get }
    init()
}

extension App {
    public static func main() {
        let app = Self()
        guard let root = app.body as? RootSceneProviding else {
            fatalError("""
                Unsupported root scene: \(Body.self).
                Only WindowGroup is implemented. This is a T1 gap, not a silent no-op.
                """)
        }
        Runtime.rootProvider = root.makeRootView
        Runtime.render(width: Runtime.viewport.width, height: Runtime.viewport.height)
    }
}
