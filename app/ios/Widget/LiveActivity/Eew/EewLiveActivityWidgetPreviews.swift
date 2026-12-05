import SwiftUI
import WidgetKit

// MARK: - Preview

struct EewLiveActivityWidget_Previews: PreviewProvider {
    static let attributes = EewLiveActivityAttributes(eventId: "20240101123456")

    static var previews: some View {
        // Lock Screen
        attributes
            .previewContext(.noto32, viewKind: .content)
            .previewDisplayName("Lock Screen - 警報")

        attributes
            .previewContext(.ibarakiForecast, viewKind: .content)
            .previewDisplayName("Lock Screen - 予報")

        attributes
            .previewContext(.notoFinal, viewKind: .content)
            .previewDisplayName("Lock Screen - 最終報")

        attributes
            .previewContext(.deepHypocenter, viewKind: .content)
            .previewDisplayName("Lock Screen - 深発(予想震度なし)")

        attributes
            .previewContext(.deepHypocenter, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 深発(予想震度なし)")

        attributes
            .previewContext(.deepHypocenter, viewKind: .dynamicIsland(.compact))
            .previewDisplayName("Compact - 深発(予想震度なし)")

        attributes
            .previewContext(.plum, viewKind: .content)
            .previewDisplayName("Lock Screen - PLUM法")

        attributes
            .previewContext(.levelMethod, viewKind: .content)
            .previewDisplayName("Lock Screen - レベル法")

        attributes
            .previewContext(.onePoint, viewKind: .content)
            .previewDisplayName("Lock Screen - 1点検知")

        attributes
            .previewContext(.canceled, viewKind: .content)
            .previewDisplayName("Lock Screen - 取消")

        attributes
            .previewContext(.canceledWithStaleValues, viewKind: .content)
            .previewDisplayName("Lock Screen - 取消(値が残存)")

        attributes
            .previewContext(.canceledWithStaleValues, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 取消(値が残存)")

        attributes
            .previewContext(.countingDown(), viewKind: .content)
            .previewDisplayName("Lock Screen - 到達カウントダウン")

        attributes
            .previewContext(
                .countingDown(secondsUntilArrival: -5),
                viewKind: .content
            )
            .previewDisplayName("Lock Screen - 到達済み")

        // Dynamic Island - Compact
        attributes
            .previewContext(.countingDown(), viewKind: .dynamicIsland(.compact))
            .previewDisplayName("Compact - 到達カウントダウン")

        attributes
            .previewContext(.noto32, viewKind: .dynamicIsland(.compact))
            .previewDisplayName("Compact - 警報")

        attributes
            .previewContext(.ibarakiForecast, viewKind: .dynamicIsland(.compact))
            .previewDisplayName("Compact - 予報")

        attributes
            .previewContext(.canceled, viewKind: .dynamicIsland(.compact))
            .previewDisplayName("Compact - 取消")

        // Dynamic Island - Expanded
        attributes
            .previewContext(.countingDown(), viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 到達カウントダウン")

        attributes
            .previewContext(.noto32, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 警報")

        attributes
            .previewContext(.ibarakiForecast, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 予報")

        attributes
            .previewContext(.notoFinal, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 最終報(到達予想なし)")

        attributes
            .previewContext(.plum, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - PLUM法")

        attributes
            .previewContext(.canceled, viewKind: .dynamicIsland(.expanded))
            .previewDisplayName("Expanded - 取消")

        // Dynamic Island - Minimal
        attributes
            .previewContext(.noto32, viewKind: .dynamicIsland(.minimal))
            .previewDisplayName("Minimal - 警報")

        attributes
            .previewContext(.ibarakiForecast, viewKind: .dynamicIsland(.minimal))
            .previewDisplayName("Minimal - 予報")
    }
}
