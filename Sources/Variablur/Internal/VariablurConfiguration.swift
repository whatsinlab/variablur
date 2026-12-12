//
//  VariablurConfiguration.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if canImport(SwiftUI)
import SwiftUI

enum VariablurMode: Hashable {
    case all(curve: Curve)
    case directional(
        curve: Curve,
        startPoint: UnitPoint,
        endPoint: UnitPoint,
        height: CGFloat
    )
}

struct VariablurConfiguration: Equatable {
    let radius: CGFloat
    let mode: VariablurMode
}

extension UnitPoint {
    fileprivate var finitePoint: UnitPoint? { x.isFinite && y.isFinite ? self : nil }
    fileprivate var opposite: UnitPoint { UnitPoint(x: 1 - x, y: 1 - y) }
}

extension Variation {
    func configurations(radius: CGFloat) -> (primary: VariablurConfiguration, secondary: VariablurConfiguration?) {
        func directional(
            _ curve: Curve,
            height: CGFloat,
            from start: UnitPoint,
            to end: UnitPoint? = nil
        ) -> VariablurConfiguration {
            // Resolve invalid endpoints once, before NaN can defeat mask reuse.
            let end = end?.finitePoint
            let start = start.finitePoint ?? end?.opposite ?? .top
            return VariablurConfiguration(
                radius: radius,
                mode: .directional(curve: curve, startPoint: start, endPoint: end ?? start.opposite, height: height)
            )
        }

        switch self {
        case let .all(curve):
            return (VariablurConfiguration(radius: radius, mode: .all(curve: curve)), nil)

        case let .top(curve, height, start, end),
            let .bottom(curve, height, start, end),
            let .leading(curve, height, start, end),
            let .trailing(curve, height, start, end),
            let .horizontal(curve, height, start?, end),
            let .vertical(curve, height, start?, end):
            return (directional(curve, height: height, from: start, to: end), nil)

        case let .horizontal(curve, height, nil, _):
            return (
                directional(curve, height: height, from: .leading), directional(curve, height: height, from: .trailing)
            )

        case let .vertical(curve, height, nil, _):
            return (directional(curve, height: height, from: .top), directional(curve, height: height, from: .bottom))
        }
    }
}
#endif
