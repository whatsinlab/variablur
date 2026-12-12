# Variablur Architecture

## Purpose

`Variablur` provides a SwiftUI variable blur modifier backed by an iOS runtime blur filter and an alpha mask.

The package separates the public API from runtime details:

- Public descriptors define what kind of variable blur the caller wants.
- Internal configuration maps descriptors into stable runtime data.
- A SwiftUI bridge hosts a UIKit view.
- The UIKit runtime host configures the private variable blur filter.
- A Core Image renderer runs Metal kernels to produce the mask image.

## Standalone Design Boundary

Variablur intentionally keeps the platform trick small: one private backdrop
filter receives one generated mask. Code outside that bridge is package-owned
API and rendering logic, centered on `Variation` and `Curve` rather than a
catalog of mask types or shared effect infrastructure.

Private runtime strings such as `CAFilter`, `filterWithType:`, and
`variableBlur` are external platform identifiers. They should not be renamed
for branding, and they should remain isolated from the public API.

## High-Level Flow

```text
SwiftUI caller
  .blur(radius, variation: ..., ignoreSafeArea: ...)
        |
        v
Variation
Curve
        |
        v
one or more VariablurConfiguration values
        |
        v
VariablurView
UIViewRepresentable
        |
        v
VariablurUIView
UIVisualEffectView subclass
        |
        v
CAFilter("variableBlur")
inputRadius + inputNormalizeEdges + inputMaskImage
        ^
        |
VariablurMaskRenderer
CIColorKernel + compiled .metallib
        |
        v
Per-pixel variable blur
```

## Public API Layer

Files:

- `Sources/Variablur/Variation.swift`
- `Sources/Variablur/View+Variablur.swift`

The primary public API is variation based. A caller passes a radius and a `Variation` to the SwiftUI `View.blur(_:variation:ignoreSafeArea:)` overload.

```swift
.blur(16, variation: .all(.linear))
.blur(18, variation: .bottom(.easeInOut, height: 110))
.blur(16, variation: .top(.easeIn, height: 72, from: .bottomTrailing, to: .top))
.blur(16, variation: .top(.easeIn, height: 72).from(.bottomTrailing).to(.top))
.blur(16, variation: .horizontal(Curve(0.2, 0.8, 0.4, 1), height: 96))
```

The API does not expose UIKit runtime types, private filter keys, mask images, or cache behavior.

## Configuration Layer

File:

- `Sources/Variablur/Internal/VariablurConfiguration.swift`

`Variation.configurations(radius:)` resolves a public variation into a primary `VariablurConfiguration` and an optional second one. The filter uses the radius to set blur strength. The renderer uses the mode, which includes the curve and, for directional fades, the endpoints and fade height.

When the caller omits the end point, a directional fade runs toward the opposite point. The start point determines whether a paired variation needs one filter or two:

- `.horizontal` maps to leading and trailing directional configurations when `from` is omitted.
- `.vertical` maps to top and bottom directional configurations when `from` is omitted.
- `.horizontal` and `.vertical` map to one customized directional configuration when `from` is provided.

`.all` maps to one full-view configuration and intentionally does not carry `from` or `to`.

## SwiftUI Bridge

File:

- `Sources/Variablur/Runtime/VariablurView.swift`

`VariablurView` is a `UIViewRepresentable` wrapper. It creates and updates one `VariablurUIView`.

Because this bridge is backed by a UIKit view, SwiftUI flattening renderers
cannot turn it into an image. Calls such as `ImageRenderer`, `drawingGroup()`,
or effects that first flatten their input may log
`Unable to render flattened version of PlatformViewRepresentableAdaptor<VariablurView>`.
That is a SwiftUI rendering limitation for platform views, not a mask or
`CAFilter` setup failure.

Responsibilities:

- Construct the UIKit runtime host for one resolved configuration.
- Forward configuration changes from SwiftUI updates.
- Keep SwiftUI API code independent from UIKit runtime setup.

## Runtime Host

Files:

- `Sources/Variablur/Runtime/VariablurUIView.swift`
- `Sources/Variablur/Internal/BackdropFilterRuntime.swift`
- `Sources/VariablurRuntime/VariablurRuntime.m`

`CAFilter` can store and return an unknown key without using it to render. When `BackdropFilterRuntime` creates a filter, the Objective-C bridge checks that `CAMLTypeForKey:` reports the expected types for the radius, mask and edge normalization inputs. Missing or incompatible metadata leaves the overlay hidden. This private API check cannot detect changes in how iOS renders a declared input.

The bridge also enables edge normalization, reads the display corner radius and catches Objective-C exceptions that Swift cannot catch.

`VariablurUIView` looks up `CAFilter` when it needs a new filter. If the lookup fails, the view stays hidden and tries again on the next layout. A radius change reuses the installed filter and mask. Core Animation needs the view to clear and reassign the filter for the new radius to appear.

If the view collapses or a mask update fails, it hides the overlay, detaches the filter and releases the old mask. The next layout retries with the current configuration.

## Metal/Core Image Mask Rendering

Files:

- `Sources/Variablur/Internal/VariablurMaskRenderer.swift`
- `Sources/Variablur/Internal/VariablurShaderLibrary.swift`
- `Sources/Variablur/Shaders/Variablur.ci.metal`

`VariablurMaskRenderer` checks the cache first. On a miss, `VariablurShaderLibrary` selects the Metal kernel and supplies its geometry and curve arguments. The renderer writes the resulting Core Image output into an alpha bitmap and caches the finished image.

The renderer flow is:

```text
VariablurUIView
  -> VariablurMaskRenderer
  -> VariablurShaderLibrary.mask(for:)
  -> CIColorKernel.apply(extent:arguments:)
  -> CIContext.startTask(toRender:to:) into an A8 bitmap
  -> CGContext.makeImage()
  -> CAFilter inputMaskImage
```

The renderer stores one byte of alpha per pixel, with no row padding. A vertical fade needs one column, and a horizontal fade needs one row. Core Animation stretches that strip across the constant axis. If the direction vector is shorter than 0.01 pixels, even on a diagonal, Metal uses a vertical fade at the original starting height. `MaskRequest` matches the shader’s endpoint rounding and squared-length calculation before choosing a strip. Other diagonals and perimeter masks retain both dimensions.

The filter interprets alpha as follows:

```text
0.0 -> no blur
1.0 -> maximum blur radius
```

The generated mask is passed to the variable blur filter as `inputMaskImage`.

### Shader Build Pipeline

Files:

- `Plugins/VariablurMetalPlugin/plugin.swift`
- `Sources/VariablurMetalCompiler/main.swift`

The build plugin discovers `*.ci.metal` files in the target and invokes `VariablurMetalCompiler`.

The compiler builds Core Image Metal kernels with `xcrun metal -fcikernel` and links them into `Variablur.iOS.metallib` with `xcrun metallib -cikernel`. The UIKit runtime loads the library from `Bundle.module` and creates each `CIColorKernel` on first use. Native macOS needs no separate library because the SwiftUI modifier returns the original view there.

### All Mode

`all` mode uses rounded-rectangle signed-distance math in `Variablur.ci.metal`.

Behavior:

- Blur is strongest outside or near the perimeter.
- Blur fades based on a fixed fade width.
- The default corner radius is derived from display corner radius when available.
- If display corner radius is unavailable, a size-based fallback is used.

### Directional Mode

`directional` mode projects each destination sample onto the vector from `startPoint` to `endPoint` inside the Metal kernel.

Behavior:

- Blur is strongest at `startPoint`.
- Blur fades toward `endPoint`.
- `height` limits the fade band when finite.
- `.infinity` uses the full vector length.

## Transition Curves

`Curve` is the public curve surface. It maps to an internal transition representation before rendering.

Public cases:

- `.linear`
- `.easeIn`
- `.easeOut`
- `.easeInOut`
- `.sineIn`, `.sineOut`, `.sineInOut`
- `.quadIn`, `.quadOut`, `.quadInOut`
- `.cubicIn`, `.cubicOut`, `.cubicInOut`
- `.quartIn`, `.quartOut`, `.quartInOut`
- `.quintIn`, `.quintOut`, `.quintInOut`
- `.expoIn`, `.expoOut`, `.expoInOut`
- `.circIn`, `.circOut`, `.circInOut`
- `Curve(p1x, p1y, p2x, p2y)`
- `Curve(UnitCurve)` on iOS 17, macOS 14, tvOS 17, and watchOS 10

These curves are evaluated as cubic Bezier curves in Metal during mask rendering. The runtime blur filter only receives the final mask image.

Native `UnitCurve` values are sampled once on the Swift side, then interpolated in Metal. This keeps the public API aligned with SwiftUI on newer OSes without raising the package minimum beyond iOS 14 and macOS 11.

The variation `height` fills the role that `duration` has in SwiftUI animation timing APIs: it controls where the curve finishes along the blur direction.

## Caching

`VariablurUIView` and the shared image cache use the same `MaskRequest` value:

- Pixel width.
- Pixel height.
- Scale.
- Mode, including the curve and any directional endpoints and fade height.

The view skips the cache lookup when the request matches the installed mask. It records the request only after the renderer succeeds, so a later layout can retry a failed render.

The shared `MaskCache` retains up to 128 images and 16 MiB of bitmap data, measured as `bytesPerRow * height`. It evicts the least recently used masks first. A UIKit memory warning clears the cache and its history.

The cache remembers up to 128 evicted requests with weak image references. This lets it reuse masks still held by filters without retaining their pixels. A returning mask only goes back into the cache if it fits alongside the cached masks used since its last request. For example, if six masks cycle through five slots, five stay cached instead of all six rendering again on every pass.

For longer sequences, the interval between repeated requests predicts the next pass. The cache protects recently used masks during that pass and samples new requests in expired history slots. It keeps the first two requests so it can recognize a restart followed by a different animation. When a new request replaces an expected sample, the cache ends that protection early.

The limits apply to cached bitmap data. They exclude images held by views, temporary render buffers and Core Image resources. See [the benchmark](Performance.md) for the cost of exceeding the limit.

## Platform Behavior

The runtime blur implementation is UIKit based.

On UIKit-capable platforms:

- The modifier overlays `VariablurView`.
- The runtime host configures the variable blur filter.

On non-UIKit platforms:

- The SwiftUI modifier returns `self`.
- Runtime and preview code are excluded from compilation.

## Failure Policy

The runtime path uses private blur filter hooks. If those hooks are unavailable, changed, or fail to instantiate, the package should:

- Avoid crashing.
- Log the failure where practical.
- Degrade to no variable blur.

The public API must remain stable even when runtime blur is unavailable.
