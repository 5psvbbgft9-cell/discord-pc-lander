import Combine
import Foundation

@MainActor
final class DiscordRPCModule: ObservableObject {
    static let shared = DiscordRPCModule()

    @Published private(set) var sessionStartEpochMs: Int64
    @Published private(set) var isPresenceActive: Bool = false

    @Published private(set) var arRPCPort: UInt16 = 0

    private init() {
        self.sessionStartEpochMs = Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    func registerModule() {
        let boundPort = DiscordRustBridge.shared.startArRPC()
        arRPCPort = boundPort

        let prefs = DiscordPreferences.shared
        isPresenceActive = prefs.rpcEnabled
        let status: DiscordModuleStatus = (prefs.rpcEnabled || boundPort > 0) ? .active : .standby
        let rpcEndpoint = boundPort > 0 ? "arRPC ws://127.0.0.1:\(boundPort)" : "Gateway op: 3"
        let detail = prefs.rpcEnabled
            ? "\(rpcEndpoint) · \(prefs.rpcActivityType.title): \(prefs.rpcAppName)"
            : "\(rpcEndpoint) activo · Rich Presence listo"

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_rpc",
                displayName: "Discord RPC + arRPC (Rust)",
                windowsBinary: "discord_rpc.node + arRPC",
                iosFramework: "Rust TCP/WS 127.0.0.1:\(boundPort > 0 ? Int(boundPort) : 6463) + Gateway op:3",
                version: DesktopIdentityScripts.discordDesktopVersion,
                status: status,
                detail: detail
            )
        )
    }

    func initialRPCJSON(preferences: DiscordPreferences) -> String {
        isPresenceActive = preferences.rpcEnabled
        guard preferences.rpcEnabled else {
            return "null"
        }
        return serializePresencePayload(preferences: preferences)
    }

    func buildPresenceUpdateJS(preferences: DiscordPreferences) -> String {
        if preferences.rpcEnabled && !isPresenceActive {
            sessionStartEpochMs = Int64(Date().timeIntervalSince1970 * 1000.0)
        }
        isPresenceActive = preferences.rpcEnabled

        let payloadJSON = serializePresencePayload(preferences: preferences)

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rpc",
            status: preferences.rpcEnabled ? .active : .standby,
            detail: preferences.rpcEnabled
                ? "\(preferences.rpcActivityType.title): \(sanitizedAppName(from: preferences))"
                : "Gateway op: 3 en espera (actividades vacías)"
        )

        return """
        (() => {
            "use strict";
            if (typeof window.__landerPushPresence === "function") {
                return window.__landerPushPresence(\(payloadJSON));
            }
            return false;
        })();
        """
    }

    private func sanitizedAppName(from preferences: DiscordPreferences) -> String {
        let trimmed = preferences.rpcAppName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Discord PC" : trimmed
    }

    private func buildPresencePayloadDictionary(preferences: DiscordPreferences) -> [String: Any] {
        var activities: [[String: Any]] = []

        if preferences.rpcEnabled {
            let appName = sanitizedAppName(from: preferences)
            let details = preferences.rpcDetails.trimmingCharacters(in: .whitespacesAndNewlines)
            let state = preferences.rpcState.trimmingCharacters(in: .whitespacesAndNewlines)

            var activity: [String: Any] = [
                "name": appName,
                "type": preferences.rpcActivityType.rawValue,
                "timestamps": [
                    "start": sessionStartEpochMs
                ]
            ]

            if !details.isEmpty {
                activity["details"] = details
            }
            if !state.isEmpty {
                activity["state"] = state
            }

            activities.append(activity)
        }

        let presenceData: [String: Any] = [
            "status": "online",
            "since": 0,
            "afk": false,
            "activities": activities
        ]

        return [
            "op": 3,
            "d": presenceData
        ]
    }

    private func serializePresencePayload(preferences: DiscordPreferences) -> String {
        let payload = buildPresencePayloadDictionary(preferences: preferences)
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return #"{"d":{"activities":[],"afk":false,"since":0,"status":"online"},"op":3}"#
        }
        return json
    }
}
