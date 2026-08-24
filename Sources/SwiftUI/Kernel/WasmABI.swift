// The browser-facing ABI. See docs/WASM-ABI.md -- that document is the
// contract; this file must not drift from it.
//
// Single-threaded wasm, called synchronously from JS, so `nonisolated(unsafe)`
// on the runtime globals is accurate rather than a concession.

#if arch(wasm32)

@_expose(wasm, "su_render")
public func su_render(_ width: Double, _ height: Double) {
    Runtime.render(width: width, height: height)
}

@_expose(wasm, "su_result_ptr")
public func su_result_ptr() -> UnsafeMutableRawPointer? {
    Runtime.resultBytes.withUnsafeBufferPointer {
        UnsafeMutableRawPointer(mutating: $0.baseAddress)
    }
}

@_expose(wasm, "su_result_len")
public func su_result_len() -> Int32 { Int32(Runtime.resultBytes.count) }

@_expose(wasm, "su_alloc")
public func su_alloc(_ len: Int32) -> UnsafeMutableRawPointer {
    UnsafeMutableRawPointer.allocate(byteCount: Int(len), alignment: 1)
}

@_expose(wasm, "su_free")
public func su_free(_ ptr: UnsafeMutableRawPointer, _ len: Int32) {
    ptr.deallocate()
}

/// Host-provided safe-area insets in logical px. Call before the first render
/// and whenever the emulated device changes.
@_expose(wasm, "su_set_safe_area")
public func su_set_safe_area(_ top: Double, _ leading: Double, _ bottom: Double, _ trailing: Double) {
    Runtime.safeArea = EdgeInsets(top: top, leading: leading, bottom: bottom, trailing: trailing)
}

@_expose(wasm, "su_tap")
public func su_tap(_ x: Double, _ y: Double) -> Int32 {
    Runtime.tap(x: x, y: y) ? 1 : 0
}

@_expose(wasm, "su_drag")
public func su_drag(_ x: Double, _ y: Double, _ phase: Int32) -> Int32 {
    Runtime.drag(x: x, y: y, phase: GesturePhase(rawValue: Int(phase)) ?? .changed) ? 1 : 0
}

@_expose(wasm, "su_scroll")
public func su_scroll(_ dx: Double, _ dy: Double) -> Int32 {
    Runtime.scroll(dx: dx, dy: dy) ? 1 : 0
}

@_expose(wasm, "su_set_text")
public func su_set_text(_ id: Int32, _ ptr: UnsafePointer<UInt8>, _ len: Int32) -> Int32 {
    let buffer = UnsafeBufferPointer(start: ptr, count: Int(len))
    let text = String(decoding: buffer, as: UTF8.self)
    return Runtime.setText(id: Int(id), value: text) ? 1 : 0
}

@_expose(wasm, "su_tick")
public func su_tick(_ timeMs: Double) -> Int32 {
    Runtime.tick(timeMs: timeMs) ? 1 : 0
}

/// Diagnostics for the text-metrics cache, the known hot path.
@_expose(wasm, "su_metrics_lookups")
public func su_metrics_lookups() -> Int32 { Int32(TextMetrics.lookups) }

@_expose(wasm, "su_metrics_misses")
public func su_metrics_misses() -> Int32 { Int32(TextMetrics.misses) }

#endif
