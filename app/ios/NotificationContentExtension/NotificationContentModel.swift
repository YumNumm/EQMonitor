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
        }
        self.payload = payload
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
                if let report = try? await api.latestEewReport(eventId: eventId), !Task.isCancelled {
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
        guard realtime == nil, payload?.eventId != nil, payload?.kind != nil,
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

    private func apply(_ report: EewReport) {
        guard payload?.kind == .eew, report.eventId == payload?.eventId else { return }
        if case .eew(let current) = detail, !report.isNewer(than: current) { return }
        detail = .eew(report)
    }

    private func apply(_ earthquake: EarthquakeDetail) {
        guard payload?.kind == .earthquake, earthquake.eventId == payload?.eventId else { return }
        detail = .earthquake(earthquake)
    }
}
