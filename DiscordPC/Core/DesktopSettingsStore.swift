import Foundation
import Security

final class DesktopSettingsStore: @unchecked Sendable {
    static let shared = DesktopSettingsStore()

    private let lock = NSLock()
    private let fileManager = FileManager.default
    private let keychainService = "com.lander.discordpc.desktop"
    private let settingsFileURL: URL
    private var settings: [String: Any]

    private init() {
        let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let discordDirURL = appSupportURL.appendingPathComponent("discord", isDirectory: true)
        try? fileManager.createDirectory(at: discordDirURL, withIntermediateDirectories: true)
        let fileURL = discordDirURL.appendingPathComponent("settings.json", isDirectory: false)
        self.settingsFileURL = fileURL

        if let data = try? Data(contentsOf: fileURL),
           let loaded = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
            self.settings = loaded
        } else {
            self.settings = [
                "SKIP_HOST_UPDATE": true,
                "MINIMIZE_TO_TRAY": false
            ]
        }
    }

    func get(key: String) -> Any? {
        lock.lock()
        defer { lock.unlock() }
        return settings[key]
    }

    func set(key: String, value: Any?) {
        lock.lock()
        defer { lock.unlock() }

        if value == nil || value is NSNull {
            settings.removeValue(forKey: key)
            persistLocked()
            return
        }

        guard let unwrapped = value else { return }
        let candidate: [String: Any] = [key: unwrapped]
        guard JSONSerialization.isValidJSONObject(candidate),
              (try? JSONSerialization.data(withJSONObject: candidate, options: [])) != nil
        else {
            return
        }

        settings[key] = unwrapped
        persistLocked()
    }

    func allSettingsJSON() -> String {
        lock.lock()
        let snapshot = settings
        lock.unlock()

        guard JSONSerialization.isValidJSONObject(snapshot),
              let data = try? JSONSerialization.data(withJSONObject: snapshot, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return json
    }

    @discardableResult
    func saveKeychainString(_ value: String, account: String) -> Bool {
        guard let data = value.data(using: .utf8) else { return false }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]

        let existingStatus = SecItemCopyMatching(baseQuery as CFDictionary, nil)
        if existingStatus == errSecSuccess {
            let attributesToUpdate: [String: Any] = [
                kSecValueData as String: data
            ]
            let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
            return updateStatus == errSecSuccess
        }

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        return addStatus == errSecSuccess
    }

    func loadKeychainString(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    func deleteKeychainString(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    private func persistLocked() {
        guard JSONSerialization.isValidJSONObject(settings),
              let data = try? JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
        else {
            return
        }

        let directoryURL = settingsFileURL.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? data.write(to: settingsFileURL, options: [.atomic])
    }
}
