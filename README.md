# swift-ui-wasm

Run a small SwiftUI-compatible UI layer in the browser with WebAssembly.

The Swift code is the source of truth. The same example files can build in
Xcode for iOS and in the browser through the local SwiftUI shim.

![AppLab screenshot](./applab.png)

## What this is

- A tiny SwiftUI-like runtime that compiles to wasm.
- A browser playground with an editor, build button, and phone-sized preview.
- A flat display-list ABI between Swift and JavaScript.
- A set of templates that exercise layout, state, gestures, controls, styling,
  collections, and animation.
- A proof that selected SwiftUI-style source can round-trip between Xcode and
  the wasm playground without changing the app code.

## What this is not

- It is not Apple's SwiftUI.
- It is not a full app framework.
- It is not production-ready.
- Missing APIs should fail at compile time instead of silently doing nothing.

## Requirements

- macOS
- Node.js / npm
- Swift.org toolchain 6.3.1
- Swift SDK for WebAssembly

Xcode's bundled Swift cannot target wasm because its LLVM build does not include
the WebAssembly backend. Use the swift.org toolchain installed by `make setup`.

## Quick start

```sh
make setup
npm install
npm run dev
```

Open:

```text
http://localhost:5173
```

Mock painter test:

```text
http://localhost:5173/?mock=1
```

## Useful commands

```sh
make wasm       # build the M0 probe to wasm
make play       # build the playground app to wasm
make smoke      # run the wasm module through the ABI smoke test
make run        # run the M0 probe under WASI and print the display list
make ios        # check the shared source still builds for iOS
make templates  # compile and render every template
make bench      # benchmark warm incremental build time

npm run dev     # build web assets and start the playground
npm run build   # build web assets once
npm run typecheck
```

## Project layout

```text
Sources/SwiftUI/Kernel/       runtime, layout, state, rendering, ABI
Sources/SwiftUI/Components/   supported SwiftUI-style components/modifiers
Playground/Sources/           app source used by the browser playground
Templates/                    example apps shown in the playground picker
Probes/M0/Shared/             source shared by wasm and Xcode probe builds
Probes/M0/MyApp.xcodeproj     iOS export/build probe
manifest/components.yml       supported component list and gaps
web/                          browser editor, painter, runtime client
server/                       local build/dev server
docs/                         implementation notes and extension docs
```

## Templates

Each file in `Templates/*.swift` is self-contained. It defines a
`ContentView`, imports `SwiftUI`, and includes metadata in header comments:

```swift
// order: 10
// name: Counter
// blurb: one button, one piece of state
// teaches: @State, Button, VStack, .font
import SwiftUI
```

Validate all templates:

```sh
make templates
```

Validate one template:

```sh
Tools/verify-template.sh Templates/Counter.swift
```

## Current status

- M0 round-trip assumptions: validated. See [M0-GO-NO-GO.md](M0-GO-NO-GO.md).
- Kernel, layout, state, gestures, scrolling, native text overlay, and basic
  animation: first pass working.
- Component coverage: see [manifest/components.yml](manifest/components.yml).
- Browser playground: working locally.
- CI/export polish: not done.

## Known limits

- Identity is mostly order-keyed, not fully structural.
- `ScrollView` has no viewport culling.
- Scroll physics is clamp-only: no rubber-banding or deceleration.
- `CGFloat` is a `Double` typealias.
- Text wrapping is simple greedy word-wrap.
- Wheel events target the topmost scroll view because the ABI does not pass the
  pointer position for wheel events.
- Rebuilds currently ship the whole unoptimized wasm binary.

## Export

Download gives you a real Xcode project, not a source dump: Xcode 16
file-system-synchronized folder groups, a static `project.pbxproj` with three
substitutions, and your Swift copied verbatim. `import SwiftUI` resolves to
Apple's SwiftUI there and to the shim in the browser -- that is the whole
premise, so nothing is rewritten on the way out.

`make export` runs every template through the same code the browser uses,
unzips each with the system `unzip`, and builds it with `xcodebuild`. All 8
currently pass. Without that gate you ship zips that don't open, which fails the
one stated goal.

## Deploying

`make deploy` publishes a static playground to Cloudflare Workers with every
template precompiled ahead of time -- fully interactive, but it cannot compile
your own edits, because Workers has no Swift toolchain. Cloudflare Containers
*can* run one; [docs/DEPLOY.md](docs/DEPLOY.md) has both options with real
limits and costs.

## Docs

- [docs/ADDING-A-COMPONENT.md](docs/ADDING-A-COMPONENT.md)
- [docs/WASM-ABI.md](docs/WASM-ABI.md)
- [M0-GO-NO-GO.md](M0-GO-NO-GO.md)

## License

MIT. See [LICENSE](LICENSE).
