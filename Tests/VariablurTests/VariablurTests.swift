//
//  VariablurTests.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

import Testing

@testable import Variablur

#if canImport(SwiftUI)
import SwiftUI

@Test func bottomVariationDefaultsFromBottomToTop() async throws {
    let configurations = Variation.bottom(.linear, height: 128).configurations(radius: 32)

    #expect(configurations.secondary == nil)
    #expect(configurations.primary.radius == 32)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .linear)
    #expect(startPoint == .bottom)
    #expect(endPoint == .top)
    #expect(height == 128)
}

@Test func bottomVariationDefaultsToOppositeOfCustomFromPoint() async throws {
    let configurations = Variation.bottom(
        .easeInOut,
        height: 128,
        from: .bottomTrailing
    ).configurations(radius: 24)

    guard case let .directional(curve, startPoint, endPoint, _) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .easeInOut)
    #expect(startPoint == .bottomTrailing)
    #expect(endPoint == .topLeading)
}

@Test func nonfiniteEndpointsUseTheOppositeOfTheValidPoint() {
    let invalid = UnitPoint(x: .nan, y: .infinity)
    let expected = Variation.bottom(height: 32, from: .bottomTrailing).configurations(radius: 8).primary
    let missingStart = Variation.top(height: 32, from: invalid, to: .topLeading)
    let missingEnd = Variation.bottom(height: 32, from: .bottomTrailing, to: invalid)
    #expect(missingStart.configurations(radius: 8).primary == expected)
    #expect(missingEnd.configurations(radius: 8).primary == expected)

    let both = Variation.top(height: 32, from: invalid).configurations(radius: 8).primary
    #expect(both == Variation.top(height: 32).configurations(radius: 8).primary)
}

@Test func topVariationSupportsFullyCustomDirection() async throws {
    let configurations = Variation.top(
        .easeIn,
        height: 72,
        from: .bottomTrailing,
        to: .top
    ).configurations(radius: 18)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .easeIn)
    #expect(startPoint == .bottomTrailing)
    #expect(endPoint == .top)
    #expect(height == 72)
}

@Test func directionalVariationSupportsFluentFromTo() async throws {
    let configurations = Variation.bottom(.linear, height: 96)
        .from(.bottomTrailing)
        .to(.topLeading)
        .configurations(radius: 20)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .linear)
    #expect(startPoint == .bottomTrailing)
    #expect(endPoint == .topLeading)
    #expect(height == 96)
}

@Test func directionalVariationFluentFromPreservesExistingTo() async throws {
    let configurations = Variation.top(.easeOut, height: 72)
        .to(.bottom)
        .from(.topTrailing)
        .configurations(radius: 18)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .easeOut)
    #expect(startPoint == .topTrailing)
    #expect(endPoint == .bottom)
    #expect(height == 72)
}

@Test func allVariationDoesNotCreateDirectionalConfiguration() async throws {
    let configurations = Variation.all(.easeInOut).configurations(radius: 12)

    #expect(configurations.secondary == nil)
    guard case let .all(curve) = configurations.primary.mode else {
        #expect(Bool(false), "Expected all configuration")
        return
    }

    #expect(curve == .easeInOut)
}

@Test func horizontalVariationCreatesBothSideConfigurations() async throws {
    let configurations = Variation.horizontal(.linear, height: 44).configurations(radius: 10)

    guard case let .directional(firstCurve, firstStart, firstEnd, firstHeight) = configurations.primary.mode,
        case let .directional(secondCurve, secondStart, secondEnd, secondHeight) = configurations.secondary?.mode
    else {
        #expect(Bool(false), "Expected two directional configurations")
        return
    }

    #expect(firstCurve == .linear)
    #expect(firstStart == .leading)
    #expect(firstEnd == .trailing)
    #expect(firstHeight == 44)

    #expect(secondCurve == .linear)
    #expect(secondStart == .trailing)
    #expect(secondEnd == .leading)
    #expect(secondHeight == 44)
}

@Test func horizontalVariationSupportsCustomFromPoint() async throws {
    let configurations = Variation.horizontal(
        .easeOut,
        height: 64,
        from: .leading
    ).configurations(radius: 10)

    #expect(configurations.secondary == nil)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .easeOut)
    #expect(startPoint == .leading)
    #expect(endPoint == .trailing)
    #expect(height == 64)
}

@Test func horizontalVariationSupportsFluentCustomDirection() async throws {
    let configurations = Variation.horizontal(.easeIn, height: 80)
        .from(.leading)
        .to(.trailing)
        .configurations(radius: 16)

    #expect(configurations.secondary == nil)

    guard case let .directional(curve, startPoint, endPoint, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(curve == .easeIn)
    #expect(startPoint == .leading)
    #expect(endPoint == .trailing)
    #expect(height == 80)
}

@Test func variationSupportsCustomCurve() async throws {
    let curve = Curve(0.2, 0.8, 0.4, 1)
    let configurations = Variation.bottom(
        curve,
        height: 88
    ).configurations(radius: 14)

    guard case let .directional(resolvedCurve, _, _, height) = configurations.primary.mode else {
        #expect(Bool(false), "Expected directional configuration")
        return
    }

    #expect(resolvedCurve == curve)
    #expect(height == 88)
}

@Test func curveSupportsSmoothBlurStylePresets() async throws {
    let presets: [Curve] = [
        .linear,
        .sineIn, .sineOut, .sineInOut,
        .quadIn, .quadOut, .quadInOut,
        .cubicIn, .cubicOut, .cubicInOut,
        .quartIn, .quartOut, .quartInOut,
        .quintIn, .quintOut, .quintInOut,
        .expoIn, .expoOut, .expoInOut,
        .circIn, .circOut, .circInOut,
    ]

    #expect(presets.count == 22)
    #expect(Curve.sineInOut == Curve(0.37, 0, 0.63, 1))
    #expect(Curve.expoOut == Curve(0.16, 1, 0.3, 1))
    #expect(Curve.circIn == Curve(0.55, 0, 1, 0.45))
}

@Test func nonfiniteCurvesUseLinearProgression() {
    #expect(Curve(0.2, .nan, 0.8, 1) == .linear)
    #expect(Curve(0.2, 0, .infinity, 1) == .linear)
    #expect(Curve(0.2, -0.3, 0.8, 1.2) != .linear)
    if #available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *) {
        let invalid = UnitCurve.bezier(startControlPoint: .init(x: 0.1, y: .nan), endControlPoint: .bottomTrailing)
        #expect(Curve(invalid) == .linear)
    }
}

@Test func variationSupportsNativeUnitCurveWhenAvailable() async throws {
    if #available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *) {
        let configurations = Variation.bottom(
            Curve(.easeInOut),
            height: 88
        ).configurations(radius: 14)

        guard case let .directional(curve, _, _, height) = configurations.primary.mode else {
            #expect(Bool(false), "Expected directional configuration")
            return
        }

        if case .sampled(let samples) = curve.kind {
            #expect(samples.count == 9)
        } else {
            #expect(Bool(false), "Expected sampled transition")
        }
        #expect(height == 88)
    }
}

#if canImport(UIKit)
@MainActor
@Test func blurOverlayKeepsItsPrimaryViewAcrossLayoutAndDirectionChanges() throws {
    func blurViews(in view: UIView) -> [VariablurUIView] {
        if let blur = view as? VariablurUIView { return [blur] }
        return view.subviews.flatMap(blurViews)
    }

    let paired = Variation.vertical(height: 32)
    let host = UIHostingController(rootView: Color.blue.blur(8, variation: paired))
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 120, height: 80))
    window.rootViewController = host
    window.isHidden = false
    defer { window.isHidden = true }
    host.view.layoutIfNeeded()
    let original = blurViews(in: host.view)
    #expect(original.count == 2)
    let primary = try #require(original.first)

    host.rootView = Color.blue.blur(8, variation: paired, ignoreSafeArea: false)
    host.view.layoutIfNeeded()
    #expect(blurViews(in: host.view) == original)

    host.rootView = Color.blue.blur(12, variation: paired.from(.top), ignoreSafeArea: false)
    host.view.layoutIfNeeded()
    #expect(blurViews(in: host.view) == [primary])
}

private class FilterRejectingMask: NSObject {
    @objc class func filterWithType(_: String) -> NSObject { FilterRejectingMask() }
    @objc var inputNormalizeEdges = false
    @objc var inputRadius: CGFloat = 0

    @objc(CAMLTypeForKey:)
    func inputType(forKey key: String) -> String? {
        ["inputNormalizeEdges": "bool", "inputRadius": "real", "inputMaskImage": "CGImage"][key]
    }
}

// Like CAFilter, this object stores the mask via KVC even though it cannot use it.
private final class FilterIgnoringMask: FilterRejectingMask {
    override class func filterWithType(_: String) -> NSObject { FilterIgnoringMask() }
    @objc var inputMaskImage: AnyObject?

    override func inputType(forKey key: String) -> String? {
        key == "inputMaskImage" ? nil : super.inputType(forKey: key)
    }
}

@MainActor
@Test func unavailableFilterHooksLeaveContentUnobscured() {
    let configuration = Variation.bottom(height: 32).configurations(radius: 8).primary
    for type: NSObject.Type? in [nil, NSObject.self, FilterRejectingMask.self, FilterIgnoringMask.self] {
        let view = VariablurUIView(configuration: configuration, resolveFilterClass: { type })
        view.bounds.size = CGSize(width: 120, height: 80)
        view.layoutIfNeeded()
        #expect(view.isHidden)
    }
    #expect(!BackdropFilterRuntime.setCaptureScale(2, on: CALayer()))
}

@MainActor
@Test func missingFilterClassRecoversOnTheNextLayout() throws {
    let variation = Variation.bottom(height: 32)
    var lookups = 0
    let view = VariablurUIView(
        configuration: variation.configurations(radius: 8).primary,
        resolveFilterClass: {
            lookups += 1
            return lookups == 1 ? nil : BackdropFilterRuntime.resolveFilterClass()
        }
    )
    view.bounds.size = CGSize(width: 120, height: 80)
    view.layoutIfNeeded()
    #expect(view.isHidden)

    view.setNeedsLayout()
    view.layoutIfNeeded()
    #expect(!view.isHidden)
    let filter = try #require(view.subviews.first?.layer.filters?.first as? NSObject)
    #expect(filter.value(forKey: BackdropFilterRuntime.maskImageInputKey) != nil)

    view.update(configuration: variation.configurations(radius: 16).primary)
    #expect(lookups == 2)
}

@MainActor
@Test func failedMaskUpdateRemovesStaleBlurAndRetriesOnLayout() throws {
    let initial = Variation.bottom(height: 32).configurations(radius: 8).primary
    let changed = Variation.top(height: 60).configurations(radius: 16).primary
    var attempts = 0
    let view = VariablurUIView(
        configuration: initial,
        makeMask: { request in
            attempts += 1
            return attempts == 2 ? nil : VariablurMaskRenderer.makeMaskImage(for: request)
        }
    )
    view.bounds.size = CGSize(width: 120, height: 80)
    view.layoutIfNeeded()
    let layer = try #require(view.subviews.first?.layer)
    let filter = try #require(layer.filters?.first as? NSObject)
    let key = BackdropFilterRuntime.maskImageInputKey
    let original = try #require(filter.value(forKey: key)) as AnyObject
    #expect(!view.isHidden)

    view.update(configuration: changed)
    #expect(view.isHidden)
    #expect(layer.filters?.first == nil)
    #expect(filter.value(forKey: key) == nil)

    view.setNeedsLayout()
    view.layoutIfNeeded()
    let restored = try #require(layer.filters?.first as? NSObject)
    let mask = try #require(restored.value(forKey: key)) as AnyObject
    #expect(!view.isHidden)
    #expect(ObjectIdentifier(mask) != ObjectIdentifier(original))
    #expect(restored.value(forKey: BackdropFilterRuntime.radiusInputKey) as? CGFloat == 16)
}

@MainActor
@Test func radiusUpdatesReuseTheInstalledMaskUntilTheFadeChanges() throws {
    let variation = Variation.bottom(.easeOut, height: 32)
    let view = VariablurUIView(configuration: variation.configurations(radius: 4).primary)
    view.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
    view.layoutIfNeeded()

    func installedFilter() throws -> NSObject {
        try #require(view.subviews.first?.layer.filters?.first as? NSObject)
    }

    func installedMask() throws -> AnyObject {
        try #require(installedFilter().value(forKey: BackdropFilterRuntime.maskImageInputKey)) as AnyObject
    }

    let original = try installedMask()
    view.update(configuration: variation.configurations(radius: 18).primary)
    let updated = try installedFilter()
    #expect(updated.value(forKey: BackdropFilterRuntime.radiusInputKey) as? CGFloat == 18)
    #expect(try installedMask() === original)

    view.bounds.size.width = 185.5
    view.layoutIfNeeded()
    #expect(try installedMask() === original)

    view.update(configuration: Variation.bottom(.easeOut, height: 60).configurations(radius: 18).primary)
    #expect(try installedMask() !== original)
}

@MainActor
@Test func collapsingViewReleasesItsMaskAndRestoresItOnLayout() throws {
    let configuration = Variation.top(height: 32, from: .topLeading).configurations(radius: 8).primary
    let view = VariablurUIView(configuration: configuration)
    let size = CGSize(width: 120, height: 80)
    view.bounds.size = size
    view.layoutIfNeeded()
    let filter = try #require(view.subviews.first?.layer.filters?.first as? NSObject)
    let key = BackdropFilterRuntime.maskImageInputKey
    #expect(filter.value(forKey: key) != nil)

    view.bounds.size = .zero
    view.layoutIfNeeded()
    #expect(filter.value(forKey: key) == nil)

    view.bounds.size = size
    view.layoutIfNeeded()
    #expect(filter.value(forKey: key) != nil)
}

@Test func maskRequestsUseTheEffectiveFadeHeight() throws {
    func request(height: CGFloat) throws -> MaskRequest {
        let variation = Variation.top(height: height, from: .topLeading)
        let mode = variation.configurations(radius: 8).primary.mode
        return try #require(MaskRequest(size: CGSize(width: 120, height: 80), scale: 3, mode: mode))
    }

    let full = try request(height: .infinity)
    #expect(try request(height: .nan) == full)
    #expect(try request(height: -.infinity) == full)
    #expect(try request(height: 32) != full)

    let onePixel = try request(height: 1.0 / 3)
    #expect(try request(height: -1) == onePixel)
    #expect(try request(height: 0.25) == onePixel)
    #expect(try request(height: 0.34) != onePixel)
}

@Test func maskRequestsIgnoreOnlyMovementAlongTheConstantAxis() throws {
    func request(_ start: UnitPoint, _ end: UnitPoint) throws -> MaskRequest {
        let mode = Variation.top(height: 32, from: start, to: end).configurations(radius: 8).primary.mode
        return try #require(MaskRequest(size: CGSize(width: 120, height: 80), scale: 2, mode: mode))
    }

    #expect(try request(.top, .bottom) == request(.topLeading, .bottomLeading))
    #expect(try request(.leading, .trailing) == request(.bottomLeading, .bottomTrailing))
    #expect(try request(.top, .bottom) != request(.bottom, .top))
    let nearby = UnitPoint(x: 0.50001, y: 0.5)
    #expect(try request(.center, nearby) == request(.center, .center))
    #expect(try request(.center, nearby) != request(.top, UnitPoint(x: nearby.x, y: 0)))

    // A 0.003 × 0.004 pixel diagonal uses the same vertical fallback.
    let diagonal = UnitPoint(x: 0.5 + 0.003 / 239, y: 0.5 - 0.004 / 159)
    #expect(try request(.center, diagonal) == request(.center, .center))
    let longer = UnitPoint(x: 0.5 + 0.008 / 239, y: 0.5 - 0.008 / 159)
    #expect(try request(.center, longer).extent.size == CGSize(width: 240, height: 160))

    // Rounding both squares separately would incorrectly collapse this diagonal.
    let boundary = UnitPoint(x: 0.004 / 239, y: 1 - sqrt(0.000084) / 159)
    #expect(try request(.bottomLeading, boundary).width == 240)
}

@Test func maskRequestsKeepFullResolutionOnlyAlongVaryingAxes() throws {
    func maskSize(_ variation: Variation) throws -> CGSize {
        let mode = variation.configurations(radius: 8).primary.mode
        let size = CGSize(width: 93.25, height: 51.5)
        return try #require(MaskRequest(size: size, scale: 2, mode: mode)).extent.size
    }

    let full = CGSize(width: 187, height: 103)
    #expect(try maskSize(.top(height: .infinity)) == CGSize(width: 1, height: 103))
    #expect(try maskSize(.trailing(height: 32)) == CGSize(width: 187, height: 1))
    #expect(try maskSize(.top(height: 32, from: .topLeading)) == full)
    #expect(try maskSize(.all()) == full)

    // Metal falls back to a vertical fade only below 0.01 pixels.
    func horizontal(_ pixels: CGFloat, from x: CGFloat = 0) throws -> CGSize {
        let start = UnitPoint(x: x / (full.width - 1), y: 0.5)
        let end = UnitPoint(x: (x + pixels) / (full.width - 1), y: 0.5)
        return try maskSize(.leading(height: 32, from: start, to: end))
    }

    #expect(try horizontal(0.009) == CGSize(width: 1, height: 103))
    #expect(try horizontal(-0.009) == CGSize(width: 1, height: 103))
    #expect(try horizontal(0.01) == CGSize(width: 187, height: 1))
    // Float(150.01) - Float(150) rounds below the threshold.
    #expect(try horizontal(0.01, from: 150) == CGSize(width: 1, height: 103))
    #expect(try horizontal(-0.5) == CGSize(width: 187, height: 1))
}

@MainActor
@Test func cyclingPastTheMaskBudgetReusesLiveImagesWithoutRetainingTheOverflow() throws {
    // Two of these 6 MiB masks fit. Replacing the oldest on every miss would
    // force all three masks to render on every pass.
    func mask(_ height: CGFloat) throws -> CGImage {
        let mode = Variation.top(height: height, from: .topLeading).configurations(radius: 8).primary.mode
        let size = CGSize(width: 2048, height: 3072)
        let request = try #require(MaskRequest(size: size, scale: 1, mode: mode))
        return try #require(VariablurMaskRenderer.makeMaskImage(for: request))
    }

    weak var first: CGImage?
    weak var second: CGImage?
    weak var third: CGImage?
    try autoreleasepool {
        let installed = try mask(40)
        first = installed
        second = try mask(80)
        third = try mask(120)
        #expect(try mask(40) === installed)
    }
    #expect(first == nil)
    for _ in 0..<2 {
        #expect(try mask(80) === second)
        #expect(try mask(120) === third)
        try autoreleasepool { _ = try mask(40) }
    }

    // Once the loop shrinks, the returning mask can displace the idle one.
    #expect(try mask(80) === second)
    try autoreleasepool { first = try mask(40) }
    #expect(first != nil)
    #expect(third == nil)
}

@MainActor
@Test(arguments: [257, 512])
func cyclingPastTheMaskHistoryKeepsRecentStrips(count: Int) throws {
    final class Slot {
        weak var image: CGImage?
    }

    let slots = (0..<count).map { _ in Slot() }
    let size = CGSize(width: 96, height: 160)
    let requests = try slots.indices.map { index in
        let variation = Variation.leading(height: CGFloat(index + 1))
        let mode = variation.configurations(radius: 8).primary.mode
        return try #require(MaskRequest(size: size, scale: 3, mode: mode))
    }

    let warning = UIApplication.didReceiveMemoryWarningNotification
    NotificationCenter.default.post(name: warning, object: nil)
    defer { NotificationCenter.default.post(name: warning, object: nil) }

    func scan(_ indices: some Sequence<Int>) throws -> Int {
        var reused = 0
        for index in indices {
            try autoreleasepool {
                let image = try #require(VariablurMaskRenderer.makeMaskImage(for: requests[index]))
                if image === slots[index].image { reused += 1 }
                slots[index].image = image
            }
        }
        return reused
    }

    _ = try scan(slots.indices)
    #expect(slots.count { $0.image != nil } == 128)
    #expect(try scan(slots.indices.suffix(128).reversed()) == 128)
    for _ in 0..<2 {
        #expect(try scan(slots.indices) == 128)
    }

    // Restart the long scan, then switch to two unrelated masks before it finishes.
    _ = try scan([0])
    func newMask(_ height: CGFloat) throws -> CGImage {
        let mode = Variation.bottom(height: height).configurations(radius: 8).primary.mode
        let request = try #require(MaskRequest(size: size, scale: 3, mode: mode))
        return try #require(VariablurMaskRenderer.makeMaskImage(for: request))
    }
    let first = try newMask(40)
    let second = try newMask(80)
    #expect(try newMask(40) === first)
    #expect(try newMask(80) === second)
}

private func maskAlpha(_ mask: CGImage, at x: Int, y: Int = 0) throws -> UInt8 {
    let context = try #require(
        CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    )
    context.setBlendMode(.copy)
    context.draw(mask, in: CGRect(x: -x, y: -y, width: mask.width, height: mask.height))
    return try #require(context.data).load(fromByteOffset: 3, as: UInt8.self)
}

@MainActor
@Test func bottomMaskKeepsItsFadeInOneBytePerRow() throws {
    let mode = Variation.bottom(.linear, height: 32).configurations(radius: 8).primary.mode
    let request = try #require(MaskRequest(size: CGSize(width: 96, height: 65), scale: 1, mode: mode))
    let mask = try #require(VariablurMaskRenderer.makeMaskImage(for: request))

    #expect(mask.bytesPerRow == 1)
    // Core Graphics samples from the bottom, while the bitmap stores the top row first.
    #expect(try maskAlpha(mask, at: 0, y: 0) > 240)
    #expect(try (120...130).contains(maskAlpha(mask, at: 0, y: 16)))
    #expect(try maskAlpha(mask, at: 0, y: 64) == 0)
}

@MainActor
@Test func directionalMasksRespectPointScaleAndCurveAtTheSamePixelSize() throws {
    func mask(scale: CGFloat, curve: Curve) throws -> CGImage {
        let mode = Variation.leading(curve, height: 32).configurations(radius: 8).primary.mode
        let size = CGSize(width: 96 / scale, height: 36 / scale)
        let request = try #require(MaskRequest(size: size, scale: scale, mode: mode))
        return try #require(VariablurMaskRenderer.makeMaskImage(for: request))
    }

    let short = try maskAlpha(mask(scale: 1, curve: .linear), at: 24)
    let long = try maskAlpha(mask(scale: 2, curve: .linear), at: 24)
    let eased = try maskAlpha(mask(scale: 2, curve: .easeIn), at: 24)
    #expect((50...70).contains(short))
    #expect((150...165).contains(long))
    #expect(eased < long)
}

@MainActor
@Test func sampledMaskInterpolatesEveryUnitCurveInterval() throws {
    if #available(iOS 17.0, tvOS 17.0, *) {
        // Align the nine samples with even pixels and their midpoints with odd pixels.
        let curve = UnitCurve.easeIn
        let start = UnitPoint(x: 1.0 / 16, y: 0.5)
        let mode = Variation.leading(Curve(curve), height: 16, from: start).configurations(radius: 8).primary.mode
        let size = CGSize(width: 17, height: 1)
        let request = try #require(MaskRequest(size: size, scale: 1, mode: mode))
        let mask = try #require(VariablurMaskRenderer.makeMaskImage(for: request))

        for x in 0...16 {
            let sample = Double(16 - x) / 2
            let lower = curve.value(at: floor(sample) / 8)
            let upper = curve.value(at: ceil(sample) / 8)
            let expected = (lower + upper) * 0.5 * 255
            let alpha = try maskAlpha(mask, at: x)
            #expect(abs(Double(alpha) - expected) <= 1)
        }
    }
}
#endif

#else

@Test func swiftUIUnavailablePlaceholder() async throws {
    #expect(true)
}

#endif
