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
              Self.category(forKind: kind) != nil,
              let eventId = arguments["eventId"] as? String,
              let title = arguments["title"] as? String,
              let body = arguments["body"] as? String,
              let stepCount = arguments["stepCount"] as? Int, stepCount > 0,
              let firstDelay = arguments["firstDelaySeconds"] as? Double, firstDelay >= 1,
              let interval = arguments["intervalSeconds"] as? Double, interval >= 1
        else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "引数が不正です", details: nil))
            return
        }
        Self.schedule(
            kind: kind,
            eventId: eventId,
            title: title,
            body: body,
            stepCount: stepCount,
            firstDelay: firstDelay,
            interval: interval
        ) { outcome in
            switch outcome {
            case .success(let count):
                result(count)
            case .failure(let error):
                result(FlutterError(code: error.code, message: error.message, details: nil))
            }
        }
    }

    struct ScheduleError: Error {
        let code: String
        let message: String
    }

    static func schedule(
        kind: String,
        eventId: String,
        title: String,
        body: String,
        stepCount: Int,
        firstDelay: TimeInterval,
        interval: TimeInterval,
        completion: @escaping (Result<Int, ScheduleError>) -> Void
    ) {
        let finish: (Result<Int, ScheduleError>) -> Void = { outcome in
            DispatchQueue.main.async { completion(outcome) }
        }
        guard let category = category(forKind: kind) else {
            finish(.failure(ScheduleError(code: "INVALID_ARGUMENTS", message: "引数が不正です")))
            return
        }
        authorize { isAuthorized in
            guard isAuthorized else {
                finish(.failure(ScheduleError(code: "NOT_AUTHORIZED", message: "通知が許可されていません")))
                return
            }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            content.categoryIdentifier = category
            content.threadIdentifier = "\(category):\(eventId)"
            content.userInfo = [
                "type": kind,
                "eventId": eventId,
                "debugStep": "0",
                "debugStepCount": String(stepCount),
                "debugIntervalSeconds": String(interval),
            ]
            // 配信済みの通知と同じ識別子で予約すると更新扱いになり、バナーが出ない。
            let request = UNNotificationRequest(
                identifier: "\(identifierPrefix)\(eventId)-\(UUID().uuidString)",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: firstDelay, repeats: false)
            )
            let center = UNUserNotificationCenter.current()
            center.add(request) { error in
                if let error {
                    finish(.failure(ScheduleError(code: "SCHEDULE_FAILED", message: error.localizedDescription)))
                } else {
                    finish(.success(stepCount))
                }
            }
        }
    }

    private static func authorize(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized:
                completion(true)
            // 仮の許可では通知センターにだけ届き、バナーが出ない。
            case .notDetermined, .provisional:
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    completion(granted)
                }
            default:
                completion(false)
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
