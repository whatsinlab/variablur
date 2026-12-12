//
//  VariablurUIView.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(UIKit)
import UIKit
internal import VariablurRuntime

final class VariablurUIView: UIVisualEffectView {
    private var configuration: VariablurConfiguration
    private let resolveFilterClass: @MainActor () -> NSObject.Type?
    private let makeMask: @MainActor (MaskRequest) -> CGImage?
    private var backdropFilter: NSObject?
    private weak var installedLayer: CALayer?
    private var installedMask: MaskRequest?

    private var currentScale: CGFloat {
        window?.screen.scale ?? UIScreen.main.scale
    }

    init(
        configuration: VariablurConfiguration,
        resolveFilterClass: @escaping @MainActor () -> NSObject.Type? = BackdropFilterRuntime.resolveFilterClass,
        makeMask: @escaping @MainActor (MaskRequest) -> CGImage? = VariablurMaskRenderer.makeMaskImage
    ) {
        self.configuration = configuration
        self.resolveFilterClass = resolveFilterClass
        self.makeMask = makeMask
        super.init(effect: UIBlurEffect(style: .regular))
        isUserInteractionEnabled = false
        isHidden = true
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
        updateFilter(refresh: radiusChanged)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        updateFilter(refresh: true)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateFilter()
    }

    override func traitCollectionDidChange(_: UITraitCollection?) {
        // Intentionally kept empty to avoid runtime issues with private filter internals.
    }

    private func hideBlur() {
        isHidden = true
        installedLayer?.filters = nil
        installedLayer = nil
        if let backdropFilter, installedMask != nil,
            !VariablurSetInput(backdropFilter, BackdropFilterRuntime.maskImageInputKey, nil)
        {
            self.backdropFilter = nil
        }
        installedMask = nil
    }

    private func updateFilter(refresh: Bool = false) {
        guard let effectLayer = subviews.first?.layer,
            let request = MaskRequest(size: bounds.size, scale: currentScale, mode: configuration.mode)
        else {
            hideBlur()
            return
        }

        let needsMask = request != installedMask
        let attaching = effectLayer !== installedLayer
        guard refresh || needsMask || attaching else { return }

        guard let filter = backdropFilter ?? BackdropFilterRuntime.makeFilter(ofType: resolveFilterClass()) else {
            hideBlur()
            return
        }

        if attaching || request.scale != installedMask?.scale,
            !BackdropFilterRuntime.setCaptureScale(request.scale, on: effectLayer)
        {
            hideBlur()
            return
        }
        if attaching || refresh, !VariablurSetInput(filter, BackdropFilterRuntime.radiusInputKey, configuration.radius)
        {
            hideBlur()
            backdropFilter = nil
            return
        }

        if needsMask {
            guard let image = makeMask(request),
                VariablurSetInput(filter, BackdropFilterRuntime.maskImageInputKey, image)
            else {
                hideBlur()
                return
            }
            installedMask = request
        }

        // Reassigning the same filter alone leaves the old blur on screen.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if attaching {
            installedLayer?.filters = nil
            installedLayer = effectLayer
            backdropFilter = filter
            for subview in subviews.dropFirst() {
                subview.alpha = 0
            }
        }
        effectLayer.filters = nil
        effectLayer.filters = [filter]
        isHidden = false
        CATransaction.commit()
    }
}
#endif
