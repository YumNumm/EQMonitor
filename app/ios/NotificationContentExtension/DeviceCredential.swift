import Foundation
import Security

enum DeviceCredential {
    private static let service = "flutter_secure_storage_service"
    private static let account = "device_token"
    private static let subjectPrefix = "device:"

    static func deviceId() -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrAccessGroup: WidgetRegionResolver.appGroupSuiteName,
            kSecMatchLimit: kSecMatchLimitOne,
            kSecReturnData: true,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let token = String(data: data, encoding: .utf8)
        else { return nil }
        return deviceId(fromToken: token)
    }

    static func deviceId(fromToken token: String) -> String? {
        let segments = token.split(separator: ".")
        guard segments.count == 3 else { return nil }
        var payload = segments[1]
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let subject = object["sub"] as? String,
              subject.hasPrefix(subjectPrefix)
        else { return nil }
        let id = String(subject.dropFirst(subjectPrefix.count))
        return id.isEmpty ? nil : id
    }
}
