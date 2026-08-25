# Deploying

There are two honest ways to host this, and they differ in one thing: whether
the server can run `swift build`.

## 1. Static — what is deployed today

Cloudflare Workers has no Swift toolchain, so nothing compiles at request time.
`Tools/build-static.mjs` precompiles every template in `Templates/` ahead of
time and assembles a bundle:

```sh
make static     # ~4 min: 8 release builds + wasm-opt -Os each
make deploy     # npx wrangler deploy
```

Each template lands at ~3.6 MB (from ~8.3 MB before `wasm-opt -Os`), 28.7 MB
total, fetched lazily one at a time.

Everything except compiling your own source works: layout, taps, drags,
scrolling, text input through the native DOM overlay, and the animation
timeline. The editor is read-only and says so — there is no Build button that
silently does nothing.

Cost: Workers static assets, effectively free at this scale.

## 2. Containers — a real build service

Cloudflare Containers went GA on 2026-04-13 and **can** run a Swift toolchain.
The limits that used to block this have moved:

| | |
|---|---|
| Image size | up to the instance's disk — **20 GB**, not the old ~2 GB ([limits](https://developers.cloudflare.com/containers/platform-details/limits/)) |
| Running a compiler | first-class: `ctx.container.exec()`, full Linux VM per instance ([exec](https://developers.cloudflare.com/containers/execute-commands/)) |
| Request duration | no cap while the client stays connected ([Workers limits](https://developers.cloudflare.com/workers/platform/limits/)) |
| Cold start | images are pre-fetched globally, so no per-request registry pull ([architecture](https://developers.cloudflare.com/containers/platform-details/architecture/)) |

A swift.org toolchain plus the WASI SDK is roughly 3 GB — about 6% of the 50 GB
per-account image storage.

### What it actually costs

Workers Paid ($5/mo) is required; Containers is N/A on the free plan. Memory and
disk bill on *provisioned* resources, so an always-warm instance is the expensive
part, not the compiling:

| instance | vCPU / mem / disk | always-warm |
|---|---|---|
| `standard-1` | 0.5 / 4 GiB / 8 GB | ~$27/mo |
| `standard-2` | 1 / 6 GiB / 12 GB | ~$41/mo |
| `standard-4` | 4 / 12 GiB / 20 GB | ~$82/mo |

CPU is negligible: a 3s build on 4 vCPU is about $0.00024, and the included 375
vCPU-minutes covers roughly 1,800 builds. With `sleepAfter` short, a bursty
workload costs almost nothing — at the price of a cold start per idle gap.

### The real constraints

- **4 vCPU is the per-instance ceiling.** Swift compilation is CPU-bound and you
  cannot throw more cores at it without contacting your account team.
- **Disk is fully ephemeral.** Every cold start loses `.build` and the module
  cache, so the measured 0.6s warm incremental only holds while an instance
  stays alive. Snapshots are announced but not shipped; today the workaround is
  FUSE-to-R2, which Cloudflare explicitly warns is slower than SSD.
- **No swap.** Swift's optimizer is memory-hungry and an OOM restarts the
  instance.
- **Cold-start time for a ~3 GB image is undocumented.** Cloudflare's published
  1–3s is explicitly image-size dependent and was not measured on an image this
  large. Benchmark before committing.
- Push to `registry.cloudflare.com` via Wrangler. Images pulled from Docker Hub,
  ECR or Artifact Registry are **not** pre-fetched to the edge.

### Note on the transfer problem

M0 found that transfer size, not text metrics, is the first perf problem: each
rebuild ships the whole unoptimised binary (~8 MB) because `wasm-opt` takes ~30s
and cannot live in the edit loop. A container build service inherits that
problem unchanged — it is a property of the pipeline, not of where it runs.
Solving it (persistent instance patched with only recompiled user code, or
binary-diffing successive builds) matters more than the hosting choice.
