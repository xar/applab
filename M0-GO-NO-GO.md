# M0 — A1 / A2 / A3 validation

**Date:** 2026-08-24 · **Verdict: GO**

All three assumptions hold. One unforeseen blocker was found and cleared; two
findings change the plan for M6 and CI.

Reproduce with `make setup && make run && make ios && make bench`.

---

## Environment

| | |
|---|---|
| Host | macOS 26 (Darwin 25.5.0), Apple silicon |
| Xcode | 26.4.1 (17E202) |
| Swift (wasm) | swift.org 6.3.1-RELEASE, user-local toolchain, id `org.swift.631202604131a` |
| Swift SDK | `swift-6.3.1-RELEASE_wasm` (WASI preview1) |
| wasm runtime | Node 24 `node:wasi` (`Tools/run-wasm.mjs`) |
| binaryen | 132 (npm) |

### Blocker found and cleared: Xcode's toolchain cannot target wasm

The first wasm build died with:

```
fatal error encountered during compilation
No available targets are compatible with triple "wasm32-unknown-wasip1"
```

Xcode 26.4's bundled `swift-frontend` is built **without the WebAssembly LLVM
backend**, even though its Swift version (6.3.1) exactly matches the SDK. The
open-source swift.org toolchain is mandatory and is *not* interchangeable with
Xcode's despite identical version strings.

**Consequence for the build service:** two different images, not one.
- preview/wasm builds → swift.org toolchain (Linux containers are fine)
- export verification (§7) → macOS runner with Xcode

`Tools/setup.sh` installs the toolchain into `~/Library/Developer/Toolchains`
with no sudo, so this is CI-friendly.

---

## A1 — Module shadowing · **PASS**

A SwiftPM target literally named `SwiftUI` satisfies a bare `import SwiftUI`
when cross-compiling to `wasm32-unknown-wasip1`. No `#if canImport`, no
conditional imports, no dialect. `Probes/M0/Shared/*.swift` are pure SwiftUI.

```swift
.target(name: "SwiftUI", path: "Sources/SwiftUI"),
.executableTarget(name: "MyApp", dependencies: ["SwiftUI"], path: "Probes/M0/Shared"),
```

The same two files compiled against Apple's real SwiftUI under `xcodebuild`
with `SDKROOT=iphoneos`, unchanged.

**Bonus finding:** a *native macOS* `swift build` also resolves `import SwiftUI`
to the local target — a same-module-name package target wins over the SDK
framework. That means the kernel and the whole component library can be unit
tested natively on macOS at native speed, with wasm reserved for integration.
Worth exploiting in the M7 conformance harness.

**Tokamak's `#if canImport` fallback is not needed. The "pure source" promise
survives intact.**

## A2 — Round-trip build · **PASS**

One directory, `Probes/M0/Shared/`, holds `MyAppApp.swift` and
`ContentView.swift`. Nothing is copied or generated; both builds read the same
bytes off disk.

- **wasm:** builds, runs under WASI, and emits a display list —
  three positioned text commands with environment-propagated colours
  (`.title`/`.blue` on the heading, inherited black on the body, accent on the
  button label).
- **iOS:** `xcodebuild -scheme MyApp -destination 'generic/platform=iOS'` →
  `** BUILD SUCCEEDED **`.

The Xcode project is the §8 static template already: `objectVersion = 77` with
a `PBXFileSystemSynchronizedRootGroup` pointing at `Shared/`, an empty Sources
build phase, and no per-file entries. Adding a `.swift` file requires **no
pbxproj edit** — confirmed, since the pbxproj was hand-written once and never
mentions either source file by name.

The probe shim covers `App`/`Scene`/`WindowGroup`, `View`, `@ViewBuilder`,
`@State`/`Binding`, `Text`, `VStack`, `Button`, `.font`, `.foregroundStyle`,
`.frame`, `Font`, `Color`, `LocalizedStringKey`. Every signature matches
Apple's. It is probe-grade scaffolding, not the kernel — M1 replaces it.

## A3 — Build latency · **PASS, with margin**

Target was <3s end-to-end; ~8s was the danger line.

| | |
|---|---|
| Cold wasm debug build (`rm -rf .build`) | **3.45s** |
| Warm incremental, user source changed | **0.58s** |
| No-op rebuild | 0.28s |

### Does it hold at library scale?

`make bench` generates N synthetic shape-3 composites into the `SwiftUI` target
and measures a warm rebuild of user code only:

| components | warm incremental | debug wasm |
|---|---|---|
| 0 | 0.75s | 7.6 MB |
| 50 | 0.55s | 8.4 MB |
| 200 | 0.58s | 10.7 MB |
| 500 | 0.70s | 15.3 MB |

**Rebuild latency is flat.** The shim recompiles once and stays warm; only user
code and the link move. This is the property the whole "component grind" plan
depends on, and it holds at 500 components.

### Binary size

| | raw | gzip |
|---|---|---|
| debug | 7.65 MB | 1.98 MB |
| release | 7.34 MB | 1.87 MB |
| release + `wasm-opt -Os` | 3.43 MB | **1.23 MB** |
| release + `wasm-opt -Os`, *with 500 unused components* | 4.25 MB | **1.33 MB** |

Dead-code elimination absorbs the library: 500 unreferenced components cost
~100 KB gzipped. Size scales with what the user's app *uses*, not with library
breadth — so component count is not a size risk.

---

## Two findings that change the plan

**1. Transfer size, not text metrics, is the first perf problem.**

The spec expects the text-metrics bridge to bite first. It won't. `wasm-opt -Os`
takes **23.7s**, so it cannot run in the edit loop — which means every rebuild
ships the *unoptimised* 7.6 MB binary (~2 MB gzipped) to the browser. At a 0.58s
compile that is a rebuild dominated entirely by transfer, and it does not
improve as the kernel matures; it gets worse.

Worth designing for at M6 rather than discovering: candidates are a persistent
wasm instance patched with only the user's recompiled code, splitting the
prebuilt shim from user code across module boundaries, or binary-diffing
successive builds over the wire. This interacts directly with open question 3
(one instance per session vs. per build) — the transfer cost argues strongly
for **per session**.

**2. Swift 6 strict concurrency needs a kernel-wide decision at M1.**

The probe runtime needed `nonisolated(unsafe)` for a single global. A real
kernel with an invalidation graph, an animation timeline and a JS bridge will
hit this constantly. Decide once — almost certainly `@MainActor` on the whole
kernel — before M1 writes code, not after fifty components have opinions.

## Known debt from the probe

- `CGFloat` is modelled as `typealias CGFloat = Double`. CoreGraphics makes it a
  distinct struct; source that relies on that will diverge. Fix in M1.
- Layout in `Runtime.swift` is a placeholder top-down vertical flow, not
  proposed-size negotiation. That is M2's entire job.
- `TextMetrics` is a `count * size * 0.55` stub. M1 replaces it with the
  JavaScriptKit `measureText` bridge.
- A2 built with `CODE_SIGNING_ALLOWED=NO`. Sufficient for the §7 export gate
  (`xcodebuild build`), untested for signed device installs.
