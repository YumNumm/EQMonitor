import Flutter
import Foundation
import UserNotifications

final class NotificationContentDebugMethodChannel: NSObject, FlutterPlugin {
    private static let channelName = "net.yumnumm.eqmonitor/notification_content_debug"
    private static let identifierPrefix = "notification-content-debug-"

    static func register(with registrar: any FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: channelName,
            binaryMessenger: registrar.messenger()
        )
        registrar.addMethodCallDelegate(NotificationContentDebugMethodChannel(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "schedule":
            schedule(call, result: result)
        case "cancel":
            cancel(result: result)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func schedule(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let arguments = call.arguments as? [String: Any],
              let kind = arguments["kind"] as? String,
              let category = Self.category(forKind: kind),
              let eventId = arguments["eventId"] as? String,
              let stepCount = arguments["stepCount"] as? Int, stepCount > 0,
              let firstDelay = arguments["firstDelaySeconds"] as? Double, firstDelay >= 1,
              let interval = arguments["intervalSeconds"] as? Double, interval >= 1
        else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "引数が不正です", details: nil))
            return
        }

        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
            else {
                DispatchQueue.main.async {
                    result(FlutterError(code: "NOT_AUTHORIZED", message: "通知が許可されていません", details: nil))
                }
                return
            }
            let group = DispatchGroup()
            var failure: Error?
            for step in 0..<stepCount {
                let content = UNMutableNotificationContent()
                content.title = "【デバッグ】\(kind == "EEW" ? "緊急地震速報" : "地震情報") \(step + 1)/\(stepCount)"
                content.body = "長押しで展開表示を確認できます（eventId: \(eventId)）"
                content.sound = .default
                content.categoryIdentifier = category
                content.threadIdentifier = "\(category):\(eventId)"
                content.userInfo = [
                    "type": kind,
                    "eventId": eventId,
                    "debugStep": String(step),
                    "debugStepCount": String(stepCount),
                ]
                let request = UNNotificationRequest(
                    identifier: "\(Self.identifierPrefix)\(eventId)-\(step)",
                    content: content,
                    trigger: UNTimeIntervalNotificationTrigger(
                        timeInterval: firstDelay + Double(step) * interval,
                        repeats: false
                    )
                )
                group.enter()
                center.add(request) { error in
                    if let error { failure = error }
                    group.leave()
                }
            }
            group.notify(queue: .main) {
                if let failure {
                    result(FlutterError(code: "SCHEDULE_FAILED", message: failure.localizedDescription, details: nil))
                } else {
                    result(stepCount)
                }
            }
        }
    }

    private func cancel(result: @escaping FlutterResult) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let identifiers = requests.map(\.identifier).filter { $0.hasPrefix(Self.identifierPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
            DispatchQueue.main.async { result(identifiers.count) }
        }
    }

    private static func category(forKind kind: String) -> String? {
        switch kind {
        case "EEW", "EARTHQUAKE": return kind
        default: return nil
        }
    }
}
