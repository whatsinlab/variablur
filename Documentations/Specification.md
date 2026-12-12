# Variablur Specification

## Objective

`Variablur` defines a SwiftUI API for applying variable blur effects where blur strength changes across the view according to a generated mask.

The current implementation targets iOS-style UIKit runtime behavior while keeping the caller-facing API platform-neutral where possible.

Mask generation must use Metal Core Image kernels rendered through `CIColorKernel` and `CIContext`. A Swift CPU pixel loop is not an accepted implementation path for the primary renderer.

## Public API

### View Modifier

```swift
extension View {
    @ViewBuilder
    public func blur(
        _ radius: CGFloat,
        variation: Variation,
        ignoreSafeArea: Bool = true
    ) -> some View
}
```

Requirements:

- `radius` is the maximum blur radius.
- `variation` determines placement, direction, and curve.
- `radius` must not control mask geometry; it only controls maximum blur strength.
- On UIKit-capable platforms, the modifier overlays one or more variable blur runtime views.
- On non-UIKit platforms, the modifier returns the original view.
- `ignoreSafeArea` controls whether the overlay extends into safe areas.

### Variation

```swift
public enum Variation: Equatable, Sendable {
    case all(_ curve: Curve = .easeInOut)

    case top(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint = .top,
        to: UnitPoint? = nil
    )

    case bottom(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint = .bottom,
        to: UnitPoint? = nil
    )

    case leading(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint = .leading,
        to: UnitPoint? = nil
    )

    case trailing(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint = .trailing,
        to: UnitPoint? = nil
    )

    case horizontal(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint? = nil,
        to: UnitPoint? = nil
    )

    case vertical(
        _ curve: Curve = .easeInOut,
        height: CGFloat,
        from: UnitPoint? = nil,
        to: UnitPoint? = nil
    )
}
```

Requirements:

- `.all` creates perimeter-oriented blur and does not support `from` or `to`.
- `.top`, `.bottom`, `.leading`, and `.trailing` create directional blur.
- Directional variation defaults must use their named side as `from`.
- If `to` is omitted, it defaults to the opposite of `from`.
- Opposite point is calculated as `UnitPoint(x: 1 - x, y: 1 - y)`.
- A nonfinite endpoint defaults to the opposite of the valid endpoint. With neither endpoint usable, the fade runs from top to bottom.
- `height` is required. Pass `.infinity` for a full-length fade.
- `.horizontal` renders both leading and trailing directional blur when `from` is omitted.
- `.vertical` renders both top and bottom directional blur when `from` is omitted.
- `.horizontal` and `.vertical` render one customized direction when `from` is provided.
- Directional cases must allow full direction customization through explicit `from` and `to`.
- Directional customization may be expressed in the case initializer or by chaining
  `.from(UnitPoint)` and `.to(UnitPoint)` on an existing variation.
- Chained `.from` and `.to` calls must preserve the variation curve and height.

Examples:

```swift
.blur(32, variation: .bottom(.linear, height: 128))
.blur(32, variation: .bottom(.easeInOut, height: 128, from: .bottomTrailing))
.blur(32, variation: .top(.easeIn, height: 72, from: .bottomTrailing, to: .top))
.blur(32, variation: .top(.easeIn, height: 72).from(.bottomTrailing).to(.top))
.blur(24, variation: .horizontal(.easeOut, height: 96))
.blur(24, variation: .horizontal(.easeOut, height: 96, from: .leading))
.blur(24, variation: .horizontal(.easeOut, height: 96).from(.leading).to(.trailing))
.blur(18, variation: .all(.easeInOut))
```

### Curve

```swift
public struct Curve: Hashable, Sendable {
    init(
        _ p1x: Double,
        _ p1y: Double,
        _ p2x: Double,
        _ p2y: Double
    )

    @available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *)
    init(_ unitCurve: UnitCurve)

    static let linear: Self
    static let easeIn: Self
    static let easeOut: Self
    static let easeInOut: Self
    static let sineIn: Self
    static let sineOut: Self
    static let sineInOut: Self
    static let quadIn: Self
    static let quadOut: Self
    static let quadInOut: Self
    static let cubicIn: Self
    static let cubicOut: Self
    static let cubicInOut: Self
    static let quartIn: Self
    static let quartOut: Self
    static let quartInOut: Self
    static let quintIn: Self
    static let quintOut: Self
    static let quintInOut: Self
    static let expoIn: Self
    static let expoOut: Self
    static let expoInOut: Self
    static let circIn: Self
    static let circOut: Self
    static let circInOut: Self
}
```

Requirements:

- `.linear` maps to `Curve(0, 0, 1, 1)`.
- `.easeIn` maps to `Curve(0.42, 0, 1, 1)`.
- `.easeOut` maps to `Curve(0, 0, 0.58, 1)`.
- `.easeInOut` maps to `Curve(0.42, 0, 0.58, 1)`.
- Smooth blur presets are grouped by curve family and easing direction:
  `sine`, `quad`, `cubic`, `quart`, `quint`, `expo`, and `circ`;
  each family supports `In`, `Out`, and `InOut` suffixes.
- The smooth blur presets map to cubic Bezier approximations.
- `Curve` follows the same cubic Bezier control-point shape as SwiftUI `Animation.timingCurve`.
- `p1x` is the x-coordinate of the first control point of the cubic Bezier curve.
- `p1y` is the y-coordinate of the first control point of the cubic Bezier curve.
- `p2x` is the x-coordinate of the second control point of the cubic Bezier curve.
- `p2y` is the y-coordinate of the second control point of the cubic Bezier curve.
- The `UnitCurve` initializer is available on iOS 17, macOS 14, tvOS 17, and watchOS 10.
- The `UnitCurve` initializer samples the native curve because SwiftUI does not expose its underlying control points.
- Nonfinite control points or samples fall back to `.linear`.
- The directional fade distance is still controlled by variation `height`, not by the curve.
- Curve math must be implemented in the Metal Core Image shader used for mask rendering.

## Behavior

### All Blur

Requirements:

- The mask is based on rounded-rectangle distance.
- Blur is weaker inside the core shape and stronger toward the perimeter/outside region.
- The transition curve maps normalized distance progress to mask alpha.
- Display corner radius may be used internally as a default corner heuristic.
- If display corner radius is unavailable, the implementation must use a deterministic fallback.
- Per-sample rounded-rectangle distance and alpha mapping must run in the Metal Core Image kernel.

### Directional Blur

Requirements:

- The implementation calculates a vector from `startPoint` to `endPoint`.
- Each destination sample is projected onto that vector in the Metal Core Image kernel.
- Normalized progress is `0` at `startPoint` and increases toward `endPoint`.
- Blur strength is inverted so maximum blur occurs at `startPoint`.
- A finite `height` sets the fade distance in points, with a minimum of one pixel. A nonfinite height uses the endpoint distance, also at least one pixel.
- Vectors shorter than 0.01 pixels use a downward vertical fade from the original starting height.

### Timing Curves

Requirements:

- Timing curves apply only to alpha progression.
- They must not change cache dimensions, runtime filter keys, or overlay layout.
- The mask request must include the curve's control points or sampled values.
- Per-sample cubic Bezier solving must run in Metal, not in a Swift CPU render loop.

Examples:

```swift
.blur(16, variation: .bottom(Curve(0.2, 0.8, 0.4, 1), height: 96))
.blur(20, variation: .all(Curve(0.42, 0, 0.58, 1)))
```

## Non-Goals

Current non-goals:

- Public-only App Store-safe blur implementation.
- macOS runtime variable blur.
- Public access to generated mask images.
- Public access to private runtime filter keys.
- Swift CPU-generated mask images as the primary renderer.

## Runtime Requirements

Requirements:

- Runtime key strings must stay internal.
- Missing private hooks and rejected filter inputs must not crash the app.
- Verify that the filter declares the required input types before installing it. A successful key-value write alone does not establish support.
- If filter setup or mask rendering fails, hide the overlay, release the previous mask and retry on the next layout.
- Runtime updates must request a matching mask when pixel dimensions, scale, or mode change.
- Radius-only updates must change the filter strength and reuse the installed mask.
- A view with empty bounds must release its installed mask and request one when its bounds become valid again.
- Core Image must render alpha coverage into an A8 bitmap. The filter receives the resulting `CGImage`.

## Shader Requirements

Requirements:

- Core Image kernels must live in `Sources/Variablur/Shaders`.
- Core Image kernel files must use the `.ci.metal` suffix.
- The build plugin must compile `.ci.metal` sources with `metal -fcikernel`.
- The build plugin must link outputs with `metallib -cikernel`.
- The package must bundle `Variablur.iOS.metallib` for the UIKit runtime.
- Swift code may prepare scalar geometry and curve arguments, but must not loop over every pixel to draw the mask.
- `VariablurShaderLibrary` must load kernels with `CIColorKernel(functionName:fromMetalLibraryData:)`.
- If a kernel or metallib cannot be loaded, runtime behavior must degrade without crashing.

## Cache Requirements

The cache key includes the effective pixel dimensions, scale, mode, curve, and any directional endpoints and fade height. Collapse constant axes to one pixel and ignore movement along those axes. Blur radius belongs to the filter and does not affect the mask.

Retain at most 128 images and 16 MiB of bitmap data. Keep at most 128 additional history entries without owning the images. A memory warning clears both collections. Views can continue using their installed masks.

## Platform Requirements

UIKit-capable platforms:

- Build runtime blur bridge.
- Apply overlay through `VariablurView`.
- Render and assign Metal/Core Image mask images.

Non-UIKit platforms:

- Compile public descriptors.
- Compile the SwiftUI modifier as a no-op.
- Exclude UIKit runtime and preview implementation.
- Still allow the build plugin to compile shader libraries when the package target is built.

## Testing Requirements

- Verify default and custom endpoints, paired edges, curve presets and nonfinite input handling on both platforms.
- On iOS, check mask dimensions and alpha at different scales, sampled curve interpolation and subpixel direction changes.
- Confirm radius changes reuse the mask, fade height changes replace it, and collapsed views release it.
- Exercise the cache with repeated, reversed and interrupted sequences larger than its capacity.

## Acceptance Criteria

The package is acceptable when:

- Public API compiles on supported package platforms.
- UIKit runtime path compiles where UIKit is available.
- Non-UIKit path compiles without UIKit runtime files.
- `.ci.metal` shaders compile into bundled `.metallib` outputs during SwiftPM builds.
- Existing `.linear`, `.easeIn`, `.easeOut`, and `.easeInOut` behavior remains source-compatible.
- Custom preset transitions compile and affect generated masks.
- Tests pass in the local SwiftPM environment.
