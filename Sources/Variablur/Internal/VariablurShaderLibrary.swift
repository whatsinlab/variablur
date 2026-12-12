//
//  VariablurShaderLibrary.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(UIKit)
import CoreImage
import Foundation
import OSLog

@MainActor
enum VariablurShaderLibrary {
    private static let logger = Logger(subsystem: "com.whatsinlab.variablur", category: "VariablurShaderLibrary")

    private static let allMask = kernel(named: "variablurAllMask")
    private static let directionalMask = kernel(named: "variablurDirectionalMask")

    static func mask(for request: MaskRequest) -> CIImage? {
        switch request.mode {
        case let .all(curve):
            let side = CGFloat(min(request.width, request.height))
            let screenRadius = BackdropFilterRuntime.displayCornerRadius * request.scale
            let radius = min(screenRadius > 0 ? screenRadius : side * 0.12, side * 0.5)
            let fadeWidth = max(1, 16 * request.scale)
            let geometry = [Float(request.width), Float(request.height), Float(radius), Float(fadeWidth)]
            return allMask?.apply(extent: request.extent, arguments: geometry + curve.kernelArguments)

        case let .directional(curve, startPoint, endPoint, height):
            let start = request.point(for: startPoint)
            let end = request.point(for: endPoint)
            let length = height.isFinite ? height * request.scale : max(1, hypot(end.x - start.x, end.y - start.y))
            let geometry = [Float(start.x), Float(start.y), Float(end.x), Float(end.y), Float(length)]
            return directionalMask?.apply(extent: request.extent, arguments: geometry + curve.kernelArguments)
        }
    }

    private static let libraryData: Data? = {
        let libraryName = "Variablur.iOS"
        guard let url = Bundle.module.url(forResource: libraryName, withExtension: "metallib") else {
            logger.error("Missing bundled Metal library: \(libraryName).metallib")
            return nil
        }

        do {
            return try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            logger.error("Failed to load bundled Metal library: \(error.localizedDescription)")
            return nil
        }
    }()

    private static func kernel(named name: String) -> CIColorKernel? {
        guard let libraryData else {
            return nil
        }

        do {
            return try CIColorKernel(functionName: name, fromMetalLibraryData: libraryData)
        } catch {
            logger.error("Failed to load Core Image kernel '\(name)': \(error.localizedDescription)")
            return nil
        }
    }
}

extension Curve {
    // Both Metal kernels take a mode followed by nine scalar curve values.
    fileprivate var kernelArguments: [Float] {
        switch kind {
        case let .bezier(x1, y1, x2, y2):
            [0, Float(x1), Float(y1), Float(x2), Float(y2), 0, 0, 0, 0, 0]
        case let .sampled(samples):
            [1] + samples.map(Float.init)
        }
    }
}
#endif
