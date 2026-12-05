import Foundation

enum RealtimeEvent: Equatable {
    case ready
    case eew(EewReport)
    case earthquake(EarthquakeDetail)
}

struct RealtimeFrame: Decodable {
    enum Kind: Equatable {
        case ready
        case ping
        case other
        case event(RealtimeEvent)
    }

    let kind: Kind

    private enum CodingKeys: String, CodingKey {
        case type
        case data
        case pingId
    }

    private enum DataKeys: String, CodingKey {
        case type
        case operation
        case record
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(String.self, forKey: .type) {
        case "ready":
            kind = .ready
        case "ping":
            kind = .ping
        case "realtime":
            let data = try container.nestedContainer(keyedBy: DataKeys.self, forKey: .data)
            let type = try data.decode(String.self, forKey: .type)
            let operation = try data.decode(String.self, forKey: .operation)
            switch (type, operation) {
            case ("eew", "upsert"):
                kind = .event(.eew(try data.decode(EewReport.self, forKey: .record)))
            case ("earthquake", "upsert"):
                kind = .event(.earthquake(try data.decode(EarthquakeDetail.self, forKey: .record)))
            default:
                kind = .other
            }
        default:
            kind = .other
        }
    }
}

final class RealtimeConnection: @unchecked Sendable {
    // Durable Objects の自動応答は文字列全体に一致するため、順序・空白も固定。
    static let heartbeatMessage = #"{"type":"ping","pingId":"heartbeat"}"#
    static let pongMessage = #"{"type":"pong"}"#
    private static let heartbeatInterval: UInt64 = 15_000_000_000
    private static let silenceTimeout: TimeInterval = 30

    private let api: NotificationAPI
    private let deviceId: String
    private let onEvent: @Sendable (RealtimeEvent) async -> Void
    private var task: Task<Void, Never>?

    init(
        api: NotificationAPI,
        deviceId: String,
        onEvent: @escaping @Sendable (RealtimeEvent) async -> Void
    ) {
        self.api = api
        self.deviceId = deviceId
        self.onEvent = onEvent
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in
            var retryDelaySeconds: UInt64 = 1
            while !Task.isCancelled {
                guard let self else { return }
                if await self.runOnce() {
                    retryDelaySeconds = 1
                }
                try? await Task.sleep(nanoseconds: retryDelaySeconds * 1_000_000_000)
                retryDelaySeconds = min(retryDelaySeconds * 2, 60)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func runOnce() async -> Bool {
        guard let url = try? await api.realtimeTicket(deviceId: deviceId) else { return false }
        let socket = api.session.webSocketTask(with: url)
        socket.resume()
        defer { socket.cancel(with: .goingAway, reason: nil) }

        let lastReceived = LastReceived()
        let heartbeat = Task {
            while !Task.isCancelled {
                try? await socket.send(.string(Self.heartbeatMessage))
                try? await Task.sleep(nanoseconds: Self.heartbeatInterval)
                if await lastReceived.elapsed() > Self.silenceTimeout {
                    socket.cancel(with: .goingAway, reason: nil)
                    return
                }
            }
        }
        defer { heartbeat.cancel() }

        var didConnect = false
        while !Task.isCancelled {
            guard let message = try? await socket.receive() else { return didConnect }
            didConnect = true
            await lastReceived.touch()
            guard case .string(let text) = message,
                  let frame = try? NotificationJSON.decoder().decode(
                      RealtimeFrame.self,
                      from: Data(text.utf8)
                  )
            else { continue }
            switch frame.kind {
            case .ping:
                try? await socket.send(.string(Self.pongMessage))
            case .ready:
                await onEvent(.ready)
            case .event(let event):
                await onEvent(event)
            case .other:
                break
            }
        }
        return didConnect
    }
}

private actor LastReceived {
    private var date = Date()

    func touch() {
        date = Date()
    }

    func elapsed() -> TimeInterval {
        Date().timeIntervalSince(date)
    }
}
