import Combine
import Foundation

enum DiscordModuleStatus: String {
    case active = "Activo"
    case standby = "En espera"
    case unavailable = "No disponible"
}

struct DiscordModuleInfo: Identifiable, Equatable {
    let id: String
    let displayName: String
    let windowsBinary: String
    let iosFramework: String
    let version: String
    var status: DiscordModuleStatus
    var detail: String
}

@MainActor
final class DiscordModuleRegistry: ObservableObject {
    static let shared = DiscordModuleRegistry()

    @Published private(set) var modules: [DiscordModuleInfo] = []

    private init() {}

    func register(_ info: DiscordModuleInfo) {
        if let index = modules.firstIndex(where: { $0.id == info.id }) {
            modules[index] = info
        } else {
            modules.append(info)
        }
    }

    func updateStatus(id: String, status: DiscordModuleStatus, detail: String? = nil) {
        guard let index = modules.firstIndex(where: { $0.id == id }) else { return }
        modules[index].status = status
        if let detail {
            modules[index].detail = detail
        }
    }

    func versionsDictionary() -> [String: String] {
        var result: [String: String] = [:]
        for module in modules {
            result[module.id] = module.version
        }
        return result
    }

    func versionsJSON() -> String {
        let dict = versionsDictionary()
        guard JSONSerialization.isValidJSONObject(dict),
              let data = try? JSONSerialization.data(withJSONObject: dict, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return json
    }

    func bootstrapAll() {
        let prefs = DiscordPreferences.shared

        let rustVersion = DiscordRustBridge.shared.version()
        register(
            DiscordModuleInfo(
                id: "discord_rust_core",
                displayName: "Rust Core Engine (ARM64)",
                windowsBinary: "libdiscord_core_rs.a",
                iosFramework: "Rust FFI · arRPC · flate2 · sha2 · DSP Shakaz 510k",
                version: "9.4.0",
                status: .active,
                detail: "\(rustVersion) · Zoom 1–500%, arRPC, DSP Shakaz 510k, Zlib y Caché LRU"
            )
        )

        register(
            DiscordModuleInfo(
                id: "discord_desktop_core",
                displayName: "Desktop Core (Equibop iOS Port)",
                windowsBinary: "discord_desktop_core + Equibop Preload",
                iosFramework: "Discord PC Original + Equicord + Shakaz 510k",
                version: "1.0.9256",
                status: .active,
                detail: "Discord PC original + VesktopNative + Equicord + Shakaz 510k + Anti-Jetsam"
            )
        )

        register(
            DiscordModuleInfo(
                id: "discord_overlay2",
                displayName: "Overlay HUD",
                windowsBinary: "discord_overlay2-1/discord_overlay2/discord_overlay2.node",
                iosFramework: "SwiftUI + CADisplayLink",
                version: "1.0.9256",
                status: prefs.showOverlayHUD ? .active : .standby,
                detail: prefs.showOverlayHUD
                    ? "HUD ProMotion 60–120 FPS visible con accesos rápidos"
                    : "HUD ProMotion listo (actívalo desde Controles o la barra PC)"
            )
        )

        DiscordVoiceModule.shared.registerModule()
        DiscordKrispModule.shared.registerModule()
        DiscordClipsModule.shared.registerModule()
        DiscordMediaModule.shared.registerModule()
        DiscordUpdaterModule.shared.registerModule()
        DiscordUtilsModule.shared.registerModule()
        DiscordSpellcheckModule.shared.registerModule()
        DiscordRPCModule.shared.registerModule()
    }
}
