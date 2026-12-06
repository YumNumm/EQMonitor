import SwiftUI

/// 低精度時にM・深さを出さない既存方針を、ロック画面とExpandedで共有する。
@available(iOS 16.1, *)
struct EewSourceMetricsView: View {
    let state: EewContentState
    var vertical: Bool = false
    var size: CGFloat = 77.23 / 3

    var body: some View {
        if state.display.isLowAccuracyDetection {
            Text(state.isPlum == true ? "PLUM 法" : state.isLevel == true ? "レベル法" : "低精度")
                .font(.system(size: 12, weight: .bold))
                .fixedSize()
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .overlay(ContainerRelativeShape().strokeBorder(.white.opacity(0.5)))
                .padding(4)
        } else {
            SourceMetricsView(
                magnitude: state.magnitude.map { String(format: "%.1f", $0) },
                depth: state.depth, vertical: vertical, size: size
            )
        }
    }
}

@available(iOS 16.1, *)
struct SourceMetricsView: View {
    var magnitude: String?
    var depth: Double?
    var vertical = false
    var size: CGFloat = 77.23 / 3

    var body: some View {
        let labelSize = max(8, size * 0.44)
        let labelFont = AppFonts.flex(size: labelSize, weight: .medium)
        let valueFont = AppFonts.code(size: size, weight: .bold)
        // 等幅フォントの小数点は1文字分の幅を取るため、小数点の前後だけを詰める。
        // 数値全体へ tracking を掛けると、縮小時に数字同士が重なり小数点が隠れる。
        let pointKerning = size * -0.14
        let magnitudeText = magnitude.map { value -> Text in
            let parts = value.split(separator: ".", maxSplits: 1).map(String.init)
            guard parts.count == 2 else {
                return Text("\(Text("M").font(labelFont))\(Text(value).font(valueFont))")
            }
            return Text(
                "\(Text("M").font(labelFont))\(Text(parts[0]).font(valueFont).kerning(pointKerning))\(Text(".").font(valueFont).kerning(pointKerning))\(Text(parts[1]).font(valueFont))"
            )
        }
        let depthText = depth.map {
            if $0 == 0 {
                return Text("\(Text(appFlex: "深さ ", size: labelSize, weight: .medium))\(Text(appFlex: "ごく浅い", size: size, weight: .bold))")
            } else {
                return Text("\(Text(appFlex: "深さ ", size: labelSize, weight: .medium))\(Text(String(Int($0))).font(valueFont))\(Text(appFlex: $0 == 700 ? "km 以上" : "km", size: labelSize, weight: .medium))")
            }
        }
        Group {
            if vertical {
                // 縦積みは右端を揃える（中央揃えだと M と深さの行がずれて見える）
                VStack(alignment: .trailing, spacing: 0) {
                    magnitudeText
                    depthText
                }
            } else if let magnitudeText, let depthText {
                // 一つの Text として縮小し、Mだけが省略されたり深さに重ならないようにする。
                Text("\(magnitudeText)  \(depthText)")
            } else {
                magnitudeText
                depthText
            }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
}
