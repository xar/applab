// The one inversion in the architecture: layout runs in Swift, but text
// measurement only the browser can do. Synchronous call out, aggressive cache.

#if arch(wasm32)
@_extern(wasm, module: "host", name: "measure_text")
@_extern(c)
func host_measure_text(_ ptr: UnsafePointer<UInt8>?, _ len: Int32, _ size: Double, _ weight: Int32) -> Double
#else
// Native builds (unit tests on macOS) have no browser. Approximate, and never
// promote a native run to a conformance baseline.
func host_measure_text(_ ptr: UnsafePointer<UInt8>?, _ len: Int32, _ size: Double, _ weight: Int32) -> Double {
    Double(len) * size * 0.5
}
#endif

enum TextMetrics {
    nonisolated(unsafe) private static var cache: [String: CGFloat] = [:]
    nonisolated(unsafe) static var lookups = 0
    nonisolated(unsafe) static var misses = 0

    static func width(_ string: String, font: Font) -> CGFloat {
        lookups += 1
        let key = "\(Int(font.size))|\(font.weight.rawValue)|\(string)"
        if let hit = cache[key] { return hit }
        misses += 1
        var bytes = Array(string.utf8)
        let w = bytes.withUnsafeMutableBufferPointer { buf in
            host_measure_text(buf.baseAddress, Int32(buf.count), font.size, Int32(font.weight.rawValue))
        }
        cache[key] = w
        return w
    }

    static func size(_ string: String, font: Font) -> CGSize {
        CGSize(width: width(string, font: font), height: font.lineHeight)
    }

    /// Greedy word wrap. Line breaking is a text-shaping problem the browser
    /// solves properly; this is the honest 90% version until we bridge to it.
    static func wrap(_ string: String, font: Font, maxWidth: CGFloat, limit: Int?) -> [String] {
        if maxWidth <= 0 || maxWidth.isInfinite { return [string] }
        if width(string, font: font) <= maxWidth { return [string] }

        var lines: [String] = []
        var current = ""
        for word in string.split(separator: " ", omittingEmptySubsequences: false) {
            let candidate = current.isEmpty ? String(word) : current + " " + word
            if width(candidate, font: font) <= maxWidth || current.isEmpty {
                current = candidate
            } else {
                lines.append(current)
                current = String(word)
            }
            if let limit, lines.count >= limit { break }
        }
        if !current.isEmpty, limit.map({ lines.count < $0 }) ?? true { lines.append(current) }
        if let limit, lines.count > limit { lines = Array(lines.prefix(limit)) }
        return lines
    }
}
