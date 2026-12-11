import Foundation
import SwiftUI

@MainActor
final class NotificationContentModel: ObservableObject {
    enum Detail: Equatable {
        case none
        case eew(EewReport)
        case earthquake(EarthquakeDetail)
    }

    @Published private(set) var payload: NotificationPayload?
    @Published private(set) var detail: Detail = .none
    @Published private(set) var clockOffset: TimeInterval = 0

    private let api: NotificationAPI
    private let deviceIdProvider: () -> String?
    private var realtime: RealtimeConnection?
    private var refreshTask: Task<Void, Never>?

    init(
        api: NotificationAPI = NotificationAPI(
            baseURL: ConfigReader.getAPIBaseURL(),
            session: NotificationAPI.makeSession()
        ),
        deviceIdProvider: @escaping () -> String? = DeviceCredential.deviceId
    ) {
        self.api = api
        self.deviceIdProvider = deviceIdProvider
    }

    func receive(_ payload: NotificationPayload) {
        if payload.eventId != self.payload?.eventId || payload.kind != self.payload?.kind {
            detail = .none
            clockOffset = 0
        }
        self.payload = payload
        if payload.kind == .eew {
            DispatchQueue.global(qos: .userInitiated).async { _ = TravelTimeTable.bundled }
        }
        refresh()
        startRealtimeIfNeeded()
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
        realtime?.stop()
        realtime = nil
    }

    private func refresh() {
        guard let payload, let eventId = payload.eventId, let kind = payload.kind else { return }
        refreshTask?.cancel()
        refreshTask = Task { [api] in
            switch kind {
            case .eew:
                guard let reports = try? await api.eewReports(eventId: eventId), !Task.isCancelled else {
                    return
                }
                if let step = payload.debugStep {
                    await replay(reports, from: step)
                } else if let report = reports.last {
                    apply(report)
                }
            case .earthquake:
                if let earthquake = try? await api.earthquake(eventId: eventId), !Task.isCancelled {
                    apply(earthquake)
                }
            }
        }
    }

    private func startRealtimeIfNeeded() {
        guard realtime == nil, payload?.eventId != nil, payload?.kind != nil, payload?.debugStep == nil,
              let deviceId = deviceIdProvider()
        else { return }
        let connection = RealtimeConnection(api: api, deviceId: deviceId) { [weak self] event in
            await self?.handle(event)
        }
        realtime = connection
        connection.start()
    }

    private func handle(_ event: RealtimeEvent) {
        switch event {
        case .ready:
            refresh()
        case .eew(let report):
            apply(report)
        case .earthquake(let earthquake):
            apply(earthquake)
        }
    }

    // デバッグ画面からの通知は過去の地震の報を順に再生する。円が動くよう、その報の発表時刻へ時計を合わせる。
    private func replay(_ reports: [EewReport], from step: NotificationPayload.DebugStep) async {
        guard !reports.isEmpty else { return }
        for index in step.index..<step.count {
            let ratio = step.count > 1 ? Double(index) / Double(step.count - 1) : 1
            let report = reports[Int((ratio * Double(reports.count - 1)).rounded())]
            if let reportDate = LiveActivityDate.parse(report.reportTime) {
                clockOffset = reportDate.timeIntervalSinceNow
            }
            detail = .eew(report)
            guard let interval = step.interval, interval > 0 else { return }
            try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            if Task.isCancelled { return }
        }
    }

    private func apply(_ report: EewReport) {
        guard payload?.kind == .eew, payload?.debugStep == nil,
              report.eventId == payload?.eventId
        else { return }
        if case .eew(let current) = detail, !report.isNewer(than: current) { return }
        detail = .eew(report)
    }

    private func apply(_ earthquake: EarthquakeDetail) {
        guard payload?.kind == .earthquake, earthquake.eventId == payload?.eventId else { return }
        detail = .earthquake(earthquake)
    }
}
