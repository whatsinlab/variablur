//
//  View+Variablur.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(SwiftUI)
import SwiftUI

extension View {
    /// Applies a blur whose strength varies across the view.
    ///
    /// Use this modifier to add a blur overlay whose mask is described by a
    /// ``Variation``. The `radius` value controls the strongest blur amount;
    /// the variation controls where that strength appears and how it fades.
    ///
    /// The following example blurs the bottom edge of a scroll view and fades
    /// the effect into the content over 96 points:
    ///
    /// ```swift
    /// ScrollView {
    ///     content
    /// }
    /// .blur(18, variation: .bottom(.easeOut, height: 96))
    /// ```
    ///
    /// This modifier is backed by a UIKit view. SwiftUI flattening renderers
    /// such as `ImageRenderer` and `drawingGroup()` cannot rasterize that view;
    /// applying those renderers to a hierarchy that contains Variablur may log
    /// `Unable to render flattened version of PlatformViewRepresentableAdaptor`.
    ///
    /// - Parameters:
    ///   - radius: The maximum blur radius, in points.
    ///   - variation: The placement, direction, and curve of the blur mask.
    ///   - ignoreSafeArea: A Boolean value that indicates whether the blur
    ///     overlay extends into safe areas.
    /// - Returns: A view with the variable blur overlay applied.
    @ViewBuilder
    public func blur(
        _ radius: CGFloat,
        variation: Variation,
        ignoreSafeArea: Bool = true
    ) -> some View {
        #if canImport(UIKit)
        overlay(
            VariablurOverlay(radius: radius, variation: variation)
                .ignoresSafeArea(edges: ignoreSafeArea ? .all : [])
        )
        #else
        self
        #endif
    }
}

#if canImport(UIKit)
private struct VariablurOverlay: View {
    let radius: CGFloat
    let variation: Variation

    var body: some View {
        let (primary, secondary) = variation.configurations(radius: radius)
        ZStack {
            VariablurView(configuration: primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let secondary {
                VariablurView(configuration: secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
#endif
#endif
