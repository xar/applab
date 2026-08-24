#!/bin/bash
# A3 stress test: does warm incremental build time hold as the component
# library grows? Generates N synthetic shape-3 composites into the SwiftUI
# target, measures a warm rebuild of user code only, then cleans up.
set -euo pipefail
cd "$(dirname "$0")/.."
export TOOLCHAINS=${TOOLCHAINS:-org.swift.631202604131a}
SDK=swift-6.3.1-RELEASE_wasm
GEN=Sources/SwiftUI/Components/Generated

for N in "$@"; do
  rm -rf "$GEN"; mkdir -p "$GEN"
  for ((i=0; i<N; i++)); do
    cat > "$GEN/GenComponent$i.swift" <<EOF
public struct GenComponent$i: View {
    let title: String
    let count: Int
    public init(title: String, count: Int = 0) { self.title = title; self.count = count }
    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline).foregroundStyle(.primary)
            Text("\\(count)").font(.caption).foregroundStyle(.secondary)
            Button("act-$i") {}
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
EOF
  done

  swift build --swift-sdk $SDK >/dev/null 2>&1   # warm the whole tree
  T=0
  for r in 1 2 3; do
    touch Probes/M0/Shared/ContentView.swift
    S=$( { /usr/bin/time -p swift build --swift-sdk $SDK >/dev/null; } 2>&1 | awk '/^real/{print $2}' )
    T=$(echo "$T + $S" | bc)
  done
  SIZE=$(stat -f '%z' .build/wasm32-unknown-wasip1/debug/MyApp.wasm)
  echo "components=$N  warm_incremental=$(echo "scale=2; $T/3" | bc)s  wasm=$((SIZE/1024))KB"
done
rm -rf "$GEN"
