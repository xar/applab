# swift-ui-wasm

SwiftUI running in the browser via WebAssembly, with the Swift source as the
**single source of truth** — the same files build for iOS in Xcode, unmodified.

Layout, hit testing, state and animation all run in Swift inside the wasm
module. The browser is a dumb painter over a flat display list.

```sh
make setup     # swift.org toolchain 6.3.1 + Swift SDK for WebAssembly (no sudo)
npm install
npm run dev    # → http://localhost:5173
```

Pick a quick-start template from the top bar, or edit the source directly. It
recompiles in about 1.5s and re-renders on the canvas. Taps, drags, scrolling,
text input and spring animations all work.

## Templates

`Templates/*.swift` are curated example apps, ordered from "hello world" to a
small real app. Each is self-contained: it defines `struct ContentView: View`
and carries its own metadata in a header comment, so adding one is a single new
file with nothing shared to edit -- the same property the component contract
has.

```swift
// order: 10
// name: Counter
// blurb: one button, one piece of state
// teaches: @State, Button, VStack, .font
import SwiftUI
```

`make templates` compiles every template against the current shim and drives it
through the real wasm ABI. That gate is what stops a kernel change from quietly
breaking the examples people learn from. `Tools/verify-template.sh <file>`
checks one, in an isolated throwaway package, safe to run concurrently.

## Status

| | |
|---|---|
| M0 — A1/A2/A3 validated | ✅ [M0-GO-NO-GO.md](M0-GO-NO-GO.md), verdict GO |
| M1–M4 — kernel | ✅ first pass complete, see below |
| M5 — extension-contract proof | ⬜ not yet run with an outside contributor |
| M6 — build service + editor | ✅ working locally |
| M7 — export + macOS CI gate | ⬜ export template exists and builds; no CI yet |

**Xcode's bundled Swift cannot target wasm** — its LLVM has no WebAssembly
backend. The swift.org toolchain is required even though the version strings
match. Two toolchains, two CI images. See M0-GO-NO-GO.md.

## What works

Layout negotiation with real flexibility resolution · environment propagation ·
`@State` invalidation · hit testing and drag gestures · scrolling · a spring
animation timeline · safe-area insets with `.ignoresSafeArea()` · the native
DOM-overlay escape hatch (`TextField` hands the browser the caret, selection,
IME and keyboard).

23 components and 22 modifiers, all at tier T2. Everything absent is a
**compile error**, never a silent no-op — see `manifest/components.yml` for the
list, including what is deliberately missing and why.

## Layout

```
Sources/SwiftUI/Kernel/       # stable, hard, done once — components never touch this
Sources/SwiftUI/Components/   # grows forever, cheap
Playground/Sources/           # the live-edited app
Probes/M0/Shared/             # M0 round-trip probe: ONE copy, built by both toolchains
Probes/M0/MyApp.xcodeproj     # export template — file-system-synchronized groups
manifest/components.yml       # coverage + tiers, the single source of truth
web/ server/                  # browser painter, editor, build service
docs/                         # ABI contract, how to add a component
```

## Commands

```sh
make wasm      # build the M0 probe to wasm
make play      # build the playground app to wasm
make smoke     # drive the wasm module headlessly through the real ABI
make run       # M0 probe: run under WASI, print the display list
make ios       # export gate: the same source must still build for iOS
make templates # gate: every quick-start template compiles and renders
make bench     # A3: warm incremental build time vs component count
npm run dev    # the browser playground
```

`http://localhost:5173/?mock=1` paints a fixture exercising every draw op —
the painter's regression test, independent of Swift.

## Docs

- [docs/ADDING-A-COMPONENT.md](docs/ADDING-A-COMPONENT.md) — the extension
  contract. One file, one manifest line, zero kernel edits.
- [docs/WASM-ABI.md](docs/WASM-ABI.md) — the frozen wasm ↔ browser contract.
- [M0-GO-NO-GO.md](M0-GO-NO-GO.md) — assumption validation and measurements.

## Known gaps

Beyond the manifest's list, the honest ones:

- **Identity is order-keyed, not structural.** Stable for static trees and
  `ForEach` over a stable collection; a conditional that changes how many
  `@State` declarations precede it will re-key everything after it. M4.
- **No viewport culling.** `ScrollView` paints rows that are off screen.
- **Scroll physics is clamp-only.** No rubber-banding, no deceleration.
- **`CGFloat` is a typealias for `Double`**, not CoreGraphics' distinct struct.
- **Text wrapping is greedy word-wrap**, not real line breaking.
- **Wheel scrolling targets the topmost scroll view**, not the one under the
  cursor — the ABI passes no pointer position for wheel events.
- **Transfer size, not text metrics, is the first perf problem** — see
  M0-GO-NO-GO.md. Every rebuild ships the whole unoptimised binary.
