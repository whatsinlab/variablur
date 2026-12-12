//
//  VariablurTestView.swift
//  Variablur
//
//  Created by Shindge Wong on 5/29/26.
//  Copyright © 2026 Whatsin Lab. All rights reserved.
//

#if DEBUG && canImport(SwiftUI) && canImport(UIKit)
import Foundation
import SwiftUI

@available(iOS 26.0, *)
private struct VariablurTestView: View {
    @State private var radius: CGFloat = 32
    @State private var height: CGFloat = 256
    @State private var variationKind: PreviewVariation = .bottom
    @State private var firstControlPoint = CGPoint(x: 0.42, y: 0)
    @State private var secondControlPoint = CGPoint(x: 1, y: 1)

    private var curve: Curve {
        Curve(
            Double(self.firstControlPoint.x),
            Double(self.firstControlPoint.y),
            Double(self.secondControlPoint.x),
            Double(self.secondControlPoint.y)
        )
    }

    private var variation: Variation {
        self.variationKind.variation(curve: self.curve, height: self.height)
    }

    var body: some View {
        VStack(spacing: 24) {
            VariablurPreviewSample(radius: self.radius, variation: self.variation)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .layoutPriority(1)

            self.controls
        }
        .padding()
        .navigationTitle("Variablur")
        .toolbarTitleDisplayMode(.inlineLarge)
    }

    private var controls: some View {
        Grid {
            GridRow {
                Text("radius")
                    .gridColumnAlignment(.leading)

                Slider(value: self.$radius, in: 0...64)
                    .gridColumnAlignment(.trailing)
            }

            GridRow {
                Text("height")

                Slider(value: self.$height, in: 0...384)
                    .disabled(self.variationKind == .all)
                    .opacity(self.variationKind == .all ? 0.4 : 1)
            }

            GridRow {
                Text("variation")

                Picker("variation", selection: self.$variationKind) {
                    ForEach(PreviewVariation.allCases) { variation in
                        Text(variation.title).tag(variation)
                    }
                }
                .pickerStyle(.menu)
            }

            GridRow {
                Text("curve")

                VStack(alignment: .leading, spacing: 20) {
                    CubicBezierGrid(
                        firstControlPoint: self.$firstControlPoint,
                        secondControlPoint: self.$secondControlPoint
                    )
                    .frame(width: 160, height: 160)

                    Text(self.curveSummary)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.caption)
        .monospaced()
        .padding(24)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 32))
    }

    private var curveSummary: String {
        String(
            format: "(%.2f, %.2f) (%.2f, %.2f)",
            self.firstControlPoint.x,
            self.firstControlPoint.y,
            self.secondControlPoint.x,
            self.secondControlPoint.y
        )
    }
}

@available(iOS 26.0, *)
private struct VariablurPreviewSample: View {
    let radius: CGFloat
    let variation: Variation

    var body: some View {
        Circle()
            .fill(.white)
            .padding(64)
            .background {
                PreviewGrid()
                    .stroke(.white.opacity(0.35), lineWidth: 2)
                    .background(.blue.gradient)
            }
            .blur(self.radius, variation: self.variation)
            .clipShape(.rect(cornerRadius: 64))
    }
}

private enum PreviewVariation: String, CaseIterable, Identifiable {
    case all
    case top
    case bottom
    case leading
    case trailing
    case horizontal
    case vertical

    var id: Self { self }

    var title: String {
        self.rawValue
    }

    func variation(curve: Curve, height: CGFloat) -> Variation {
        switch self {
        case .all:
            .all(curve)
        case .top:
            .top(curve, height: height)
        case .bottom:
            .bottom(curve, height: height)
        case .leading:
            .leading(curve, height: height)
        case .trailing:
            .trailing(curve, height: height)
        case .horizontal:
            .horizontal(curve, height: height)
        case .vertical:
            .vertical(curve, height: height)
        }
    }
}

private struct PreviewGrid: Shape {
    func path(in rect: CGRect) -> Path {
        var grid = Path()
        for index in 0...4 {
            let offset = CGFloat(index) / 4
            let x = rect.minX + offset * rect.width
            let y = rect.minY + offset * rect.height
            grid.move(to: CGPoint(x: x, y: rect.minY))
            grid.addLine(to: CGPoint(x: x, y: rect.maxY))
            grid.move(to: CGPoint(x: rect.minX, y: y))
            grid.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return grid
    }
}

@available(iOS 26.0, *)
private struct CubicBezierGrid: View {
    @Binding var firstControlPoint: CGPoint
    @Binding var secondControlPoint: CGPoint

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                PreviewGrid().stroke(.secondary.opacity(0.22))
                Canvas { context, size in
                    self.drawCurve(in: &context, size: size)
                }

                self.handle("1", point: self.$firstControlPoint, in: proxy.size)
                self.handle("2", point: self.$secondControlPoint, in: proxy.size)
            }
            .contentShape(Rectangle())
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func drawCurve(in context: inout GraphicsContext, size: CGSize) {
        let start = self.screenPoint(for: CGPoint(x: 0, y: 0), in: size)
        let end = self.screenPoint(for: CGPoint(x: 1, y: 1), in: size)
        let first = self.screenPoint(for: self.firstControlPoint, in: size)
        let second = self.screenPoint(for: self.secondControlPoint, in: size)

        var handles = Path()
        handles.move(to: start)
        handles.addLine(to: first)
        handles.move(to: end)
        handles.addLine(to: second)

        var curve = Path()
        curve.move(to: start)
        curve.addCurve(to: end, control1: first, control2: second)

        context.stroke(
            handles,
            with: .color(.secondary.opacity(0.45)),
            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
        )
        context.stroke(curve, with: .color(.accentColor), lineWidth: 3)
    }

    private func handle(_ title: String, point: Binding<CGPoint>, in size: CGSize) -> some View {
        Text(title)
            .font(.caption2.bold())
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(.tint, in: Circle())
            .position(self.screenPoint(for: point.wrappedValue, in: size))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        point.wrappedValue = self.normalizedPoint(from: value.location, in: size)
                    }
            )
    }

    private func screenPoint(for point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: point.x * size.width,
            y: (1 - point.y) * size.height
        )
    }

    private func normalizedPoint(from location: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(
            x: min(max(location.x / max(size.width, 1), 0), 1),
            y: min(max(1 - location.y / max(size.height, 1), 0), 1)
        )
    }
}

@available(iOS 26.0, *)
#Preview("Variablur") {
    NavigationStack {
        VariablurTestView()
    }
}
#endif
