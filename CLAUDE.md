# CLAUDE.md

SwiftUI compiled to WebAssembly, rendered on a canvas, with the Swift source as
the single source of truth — the same files must build for iOS in Xcode,
unmodified.

## The one rule that governs everything

**The Swift source is what ships in the export zip.** Therefore:

- The shim may only implement APIs that exist in Apple's SwiftUI, with
  **identical signatures**.
- The shim may **never** add a convenience Apple doesn't have. One such addition
  and every export breaks. (`Color(240, 240, 245)` is deliberately internal for
  exactly this reason — Apple's spelling is `Color(red:green:blue:)`.)
- Unimplemented API must fail at **compile time**, never as a silent no-op. A
  missing `Menu` producing `cannot find 'Menu' in scope` is correct and useful;
  a grey box is neither.

## Kernel vs. library — the line that is enforced in review

```
Sources/SwiftUI/Kernel/       stable, hard, done once
Sources/SwiftUI/Components/   grows forever, cheap
```

Components depend on the kernel. **The kernel never depends on components.** If
you find yourself writing a `switch` over component types in `Kernel/`, the
wires are wrong. `VStack` is not special-cased anywhere; it is a `Layout`
conformance. `.padding` is not special-cased; it is a `ViewDecorator`.

Adding a component is: one new file in `Components/`, one line in
`manifest/components.yml`, **zero kernel edits**. Read
`docs/ADDING-A-COMPONENT.md` before writing one — it has the three legal
component shapes and the escalation path when none of them fit.

When a component can't be expressed in the three shapes, that is a **kernel
gap**. Design it as a general primitive or let the component wait. Adding a
private hook to the kernel for one component is how this architecture dies.

## Toolchain — the thing that will waste your afternoon

**Xcode's bundled Swift cannot target wasm.** Its LLVM has no WebAssembly
backend, and it fails with `No available targets are compatible with triple
"wasm32-unknown-wasip1"` despite reporting the identical Swift version. You need
the swift.org toolchain:

```sh
make setup    # installs it user-locally, no sudo
export TOOLCHAINS=org.swift.631202604131a
```

Two toolchains, two CI images: wasm builds want swift.org, the iOS export gate
wants Xcode. `make ios` deliberately unsets `TOOLCHAINS`.

## Gates — run these before claiming anything works

```sh
make smoke      # drive the wasm module headlessly through the real ABI
make templates  # every quick-start template must compile and render
make ios        # shared source must still build for iOS
make export     # every template's exported zip must build in real Xcode
```

`make ios` and `make export` are the ones that protect the entire premise. If
either breaks, the project's stated goal is broken. The export implementation
lives in `web/src/export.ts` and is shared by the browser and
`Tools/verify-export.mjs`, so there is exactly one thing to keep correct.

## Layers

| | |
|---|---|
| `Sources/SwiftUI/Kernel/` | View protocol, ViewBuilder, Layout, decorators, render tree, state, animation, ABI |
| `Sources/SwiftUI/Components/` | everything a user writes in their app |
| `Playground/Sources/` | the live-edited app (read by the server; not the source of truth) |
| `Templates/` | curated examples, each self-contained with header metadata |
| `Probes/M0/Shared/` | round-trip probe: ONE copy, built by both toolchains |
| `web/`, `server/` | browser painter, editor, build service |
| `docs/WASM-ABI.md` | the frozen wasm ↔ browser contract |
| `manifest/components.yml` | coverage and tiers, the single source of truth |

## Architectural invariants

- **Layout runs in Swift, in wasm.** The TypeScript side is a dumb painter over
  a flat display list of absolutely-positioned commands. It never computes a
  position, never decides a hit result, never interprets view semantics. Keep it
  that way — it is what makes the renderer swappable.
- **Text metrics are the one inversion.** Layout needs measurement, which only
  the browser has, so the kernel calls out synchronously via
  `host.measure_text`. It is cached on `(string, size, weight)` and runs at ~98%
  hit rate. Do not add a second synchronous host call without a very good reason.
- **`docs/WASM-ABI.md` is a contract, not documentation.** Changing an export
  signature breaks the browser host. Prefer additive changes —
  `su_set_safe_area` was added that way.
- **Single-threaded wasm.** `nonisolated(unsafe)` on runtime globals is accurate
  here, not a concession. Do not sprinkle actors.

## Traps that have already bitten

- **`ViewDecorator` members must be protocol requirements, not extension-only.**
  Decorators are reached through an existential, so an extension-only member is
  dispatched statically and silently skipped. This made every `.font` and
  `.foregroundStyle` a no-op with no error anywhere.
- **Animatable modifiers own a *slot* under one `AnimKey` base.** Two modifiers
  drawing raw keys from the same cursor with different strides will collide and
  both snap instead of tweening. Use
  `AnimationTimeline.value(for: key, slot: n, target:)`.
- **Hit regions register *before* painting the child**, so an inner tap target
  wins over an enclosing row. Reverse-order lookup means later registration
  wins.
- **Anything flexible must be axis-aware.** `Spacer` reporting flexibility on
  the cross axis made every stack containing one look infinitely stretchy to its
  parent. Layouts publish their axis via `modifyChildEnvironment`.
- **The dev server writes into the repo.** A stale browser tab once clobbered
  `Playground/Sources/ContentView.swift`. Builds now go to a scratch package.

## Honest-preview rules

- Absence from `manifest/components.yml` means a **compile error**. That is the
  feature.
- A T1 placeholder must be visually obvious. An unmapped SF Symbol paints a
  magenta box with the name, never a plausible wrong glyph.
- SF Symbols are licensed for Apple platforms and are **never** shipped to the
  browser. `web/src/symbols.ts` maps names onto Lucide (ISC) substitutes.
- Third-party SDKs (Firebase, RevenueCat) are permanently out of scope — ObjC/C++
  and binary xcframeworks will never compile to wasm.

## Style

Match the surrounding code. Comments explain *why* — a gotcha, a deliberate
trade-off, a debt marker with the milestone that pays it — never line-by-line
narration. Debt gets a `DEBT:` marker naming the real fix.
