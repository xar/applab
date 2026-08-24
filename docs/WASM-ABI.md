# wasm ↔ browser ABI

Frozen contract between the Swift kernel and the TypeScript painter. The
TS side is a dumb painter: it never computes layout, never decides hit
results, never interprets view semantics. It paints a flat list and forwards
raw pointer events.

Module is built as a WASI **command**. Call `_start` exactly once (it runs the
`@main` App and performs the first render); the instance stays alive and every
export below remains callable afterwards, with Swift-side state preserved.

## Host imports — module `"host"`

| function | signature | meaning |
|---|---|---|
| `measure_text` | `(ptr: i32, len: i32, size: f64, weight: i32) -> f64` | width in CSS px of the UTF-8 string at `[ptr, ptr+len)` measured in the app font at `size`/`weight`. Called synchronously during layout, many times per frame. **Must be cached on (string, size, weight).** |

## Wasm exports

| export | signature | meaning |
|---|---|---|
| `memory` | — | linear memory; all pointers index into this |
| `_start` | `() -> ()` | run once, before anything else |
| `su_render` | `(w: f64, h: f64) -> ()` | lay out and build the display list for a `w`×`h` logical viewport |
| `su_result_ptr` | `() -> i32` | pointer to the UTF-8 JSON of the last `su_render` |
| `su_result_len` | `() -> i32` | its byte length |
| `su_alloc` | `(len: i32) -> i32` | allocate `len` bytes for JS to write into |
| `su_free` | `(ptr: i32, len: i32) -> ()` | release it |
| `su_set_safe_area` | `(top: f64, leading: f64, bottom: f64, trailing: f64) -> ()` | safe-area insets in logical px. Call before the first render and whenever the emulated device changes. Defaults to zero. |
| `su_tap` | `(x: f64, y: f64) -> i32` | 1 if state changed and a re-render is needed |
| `su_drag` | `(x: f64, y: f64, phase: i32) -> i32` | phase 0 = began, 1 = changed, 2 = ended; 1 if changed |
| `su_scroll` | `(dx: f64, dy: f64) -> i32` | 1 if changed |
| `su_set_text` | `(id: i32, ptr: i32, len: i32) -> i32` | commit text from a native DOM overlay back into the binding |
| `su_tick` | `(timeMs: f64) -> i32` | advance the animation timeline; 1 if a redraw is needed |
| `su_metrics_lookups` | `() -> i32` | total `measure_text` calls the kernel made (diagnostics) |
| `su_metrics_misses` | `() -> i32` | how many of those missed the kernel-side cache (diagnostics) |

Any export returning 1 means: call `su_render` again and repaint.

## Display list JSON

`su_render` produces:

```json
{ "w": 393, "h": 852, "ops": [ ... ] }
```

Every op has `x, y, w, h` in logical px, top-left origin, absolutely
positioned and already clipped-tested by Swift. Ops paint in array order.

| `op` | extra fields | painting rule |
|---|---|---|
| `rect` | `fill`, `radius` | rounded rect fill |
| `ellipse` | `fill` | ellipse inscribed in the rect |
| `line` | `fill` | fill the rect as-is; substitute 1 logical px for a zero `w` or `h` |
| `text` | `t`, `size`, `weight`, `fill`, `align` | `textBaseline="top"`, `fillText(t, x, y)`; `align` is `leading`/`center`/`trailing` within `w` |
| `image` | `sym`, `fill` | SF Symbol *substitute* glyph named `sym` (see below) |
| `clip` | `radius` | push clip to this rounded rect, **intersected** with the active clip |
| `opacity` | `a` | **multiply** the active global alpha by `a` (nested opacities compose, as in SwiftUI) |
| `pop` | — | pop the most recent `clip` or `opacity` |
| `input` | `id`, `text`, `placeholder`, `size`, `fill` | **native overlay**: position a DOM `<input>` at this rect. Do not paint text for it. |

`fill` is always a CSS colour string (`#rrggbb` or `#rrggbbaa`).

`radius` is optional (default 0) and the host clamps it to `min(w,h)/2`, so a
radius at or above half the shorter side yields a circle rather than an error.
`weight` on `text` is optional (default 400) and **must match** the weight the
kernel passes to `measure_text` for the same string, or text will be
mismeasured. `_start` may exit with any code; the instance stays usable either
way, and a non-zero code is a warning, not a failure.

### Safe area

The canvas is the full logical viewport, and device chrome the host paints over
it -- a notch, Dynamic Island or home indicator -- would otherwise sit on top of
real content. `su_set_safe_area` tells the kernel how much of each edge is
obstructed; root content is laid out inside those insets, and
`.ignoresSafeArea()` is the escape hatch that expands a subtree back out to the
full viewport.

Portrait insets for the devices the playground emulates:

| device | logical size | top | bottom |
|---|---|---|---|
| iPhone SE (2nd/3rd gen) | 375x667 | 20 | 0 |
| iPhone 16 | 393x852 | 59 | 34 |
| iPad (10th gen) | 820x1180 | 24 | 20 |

Leading and trailing are 0 in portrait for all three.

### Native overlay contract

`input` ops are the kernel's escape hatch. For each one, the host keeps a
pooled `<input>` element positioned over the canvas at the given rect, with
matching font size and colour, `background: transparent`, `border: none`.
On every `input` event, copy the value into wasm with `su_alloc` +
`su_set_text(id, ptr, len)`, then re-render. Overlays whose `id` is absent
from the current frame must be removed.

### SF Symbols

Apple's SF Symbols are licensed for Apple platforms and **must not** be shipped
to a browser. `sym` is a symbol *name*; the host maps it to a freely licensed
substitute glyph. A name with no mapping paints a visibly obvious T1
placeholder — never a plausible-looking wrong glyph.
