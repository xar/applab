#if canImport(WASILibc)
import WASILibc
#elseif canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

// Animation timeline.
//
// Any modifier whose value is a `Double` can opt in by routing its value
// through `AnimationTimeline.value(for:target:)`. The timeline owns easing and
// clock; the modifier owns nothing. That is what lets a future `.blur` or
// `.saturation` animate on the day it is written, with no kernel change.

public struct Animation: Equatable, Sendable {
    enum Curve: Equatable, Sendable { case linear, easeIn, easeOut, easeInOut, spring(response: Double, damping: Double) }
    var curve: Curve
    var duration: Double

    public static let `default` = Animation(curve: .easeInOut, duration: 0.35)
    public static let linear = Animation(curve: .linear, duration: 0.35)
    public static let easeIn = Animation(curve: .easeIn, duration: 0.35)
    public static let easeOut = Animation(curve: .easeOut, duration: 0.35)
    public static let easeInOut = Animation(curve: .easeInOut, duration: 0.35)

    public static func linear(duration: Double) -> Animation { Animation(curve: .linear, duration: duration) }
    public static func easeIn(duration: Double) -> Animation { Animation(curve: .easeIn, duration: duration) }
    public static func easeOut(duration: Double) -> Animation { Animation(curve: .easeOut, duration: duration) }
    public static func easeInOut(duration: Double) -> Animation { Animation(curve: .easeInOut, duration: duration) }
    public static func spring(response: Double = 0.55, dampingFraction: Double = 0.825) -> Animation {
        Animation(curve: .spring(response: response, damping: dampingFraction), duration: response * 1.8)
    }

    func eased(_ t: Double) -> Double {
        let x = min(1, max(0, t))
        switch curve {
        case .linear: return x
        case .easeIn: return x * x
        case .easeOut: return 1 - (1 - x) * (1 - x)
        case .easeInOut: return x < 0.5 ? 2 * x * x : 1 - 2 * (1 - x) * (1 - x)
        case .spring(let response, let damping):
            // Sampled underdamped spring, normalised to reach ~1 at duration.
            let omega = 2 * Double.pi / max(0.0001, response)
            let zeta = min(0.999, max(0.0001, damping))
            let wd = omega * (1 - zeta * zeta).squareRoot()
            let t2 = x * duration
            let decay = exp(-zeta * omega * t2)
            return 1 - decay * (cos(wd * t2) + (zeta * omega / wd) * sin(wd * t2))
        }
    }
}

enum AnimationTimeline {
    struct Track { var from: Double; var to: Double; var start: Double; var animation: Animation }

    nonisolated(unsafe) static var now: Double = 0
    nonisolated(unsafe) static var tracks: [Int: Track] = [:]
    nonisolated(unsafe) static var transaction: Animation?
    /// `withAnimation` runs during event dispatch, but values are only
    /// retargeted on the render pass that follows it, so the transaction has to
    /// outlive the closure that opened it.
    nonisolated(unsafe) static var pending: Animation?

    /// Slots per animatable modifier. A modifier takes one base key from
    /// `AnimKey` and owns `slot 0..<slotsPerKey` under it, so two different
    /// modifiers can never share a track no matter how many values each
    /// animates. Raise this before writing a modifier that needs more.
    static let slotsPerKey = 8

    /// Current displayed value for one slot of `key`, retargeting if `target`
    /// changed.
    static func value(for baseKey: Int, slot: Int = 0, target: Double) -> Double {
        precondition(slot >= 0 && slot < slotsPerKey, "animation slot out of range")
        let key = baseKey &* slotsPerKey &+ slot
        guard var track = tracks[key] else {
            tracks[key] = Track(from: target, to: target, start: now, animation: .default)
            return target
        }
        if track.to != target {
            let current = sample(track)
            let anim = transaction
            if let anim {
                track = Track(from: current, to: target, start: now, animation: anim)
            } else {
                track = Track(from: target, to: target, start: now, animation: track.animation)
            }
            tracks[key] = track
        }
        return sample(settle(key, track))
    }

    /// Collapses a finished track so `isAnimating` stops reporting it and the
    /// host can stop asking for frames.
    private static func settle(_ key: Int, _ t: Track) -> Track {
        guard t.from != t.to, (now - t.start) >= t.animation.duration else { return t }
        let done = Track(from: t.to, to: t.to, start: t.start, animation: t.animation)
        tracks[key] = done
        return done
    }

    private static func sample(_ t: Track) -> Double {
        guard t.animation.duration > 0 else { return t.to }
        let progress = (now - t.start) / t.animation.duration
        if progress >= 1 { return t.to }
        return t.from + (t.to - t.from) * t.animation.eased(progress)
    }

    /// True while any track is still in flight.
    static var isAnimating: Bool {
        for (_, t) in tracks where t.from != t.to && (now - t.start) < t.animation.duration {
            return true
        }
        return false
    }
}

/// Runs `body` with an active animation transaction, so every animatable value
/// it changes tweens instead of snapping.
public func withAnimation<Result>(_ animation: Animation? = .default, _ body: () throws -> Result) rethrows -> Result {
    let saved = AnimationTimeline.transaction
    AnimationTimeline.transaction = animation ?? .default
    defer { AnimationTimeline.transaction = saved }
    let r = try body()
    AnimationTimeline.pending = animation ?? .default
    Runtime.invalidate()
    return r
}
