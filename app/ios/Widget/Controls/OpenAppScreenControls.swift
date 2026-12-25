#if !IS_PRODUCTION
import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 18.0, *)
struct OpenKyoshinMonitorControl: ControlWidget {
    static let kind = "net.yumnumm.eqmonitor.control.open-kyoshin-monitor"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenEarthquakeHistoryIntent(target: .kyoshinMonitor)) {
                Label("強震モニタ", systemImage: "dot.radiowaves.left.and.right")
            }
        }
        .displayName("強震モニタを開く")
        .description("EQMonitor の強震モニタを開きます")
    }
}

@available(iOS 18.0, *)
struct SearchEarthquakesControl: ControlWidget {
    static let kind = "net.yumnumm.eqmonitor.control.search-earthquakes"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenEarthquakeHistoryIntent(target: .earthquakeSearch)) {
                Label("地震を検索", systemImage: "magnifyingglass")
            }
        }
        .displayName("地震を検索")
        .description("EQMonitor で地域名から地震を検索します")
    }
}

#endif
