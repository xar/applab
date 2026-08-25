TOOLCHAINS ?= org.swift.631202604131a
SDK        := swift-6.3.1-RELEASE_wasm
WASM       := .build/wasm32-unknown-wasip1/debug/MyApp.wasm
PLAY       := .build/wasm32-unknown-wasip1/debug/Playground.wasm
export TOOLCHAINS

.PHONY: setup wasm run play smoke web ios templates export bench static deploy clean

setup:            ## install swift.org toolchain + wasm SDK
	./Tools/setup.sh

wasm:             ## build the shared app source to wasm
	swift build --swift-sdk $(SDK)

run: wasm         ## build and dump the display list
	node --no-warnings Tools/run-wasm.mjs $(WASM)

ios:              ## A2 gate: same source must build for iOS (Xcode's own toolchain)
	unset TOOLCHAINS; xcodebuild -project Probes/M0/MyApp.xcodeproj -scheme MyApp \
	  -destination 'generic/platform=iOS' -quiet build

play:             ## build the live-edited playground app to wasm
	swift build --swift-sdk $(SDK) --product Playground

smoke: play       ## drive the wasm module headlessly through the real ABI
	node --no-warnings Tools/harness.mjs $(PLAY)

web: play         ## build wasm, then start the browser playground
	npm run dev

templates:        ## gate: every quick-start template must compile and render
	./Tools/verify-all-templates.sh

static:           ## precompile every template and assemble the hosted bundle
	npm run build
	node Tools/build-static.mjs

deploy: static    ## publish the static playground to Cloudflare Workers
	npx wrangler deploy

export:           ## gate: every template's exported zip must build in Xcode
	node Tools/verify-export.mjs

bench:            ## A3: warm incremental time vs component count
	./Tools/bench-scale.sh 0 50 200 500

clean:
	rm -rf .build Sources/SwiftUI/Components/Generated deploy/public/wasm deploy/public/dist
