#!/bin/bash
# Compiles one template against the shim in a throwaway package with its own
# build directory, then drives it through the real wasm ABI. Safe to run
# concurrently: nothing is shared with the repo's own .build.
#
#   Tools/verify-template.sh Templates/Counter.swift
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
TEMPLATE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
NAME="$(basename "$TEMPLATE" .swift)"
export TOOLCHAINS="${TOOLCHAINS:-org.swift.631202604131a}"
SDK=swift-6.3.1-RELEASE_wasm

WORK="$(mktemp -d "${TMPDIR:-/tmp}/tmpl-$NAME-XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/Sources"

cat > "$WORK/Package.swift" <<EOF
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "TemplateCheck",
    dependencies: [.package(path: "$REPO")],
    targets: [.executableTarget(
        name: "TemplateCheck",
        dependencies: [.product(name: "SwiftUI", package: "swift-ui-wasm")],
        path: "Sources",
        swiftSettings: [.enableExperimentalFeature("Extern"), .enableExperimentalFeature("Expose")])]
)
EOF

cat > "$WORK/Sources/TemplateApp.swift" <<'EOF'
import SwiftUI

@main
struct TemplateApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
EOF

cp "$TEMPLATE" "$WORK/Sources/ContentView.swift"

if ! OUT=$(cd "$WORK" && swift build --swift-sdk "$SDK" 2>&1); then
    echo "FAIL $NAME -- does not compile"
    echo "$OUT" | grep -E '^/.*(error|warning):' | sed 's|.*/Sources/|  |' | head -20
    exit 1
fi

WASM="$WORK/.build/wasm32-unknown-wasip1/debug/TemplateCheck.wasm"
node --no-warnings -e '
import(process.argv[1]).then(async ({ load }) => {
  const app = await load(process.argv[2]);
  const f = app.render(393, 852);
  if (!f.ops.length) { console.log("FAIL -- rendered nothing"); process.exit(1); }
  const kinds = f.ops.reduce((a, o) => ((a[o.op] = (a[o.op] ?? 0) + 1), a), {});
  // Probe for tap targets so a template that looks interactive really is.
  let hits = 0;
  for (let y = 4; y < 852; y += 13) for (let x = 4; x < 393; x += 23) if (app.tap(x, y)) { hits++; break; }
  app.render(393, 852);
  const m = app.metrics();
  console.log(`  ${f.ops.length} ops (` + Object.entries(kinds).map(([k, v]) => `${k}=${v}`).join(" ") +
              `), ${hits} live tap targets, ${m.lookups} text measures`);
}).catch(e => { console.log("FAIL -- " + e.message); process.exit(1); });
' "file://$REPO/Tools/harness.mjs" "$WASM"

echo "PASS $NAME"
