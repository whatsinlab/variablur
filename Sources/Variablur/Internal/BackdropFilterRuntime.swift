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
internal import VariablurRuntime

@MainActor
enum BackdropFilterRuntime {
    private static let logger = Logger(subsystem: "com.whatsinlab.variablur", category: "BackdropFilterRuntime")

    static let filterClass = NSClassFromString("CAFilter") as? NSObject.Type
    static let radiusInputKey = "inputRadius"
    static let maskImageInputKey = "inputMaskImage"

    static var displayCornerRadius: CGFloat {
        VariablurDisplayCornerRadius(UIScreen.main)
    }

    static func setCaptureScale(_ scale: CGFloat, on layer: CALayer) -> Bool {
        layer.responds(to: NSSelectorFromString("setScale:")) && VariablurSetInput(layer, "scale", scale)
    }

    static func makeFilter(ofType type: NSObject.Type?) -> NSObject? {
        guard let filter = VariablurMakeFilter(type), VariablurSetInput(filter, "inputNormalizeEdges", true) else {
            logger.error("Failed to instantiate variable blur filter.")
            return nil
        }
        return filter
    }
}
#endif
