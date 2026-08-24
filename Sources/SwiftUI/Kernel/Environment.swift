public protocol EnvironmentKey {
    associatedtype Value
    static var defaultValue: Value { get }
}

public struct EnvironmentValues {
    private var storage: [ObjectIdentifier: Any] = [:]

    public init() {}

    public subscript<K: EnvironmentKey>(key: K.Type) -> K.Value {
        get { storage[ObjectIdentifier(K.self)] as? K.Value ?? K.defaultValue }
        set { storage[ObjectIdentifier(K.self)] = newValue }
    }
}

// MARK: - Built-in keys

private struct FontKey: EnvironmentKey { static let defaultValue = Font.body }
private struct FontWeightKey: EnvironmentKey { static let defaultValue: Font.Weight? = nil }
private struct ForegroundStyleKey: EnvironmentKey { static let defaultValue = Color.primary }
private struct TintKey: EnvironmentKey { static let defaultValue = Color.accentColor }
private struct LayoutAxisKey: EnvironmentKey { static let defaultValue: Axis? = nil }
private struct SafeAreaKey: EnvironmentKey { static let defaultValue = EdgeInsets.zero }
private struct IsEnabledKey: EnvironmentKey { static let defaultValue = true }
private struct LineLimitKey: EnvironmentKey { static let defaultValue: Int? = nil }
private struct MultilineAlignmentKey: EnvironmentKey { static let defaultValue = HorizontalAlignment.leading }

extension EnvironmentValues {
    public var font: Font {
        get { self[FontKey.self] } set { self[FontKey.self] = newValue }
    }
    public var fontWeight: Font.Weight? {
        get { self[FontWeightKey.self] } set { self[FontWeightKey.self] = newValue }
    }
    /// `.font` and `.fontWeight` are independent environment values, so
    /// `.font(.largeTitle).bold()` keeps both regardless of modifier order.
    public var resolvedFont: Font {
        fontWeight.map { font.weight($0) } ?? font
    }
    public var foregroundStyle: Color {
        get { self[ForegroundStyleKey.self] } set { self[ForegroundStyleKey.self] = newValue }
    }
    public var tint: Color {
        get { self[TintKey.self] } set { self[TintKey.self] = newValue }
    }
    /// The axis of the nearest enclosing stack, published by the stack itself.
    public var layoutAxis: Axis? {
        get { self[LayoutAxisKey.self] } set { self[LayoutAxisKey.self] = newValue }
    }
    /// Insets of the current display's safe area. Read-only in practice; the
    /// host sets it per device.
    public var safeAreaInsets: EdgeInsets {
        get { self[SafeAreaKey.self] } set { self[SafeAreaKey.self] = newValue }
    }
    public var isEnabled: Bool {
        get { self[IsEnabledKey.self] } set { self[IsEnabledKey.self] = newValue }
    }
    public var lineLimit: Int? {
        get { self[LineLimitKey.self] } set { self[LineLimitKey.self] = newValue }
    }
    public var multilineTextAlignment: HorizontalAlignment {
        get { self[MultilineAlignmentKey.self] } set { self[MultilineAlignmentKey.self] = newValue }
    }
}

/// `@Environment(\.font)` etc. Reads the environment captured when the
/// enclosing view was resolved.
@propertyWrapper
public struct Environment<Value>: DynamicProperty {
    private let keyPath: KeyPath<EnvironmentValues, Value>
    public init(_ keyPath: KeyPath<EnvironmentValues, Value>) { self.keyPath = keyPath }
    public var wrappedValue: Value { Runtime.resolvingEnvironment[keyPath: keyPath] }
}
