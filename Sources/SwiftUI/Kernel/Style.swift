// Font and Color are part of the display-list vocabulary, so they live in the
// kernel next to RenderContext rather than in the component library.

public struct Font: Equatable, Sendable {
    public struct Weight: Equatable, Sendable {
        public let rawValue: Int  // CSS numeric weight
        public static let ultraLight = Weight(rawValue: 100)
        public static let thin = Weight(rawValue: 200)
        public static let light = Weight(rawValue: 300)
        public static let regular = Weight(rawValue: 400)
        public static let medium = Weight(rawValue: 500)
        public static let semibold = Weight(rawValue: 600)
        public static let bold = Weight(rawValue: 700)
        public static let heavy = Weight(rawValue: 800)
        public static let black = Weight(rawValue: 900)
    }

    public var size: CGFloat
    public var weight: Weight

    init(size: CGFloat, weight: Weight = .regular) { self.size = size; self.weight = weight }

    // iOS 17 default text styles at the default Dynamic Type size.
    public static let largeTitle = Font(size: 34)
    public static let title = Font(size: 28)
    public static let title2 = Font(size: 22)
    public static let title3 = Font(size: 20)
    public static let headline = Font(size: 17, weight: .semibold)
    public static let body = Font(size: 17)
    public static let callout = Font(size: 16)
    public static let subheadline = Font(size: 15)
    public static let footnote = Font(size: 13)
    public static let caption = Font(size: 12)
    public static let caption2 = Font(size: 11)

    public static func system(size: CGFloat, weight: Weight = .regular) -> Font {
        Font(size: size, weight: weight)
    }
    public func weight(_ w: Weight) -> Font { Font(size: size, weight: w) }
    public func bold() -> Font { weight(.bold) }

    public var lineHeight: CGFloat { (size * 1.21).rounded() }
}

public protocol ShapeStyle {}

public struct Color: ShapeStyle, Equatable, Sendable {
    var r: Int, g: Int, b: Int, a: Double

    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) {
        self.r = Int((red * 255).rounded()); self.g = Int((green * 255).rounded())
        self.b = Int((blue * 255).rounded()); self.a = opacity
    }
    init(_ r: Int, _ g: Int, _ b: Int, _ a: Double = 1) { self.r = r; self.g = g; self.b = b; self.a = a }

    public func opacity(_ o: Double) -> Color { Color(r, g, b, a * o) }

    var css: String {
        let hx = { (v: Int) -> String in
            let s = String(max(0, min(255, v)), radix: 16)
            return s.count == 1 ? "0" + s : s
        }
        let base = "#" + hx(r) + hx(g) + hx(b)
        if a >= 0.999 { return base }
        return base + hx(Int((a * 255).rounded()))
    }

    // iOS system palette (light appearance).
    public static let primary = Color(0, 0, 0)
    public static let secondary = Color(60, 60, 67, 0.6)
    public static let accentColor = Color(0, 122, 255)
    public static let clear = Color(0, 0, 0, 0)
    public static let black = Color(0, 0, 0)
    public static let white = Color(255, 255, 255)
    public static let blue = Color(0, 122, 255)
    public static let red = Color(255, 59, 48)
    public static let green = Color(52, 199, 89)
    public static let orange = Color(255, 149, 0)
    public static let yellow = Color(255, 204, 0)
    public static let pink = Color(255, 45, 85)
    public static let purple = Color(175, 82, 222)
    public static let teal = Color(48, 176, 199)
    public static let indigo = Color(88, 86, 214)
    public static let mint = Color(0, 199, 190)
    public static let brown = Color(162, 132, 94)
    public static let gray = Color(142, 142, 147)
}

extension ShapeStyle where Self == Color {
    public static var primary: Color { .primary }
    public static var secondary: Color { .secondary }
    public static var clear: Color { .clear }
    public static var black: Color { .black }
    public static var white: Color { .white }
    public static var blue: Color { .blue }
    public static var red: Color { .red }
    public static var green: Color { .green }
    public static var orange: Color { .orange }
    public static var yellow: Color { .yellow }
    public static var pink: Color { .pink }
    public static var purple: Color { .purple }
    public static var teal: Color { .teal }
    public static var indigo: Color { .indigo }
    public static var mint: Color { .mint }
    public static var brown: Color { .brown }
    public static var gray: Color { .gray }
}

public struct LocalizedStringKey: ExpressibleByStringInterpolation, Equatable, Sendable {
    let value: String
    public init(stringLiteral value: String) { self.value = value }
    public init(stringInterpolation: StringInterpolation) { self.value = stringInterpolation.text }
    public init(_ value: String) { self.value = value }

    public struct StringInterpolation: StringInterpolationProtocol {
        var text = ""
        public init(literalCapacity: Int, interpolationCount: Int) { text.reserveCapacity(literalCapacity) }
        public mutating func appendLiteral(_ literal: String) { text += literal }
        public mutating func appendInterpolation<T>(_ value: T) { text += "\(value)" }
        public mutating func appendInterpolation<T: CustomStringConvertible>(_ value: T) { text += value.description }
    }
}
