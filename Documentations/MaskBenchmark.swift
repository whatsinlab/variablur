// Copy into the test target as described in Performance.md. Timing is opt-in.
import SwiftUI
import Testing
import UIKit

@testable import Variablur

// Version 0.1.0 returned an array instead of a named pair.
extension Array where Element == VariablurConfiguration {
    fileprivate var primary: Element { self[0] }
}

@MainActor
@Test func measureMaskUpdates() throws {
    let bottom = Variation.bottom(height: 112)
    let view = VariablurUIView(configuration: bottom.configurations(radius: 12).primary)
    view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
    view.layoutIfNeeded()
    let filter = try #require(view.subviews.first?.layer.filters?.first as? NSObject)

    for variation in [bottom, .leading(height: 112), .top(height: .infinity, from: .topLeading), .all()] {
        view.update(configuration: variation.configurations(radius: 12).primary)
        let mask = try #require(filter.value(forKey: "inputMaskImage")) as! CGImage
        print("Mask bytes:", mask.width, "x", mask.height, mask.bytesPerRow * mask.height)
    }

    for count in [5, 6] {
        let configurations = (0..<count).map { index in
            Variation.top(height: CGFloat(100 + index), from: .topLeading).configurations(radius: 12).primary
        }
        func cycle() {
            for configuration in configurations {
                autoreleasepool { view.update(configuration: configuration) }
            }
        }

        cycle()
        let samples = (0..<9).map { _ in
            let start = CACurrentMediaTime()
            for _ in 0..<10 { cycle() }
            return (CACurrentMediaTime() - start) * 1_000_000 / Double(count * 10)
        }
        print("Mask cycle:", count, "median µs/update:", samples.sorted()[4])
    }
}
