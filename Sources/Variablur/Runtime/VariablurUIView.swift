//
//  VariablurUIView.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(UIKit)
import UIKit

final class VariablurUIView: UIVisualEffectView {
    private var configuration: VariablurConfiguration
    private var backdropFilter: NSObject?
    private var installedMask: MaskRequest?

    private var currentScale: CGFloat {
        window?.screen.scale ?? UIScreen.main.scale
    }

    init(configuration: VariablurConfiguration) {
        self.configuration = configuration
        super.init(effect: UIBlurEffect(style: .regular))
        isUserInteractionEnabled = false
        installBackdropFilterIfNeeded()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(configuration: VariablurConfiguration) {
        guard self.configuration != configuration else {
            return
        }

        let radiusChanged = self.configuration.radius != configuration.radius
        self.configuration = configuration
        if radiusChanged {
            backdropFilter?.setValue(configuration.radius, forKey: BackdropFilterRuntime.radiusInputKey)
        }
        updateFilter(refresh: radiusChanged)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        effectLayer?.setValue(window.screen.scale, forKey: BackdropFilterRuntime.layerCaptureScaleKey)
        updateFilter(refresh: true)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateFilter()
    }

    override func traitCollectionDidChange(_: UITraitCollection?) {
        // Intentionally kept empty to avoid runtime issues with private filter internals.
    }

    private var effectLayer: CALayer? {
        subviews.first?.layer
    }

    private func installBackdropFilterIfNeeded() {
        guard backdropFilter == nil, let filter = BackdropFilterRuntime.makeFilter(radius: configuration.radius) else {
            return
        }
        backdropFilter = filter

        let effectSubviews = subviews
        effectSubviews.first?.layer.filters = [filter]
        for subview in effectSubviews.dropFirst() {
            subview.alpha = 0
        }
    }

    private func updateFilter(refresh: Bool = false) {
        guard let request = MaskRequest(size: bounds.size, scale: currentScale, mode: configuration.mode) else {
            if installedMask != nil {
                backdropFilter?.setValue(nil, forKey: BackdropFilterRuntime.maskImageInputKey)
                installedMask = nil
            }
            return
        }

        let needsMask = request != installedMask
        guard refresh || needsMask else { return }

        installBackdropFilterIfNeeded()
        guard let backdropFilter, let effectLayer else {
            return
        }

        if needsMask {
            guard let image = VariablurMaskRenderer.makeMaskImage(for: request) else { return }
            backdropFilter.setValue(image, forKey: BackdropFilterRuntime.maskImageInputKey)
            installedMask = request
        }

        // Reassigning the same filter alone leaves the old blur on screen.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        effectLayer.filters = nil
        effectLayer.filters = [backdropFilter]
        CATransaction.commit()
    }
}
#endif
