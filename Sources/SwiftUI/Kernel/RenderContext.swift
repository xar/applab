// The kernel's output. Components append draw commands and register
// interaction regions; nothing here knows what a Button or a ScrollView is.

public struct RenderContext {
    var ops: [String] = []
    var hits: [HitRegion] = []
    var overlays: [OverlaySlot] = []
    private var clipStack: [CGRect] = []

    var currentClip: CGRect? { clipStack.last }

    // MARK: Draw commands

    public mutating func fill(_ rect: CGRect, color: Color, cornerRadius: CGFloat = 0) {
        guard rect.width > 0, rect.height > 0 else { return }
        ops.append("{\"op\":\"rect\",\(geom(rect)),\"fill\":\"\(color.css)\",\"radius\":\(num(cornerRadius))}")
    }

    public mutating func fillEllipse(_ rect: CGRect, color: Color) {
        guard rect.width > 0, rect.height > 0 else { return }
        ops.append("{\"op\":\"ellipse\",\(geom(rect)),\"fill\":\"\(color.css)\"}")
    }

    public mutating func hairline(_ rect: CGRect, color: Color) {
        ops.append("{\"op\":\"line\",\(geom(rect)),\"fill\":\"\(color.css)\"}")
    }

    public mutating func text(_ string: String, in rect: CGRect, font: Font,
                              color: Color, align: HorizontalAlignment = .leading) {
        ops.append("{\"op\":\"text\",\(geom(rect)),\"t\":\"\(jsonEscape(string))\",\"size\":\(num(font.size)),\"weight\":\(font.weight.rawValue),\"fill\":\"\(color.css)\",\"align\":\"\(align.key)\"}")
    }

    public mutating func symbol(_ name: String, in rect: CGRect, color: Color) {
        ops.append("{\"op\":\"image\",\(geom(rect)),\"sym\":\"\(jsonEscape(name))\",\"fill\":\"\(color.css)\"}")
    }

    // MARK: Layers

    public mutating func pushClip(_ rect: CGRect, cornerRadius: CGFloat = 0) {
        ops.append("{\"op\":\"clip\",\(geom(rect)),\"radius\":\(num(cornerRadius))}")
        clipStack.append(clipStack.last.map { $0.intersection(rect) } ?? rect)
    }

    public mutating func pushOpacity(_ alpha: Double) {
        // A spring may overshoot past 1 or below 0. Canvas silently ignores an
        // out-of-range globalAlpha, which turns an overshooting fade-out into a
        // flash of full opacity, so clamp here rather than at each call site.
        let a = min(1, max(0, alpha))
        ops.append("{\"op\":\"opacity\",\"a\":\(num(a))}")
        clipStack.append(clipStack.last ?? CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6))
    }

    public mutating func pop() {
        ops.append("{\"op\":\"pop\"}")
        if !clipStack.isEmpty { clipStack.removeLast() }
    }

    // MARK: Interaction

    /// Regions are tested topmost-first, i.e. last registered wins, and are
    /// automatically clipped by any enclosing `pushClip`.
    public mutating func register(_ region: HitRegion) {
        var r = region
        if let clip = currentClip {
            r.rect = r.rect.intersection(clip)
            if r.rect.width <= 0 || r.rect.height <= 0 { return }
        }
        hits.append(r)
    }

    /// A rect the host must cover with a real DOM element. The kernel's escape
    /// hatch for anything the browser must own: text input, video, maps.
    public mutating func nativeOverlay(_ slot: OverlaySlot) {
        var s = slot
        if let clip = currentClip {
            s.rect = s.rect.intersection(clip)
            if s.rect.width <= 0 || s.rect.height <= 0 { return }
        }
        overlays.append(s)
        ops.append("{\"op\":\"input\",\"id\":\(s.id),\(geom(s.rect)),\"text\":\"\(jsonEscape(s.text))\",\"placeholder\":\"\(jsonEscape(s.placeholder))\",\"size\":\(num(s.font.size)),\"weight\":\(s.font.weight.rawValue),\"fill\":\"\(s.color.css)\"}")
    }

    // MARK: Serialisation

    func json(viewport: CGSize) -> String {
        "{\"w\":\(num(viewport.width)),\"h\":\(num(viewport.height)),\"ops\":[" + ops.joined(separator: ",") + "]}"
    }

    private func geom(_ r: CGRect) -> String {
        "\"x\":\(num(r.minX)),\"y\":\(num(r.minY)),\"w\":\(num(r.width)),\"h\":\(num(r.height))"
    }
}

public struct HitRegion {
    public var rect: CGRect
    public var onTap: (() -> Void)?
    public var onDrag: ((DragValue, GesturePhase) -> Void)?
    public var onScroll: ((CGFloat, CGFloat) -> Bool)?
    public init(rect: CGRect,
                onTap: (() -> Void)? = nil,
                onDrag: ((DragValue, GesturePhase) -> Void)? = nil,
                onScroll: ((CGFloat, CGFloat) -> Bool)? = nil) {
        self.rect = rect; self.onTap = onTap; self.onDrag = onDrag; self.onScroll = onScroll
    }
}

public struct OverlaySlot {
    public var id: Int
    public var rect: CGRect
    public var text: String
    public var placeholder: String
    public var font: Font
    public var color: Color
    public var commit: (String) -> Void
    public init(id: Int, rect: CGRect, text: String, placeholder: String,
                font: Font, color: Color, commit: @escaping (String) -> Void) {
        self.id = id; self.rect = rect; self.text = text; self.placeholder = placeholder
        self.font = font; self.color = color; self.commit = commit
    }
}

public enum GesturePhase: Int, Sendable { case began = 0, changed = 1, ended = 2 }

/// Numbers are emitted with a fixed, small precision. Swift's default Double
/// description produces things like 96.39999999999999, which bloats the payload
/// for no visual benefit.
func num(_ v: CGFloat) -> String {
    if v.isNaN { return "0" }
    if v.isInfinite { return v > 0 ? "1e9" : "-1e9" }
    let scaled = (v * 100).rounded() / 100
    if scaled == scaled.rounded() && abs(scaled) < 1e15 { return String(Int(scaled)) }
    return String(scaled)
}

func jsonEscape(_ s: String) -> String {
    var out = ""
    out.reserveCapacity(s.utf8.count)
    for ch in s.unicodeScalars {
        switch ch {
        case "\"": out += "\\\""
        case "\\": out += "\\\\"
        case "\n": out += "\\n"
        case "\t": out += "\\t"
        case "\r": out += "\\r"
        default:
            if ch.value < 0x20 { out += "\\u\(hex4(ch.value))" }
            else { out.unicodeScalars.append(ch) }
        }
    }
    return out
}

func hex4(_ v: UInt32) -> String {
    let hex = String(v, radix: 16)
    return String(repeating: "0", count: max(0, 4 - hex.count)) + hex
}
