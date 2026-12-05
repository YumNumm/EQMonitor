import SwiftUI
import UIKit

enum EarthquakeSummaryStyle {
    static let surface = Color(rgb: 0x171E26)
    static let onSurface = Color(rgb: 0xF3F6FA)
    static let onSurfaceVariant = Color(rgb: 0xC4CCD7)
    static let cardTintOpacity = 0.3
    static let cornerRadius: CGFloat = 16
    static let iconSize: CGFloat = 60
    static let labelOpacity = 0.8

    static let metricsSize: CGFloat = 28

    static func name(_ size: CGFloat) -> Font {
        AppFonts.flex(size: size, weight: .heavy)
    }

    static func label(_ size: CGFloat) -> Font {
        AppFonts.flex(size: size, weight: .medium)
    }
}

struct EarthquakeSummaryView: View {
    let earthquake: EarthquakeDetail

    var body: some View {
        let intensity = earthquake.intensity?.maxIntensity.flatMap(IntensityValue.init(rawValue:))
        HStack(spacing: 4) {
            if let intensity {
                VStack(spacing: 4) {
                    Text("最大震度")
                        .font(AppFonts.flex(size: 14, weight: .bold))
                        .foregroundStyle(EarthquakeSummaryStyle.onSurfaceVariant)
                    EarthquakeIntensityIcon(intensity: intensity)
                }
            }
            EarthquakeSummaryBody(earthquake: earthquake)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background {
            let shape = RoundedRectangle(
                cornerRadius: EarthquakeSummaryStyle.cornerRadius,
                style: .continuous
            )
            shape.fill(EarthquakeSummaryStyle.surface)
            if let intensity {
                shape.fill(intensity.backgroundColor.opacity(EarthquakeSummaryStyle.cardTintOpacity))
            }
        }
    }
}

struct EarthquakeIntensityIcon: View {
    let intensity: IntensityValue
    var size: CGFloat = EarthquakeSummaryStyle.iconSize

    var body: some View {
        let parts = intensity.formattedParts
        let scale = Self.scale(size: size, main: parts.main, sub: parts.sub)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(parts.main)
                .font(AppFonts.code(size: 100 * scale, weight: .bold))
            if let sub = parts.sub {
                Text(sub)
                    .font(AppFonts.code(size: 50 * scale, weight: .bold))
            }
        }
        .lineLimit(1)
        .fixedSize()
        .foregroundStyle(intensity.textColor)
        .frame(width: size, height: size)
        .background(
            RoundedRectangle(cornerRadius: size / 4).fill(intensity.backgroundColor)
        )
    }

    // Flutter の JmaIntensityIcon は 100pt の文字を FittedBox(scaleDown) で枠に収める。
    private static func scale(size: CGFloat, main: String, sub: String?) -> CGFloat {
        AppFonts.registerIfNeeded()
        let mainFont = UIFont(
            descriptor: UIFontDescriptor(fontAttributes: [.family: "Google Sans Code"]),
            size: 100
        )
        let subFont = mainFont.withSize(50)
        let width = (main as NSString).size(withAttributes: [.font: mainFont]).width
            + ((sub ?? "") as NSString).size(withAttributes: [.font: subFont]).width
        return min(1, size / mainFont.lineHeight, size / max(width, 1))
    }
}

private struct EarthquakeSummaryBody: View {
    let earthquake: EarthquakeDetail

    var body: some View {
        let hypocenter = earthquake.hypocenter
        let magnitude = Self.magnitude(hypocenter?.magnitude)
        let depth = Self.depth(hypocenter?.depth)
        let hasIntensityDetails = !(earthquake.intensity?.intensityTree ?? []).isEmpty
        let isOverseas = earthquake.earthquakeType == "DISTANT" || earthquake.earthquakeType == "VOLCANO"
        VStack(spacing: 0) {
            if isOverseas {
                if magnitude.isKnown || depth.isKnown {
                    metrics(magnitude: magnitude, depth: depth)
                }
                hypocenterText(label: earthquake.earthquakeType == "VOLCANO" ? "発生場所" : "震源地")
            } else if hypocenter == nil {
                unknownText(label: "震源要素", value: hasIntensityDetails ? "不明" : "調査中")
            } else if !magnitude.isKnown, !depth.isKnown {
                unknownText(label: "M・深さ", value: hasIntensityDetails ? "不明" : "調査中")
                hypocenterText(label: "震源地")
            } else {
                metrics(magnitude: magnitude, depth: depth)
                hypocenterText(label: "震源地")
            }
            if earthquake.earthquakeType == "VOLCANO" {
                Text("大規模な火山の噴火")
                    .font(AppFonts.flex(size: 14))
                    .foregroundStyle(EarthquakeSummaryStyle.onSurfaceVariant)
            }
            if let time = timeText {
                Text(time)
                    .font(AppFonts.code(size: 12, weight: .medium))
                    .foregroundStyle(EarthquakeSummaryStyle.onSurfaceVariant)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.6)
    }

    private struct Quantity {
        let text: String
        let isKnown: Bool
        var depthValue: Double?
    }

    private static func magnitude(_ value: EarthquakeDetail.Quantity?) -> Quantity {
        switch (value?.type, value?.value) {
        case ("NORMAL", let number?):
            return Quantity(text: String(format: "%.1f", number), isKnown: true)
        case ("OVER_M8", _):
            return Quantity(text: "8+", isKnown: true)
        case (nil, _):
            return Quantity(text: "調査中", isKnown: false)
        default:
            return Quantity(text: "不明", isKnown: false)
        }
    }

    private static func depth(_ value: EarthquakeDetail.Quantity?) -> Quantity {
        switch (value?.type, value?.value) {
        case ("SHALLOW", _):
            return Quantity(text: "ごく浅い", isKnown: true, depthValue: 0)
        case ("NORMAL", let number?):
            return Quantity(text: String(Int(number)), isKnown: true, depthValue: number)
        case ("OVER_700", _):
            return Quantity(text: "700", isKnown: true, depthValue: 700)
        default:
            return Quantity(text: "調査中", isKnown: false)
        }
    }

    private func metrics(magnitude: Quantity, depth: Quantity) -> some View {
        SourceMetricsView(
            magnitude: magnitude.isKnown ? magnitude.text : nil,
            depth: depth.depthValue,
            size: EarthquakeSummaryStyle.metricsSize
        )
    }

    private func label(_ text: String, size: CGFloat, color: Color = EarthquakeSummaryStyle.onSurface) -> Text {
        Text(text)
            .font(EarthquakeSummaryStyle.label(size))
            .foregroundColor(color.opacity(EarthquakeSummaryStyle.labelOpacity))
    }

    private func name(_ text: String, size: CGFloat) -> Text {
        Text(PlaceName.halfWidth(text))
            .font(EarthquakeSummaryStyle.name(size))
            .foregroundColor(EarthquakeSummaryStyle.onSurface)
    }

    private func hypocenterText(label title: String) -> some View {
        let hypocenter = earthquake.hypocenter
        let detail = hypocenter?.detailed?.name?.replacingOccurrences(of: "、", with: " ")
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            label(title, size: 13, color: EarthquakeSummaryStyle.onSurfaceVariant)
            if let detail {
                Text("\(name(hypocenter?.name ?? "不明", size: 24)) \n\(name("(\(detail))", size: 18))")
            } else {
                name(hypocenter?.name ?? "不明", size: 24)
            }
        }
    }

    private func unknownText(label title: String, value text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            label(title, size: 16)
            Text(text)
                .font(AppFonts.flex(size: 22, weight: .bold))
                .foregroundStyle(EarthquakeSummaryStyle.onSurface)
        }
    }

    private var timeText: String? {
        if let date = LiveActivityDate.parse(earthquake.originTime) {
            return "発生時刻: \(JSTDateFormat.yearMonthDayTime(date))頃"
        }
        if let date = LiveActivityDate.parse(earthquake.arrivalTime) {
            return "検知時刻: \(JSTDateFormat.yearMonthDayTime(date))頃"
        }
        return nil
    }
}
