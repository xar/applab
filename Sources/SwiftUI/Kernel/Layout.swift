public struct ProposedViewSize: Equatable, Sendable {
    public var width: CGFloat?
    public var height: CGFloat?
    public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }
    public init(_ size: CGSize) { self.init(width: size.width, height: size.height) }
    public static let unspecified = ProposedViewSize(width: nil, height: nil)
    public static let zero = ProposedViewSize(width: 0, height: 0)
    public static let infinity = ProposedViewSize(width: .infinity, height: .infinity)

    public func replacingUnspecifiedDimensions(by size: CGSize = CGSize(width: 10, height: 10)) -> CGSize {
        CGSize(width: width ?? size.width, height: height ?? size.height)
    }
    func replacing(width w: CGFloat?) -> ProposedViewSize { ProposedViewSize(width: w, height: height) }
    func replacing(height h: CGFloat?) -> ProposedViewSize { ProposedViewSize(width: width, height: h) }
}

// MARK: - Alignment

public struct HorizontalAlignment: Equatable, Sendable {
    let key: String
    public static let leading = HorizontalAlignment(key: "leading")
    public static let center = HorizontalAlignment(key: "center")
    public static let trailing = HorizontalAlignment(key: "trailing")

    /// Offset of this alignment guide within a box of the given width.
    func offset(in width: CGFloat) -> CGFloat {
        switch self {
        case .leading:  return 0
        case .trailing: return width
        default:        return width / 2
        }
    }
}

public struct VerticalAlignment: Equatable, Sendable {
    let key: String
    public static let top = VerticalAlignment(key: "top")
    public static let center = VerticalAlignment(key: "center")
    public static let bottom = VerticalAlignment(key: "bottom")
    public static let firstTextBaseline = VerticalAlignment(key: "firstTextBaseline")
    public static let lastTextBaseline = VerticalAlignment(key: "lastTextBaseline")

    func offset(in height: CGFloat) -> CGFloat {
        switch self {
        case .top:    return 0
        case .bottom: return height
        default:      return height / 2
        }
    }
}

public struct Alignment: Equatable, Sendable {
    public var horizontal: HorizontalAlignment
    public var vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) {
        self.horizontal = horizontal; self.vertical = vertical
    }
    public static let center = Alignment(horizontal: .center, vertical: .center)
    public static let leading = Alignment(horizontal: .leading, vertical: .center)
    public static let trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let top = Alignment(horizontal: .center, vertical: .top)
    public static let bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top)
    public static let topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom)
    public static let bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom)

    /// Origin for a child of `child` size aligned inside a `container` box.
    func origin(child: CGSize, in container: CGSize) -> CGPoint {
        CGPoint(x: horizontal.offset(in: container.width) - horizontal.offset(in: child.width),
                y: vertical.offset(in: container.height) - vertical.offset(in: child.height))
    }
}

// MARK: - Layout

/// One of the three shapes a component may take. Mirrors Apple's `Layout`
/// (iOS 16+) minus the associated `Cache` type.
/// DEBT: a user-authored `Layout` conformance in exported source would not
/// compile against Apple's SwiftUI, which requires the `cache:` parameter.
public protocol Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews)
}

public typealias LayoutSubviews = [LayoutSubview]

/// A child of a `Layout`, measurable and placeable exactly once per pass.
public struct LayoutSubview {
    let node: Node

    public var priority: Double { node.layoutPriority }

    public func sizeThatFits(_ proposal: ProposedViewSize) -> CGSize {
        node.measure(proposal)
    }

    public func place(at position: CGPoint, anchor: UnitPoint = .topLeading, proposal: ProposedViewSize) {
        let size = node.measure(proposal)
        node.frame = CGRect(x: position.x - anchor.x * size.width,
                            y: position.y - anchor.y * size.height,
                            width: size.width, height: size.height)
        node.placeChildren()
    }

    /// Place into an exact box without re-proposing. Used by stacks that have
    /// already resolved the child's extent along the stack axis.
    public func place(in rect: CGRect) {
        node.frame = rect
        node.placeChildren()
    }
}

// MARK: - Flexibility distribution
//
// Shared by every stack. A child's flexibility along an axis is the spread
// between what it takes when starved and what it takes when given everything.
// Space is handed out starting with the least flexible child, which is what
// makes `Spacer` absorb the remainder and `Text` keep its intrinsic width.

struct Flex {
    var minExtent: CGFloat
    var maxExtent: CGFloat
    var index: Int
    var priority: Double
    var spread: CGFloat { maxExtent - minExtent }
}

enum StackMath {
    /// Distribute `available` across children, honouring layout priority first
    /// and flexibility second. Returns the extent granted to each child, in
    /// original child order.
    static func distribute(available: CGFloat, flexes: [Flex]) -> [CGFloat] {
        var result = [CGFloat](repeating: 0, count: flexes.count)
        for f in flexes { result[f.index] = f.minExtent }
        var remaining = available - flexes.reduce(0) { $0 + $1.minExtent }
        guard remaining > 0 else { return result }

        // Highest priority band first; within a band, least flexible first.
        let bands = Dictionary(grouping: flexes, by: { $0.priority })
            .sorted { $0.key > $1.key }

        for (_, band) in bands {
            var pool = band.filter { $0.spread > 0 }.sorted { $0.spread < $1.spread }
            while !pool.isEmpty, remaining > 0 {
                let share = remaining / CGFloat(pool.count)
                let f = pool.removeFirst()
                let grant = min(share, f.spread)
                result[f.index] = f.minExtent + grant
                remaining -= grant
            }
            if remaining <= 0 { break }
        }
        return result
    }
}
