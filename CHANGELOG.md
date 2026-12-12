# Changelog

## 0.2.1 (unreleased)

- If iOS cannot create the live filter, rejects an input, or fails to render a
  mask, Variablur hides the overlay and retries on the next layout. This keeps
  the original content visible instead of showing a uniform blur or an old fade.
- Perimeter blur uses a size-based corner radius when iOS cannot provide the
  display corner radius.

## 0.2.0 (2026-12-12)

Existing 0.1.0 calls need no changes. `Curve` now conforms to `Hashable`, so
you can use curves as dictionary keys or store them in a set.

- Edge fades use a single row or column of alpha values. Diagonal and perimeter
  masks use one byte per pixel.
- Changing the blur radius reuses the installed mask. Switching between one and
  two edges keeps the primary SwiftUI overlay in place.
- The shared cache retains at most 128 masks and 16 MiB of bitmap data. Large
  repeating sequences can trade update speed for lower memory use. See the
  [0.1.0 comparison](Documentations/Performance.md) for both cases.
- Empty views release their installed masks. Nonfinite curve values fall back
  to linear easing, and very short directions match Metal’s vertical fallback.
- The build plugin compiles only the iOS Metal library. Native macOS continues
  to return the original view without applying blur.

Live blur still depends on private Core Animation APIs, which can change across
OS versions and carry App Store review risk. For snapshots and context menu
previews, see the [SwiftUI fallback](README.md#snapshots-and-context-menu-previews).
