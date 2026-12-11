import SwiftUI

/// Lock Screen のヘッダー用。アプリの EEW カードと同じく、MAX の下に震度色のバッジを置く。
/// 未発表でもMAXと「-」を残す。
@available(iOS 16.1, *)
struct EewMaximumIntensityBadge: View {
    let intensity: IntensityValue?
    let size: CGFloat

    var body: some View {
        let appearance = IntensityBadgeAppearance(intensity: intensity)
        VStack(alignment: .center, spacing: 1) {
            Text("MAX")
                .font(AppFonts.code(size: size * 0.25, weight: .heavy))
                .foregroundStyle(.white)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(appearance.main)
                    .font(AppFonts.code(size: size * 0.76, weight: .heavy))
                if let sub = appearance.sub {
                    Text(appFlex: sub, size: size * 0.36, weight: .heavy)
                }
            }
            .foregroundStyle(appearance.textColor)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, size * 0.08)
            .frame(minWidth: size, minHeight: size)
            .background {
                RoundedRectangle(cornerRadius: size * 0.2).fill(appearance.backgroundColor)
            }
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("最大予想震度 \(intensity?.displayString ?? "未発表")")
    }
}

/// Dynamic Island とスモール表示用。色付きの現在地バッジと並ぶため塗りを付けない。未発表でもMAXと「-」を残す。
@available(iOS 16.1, *)
struct EewMaximumIntensityView: View {
    let intensity: IntensityValue?
    let size: CGFloat
    var inlineMaximumLabel = false

    var body: some View {
        let appearance = IntensityBadgeAppearance(intensity: intensity)
        Group {
            if let sub = appearance.sub {
                HStack(alignment: .bottom, spacing: 0) {
                    Text(appearance.main)
                        .font(AppFonts.code(size: size, weight: .heavy))
                    VStack(alignment: .leading, spacing: 0) {
                        Text("MAX")
                            .font(AppFonts.code(size: max(7, size * 0.28), weight: .heavy))
                        Text(appFlex: sub, size: size * 0.45, weight: .heavy)
                    }
                    .padding(.bottom, size * 0.12)
                }
            } else if inlineMaximumLabel {
                HStack(alignment: .top, spacing: 0) {
                    Text(appearance.main)
                        .font(AppFonts.code(size: size, weight: .heavy))
                    Text("MAX")
                        .font(AppFonts.code(size: max(7, size * 0.28), weight: .heavy))
                        .padding(.top, size * 0.18)
                }
            } else {
                VStack(alignment: .center, spacing: -size * 0.12) {
                    Text("MAX")
                        .font(AppFonts.code(size: max(7, size * 0.28), weight: .heavy))
                    Text(appearance.main)
                        .font(AppFonts.code(size: size, weight: .heavy))
                }
            }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("最大予想震度 \(intensity?.displayString ?? "未発表")")
    }
}

@available(iOS 16.1, *)
struct EewLocalIntensityView: View {
    let intensity: IntensityValue
    let size: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Text(intensity.mainNumber)
                .font(AppFonts.code(size: size * 0.76, weight: .heavy))
            if let sub = intensity.subText {
                Text(appFlex: sub, size: size * 0.36, weight: .heavy)
            }
        }
        .foregroundStyle(intensity.textColor)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, size * 0.08)
        .frame(minWidth: size, minHeight: size)
        .background {
            RoundedRectangle(cornerRadius: size * 0.2).fill(intensity.backgroundColor)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("現在地の予想震度 \(intensity.displayString)")
    }
}
