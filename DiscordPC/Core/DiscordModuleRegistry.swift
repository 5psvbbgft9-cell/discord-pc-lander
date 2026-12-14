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

        register(
            DiscordModuleInfo(
                id: "discord_rust_core",
                displayName: "Rust Core Engine",
                windowsBinary: "discord_desktop_core.asar",
                iosFramework: "Rust 1.100 staticlib (Tokio + Rustls + Zlib)",
                version: DPCClientConstants.appVersion,
                status: .active,
                detail: "Motor nativo Rust Gateway v9 (zlib-stream) + REST v9 + C FFI"
            )
        )

        register(
            DiscordModuleInfo(
                id: "discord_webrtc_native",
                displayName: "Native WebRTC Media Engine",
                windowsBinary: "discord_media_engine.node",
                iosFramework: "WebRTC.xcframework + AVAudioEngine",
                version: DPCClientConstants.desktopVersion,
                status: .standby,
                detail: "WebRTC ARM64 nativo embebido · listo para canales de voz"
            )
        )

        DiscordVoiceModule.shared.registerModule()
        DiscordKrispModule.shared.registerModule()
        DiscordClipsModule.shared.registerModule()

        register(
            DiscordModuleInfo(
                id: "discord_overlay2",
                displayName: "Overlay HUD",
                windowsBinary: "discord_overlay2.node",
                iosFramework: "SwiftUI + CADisplayLink (120Hz)",
                version: DPCClientConstants.desktopVersion,
                status: prefs.showOverlayHUD ? .active : .standby,
                detail: prefs.showOverlayHUD
                    ? "HUD ProMotion 60–120 FPS visible con accesos rápidos"
                    : "HUD ProMotion listo (actívalo desde Controles o la barra PC)"
            )
        )

        DiscordRPCModule.shared.registerModule()
        DiscordUtilsModule.shared.registerModule()
        DiscordSpellcheckModule.shared.registerModule()
        DiscordMediaModule.shared.registerModule()
        DiscordAssetCacheModule.shared.registerModule()
    }
}
