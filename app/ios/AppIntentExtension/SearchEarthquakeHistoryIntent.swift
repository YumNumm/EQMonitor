#if !IS_PRODUCTION
import AppIntents
import EQMonitorAPI
import Foundation

@available(iOS 26.0, *)
struct SearchEarthquakeHistoryIntent: AppIntent {
    static let title: LocalizedStringResource = "条件を指定して地震を検索"
    static let description = IntentDescription(
        "震度・マグニチュード・深さ・期間・地震の種類を指定して過去の地震を検索し、カードで表示します。地域指定は EQMonitor Pro の機能です。",
        searchKeywords: ["地震", "検索", "震度", "マグニチュード", "履歴"]
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "対象地域", description: "都道府県または市区町村。未指定の場合は全国。指定には EQMonitor Pro が必要です。")
    var region: RegionEntity?

    @Parameter(title: "最小震度", description: "この震度以上を観測した地震。地域を指定した場合はその地域で観測した震度。")
    var minIntensity: MinIntensityOption?

    @Parameter(title: "最小マグニチュード", description: "この値以上のマグニチュードの地震。")
    var minMagnitude: Double?

    @Parameter(title: "最大マグニチュード", description: "この値以下のマグニチュードの地震。")
    var maxMagnitude: Double?

    @Parameter(title: "最小の深さ（km）", description: "震源の深さがこの値以上の地震。")
    var minDepth: Int?

    @Parameter(title: "最大の深さ（km）", description: "震源の深さがこの値以下の地震。")
    var maxDepth: Int?

    @Parameter(title: "開始日", description: "この日以降に発生した地震。", kind: .date)
    var startDate: Date?

    @Parameter(title: "終了日", description: "この日以前に発生した地震。", kind: .date)
    var endDate: Date?

    @Parameter(title: "地震の種類", description: "通常の地震、遠地地震、火山噴火のいずれか。")
    var earthquakeType: EarthquakeTypeOption?

    @Parameter(title: "表示件数", default: 5, controlStyle: .stepper, inclusiveRange: (1, 10))
    var limit: Int

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$region)の地震を検索") {
            \.$minIntensity
            \.$minMagnitude
            \.$maxMagnitude
            \.$minDepth
            \.$maxDepth
            \.$startDate
            \.$endDate
            \.$earthquakeType
            \.$limit
        }
    }

    func perform() async throws
        -> some IntentResult & ReturnsValue<[EarthquakeEntity]> & ProvidesDialog & ShowsSnippetIntent {
        try await execute(service: .shared, index: EarthquakeSpotlightIndexer.index)
    }

    func execute(
        service: EarthquakeAPIService, snapshotID: String = UUID().uuidString,
        index: ([EarthquakeDisplayItem]) async -> Void = { _ in }
    ) async throws -> some IntentResult & ReturnsValue<[EarthquakeEntity]> & ProvidesDialog & ShowsSnippetIntent {
        let condition = try EarthquakeSearchCondition(
            minMagnitude: minMagnitude, maxMagnitude: maxMagnitude,
            minDepth: minDepth, maxDepth: maxDepth,
            startDate: startDate, endDate: endDate,
            earthquakeType: earthquakeType
        )
        let request = try EarthquakeIntentRequest.current(regionID: region?.id, limit: limit)
        let items = try await EarthquakeFetcher.fetch(
            plan: request.plan, limit: limit,
            minIntensity: minIntensity?.apiValue, filter: condition.filter, service: service
        )
        let summary = EarthquakeIntentDialog.summary(
            items: items, area: request.area, isRegional: region != nil
        )
        let savedSnapshotID = await EarthquakeSnippetStore.shared.save(.init(
            request: request, items: items, fetchedAt: Date(), wasRefreshed: false,
            minIntensity: minIntensity, filter: condition.filter, conditionSummary: condition.summary), id: snapshotID)
        await index(items)
        return .result(
            value: items.map(EarthquakeEntity.init),
            dialog: IntentDialog(full: "\(summary)", supporting: "条件に合う地震情報を\(items.count)件取得しました。"),
            snippetIntent: EarthquakeSnippetIntent(
                regionID: region?.id, minIntensity: minIntensity,
                limit: limit, snapshotID: savedSnapshotID
            )
        )
    }
}

enum EarthquakeTypeOption: String, AppEnum {
    case normal = "NORMAL"
    case distant = "DISTANT"
    case volcano = "VOLCANO"

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "地震の種類"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .normal: "通常の地震",
        .distant: "遠地地震",
        .volcano: "火山噴火",
    ]

    var apiValue: Components.Schemas.EarthquakeType {
        switch self {
        case .normal: .NORMAL
        case .distant: .DISTANT
        case .volcano: .VOLCANO
        }
    }
}

struct EarthquakeSearchCondition: Equatable, Sendable {
    let filter: EarthquakeSearchFilter
    let summary: String

    init(
        minMagnitude: Double?, maxMagnitude: Double?,
        minDepth: Int?, maxDepth: Int?,
        startDate: Date?, endDate: Date?,
        earthquakeType: EarthquakeTypeOption?
    ) throws {
        for value in [minMagnitude, maxMagnitude].compactMap({ $0 }) where !(0...20).contains(value) {
            throw EQIntentError.invalidCondition("マグニチュードは0から20の範囲で指定してください。")
        }
        for value in [minDepth, maxDepth].compactMap({ $0 }) where !(0...2000).contains(value) {
            throw EQIntentError.invalidCondition("深さは0kmから2000kmの範囲で指定してください。")
        }
        if let minMagnitude, let maxMagnitude, minMagnitude > maxMagnitude {
            throw EQIntentError.invalidCondition("最小マグニチュードが最大マグニチュードを超えています。")
        }
        if let minDepth, let maxDepth, minDepth > maxDepth {
            throw EQIntentError.invalidCondition("最小の深さが最大の深さを超えています。")
        }
        let start = startDate.map(Self.dateText)
        let end = endDate.map(Self.dateText)
        if let start, let end, start > end {
            throw EQIntentError.invalidCondition("開始日が終了日より後になっています。")
        }
        filter = EarthquakeSearchFilter(
            magnitudeGte: minMagnitude, magnitudeLte: maxMagnitude,
            depthGte: minDepth, depthLte: maxDepth,
            originDateGte: start, originDateLte: end,
            earthquakeType: earthquakeType?.apiValue
        )
        var parts: [String] = []
        switch (minMagnitude, maxMagnitude) {
        case let (min?, max?):
            parts.append("M\(EarthquakeSearchFilter.magnitudeText(min))〜\(EarthquakeSearchFilter.magnitudeText(max))")
        case let (min?, nil): parts.append("M\(EarthquakeSearchFilter.magnitudeText(min))以上")
        case let (nil, max?): parts.append("M\(EarthquakeSearchFilter.magnitudeText(max))以下")
        case (nil, nil): break
        }
        switch (minDepth, maxDepth) {
        case let (min?, max?): parts.append("深さ\(min)〜\(max)km")
        case let (min?, nil): parts.append("深さ\(min)km以上")
        case let (nil, max?): parts.append("深さ\(max)km以下")
        case (nil, nil): break
        }
        switch (start, end) {
        case let (start?, end?): parts.append("\(start)〜\(end)")
        case let (start?, nil): parts.append("\(start)以降")
        case let (nil, end?): parts.append("\(end)以前")
        case (nil, nil): break
        }
        if let earthquakeType, let title = EarthquakeTypeOption.caseDisplayRepresentations[earthquakeType]?.title {
            parts.append(String(localized: title))
        }
        summary = parts.joined(separator: "、")
    }

    static func dateText(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0, components.month ?? 0, components.day ?? 0
        )
    }
}

#endif
