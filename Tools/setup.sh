#!/bin/bash
# Reproduces the M0 toolchain. Xcode's bundled swift-frontend has NO
# WebAssembly LLVM backend, so the open-source toolchain is mandatory.
set -euo pipefail
V=6.3.1
TC="$HOME/Library/Developer/Toolchains/swift-${V}-RELEASE.xctoolchain"

if [ ! -d "$TC" ]; then
  echo "==> installing swift.org toolchain ${V} (no sudo, user-local)"
  curl -fL -o /tmp/swift-toolchain.pkg \
    "https://download.swift.org/swift-${V}-release/xcode/swift-${V}-RELEASE/swift-${V}-RELEASE-osx.pkg"
  installer -pkg /tmp/swift-toolchain.pkg -target CurrentUserHomeDirectory
fi

if ! swift sdk list 2>/dev/null | grep -q "swift-${V}-RELEASE_wasm"; then
  echo "==> installing Swift SDK for WebAssembly ${V}"
  curl -fL -o /tmp/wasm-sdk.tar.gz \
    "https://download.swift.org/swift-${V}-release/wasm-sdk/swift-${V}-RELEASE/swift-${V}-RELEASE_wasm.artifactbundle.tar.gz"
  swift sdk install /tmp/wasm-sdk.tar.gz
fi

echo "==> toolchain id: $(plutil -extract CFBundleIdentifier raw "$TC/Info.plist")"
echo "==> export TOOLCHAINS=$(plutil -extract CFBundleIdentifier raw "$TC/Info.plist")"
