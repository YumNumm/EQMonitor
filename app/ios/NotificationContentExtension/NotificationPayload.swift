import Foundation
import UserNotifications

struct NotificationPayload: Equatable {
    enum Kind: Equatable {
        case eew
        case earthquake
    }

    struct DebugStep: Equatable {
        let index: Int
        let count: Int
        var interval: TimeInterval?
    }

    let kind: Kind?
    let eventId: String?
    var debugStep: DebugStep?
    let title: String
    let subtitle: String
    let body: String
}

extension NotificationPayload {
    init(content: UNNotificationContent) {
        let userInfo = content.userInfo
        let type = userInfo["type"] as? String
        let isTest = (userInfo["isTest"] as? String) == "true"
        let rawEventId = userInfo["eventId"] as? String
        let hasEventId = rawEventId.map(Self.isEventId) ?? false

        let kind: Kind?
        switch type {
        case "EEW", "EEW_WARNING": kind = .eew
        case "EARTHQUAKE": kind = .earthquake
        default: kind = nil
        }
        self.init(
            kind: kind,
            eventId: (!isTest && hasEventId) ? rawEventId : nil,
            title: content.title,
            subtitle: content.subtitle,
            body: content.body
        )
        if let index = (userInfo["debugStep"] as? String).flatMap(Int.init),
           let count = (userInfo["debugStepCount"] as? String).flatMap(Int.init),
           count > 0, (0..<count).contains(index) {
            debugStep = DebugStep(
                index: index,
                count: count,
                interval: (userInfo["debugIntervalSeconds"] as? String).flatMap(TimeInterval.init)
            )
        }
    }

    private static func isEventId(_ value: String) -> Bool {
        value.count == 14 && value.allSatisfy { $0.isASCII && $0.isNumber }
    }
}
