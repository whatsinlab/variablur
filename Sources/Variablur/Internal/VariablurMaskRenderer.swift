//
//  VariablurMaskRenderer.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(UIKit)
import CoreImage
import OSLog
import SwiftUI
import UIKit

// Radius controls the backdrop filter, not the pixels in its mask.
struct MaskRequest: Hashable {
    let width: Int
    let height: Int
    let scale: CGFloat
    let mode: VariablurMode

    init?(size: CGSize, scale: CGFloat, mode: VariablurMode) {
        guard var width = Int(exactly: ceil(size.width * scale)), width > 0,
            var height = Int(exactly: ceil(size.height * scale)), height > 0
        else { return nil }

        // Core Animation stretches identical rows or columns. The position
        // along a collapsed axis doesn't affect the mask either.
        if case .directional(let curve, var start, var end, let fadeHeight) = mode {
            if start.x != end.x {
                // Metal treats subpixel spans below its threshold as vertical.
                // Round each endpoint to Float before testing the squared length.
                let spanX = CGFloat(max(width - 1, 1))
                let spanY = CGFloat(max(height - 1, 1))
                let dx = Float(end.x * spanX) - Float(start.x * spanX)
                let dy = Float((1 - end.y) * spanY) - Float((1 - start.y) * spanY)
                // Match the fused multiply-add in Metal's dot product at the cutoff.
                if (dx * dx).addingProduct(dy, dy) < 0.0001 {
                    end = start
                } else if start.y == end.y {
                    height = 1
                    start.y = 0
                    end.y = 0
                }
            }
            if start.x == end.x {
                width = 1
                start.x = 0
                end.x = 0
            }

            // Fades span at least one pixel. Nonfinite heights mean a full-length fade.
            self.mode = .directional(
                curve: curve,
                startPoint: start,
                endPoint: end,
                height: fadeHeight.isFinite ? max(fadeHeight, 1 / scale) : .infinity
            )
        } else {
            self.mode = mode
        }

        self.width = width
        self.height = height
        self.scale = scale
    }

    var extent: CGRect {
        CGRect(x: 0, y: 0, width: width, height: height)
    }

    func point(for unit: UnitPoint) -> CGPoint {
        // SwiftUI measures from the top left, Core Image from the bottom left.
        CGPoint(
            x: unit.x * CGFloat(max(width - 1, 1)),
            y: (1 - unit.y) * CGFloat(max(height - 1, 1))
        )
    }
}

@MainActor
private final class MaskCache {
    private final class Entry {
        let image: CGImage
        let cost: Int
        var lastUse: Int

        init(image: CGImage, cost: Int, lastUse: Int) {
            self.image = image
            self.cost = cost
            self.lastUse = lastUse
        }
    }

    private struct Evicted {
        weak var image: CGImage?
        let lastUse: Int
    }

    private let byteLimit = 16 * 1024 * 1024
    private let countLimit = 128
    private var masks: [MaskRequest: Entry] = [:]
    private var history: [MaskRequest: Evicted] = [:]
    private var clock = 0
    // The first miss after a resident hit starts a scan. A repeat predicts its length.
    private var scan = 1..<1

    init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(clear(_:)),
            name: UIApplication.didReceiveMemoryWarningNotification,
            object: nil
        )
    }

    @objc private func clear(_: Notification) {
        masks.removeAll()
        history.removeAll()
        clock = 0
        scan = 1..<1
    }

    func image(for request: MaskRequest, render: () -> CGImage?) -> CGImage? {
        clock += 1
        if let entry = masks[request] {
            scan = (clock + 1)..<(clock + 1)
            entry.lastUse = clock
            return entry.image
        }

        let previous = history.removeValue(forKey: request)
        guard let image = previous?.image ?? render() else { return nil }
        let cost = image.bytesPerRow * image.height
        if makeRoom(for: cost, since: previous?.lastUse) {
            masks[request] = Entry(image: image, cost: cost, lastUse: clock)
        } else {
            remember(image, for: request, lastUse: clock)
        }
        return image
    }

    private func makeRoom(for cost: Int, since lastUse: Int?) -> Bool {
        guard cost <= byteLimit else { return false }

        // Protect masks used since this one, even when evicting several to fit it.
        var excess = cost - byteLimit
        var protectedBytes = cost
        var protectedCount = 1
        for mask in masks.values {
            excess += mask.cost
            if let lastUse, mask.lastUse > lastUse {
                protectedBytes += mask.cost
                protectedCount += 1
            }
        }
        if let lastUse, protectedBytes > byteLimit || protectedCount > countLimit {
            // Use the repeat distance to protect the tail until a resident hit
            // or the next pass, even if some requests fell out of history.
            if clock >= scan.upperBound { scan = clock..<(clock + (clock - lastUse)) }
            return false
        }
        if excess <= 0 && masks.count < countLimit { return true }
        if history.count == countLimit && scan.contains(clock) {
            // A missing sample at its predicted position means the animation changed.
            guard history.values.contains(where: { $0.lastUse == clock - scan.count }) else { return false }
            scan = clock..<clock
        }

        for (key, victim) in masks.sorted(by: { $0.value.lastUse < $1.value.lastUse }) {
            masks.removeValue(forKey: key)
            remember(victim.image, for: key, lastUse: victim.lastUse)
            excess -= victim.cost
            if excess <= 0 { break }
        }
        return true
    }

    private func remember(_ image: CGImage, for request: MaskRequest, lastUse: Int) {
        if history.count == countLimit {
            // Keep the first two requests to detect both a restart and a switch.
            // Within a pass, sample new requests without displacing live images.
            guard let victim = history.randomElement(),
                victim.value.lastUse != scan.lowerBound, victim.value.lastUse != scan.lowerBound + 1,
                !scan.contains(clock) || victim.value.image == nil
            else { return }
            history.removeValue(forKey: victim.key)
        }
        history[request] = Evicted(image: image, lastUse: lastUse)
    }
}

@MainActor
enum VariablurMaskRenderer {
    private static let logger = Logger(subsystem: "com.whatsinlab.variablur", category: "VariablurMaskRenderer")

    private static let cache = MaskCache()
    private static let maskColorSpace = CGColorSpaceCreateDeviceGray()
    private static let context = CIContext(options: [
        // Mask values represent coverage, so skip color matching.
        .workingColorSpace: NSNull(),
        .cacheIntermediates: false,
        .priorityRequestLow: true,
    ])

    static func makeMaskImage(for request: MaskRequest) -> CGImage? {
        cache.image(for: request) { render(request) }
    }

    private static func render(_ request: MaskRequest) -> CGImage? {
        guard let output = VariablurShaderLibrary.mask(for: request) else {
            logger.error("Failed to apply Core Image mask kernel.")
            return nil
        }

        // CIContext.createCGImage doesn't support A8. Render directly into a
        // tightly packed alpha bitmap so even a one-pixel column needs no padding.
        guard
            let bitmap = CGContext(
                data: nil,
                width: request.width,
                height: request.height,
                bitsPerComponent: 8,
                bytesPerRow: request.width,
                space: maskColorSpace,
                bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue
            ),
            let data = bitmap.data
        else {
            logger.error("Failed to allocate mask bitmap.")
            return nil
        }

        let destination = CIRenderDestination(
            bitmapData: data,
            width: request.width,
            height: request.height,
            bytesPerRow: bitmap.bytesPerRow,
            format: .A8
        )
        destination.isFlipped = true
        do {
            let task = try context.startTask(toRender: output, to: destination)
            try task.waitUntilCompleted()
        } catch {
            logger.error("Failed to render mask: \(error.localizedDescription)")
            return nil
        }
        guard let cgImage = bitmap.makeImage() else {
            logger.error("Failed to create mask image.")
            return nil
        }
        return cgImage
    }
}
#endif
