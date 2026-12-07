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
        lock.lock()
        self.contentHandler = contentHandler
        originalContent = request.content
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
            deliver(request.content)
            return
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = Self.imageDownloadTimeout
        configuration.timeoutIntervalForResource = Self.imageDownloadTimeout
        let session = URLSession(configuration: configuration)
        let task = session.downloadTask(with: imageURL) { location, response, _ in
            guard let attachment = Self.makeAttachment(location: location, response: response) else {
                self.deliver(request.content)
                return
            }
            let content = (request.content.mutableCopy() as? UNMutableNotificationContent)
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
            self.deliver(request.content)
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
