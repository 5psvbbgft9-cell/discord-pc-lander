import Combine
import Foundation

@MainActor
final class DiscordRPCModule: ObservableObject {
    static let shared = DiscordRPCModule()

    @Published private(set) var sessionStartEpochMs: Int64
    @Published private(set) var isPresenceActive: Bool = false

    private init() {
        self.sessionStartEpochMs = Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    func registerModule() {
        let prefs = DiscordPreferences.shared
        isPresenceActive = prefs.rpcEnabled
        let status: DiscordModuleStatus = prefs.rpcEnabled ? .active : .standby
        let detail = prefs.rpcEnabled
            ? "\(prefs.rpcActivityType.title): \(sanitizedAppName(from: prefs))"
            : "Rust Gateway Op 3 listo (Rich Presence desactivado)"

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_rpc",
                displayName: "Discord RPC",
                windowsBinary: "discord_rpc.node",
                iosFramework: "Rust Gateway Op 3 Presence",
                version: DPCClientConstants.desktopVersion,
                status: status,
                detail: detail
            )
        )
    }

    func pushPresence(status: String, preferences: DiscordPreferences) {
        if preferences.rpcEnabled && !isPresenceActive {
            sessionStartEpochMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        }
        isPresenceActive = preferences.rpcEnabled

        let normalizedStatus = status.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "online"
            : status
        let activityType: Int32 = preferences.rpcEnabled ? Int32(preferences.rpcActivityType.rawValue) : -1
        let appName = preferences.rpcEnabled ? sanitizedAppName(from: preferences) : ""
        let details = preferences.rpcEnabled ? preferences.rpcDetails.trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let stateText = preferences.rpcEnabled ? preferences.rpcState.trimmingCharacters(in: .whitespacesAndNewlines) : ""

        normalizedStatus.withCString { statusPtr in
            appName.withCString { appPtr in
                details.withCString { detailsPtr in
                    stateText.withCString { statePtr in
                        dpc_update_presence(statusPtr, activityType, appPtr, detailsPtr, statePtr)
                    }
                }
            }
        }

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rpc",
            status: preferences.rpcEnabled ? .active : .standby,
            detail: preferences.rpcEnabled
                ? "\(preferences.rpcActivityType.title): \(appName)"
                : "Rust Gateway Op 3 en espera (estado: \(normalizedStatus))"
        )
    }

    private func sanitizedAppName(from preferences: DiscordPreferences) -> String {
        let trimmed = preferences.rpcAppName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Discord PC" : trimmed
    }
}
