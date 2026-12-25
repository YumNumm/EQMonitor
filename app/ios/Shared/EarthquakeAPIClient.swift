//
//  EarthquakeAPIClient.swift
//  Widget
//
//  API v2 クライアント（EQMonitorAPI 生成コードを使用）
//

import Foundation
import EQMonitorAPI
import OpenAPIRuntime

// MARK: - API Error Types

enum APIError: Error, LocalizedError {
    case networkError(URLError)
    case serverError(Int)
    /// 通信・デコードのいずれとも判別できなかった失敗
    case unexpected

    /// ウィジェットに表示する文言。開発者向けの詳細は含めない。
    var errorDescription: String? {
        switch self {
        case .networkError(let error):
            return WidgetErrorMessage.network(error.code)
        case .serverError(let code):
            return WidgetErrorMessage.server(statusCode: code)
        case .unexpected:
            return WidgetErrorMessage.unknown
        }
    }

    /// 任意の Error を APIError へ正規化する。
    /// swift-openapi-runtime は transport の失敗を `ClientError` で包むため、
    /// 中の `URLError` を取り出して圏外・タイムアウトを判別できるようにする。
    static func from(_ error: Error) -> APIError {
        if let apiError = error as? APIError {
            return apiError
        }
        if let urlError = error as? URLError {
            return .networkError(urlError)
        }
        if let clientError = error as? ClientError,
           let urlError = clientError.underlyingError as? URLError {
            return .networkError(urlError)
        }
        return .unexpected
    }
}

// MARK: - User-Agent

// API のエッジは Flutter 本体と同じ形式の User-Agent だけを通す。
// URLSession 既定値は拡張ごとに実行ファイル名が変わり、AppIntentExtension は 403 になる。
enum APIUserAgent {
    static let current = make(
        bundle: hostAppBundle() ?? .main,
        processName: ProcessInfo.processInfo.processName
    )

    static func make(bundle: Bundle, processName: String) -> String {
        let version = normalizedVersion(
            bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        )
        let build = normalizedBuild(bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let osVersion = os.patchVersion == 0
            ? "\(os.majorVersion).\(os.minorVersion)"
            : "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        return "net.yumnumm.eqmonitor/\(version)+\(build) "
            + "(+https://github.com/YumNumm/EQMonitor) "
            + "(\(machine()); iOS \(osVersion); \(processName))"
    }

    // 拡張自身の MARKETING_VERSION は 1.0 のままなので、収容アプリの版を使う。
    private static func hostAppBundle() -> Bundle? {
        let url = Bundle.main.bundleURL
        guard url.pathExtension == "appex" else { return nil }
        return Bundle(url: url.deletingLastPathComponent().deletingLastPathComponent())
    }

    static func normalizedVersion(_ raw: String?) -> String {
        let parts = (raw ?? "").split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count), parts.allSatisfy(isDecimal) else { return "0.0.0" }
        return (parts.map(String.init) + Array(repeating: "0", count: 3 - parts.count))
            .joined(separator: ".")
    }

    static func normalizedBuild(_ raw: String?) -> String {
        guard let raw, isDecimal(Substring(raw)) else { return "0" }
        return raw
    }

    private static func isDecimal(_ value: Substring) -> Bool {
        !value.isEmpty && value.allSatisfy { $0.isASCII && $0.isNumber }
    }

    private static func machine() -> String {
        var info = utsname()
        uname(&info)
        return withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) { String(cString: $0) }
        }
    }
}

struct EarthquakeSearchFilter: Equatable, Sendable {
    var magnitudeGte: Double?
    var magnitudeLte: Double?
    var depthGte: Int?
    var depthLte: Int?
    var originDateGte: String?
    var originDateLte: String?
    var earthquakeType: Components.Schemas.EarthquakeType?

    static let none = Self()

    static func magnitudeText(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}

// MARK: - API Service

class EarthquakeAPIService {
    private let client: Client

    init(baseURL: URL, transport: any ClientTransport = EarthquakeAPIService.defaultTransport) {
        self.client = Client(
            serverURL: baseURL,
            configuration: Configuration(dateTranscoder: LenientISO8601DateTranscoder()),
            transport: transport
        )
    }

    // 拡張の実行時間は限られるため、URLSession 既定の 60 秒を待たずに失敗させる
    static let defaultTransport: URLSessionTransport = {
        let configuration = URLSessionConfiguration.default
        configuration.httpAdditionalHeaders = ["User-Agent": APIUserAgent.current]
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 20
        return URLSessionTransport(
            configuration: .init(session: URLSession(configuration: configuration))
        )
    }()

    func fetchEarthquake(eventID: String) async throws -> EarthquakeDisplayItem? {
        let response = try await client.getV2EarthquakeByEventId(path: .init(eventId: eventID))
        switch response {
        case .ok(let response):
            let item = try EarthquakeDisplayItem(from: response.body.json.earthquake)
            guard item.id == eventID else { throw APIError.unexpected }
            return item
        case .notFound: return nil
        case .badRequest: throw APIError.serverError(400)
        case .internalServerError: throw APIError.serverError(500)
        case .undocumented(let code, _): throw APIError.serverError(code)
        }
    }

    // MARK: - Fetch Earthquakes (全国)

    /// 地震情報一覧を取得
    /// - Parameters:
    ///   - limit: 取得件数（デフォルト10件）
    ///   - minIntensity: 最小震度（指定時は intensityGte で絞り込み）
    /// - Returns: Widget表示用の地震情報配列
    func fetchEarthquakes(
        limit: Int = 10,
        minIntensity: Components.Schemas.JmaIntensity? = nil,
        filter: EarthquakeSearchFilter = .none,
        normalOnly: Bool = false
    ) async throws -> [EarthquakeDisplayItem] {
        let response = try await client.getV2Earthquake(
            query: .init(
                limit: String(limit),
                magnitudeLte: filter.magnitudeLte.map(EarthquakeSearchFilter.magnitudeText),
                magnitudeGte: filter.magnitudeGte.map(EarthquakeSearchFilter.magnitudeText),
                depthLte: filter.depthLte.map(String.init),
                depthGte: filter.depthGte.map(String.init),
                intensityGte: minIntensity,
                originTimeGte: filter.originDateGte,
                originTimeLte: filter.originDateLte,
                statuses: normalOnly ? .init(value2: .NORMAL) : nil,
                earthquakeType: filter.earthquakeType
            )
        )
        switch response {
        case .ok(let okResponse):
            let body = try okResponse.body.json
            return body.items.map { EarthquakeDisplayItem(from: $0) }
        case .badRequest:
            throw APIError.serverError(400)
        case .internalServerError:
            throw APIError.serverError(500)
        case .undocumented(let statusCode, _):
            throw APIError.serverError(statusCode)
        }
    }

    // MARK: - Fetch Earthquakes by Region

    /// 地域別の地震情報を取得
    /// - Parameters:
    ///   - regionCode: 震度細分区域コード
    ///   - limit: 取得件数（デフォルト10件）
    ///   - minIntensity: 最小震度（指定時は intensityGte で絞り込み）
    /// - Returns: Widget表示用の地震情報配列
    func fetchEarthquakesByRegion(
        regionCode: String,
        limit: Int = 10,
        minIntensity: Components.Schemas.JmaIntensity? = nil,
        filter: EarthquakeSearchFilter = .none,
        normalOnly: Bool = false
    ) async throws -> [EarthquakeDisplayItem] {
        let response = try await client.getV2EarthquakeIntensityRegionByCode(
            path: .init(code: regionCode),
            query: .init(
                limit: String(limit),
                magnitudeLte: filter.magnitudeLte.map(EarthquakeSearchFilter.magnitudeText),
                magnitudeGte: filter.magnitudeGte.map(EarthquakeSearchFilter.magnitudeText),
                depthLte: filter.depthLte.map(String.init),
                depthGte: filter.depthGte.map(String.init),
                intensityGte: minIntensity,
                originTimeGte: filter.originDateGte,
                originTimeLte: filter.originDateLte,
                statuses: normalOnly ? .init(value2: .NORMAL) : nil,
                earthquakeType: filter.earthquakeType
            )
        )
        switch response {
        case .ok(let okResponse):
            let body = try okResponse.body.json
            return body.items.map { EarthquakeDisplayItem(from: $0) }
        case .badRequest:
            throw APIError.serverError(400)
        case .internalServerError:
            throw APIError.serverError(500)
        case .undocumented(let statusCode, _):
            throw APIError.serverError(statusCode)
        }
    }

    // MARK: - Fetch Earthquakes by Prefecture / City

    /// 都道府県別の地震情報を取得
    func fetchEarthquakesByPrefecture(
        prefectureCode: String,
        limit: Int = 10,
        minIntensity: Components.Schemas.JmaIntensity? = nil,
        filter: EarthquakeSearchFilter = .none,
        normalOnly: Bool = false
    ) async throws -> [EarthquakeDisplayItem] {
        let response = try await client.getV2EarthquakeIntensityPrefectureByCode(
            path: .init(code: prefectureCode),
            query: .init(
                limit: String(limit),
                magnitudeLte: filter.magnitudeLte.map(EarthquakeSearchFilter.magnitudeText),
                magnitudeGte: filter.magnitudeGte.map(EarthquakeSearchFilter.magnitudeText),
                depthLte: filter.depthLte.map(String.init),
                depthGte: filter.depthGte.map(String.init),
                intensityGte: minIntensity,
                originTimeGte: filter.originDateGte,
                originTimeLte: filter.originDateLte,
                statuses: normalOnly ? .init(value2: .NORMAL) : nil,
                earthquakeType: filter.earthquakeType
            )
        )
        switch response {
        case .ok(let okResponse):
            let body = try okResponse.body.json
            return body.items.map { EarthquakeDisplayItem(from: $0) }
        case .badRequest:
            throw APIError.serverError(400)
        case .internalServerError:
            throw APIError.serverError(500)
        case .undocumented(let statusCode, _):
            throw APIError.serverError(statusCode)
        }
    }

    /// 市区町村別の地震情報を取得
    func fetchEarthquakesByCity(
        cityCode: String,
        limit: Int = 10,
        minIntensity: Components.Schemas.JmaIntensity? = nil,
        filter: EarthquakeSearchFilter = .none,
        normalOnly: Bool = false
    ) async throws -> [EarthquakeDisplayItem] {
        let response = try await client.getV2EarthquakeIntensityCityByCode(
            path: .init(code: cityCode),
            query: .init(
                limit: String(limit),
                magnitudeLte: filter.magnitudeLte.map(EarthquakeSearchFilter.magnitudeText),
                magnitudeGte: filter.magnitudeGte.map(EarthquakeSearchFilter.magnitudeText),
                depthLte: filter.depthLte.map(String.init),
                depthGte: filter.depthGte.map(String.init),
                intensityGte: minIntensity,
                originTimeGte: filter.originDateGte,
                originTimeLte: filter.originDateLte,
                statuses: normalOnly ? .init(value2: .NORMAL) : nil,
                earthquakeType: filter.earthquakeType
            )
        )
        switch response {
        case .ok(let okResponse):
            let body = try okResponse.body.json
            return body.items.map { EarthquakeDisplayItem(from: $0) }
        case .badRequest:
            throw APIError.serverError(400)
        case .internalServerError:
            throw APIError.serverError(500)
        case .undocumented(let statusCode, _):
            throw APIError.serverError(statusCode)
        }
    }
}

// MARK: - Config Reader

/// xconfigから設定を読み込むヘルパー
class ConfigReader {
    /// 最終フォールバック用の本番 API ベース URL
    private static let fallbackBaseURL = URL(string: "https://v2.api.eqmonitor.app")!

    /// APIベースURLを取得
    /// 優先順位: App Groups UserDefaults → Info.plist (REST_API_URL) → ハードコードフォールバック
    static func getAPIBaseURL() -> URL {
        // Flutter アプリが App Groups UserDefaults に書き込んだ URL を優先する
        if let appGroupDefaults = UserDefaults(
            suiteName: WidgetRegionResolver.appGroupSuiteName
        ),
           let urlString = appGroupDefaults.string(forKey: "apiServerUrl"),
           let url = validBaseURL(from: urlString) {
            return url
        }
        if let urlString = Bundle.main.object(forInfoDictionaryKey: "REST_API_URL") as? String,
           let url = validBaseURL(from: urlString) {
            return url
        }
        return fallbackBaseURL
    }

    /// host が欠落した壊れた値（例: xcconfig の `//` 切り捨てで `https:` になったもの）を
    /// 弾き、scheme が http/https の完全な URL のみを受理する
    private static func validBaseURL(from string: String) -> URL? {
        guard !string.isEmpty,
              let url = URL(string: string),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = url.host,
              !host.isEmpty
        else {
            return nil
        }
        return url
    }
}

// MARK: - Shared Instance

extension EarthquakeAPIService {
    /// ベース URL ごとに使い回す共有インスタンス。
    ///
    /// `static let` で 1 度だけ生成すると、拡張プロセスが生きている間は App Group の
    /// `apiServerUrl` を読み直さない。アプリ側で API サーバを切り替えると
    /// `WidgetCenter.reloadAllTimelines()` は走るのに古い URL を叩き続けるため、
    /// URL が変わったときだけ Client を作り直す。
    static var shared: EarthquakeAPIService {
        cache.service(for: ConfigReader.getAPIBaseURL())
    }

    private static let cache = ServiceCache()

    /// ベース URL をキーにした 1 件キャッシュ。TimelineProvider は並行して呼ばれうるため
    /// ロックで保護する。
    private final class ServiceCache: @unchecked Sendable {
        private let lock = NSLock()
        private var entry: (baseURL: URL, service: EarthquakeAPIService)?

        func service(for baseURL: URL) -> EarthquakeAPIService {
            lock.lock()
            defer { lock.unlock() }
            if let entry, entry.baseURL == baseURL {
                return entry.service
            }
            let service = EarthquakeAPIService(baseURL: baseURL)
            entry = (baseURL: baseURL, service: service)
            return service
        }
    }
}
