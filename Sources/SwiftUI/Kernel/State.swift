// Identity and invalidation.
//
// Views are value types recreated from scratch on every pass, so `@State`
// storage must live outside them. Boxes are keyed by the order in which they
// are created during a resolve pass, which is deterministic for a given tree.
//
// DEBT: order-keyed identity is stable for static trees and for `ForEach` over
// a stable collection, but a conditional that changes the number of preceding
// `@State` declarations will re-key everything after it. The real fix is
// structural identity (M4); this is deliberately the simplest thing that makes
// the invalidation graph observable.

final class Box<Value>: @unchecked Sendable {
    var value: Value
    init(_ value: Value) { self.value = value }
}

enum StateStore {
    nonisolated(unsafe) private static var boxes: [Int: Any] = [:]
    nonisolated(unsafe) private static var cursor = 0
    nonisolated(unsafe) private static var internalCursor = 0

    static func beginPass() { cursor = 0; internalCursor = 0 }

    static func bind<Value>(_ initial: @autoclosure () -> Value) -> Box<Value> {
        let key = cursor
        cursor += 1
        if let existing = boxes[key] as? Box<Value> { return existing }
        let fresh = Box(initial())
        boxes[key] = fresh
        return fresh
    }

    /// Storage for kernel-internal per-view state (scroll offsets, animation
    /// targets, focus). Same keying rules as `@State`.
    static func bindInternal<Value>(_ initial: @autoclosure () -> Value) -> Box<Value> {
        internalCursor += 1
        let key = -internalCursor
        if let existing = boxes[key] as? Box<Value> { return existing }
        let fresh = Box(initial())
        boxes[key] = fresh
        return fresh
    }

    static func reset() { boxes.removeAll(); cursor = 0 }
}

public protocol DynamicProperty {}

@propertyWrapper
public struct State<Value>: DynamicProperty {
    let box: Box<Value>

    public init(wrappedValue: Value) { self.box = StateStore.bind(wrappedValue) }
    public init(initialValue: Value) { self.init(wrappedValue: initialValue) }

    public var wrappedValue: Value {
        get { box.value }
        nonmutating set { box.value = newValue; Runtime.invalidate() }
    }
    public var projectedValue: Binding<Value> {
        Binding(get: { box.value }, set: { box.value = $0; Runtime.invalidate() })
    }
}

@propertyWrapper
public struct Binding<Value> {
    let get: () -> Value
    let set: (Value) -> Void

    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) {
        self.get = get; self.set = set
    }
    public static func constant(_ value: Value) -> Binding<Value> {
        Binding(get: { value }, set: { _ in })
    }
    public var wrappedValue: Value {
        get { get() }
        nonmutating set { set(newValue) }
    }
    public var projectedValue: Binding<Value> { self }

    public subscript<Sub>(dynamicMember keyPath: WritableKeyPath<Value, Sub>) -> Binding<Sub> {
        Binding<Sub>(get: { get()[keyPath: keyPath] },
                     set: { var v = get(); v[keyPath: keyPath] = $0; set(v) })
    }
}
