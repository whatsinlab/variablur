//
//  BackdropFilterRuntime.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(UIKit)
import OSLog
import UIKit

@MainActor
enum BackdropFilterRuntime {
    private static let logger = Logger(subsystem: "com.whatsinlab.variablur", category: "BackdropFilterRuntime")

    static let radiusInputKey = "inputRadius"
    static let maskImageInputKey = "inputMaskImage"
    static let layerCaptureScaleKey = "scale"

    static var displayCornerRadius: CGFloat {
        UIScreen.main.value(forKey: "_displayCornerRadius") as? CGFloat ?? 0
    }

    static func makeFilter(radius: CGFloat) -> NSObject? {
        guard let filterClass = NSClassFromString("CAFilter") as? NSObject.Type else {
            logger.error("Failed to resolve CAFilter runtime class.")
            return nil
        }

        let factory = NSSelectorFromString("filterWithType:")
        guard let filter = filterClass.perform(factory, with: "variableBlur")?.takeUnretainedValue() as? NSObject else {
            logger.error("Failed to instantiate variable blur filter.")
            return nil
        }

        filter.setValue(radius, forKey: radiusInputKey)
        filter.setValue(true, forKey: "inputNormalizeEdges")
        return filter
    }
}
#endif
