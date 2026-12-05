//
//  NotificationService.swift
//  FcmServiceExtension
//
//  Created by 尾上 遼太朗 on 2024/05/23.
//

import Foundation
import UserNotifications
import WidgetKit

class NotificationService: UNNotificationServiceExtension {

    private static let imageDownloadTimeout: TimeInterval = 1

    private let lock = NSLock()
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var originalContent: UNNotificationContent?
    private var downloadTask: URLSessionDownloadTask?

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        let baseContent = Self.contentWithCategory(request.content)
        lock.lock()
        self.contentHandler = contentHandler
        originalContent = baseContent
        lock.unlock()

        let channelId = (request.content.userInfo["channelId"] as? String) ?? "unknown"
        #if !IS_PRODUCTION
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let eventId = (request.content.userInfo["eventId"] as? String)
        let payloadDict: [String: Any] = [
            "framework": "apns",
            "channel_id": channelId,
            "title": request.content.title,
        ]
        if let payloadData = try? JSONSerialization.data(withJSONObject: payloadDict),
           let payloadStr = String(data: payloadData, encoding: .utf8) {
            TelemetryWriter.record(
                eventType: "notification_received",
                timestampMs: now,
                eventId: eventId,
                payload: payloadStr
            )
        }

        #endif

        // 地震情報の通知（VXSE* テレグラム）はウィジェットの地震履歴を更新しうるため、
        // 受信時にタイムラインを再読み込みし、15分ポーリングを待たず即時反映する。
        if channelId.hasPrefix("VXSE") {
            WidgetCenter.shared.reloadAllTimelines()
        }

        guard let imageURL = Self.imageURL(from: request.content.userInfo) else {
            deliver(baseContent)
            return
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Self.imageDownloadTimeout
        configuration.timeoutIntervalForResource = Self.imageDownloadTimeout
        let session = URLSession(configuration: configuration)
        let task = session.downloadTask(with: imageURL) { location, response, _ in
            guard let attachment = Self.makeAttachment(location: location, response: response) else {
                self.deliver(baseContent)
                return
            }
            let content = (baseContent.mutableCopy() as? UNMutableNotificationContent)
                ?? UNMutableNotificationContent()
            content.attachments = [attachment]
            self.deliver(content)
        }
        lock.lock()
        downloadTask = task
        lock.unlock()
        task.resume()
        session.finishTasksAndInvalidate()

        DispatchQueue.global().asyncAfter(deadline: .now() + Self.imageDownloadTimeout) {
            self.deliver(baseContent)
        }
    }

    override func serviceExtensionTimeWillExpire() {
        lock.lock()
        let content = originalContent
        lock.unlock()
        if let content {
            deliver(content)
        }
    }

    private func deliver(_ content: UNNotificationContent) {
        lock.lock()
        let handler = contentHandler
        let task = downloadTask
        contentHandler = nil
        downloadTask = nil
        lock.unlock()

        guard let handler else { return }
        task?.cancel()
        handler(content)
    }

    // category を付けないバックエンドからの通知でも Notification Content Extension を起動する。
    private static func contentWithCategory(_ content: UNNotificationContent) -> UNNotificationContent {
        guard content.categoryIdentifier.isEmpty,
              let category = category(forType: content.userInfo["type"] as? String),
              let mutable = content.mutableCopy() as? UNMutableNotificationContent
        else { return content }
        mutable.categoryIdentifier = category
        return mutable
    }

    private static func category(forType type: String?) -> String? {
        switch type {
        case "EEW", "EEW_WARNING": return "EEW"
        case "EARTHQUAKE": return "EARTHQUAKE"
        default: return nil
        }
    }

    private static func imageURL(from userInfo: [AnyHashable: Any]) -> URL? {
        let fcmImage = (userInfo["fcm_options"] as? [AnyHashable: Any])?["image"] as? String
        guard let value = (userInfo["imageUrl"] as? String) ?? fcmImage,
              let url = URL(string: value),
              url.scheme?.lowercased() == "https"
        else { return nil }
        return url
    }

    private static func makeAttachment(location: URL?, response: URLResponse?) -> UNNotificationAttachment? {
        guard let location,
              (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("jpg")
        do {
            try FileManager.default.moveItem(at: location, to: destination)
            return try UNNotificationAttachment(
                identifier: "intensity-map",
                url: destination,
                options: [UNNotificationAttachmentOptionsTypeHintKey: "public.jpeg"]
            )
        } catch {
            try? FileManager.default.removeItem(at: destination)
            return nil
        }
    }
}
