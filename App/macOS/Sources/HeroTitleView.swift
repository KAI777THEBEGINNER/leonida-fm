#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
import CoreText
import SwiftUI

struct HeroTitleView: View {
    let text: String
    let spec: HeroFontSpec
    let baseFontSize: CGFloat
    let maxWidth: CGFloat
    let alignment: HorizontalAlignment

    private let shadowBleed: CGFloat = 24

    var body: some View {
        let safeMaxWidth = max(160, maxWidth)
        let layout = Self.measureLayout(
            text: text,
            spec: spec,
            baseFontSize: baseFontSize,
            maxWidth: safeMaxWidth,
            alignment: alignment
        )

        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: max(20, layout.height))
            .overlay {
                Canvas { context, canvasSize in
                    let actualWidth = max(160, canvasSize.width - shadowBleed * 2)
                    let drawLayout = Self.measureLayout(
                        text: text,
                        spec: spec,
                        baseFontSize: baseFontSize,
                        maxWidth: actualWidth,
                        alignment: alignment
                    )
                    context.withCGContext { cg in
                        Self.draw(
                            layout: drawLayout,
                            spec: spec,
                            shadowBleed: shadowBleed,
                            canvasSize: canvasSize,
                            in: cg
                        )
                    }
                }
                .padding(-shadowBleed)
                .allowsHitTesting(false)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
    }

    // MARK: - Measurement

    private struct LineMetrics {
        let ctLine: CTLine
        let ascent: CGFloat
        let descent: CGFloat
        let imageBounds: CGRect
        let inkWidth: CGFloat
    }

    private struct PositionedLine {
        let ctLine: CTLine
        let drawX: CGFloat
        let baselineY: CGFloat
    }

    private struct MeasuredLayout {
        let fontSize: CGFloat
        let strokeRadius: CGFloat
        let lines: [PositionedLine]
        let height: CGFloat
    }

    private static func makeCTFont(spec: HeroFontSpec, fontSize: CGFloat) -> CTFont {
        if let psName = spec.postScriptName {
            return CTFontCreateWithName(psName as CFString, fontSize, nil)
        }
        if spec.usesFallbackCondensedBlack {
            let condensedSize = (fontSize * 0.90).rounded()
            #if canImport(AppKit)
            let baseDesc = NSFont.systemFont(ofSize: condensedSize, weight: .black).fontDescriptor
            let condensedDesc = baseDesc.addingAttributes([
                .traits: [
                    NSFontDescriptor.TraitKey.weight: NSFont.Weight.black.rawValue,
                    NSFontDescriptor.TraitKey.width: -0.25,
                ]
            ])
            let font = NSFont(descriptor: condensedDesc, size: condensedSize)
                ?? NSFont.systemFont(ofSize: condensedSize, weight: .black)
            return font as CTFont
            #elseif canImport(UIKit)
            let baseDesc = UIFont.systemFont(ofSize: condensedSize, weight: .black).fontDescriptor
            let condensedDesc = baseDesc.addingAttributes([
                .traits: [
                    UIFontDescriptor.TraitKey.weight: UIFont.Weight.black.rawValue,
                    UIFontDescriptor.TraitKey.width: -0.25,
                ]
            ])
            return UIFont(descriptor: condensedDesc, size: condensedSize) as CTFont
            #endif
        }
        #if canImport(AppKit)
        return NSFont.systemFont(ofSize: fontSize, weight: .bold) as CTFont
        #elseif canImport(UIKit)
        return UIFont.systemFont(ofSize: fontSize, weight: .bold) as CTFont
        #endif
    }

    private static func makeLine(for string: String, ctFont: CTFont) -> CTLine {
        let attr = NSAttributedString(
            string: string,
            attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
                NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
            ]
        )
        return CTLineCreateWithAttributedString(attr)
    }

    private static func inkMetrics(for line: CTLine, strokePad: CGFloat) -> LineMetrics {
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let typWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        var bounds = CTLineGetImageBounds(line, nil)
        if bounds.isNull || bounds.width <= 0 {
            bounds = CGRect(
                x: 0,
                y: -max(descent, 1),
                width: max(typWidth, 1),
                height: max(ascent + descent, 1)
            )
        }
        let inkWidth = bounds.width + strokePad * 2
        return LineMetrics(
            ctLine: line,
            ascent: ascent,
            descent: descent,
            imageBounds: bounds,
            inkWidth: inkWidth
        )
    }

    private static func spaceSplitCandidates(for string: String) -> [(String, String)] {
        var pairs: [(String, String)] = []
        for idx in string.indices where string[idx] == " " {
            let left = String(string[..<idx]).trimmingCharacters(in: .whitespaces)
            let rightStart = string.index(after: idx)
            let right = String(string[rightStart...]).trimmingCharacters(in: .whitespaces)
            if !left.isEmpty && !right.isEmpty {
                pairs.append((left, right))
            }
        }
        return pairs
    }

    private static func bestTwoLineMetrics(
        for text: String,
        ctFont: CTFont,
        strokePad: CGFloat,
        maxWidth: CGFloat
    ) -> (LineMetrics, LineMetrics)? {
        let splits = spaceSplitCandidates(for: text)
        if !splits.isEmpty {
            var bestPair: (LineMetrics, LineMetrics)?
            var bestMaxWidth = CGFloat.infinity
            for (left, right) in splits {
                let m1 = inkMetrics(for: makeLine(for: left, ctFont: ctFont), strokePad: strokePad)
                let m2 = inkMetrics(for: makeLine(for: right, ctFont: ctFont), strokePad: strokePad)
                let widest = max(m1.inkWidth, m2.inkWidth)
                if widest < bestMaxWidth {
                    bestMaxWidth = widest
                    bestPair = (m1, m2)
                }
            }
            return bestPair
        }

        let attr = NSAttributedString(
            string: text,
            attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
                NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
            ]
        )
        let typesetter = CTTypesetterCreateWithAttributedString(attr)
        let breakCount = CTTypesetterSuggestLineBreak(typesetter, 0, Double(max(40, maxWidth - strokePad * 2)))
        guard breakCount > 0 && breakCount < text.utf16.count else {
            return nil
        }
        let nsText = text as NSString
        let left = nsText.substring(to: breakCount)
        let right = nsText.substring(from: breakCount)
        guard !left.isEmpty && !right.isEmpty else { return nil }
        return (
            inkMetrics(for: makeLine(for: left, ctFont: ctFont), strokePad: strokePad),
            inkMetrics(for: makeLine(for: right, ctFont: ctFont), strokePad: strokePad)
        )
    }

    private static func positionLines(
        lines: [LineMetrics],
        fontSize: CGFloat,
        strokeRadius: CGFloat,
        maxWidth: CGFloat,
        alignment: HorizontalAlignment,
        lineSpacing: CGFloat
    ) -> MeasuredLayout {
        func drawX(for m: LineMetrics) -> CGFloat {
            if alignment == .leading {
                return -m.imageBounds.minX + strokeRadius
            }
            return (maxWidth - m.inkWidth) / 2.0 - m.imageBounds.minX + strokeRadius
        }

        guard let first = lines.first else {
            return MeasuredLayout(fontSize: fontSize, strokeRadius: strokeRadius, lines: [], height: 0)
        }

        let top0 = max(first.ascent, first.imageBounds.maxY + strokeRadius)
        let bot0 = max(first.descent, -first.imageBounds.minY + strokeRadius)

        if lines.count == 1 {
            let positioned = PositionedLine(ctLine: first.ctLine, drawX: drawX(for: first), baselineY: top0)
            return MeasuredLayout(
                fontSize: fontSize,
                strokeRadius: strokeRadius,
                lines: [positioned],
                height: ceil(top0 + bot0)
            )
        }

        let second = lines[1]
        let bot1 = max(second.descent, -second.imageBounds.minY + strokeRadius)
        let lineAdvance = max(
            first.ascent + second.descent + lineSpacing,
            (top0 + bot0) * 0.72
        )
        let baseline1 = top0 + lineAdvance
        let totalHeight = ceil(baseline1 + bot1)

        return MeasuredLayout(
            fontSize: fontSize,
            strokeRadius: strokeRadius,
            lines: [
                PositionedLine(ctLine: first.ctLine, drawX: drawX(for: first), baselineY: top0),
                PositionedLine(ctLine: second.ctLine, drawX: drawX(for: second), baselineY: baseline1),
            ],
            height: totalHeight
        )
    }

    private static func measureLayout(
        text: String,
        spec: HeroFontSpec,
        baseFontSize: CGFloat,
        maxWidth: CGFloat,
        alignment: HorizontalAlignment
    ) -> MeasuredLayout {
        let baseEff = spec.effectiveSize(baseSize: baseFontSize)
        var scales: [CGFloat] = []
        var s: CGFloat = 1.0
        while s > spec.minimumScaleFactor + 0.001 {
            scales.append(s)
            s -= 0.04
        }
        scales.append(spec.minimumScaleFactor)

        var fallbackChoice: (scale: CGFloat, single: LineMetrics, twoLine: (LineMetrics, LineMetrics)?)?

        for scale in scales {
            let fontSize = (baseEff * scale).rounded()
            let strokePad = spec.usesGTAOutline ? max(2.2, fontSize * 0.042) : 0
            let ctFont = makeCTFont(spec: spec, fontSize: fontSize)

            let single = inkMetrics(for: makeLine(for: text, ctFont: ctFont), strokePad: strokePad)
            if single.inkWidth <= maxWidth {
                return positionLines(
                    lines: [single],
                    fontSize: fontSize,
                    strokeRadius: strokePad,
                    maxWidth: maxWidth,
                    alignment: alignment,
                    lineSpacing: spec.lineSpacing
                )
            }

            let twoLine = bestTwoLineMetrics(
                for: text,
                ctFont: ctFont,
                strokePad: strokePad,
                maxWidth: maxWidth
            )
            if let twoLine, max(twoLine.0.inkWidth, twoLine.1.inkWidth) <= maxWidth {
                return positionLines(
                    lines: [twoLine.0, twoLine.1],
                    fontSize: fontSize,
                    strokeRadius: strokePad,
                    maxWidth: maxWidth,
                    alignment: alignment,
                    lineSpacing: spec.lineSpacing
                )
            }

            fallbackChoice = (scale, single, twoLine)
        }

        // Guarantee visible ink fits inside maxWidth even for unusually long single tokens.
        let minScale = fallbackChoice?.scale ?? spec.minimumScaleFactor
        let minFontSize = (baseEff * minScale).rounded()
        let widestInk: CGFloat
        if let two = fallbackChoice?.twoLine {
            widestInk = max(two.0.inkWidth, two.1.inkWidth)
        } else {
            widestInk = fallbackChoice?.single.inkWidth ?? maxWidth
        }

        let shrinkFactor = min(1.0, (maxWidth - 2) / max(widestInk, 1))
        let finalSize = max(14, (minFontSize * shrinkFactor).rounded(.down))
        let strokePad = spec.usesGTAOutline ? max(2.2, finalSize * 0.042) : 0
        let finalFont = makeCTFont(spec: spec, fontSize: finalSize)

        let finalSingle = inkMetrics(for: makeLine(for: text, ctFont: finalFont), strokePad: strokePad)
        if finalSingle.inkWidth <= maxWidth {
            return positionLines(
                lines: [finalSingle],
                fontSize: finalSize,
                strokeRadius: strokePad,
                maxWidth: maxWidth,
                alignment: alignment,
                lineSpacing: spec.lineSpacing
            )
        }

        if let finalTwo = bestTwoLineMetrics(
            for: text,
            ctFont: finalFont,
            strokePad: strokePad,
            maxWidth: maxWidth
        ) {
            return positionLines(
                lines: [finalTwo.0, finalTwo.1],
                fontSize: finalSize,
                strokeRadius: strokePad,
                maxWidth: maxWidth,
                alignment: alignment,
                lineSpacing: spec.lineSpacing
            )
        }

        return positionLines(
            lines: [finalSingle],
            fontSize: finalSize,
            strokeRadius: strokePad,
            maxWidth: maxWidth,
            alignment: alignment,
            lineSpacing: spec.lineSpacing
        )
    }

    // MARK: - CoreGraphics Drawing

    private static func draw(
        layout: MeasuredLayout,
        spec: HeroFontSpec,
        shadowBleed: CGFloat,
        canvasSize: CGSize,
        in cg: CGContext
    ) {
        cg.saveGState()
        cg.translateBy(x: 0, y: canvasSize.height)
        cg.scaleBy(x: 1, y: -1)
        cg.textMatrix = .identity

        if spec.usesGTAOutline {
            cg.setShadow(offset: CGSize(width: 0, height: 4), blur: 14, color: CGColor(gray: 0, alpha: 0.62))
            cg.beginTransparencyLayer(auxiliaryInfo: nil)

            cg.setTextDrawingMode(.stroke)
            cg.setLineWidth(layout.strokeRadius * 2)
            cg.setLineJoin(.round)
            cg.setLineCap(.round)
            cg.setStrokeColor(CGColor(gray: 0, alpha: 1))
            for line in layout.lines {
                cg.textPosition = CGPoint(
                    x: shadowBleed + line.drawX,
                    y: canvasSize.height - shadowBleed - line.baselineY
                )
                CTLineDraw(line.ctLine, cg)
            }

            cg.setTextDrawingMode(.fill)
            cg.setFillColor(CGColor(gray: 1, alpha: 1))
            for line in layout.lines {
                cg.textPosition = CGPoint(
                    x: shadowBleed + line.drawX,
                    y: canvasSize.height - shadowBleed - line.baselineY
                )
                CTLineDraw(line.ctLine, cg)
            }

            cg.endTransparencyLayer()
        } else {
            cg.setShadow(offset: CGSize(width: 0, height: 4), blur: 14, color: CGColor(gray: 0, alpha: 0.58))
            cg.setTextDrawingMode(.fill)
            cg.setFillColor(CGColor(gray: 1, alpha: 1))
            for line in layout.lines {
                cg.textPosition = CGPoint(
                    x: shadowBleed + line.drawX,
                    y: canvasSize.height - shadowBleed - line.baselineY
                )
                CTLineDraw(line.ctLine, cg)
            }
        }

        cg.restoreGState()
    }
}
