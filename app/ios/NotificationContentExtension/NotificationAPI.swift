import Foundation

struct RealtimeTicket: Decodable {
    let url: String
}

struct NotificationAPI {
    let baseURL: URL
    let session: URLSession

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpAdditionalHeaders = [
            "User-Agent": APIUserAgent.current,
            "x-eqmonitor-platform": "ios",
        ]
        configuration.timeoutIntervalForRequest = 10
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }

    func latestEewReport(eventId: String) async throws -> EewReport? {
        guard let data = try await get(path: "v2/eew/\(eventId)") else { return nil }
        let response = try NotificationJSON.decoder().decode(EewListResponse.self, from: data)
        return response.items.max { $1.isNewer(than: $0) }
    }

    func earthquake(eventId: String) async throws -> EarthquakeDetail? {
        guard let data = try await get(path: "v2/earthquake/\(eventId)") else { return nil }
        return try NotificationJSON.decoder().decode(EarthquakeResponse.self, from: data).earthquake
    }

    func realtimeTicket(deviceId: String) async throws -> URL {
        guard let data = try await get(
            path: "v2/realtime/ticket",
            headers: ["x-eqmonitor-device-id": deviceId]
        ) else { throw URLError(.badServerResponse) }
        let ticket = try NotificationJSON.decoder().decode(RealtimeTicket.self, from: data)
        guard var components = URLComponents(string: ticket.url) else {
            throw URLError(.badURL)
        }
        components.queryItems = (components.queryItems ?? []) + [
            URLQueryItem(name: "heartbeat", value: "fixed-v1"),
        ]
        guard let url = components.url else { throw URLError(.badURL) }
        return url
    }

    private func get(path: String, headers: [String: String] = [:]) async throws -> Data? {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.cachePolicy = .reloadIgnoringLocalCacheData
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if http.statusCode == 404 { return nil }
        guard http.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
