#if !IS_PRODUCTION
import AppIntents
import Foundation

/// Control CenterはSnippetを表示できないため、アプリ本体で履歴画面を開く。
/// このIntentはRunnerとWidgetExtensionの両方に含める。
@available(iOS 18.0, *)
struct OpenEarthquakeHistoryIntent: OpenIntent {
    static let title: LocalizedStringResource = "EQMonitor の画面を開く"
    static let description = IntentDescription("地震履歴・地震の検索・強震モニタのいずれかの画面を EQMonitor で開きます。")
    @available(iOS 26.0, *)
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "画面", default: .earthquakeHistory)
    var target: EarthquakeHistoryDestination

    @Dependency var navigation: EarthquakeHistoryNavigation

    init() {}

    init(target: EarthquakeHistoryDestination) {
        self.target = target
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await navigation.open(target)
        return .result()
    }
}

@available(iOS 26.0, *)
struct OpenEarthquakeDetailsIntent: AppIntent {
    static let title: LocalizedStringResource = "地震の詳細を開く"
    static let supportedModes: IntentModes = .foreground
    static let isDiscoverable = false

    @Parameter(title: "地震 ID")
    var eventID: String

    @Dependency var navigation: EarthquakeHistoryNavigation

    init() {}

    init(eventID: String) {
        self.eventID = eventID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let url = EarthquakeDetailURL.make(eventId: eventID),
              await navigation.openURL(url) else {
            throw EarthquakeHistoryNavigationError.cannotOpenDetails
        }
        return .result()
    }
}

enum EarthquakeHistoryDestination: String, AppEnum {
    case earthquakeHistory
    case earthquakeSearch
    case kyoshinMonitor
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "EQMonitor の画面"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .earthquakeHistory: "地震履歴",
        .earthquakeSearch: "地震の検索",
        .kyoshinMonitor: "強震モニタ",
    ]

    var url: URL? {
        switch self {
        case .earthquakeHistory: URL(string: "eqmonitor:///earthquake-history")
        case .earthquakeSearch: URL(string: "eqmonitor:///earthquake-history/search")
        case .kyoshinMonitor: URL(string: "eqmonitor:///")
        }
    }
}

/// UIApplicationへのアクセスはRunnerから注入し、Widget側では呼ばない。
struct EarthquakeHistoryNavigation: Sendable {
    let openURL: @MainActor @Sendable (URL) async -> Bool

    @MainActor
    func open(_ destination: EarthquakeHistoryDestination = .earthquakeHistory) async throws {
        guard let url = destination.url,
              await openURL(url) else {
            throw EarthquakeHistoryNavigationError.cannotOpen
        }
    }
}

enum EarthquakeHistoryNavigationError: Error, Equatable, CustomLocalizedStringResourceConvertible {
    case cannotOpen
    case cannotOpenDetails
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .cannotOpen:
            "画面を開けませんでした。EQMonitor を起動して、もう一度お試しください。"
        case .cannotOpenDetails:
            "地震の詳細を開けませんでした。EQMonitor を起動して、もう一度お試しください。"
        }
    }
}

#endif
