public typealias DragValue = DragGesture.Value

public struct DragGesture {
    public struct Value: Equatable, Sendable {
        public var time: Double
        public var location: CGPoint
        public var startLocation: CGPoint
        public var translation: CGSize {
            CGSize(width: location.x - startLocation.x, height: location.y - startLocation.y)
        }
        public var velocity: CGSize
    }

    public var minimumDistance: CGFloat
    public var coordinateSpace: Int

    public init(minimumDistance: CGFloat = 10, coordinateSpace: Int = 0) {
        self.minimumDistance = minimumDistance
        self.coordinateSpace = coordinateSpace
    }

    var onChanged: ((Value) -> Void)?
    var onEnded: ((Value) -> Void)?

    public func onChanged(_ action: @escaping (Value) -> Void) -> DragGesture {
        var copy = self; copy.onChanged = action; return copy
    }
    public func onEnded(_ action: @escaping (Value) -> Void) -> DragGesture {
        var copy = self; copy.onEnded = action; return copy
    }
}
