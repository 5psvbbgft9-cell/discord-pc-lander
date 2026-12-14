import Combine
import Darwin
import Foundation
import UIKit
import UserNotifications

@MainActor
final class DiscordUtilsModule: NSObject, ObservableObject {
    static let shared = DiscordUtilsModule()

    @Published private(set) var lastMemoryMB: Double = 0.0
    @Published private(set) var currentBadgeCount: Int = 0
    @Published private(set) var notificationsAuthorized: Bool = false

    private let notificationCenter = UNUserNotificationCenter.current()
    private let contextMenuImpact = UIImpactFeedbackGenerator(style: .medium)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)

    private override init() {
        super.init()
        notificationCenter.delegate = self
        UIDevice.current.isBatteryMonitoringEnabled = true
        lastMemoryMB = currentMemoryUsageMB()
        refreshNotificationAuthorizationStatus()
    }

    func registerModule() {
        let memMB = currentMemoryUsageMB()
        lastMemoryMB = memMB
        let cores = ProcessInfo.processInfo.processorCount
        let formattedMem = String(format: "%.1f MB", locale: Locale(identifier: "en_US_POSIX"), memMB)

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_utils",
                displayName: "Discord Utils",
                windowsBinary: "discord_utils.node",
                iosFramework: "Darwin / UserNotifications / UIKit",
                version: DesktopIdentityScripts.discordDesktopVersion,
                status: .active,
                detail: "Telemetría Mach (\(formattedMem), \(cores) núcleos), notificaciones y háptica"
            )
        )
    }

    func currentMemoryUsageMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<mach_task_basic_info>.size / MemoryLayout<integer_t>.size
        )

        let result: kern_return_t = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(
                    mach_task_self_,
                    task_flavor_t(MACH_TASK_BASIC_INFO),
                    intPtr,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            return 0.0
        }

        let megabytes = Double(info.resident_size) / (1024.0 * 1024.0)
        lastMemoryMB = megabytes
        return megabytes
    }

    func systemTelemetryDictionary() -> [String: Any] {
        let processInfo = ProcessInfo.processInfo
        let device = UIDevice.current
        if !device.isBatteryMonitoringEnabled {
            device.isBatteryMonitoringEnabled = true
        }

        let memoryMB = currentMemoryUsageMB()
        let roundedMemoryMB = (memoryMB * 100.0).rounded() / 100.0
        let memoryKB = Int((memoryMB * 1024.0).rounded())
        let physicalMemoryMB = (Double(processInfo.physicalMemory) / (1024.0 * 1024.0)).rounded()

        let thermalStateName: String
        switch processInfo.thermalState {
        case .nominal:
            thermalStateName = "nominal"
        case .fair:
            thermalStateName = "fair"
        case .serious:
            thermalStateName = "serious"
        case .critical:
            thermalStateName = "critical"
        @unknown default:
            thermalStateName = "unknown"
        }

        let rawBattery = device.batteryLevel
        let batteryLevel: Double = rawBattery >= 0 ? Double(rawBattery) : -1.0
        let batteryPercent: Int = rawBattery >= 0 ? Int((rawBattery * 100.0).rounded()) : -1

        let batteryStateName: String
        switch device.batteryState {
        case .unplugged:
            batteryStateName = "unplugged"
        case .charging:
            batteryStateName = "charging"
        case .full:
            batteryStateName = "full"
        case .unknown:
            batteryStateName = "unknown"
        @unknown default:
            batteryStateName = "unknown"
        }

        return [
            "memoryUsageMB": roundedMemoryMB,
            "memoryUsageKB": memoryKB,
            "physicalMemoryMB": physicalMemoryMB,
            "cpuCoreCount": processInfo.processorCount,
            "activeCpuCoreCount": processInfo.activeProcessorCount,
            "thermalState": thermalStateName,
            "uptimeSeconds": Int(processInfo.systemUptime.rounded()),
            "batteryLevel": batteryLevel,
            "batteryPercent": batteryPercent,
            "batteryState": batteryStateName,
            "lowPowerMode": processInfo.isLowPowerModeEnabled,
            "osVersion": processInfo.operatingSystemVersionString
        ]
    }

    func requestNotificationAuthorizationIfNeeded() {
        let center = notificationCenter
        center.getNotificationSettings { [weak self] settings in
            let isAuthorized = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral

            Task { @MainActor [weak self] in
                self?.notificationsAuthorized = isAuthorized
            }

            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                Task { @MainActor [weak self] in
                    self?.notificationsAuthorized = granted
                }
            }
        }
    }

    func updateBadgeCount(_ count: Int) {
        let clamped = max(0, count)
        currentBadgeCount = clamped
        notificationCenter.setBadgeCount(clamped) { _ in }
    }

    func postDesktopNotification(title: String, body: String, tag: String?) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty || !trimmedBody.isEmpty else { return }

        requestNotificationAuthorizationIfNeeded()

        let content = UNMutableNotificationContent()
        content.title = trimmedTitle.isEmpty ? "Discord PC" : trimmedTitle
        content.body = trimmedBody
        content.sound = .default

        let sanitizedTag = tag?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let sanitizedTag, !sanitizedTag.isEmpty {
            content.threadIdentifier = sanitizedTag
        }

        let identifier = (sanitizedTag?.isEmpty == false) ? sanitizedTag! : UUID().uuidString
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        notificationCenter.add(request) { _ in }
    }

    func triggerContextMenuHaptic() {
        contextMenuImpact.prepare()
        contextMenuImpact.impactOccurred()
    }

    func triggerLightHaptic() {
        lightImpact.prepare()
        lightImpact.impactOccurred()
    }

    private func refreshNotificationAuthorizationStatus() {
        let center = notificationCenter
        center.getNotificationSettings { [weak self] settings in
            let isAuthorized = settings.authorizationStatus == .authorized
                || settings.authorizationStatus == .provisional
                || settings.authorizationStatus == .ephemeral
            Task { @MainActor [weak self] in
                self?.notificationsAuthorized = isAuthorized
            }
        }
    }
}

extension DiscordUtilsModule: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound, .badge])
    }
}
