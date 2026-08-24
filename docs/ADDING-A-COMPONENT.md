# Adding a component

The architecture is only worth anything if this page stays short.

**The rule:** a new component is one new file in `Sources/SwiftUI/Components/`,
one line in `manifest/components.yml`, and **zero edits under
`Sources/SwiftUI/Kernel/`**. If you need a kernel edit, stop and read
[When you can't](#when-you-cant) at the bottom.

## Pick one of three shapes

There are exactly three, and no others.

### Shape 3 — composite (aim for this)

No new kernel surface at all. Most of SwiftUI is this.

```swift
public struct Label<Title: View, Icon: View>: View {
    let title: Title
    let icon: Icon
    public var body: some View {
        HStack(spacing: 6) { icon; title }
    }
}
```

`Toggle`, `Stepper`, `Button` and `Label` are all shape 3 today. `Toggle` in
particular is worth reading: a `Capsule`, a `Circle`, an `.overlay`, an
`.offset` and an `.onTapGesture` — an animated iOS switch with nothing bespoke
in it.

### Shape 1 — layout container

Conform to `LayoutView`, which is `View` + Apple's `Layout`.

```swift
public struct HStack<Content: View>: LayoutView {
    public var layoutContent: any View { content }

    // Optional: publish values to your own children. This is how Spacer and
    // Divider learn which way to grow without the kernel knowing they exist.
    public func modifyChildEnvironment(_ env: inout EnvironmentValues) {
        env.layoutAxis = .horizontal
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: LayoutSubviews) -> CGSize
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: LayoutSubviews)
}
```

Measure children with `subview.sizeThatFits(_:)`; position them with
`subview.place(in:)`. Use `StackMath.distribute(available:flexes:)` if you need
flexibility resolution — it is the same code `VStack` and `HStack` share, and
it is what makes `Spacer` absorb the remainder.

### Shape 2 — leaf

Conform to `PrimitiveView`: measure yourself, emit draw commands, register hit
regions. Reach for this only when the component genuinely needs its own
resolved geometry.

```swift
public struct Divider: PrimitiveView {
    public func sizeThatFits(_ proposal: ProposedViewSize, env: EnvironmentValues) -> CGSize
    public func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext)
}
```

`ctx` gives you `fill`, `fillEllipse`, `hairline`, `text`, `symbol`,
`pushClip` / `pushOpacity` / `pop`, `register(HitRegion)` for taps, drags and
scrolls, and `nativeOverlay` for anything the browser must own.

## Modifiers

A modifier is a `ViewDecorator` plus one `View` extension method. Never a
kernel change.

```swift
struct _ShadowDecorator: ViewDecorator {
    let radius: CGFloat
    // Override only what you need; everything else passes through.
    func render(in bounds: CGRect, env: EnvironmentValues, into ctx: inout RenderContext,
                child: (inout RenderContext) -> Void) { ... }
}

extension View {
    public func shadow(radius: CGFloat) -> some View {
        ModifiedContent(content: self, decorator: _ShadowDecorator(radius: radius))
    }
}
```

Available hooks: `modifyEnvironment` (resolve time, free at layout),
`sizeThatFits`, `place`, `render`, `priorityDelta`.

> **Watch out.** `ViewDecorator` methods are reached through an existential.
> Anything you implement must be declared as a *protocol requirement*, not only
> in an extension, or it will be dispatched statically and silently skipped.
> This has already bitten once — it made every `.font` and `.foregroundStyle` a
> no-op with no error anywhere.

## The two hard rules

**1. Only APIs Apple actually has, with identical signatures.** The Swift
source is what ships in the export zip. One convenience Apple does not have and
every export breaks. If you want `Color(240, 240, 245)`, you may not have it —
Apple's spelling is `Color(red:green:blue:)`, and ours is deliberately internal
so the mistake is a compile error.

**2. Unimplemented means a compile error, never a silent no-op.** Absence from
`manifest/components.yml` is a feature: the user gets `cannot find 'Menu' in
scope`, which is true and useful, instead of a blank rectangle that is neither.

## Checklist

- [ ] One new file in `Sources/SwiftUI/Components/`
- [ ] One entry in `manifest/components.yml` with `tier` and `shape`
- [ ] `make smoke` still passes
- [ ] `make ios` still passes — the export gate
- [ ] Zero files changed under `Sources/SwiftUI/Kernel/`

## When you can't

If the component cannot be expressed in the three shapes, that is a **kernel
gap**, and it gets escalated rather than worked around. Adding a private hook
to the kernel for one component is how this architecture dies.

Real examples currently blocked, and correctly so:

| Component | Gap | Right fix |
|---|---|---|
| `GeometryReader` | content depends on resolved size; resolve runs before layout | second resolve pass in the kernel |
| `List` | needs `GeometryReader`-class sizing plus lazy layout | after the above |
| `NavigationStack`, `.sheet` | presentation layers above the root window | kernel: presentation layer stack (M4) |
| custom `Shape` | needs `Path` | kernel: path emission in `RenderContext` + a path op in the ABI |
| `.shadow`, `.blur` | no such draw command | ABI addition, then a trivial decorator |

Each of those is a general primitive that many components inherit at once —
which is the point. Design it that way, or let the component wait.
