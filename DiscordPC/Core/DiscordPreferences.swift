import Combine
import Foundation
import UIKit

extension Notification.Name {
    static let discordDeepLinkReceived = Notification.Name("DiscordPC.deepLinkReceived")
    static let discordRPCDidChange = Notification.Name("DiscordPC.rpcDidChange")
    static let discordDeviceDidShake = Notification.Name("DiscordPC.deviceDidShake")
}

enum DiscordReleaseChannel: String, CaseIterable, Identifiable {
    case stable
    case ptb
    case canary

    var id: String { rawValue }

    var appURL: URL {
        switch self {
        case .stable:
            return URL(string: "https://discord.com/app")!
        case .ptb:
            return URL(string: "https://ptb.discord.com/app")!
        case .canary:
            return URL(string: "https://canary.discord.com/app")!
        }
    }

    var title: String {
        switch self {
        case .stable:
            return "Stable (PC)"
        case .ptb:
            return "PTB"
        case .canary:
            return "Canary"
        }
    }

    var releaseChannelName: String {
        switch self {
        case .stable:
            return "stable"
        case .ptb:
            return "ptb"
        case .canary:
            return "canary"
        }
    }
}

enum ScaleMode: String, CaseIterable, Identifiable {
    case auto
    case compact
    case desktop1280
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            return "Auto HD"
        case .compact:
            return "Compacta"
        case .desktop1280:
            return "1080p"
        case .custom:
            return "Libre"
        }
    }

    var subtitle: String {
        switch self {
        case .auto:
            return "Monitor virtual 1040px vertical / 1600px horizontal"
        case .compact:
            return "820px vertical / 1280px horizontal (texto más grande)"
        case .desktop1280:
            return "Monitor Full HD 1920px real siempre"
        case .custom:
            return "Resolución y zoom libre 1% – 500% por GPU + Rust"
        }
    }

    var rustModeCode: Int32 {
        switch self {
        case .auto:
            return 0
        case .compact:
            return 1
        case .desktop1280:
            return 2
        case .custom:
            return 3
        }
    }

    func targetDesktopWidth(isLandscape: Bool) -> CGFloat {
        switch self {
        case .auto:
            return isLandscape ? 1600 : 1040
        case .compact:
            return isLandscape ? 1280 : 820
        case .desktop1280:
            return 1920
        case .custom:
            return 1920
        }
    }
}

enum OrientationMode: String, CaseIterable, Identifiable {
    case auto
    case landscape
    case portrait

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            return "Libre"
        case .landscape:
            return "Horizontal"
        case .portrait:
            return "Vertical"
        }
    }
}

enum CallAudioMode: String, CaseIterable, Identifiable {
    case voiceChat
    case rawMeasurement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .voiceChat:
            return "Voz (Estándar)"
        case .rawMeasurement:
            return "Alta Fidelidad (Raw)"
        }
    }

    var subtitle: String {
        switch self {
        case .voiceChat:
            return "WebRTC M159 + Cancelación de eco y ruido nativa de iOS"
        case .rawMeasurement:
            return "Modo Measurement sin compresión agresiva de voz"
        }
    }
}

enum RPCActivityType: Int, CaseIterable, Identifiable {
    case playing = 0
    case streaming = 1
    case listening = 2
    case watching = 3
    case competing = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .playing:
            return "Jugando"
        case .streaming:
            return "Transmitiendo"
        case .listening:
            return "Escuchando"
        case .watching:
            return "Viendo"
        case .competing:
            return "Compitiendo"
        }
    }
}

@MainActor
final class DiscordPreferences: ObservableObject {
    static let shared = DiscordPreferences()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let releaseChannel = "v7.releaseChannel"
        static let scaleMode = "v7.scaleMode"
        static let customZoom = "v7.customZoom"
        static let orientationMode = "v7.orientationMode"
        static let fullDesktopNativeShim = "v7.fullDesktopNativeShim"
        static let equicordEnabled = "v7.equicordEnabled"
        static let showDesktopTitlebar = "v7.showDesktopTitlebar"
        static let showOverlayHUD = "v7.showOverlayHUD"
        static let showFloatingControlPill = "v7.showFloatingControlPill"
        static let callAudioMode = "v7.callAudioMode"
        static let krispEnabled = "v7.krispEnabled"
        static let krispNoiseGateDB = "v7.krispNoiseGateDB"
        static let micInputGain = "v7.micInputGain"
        static let soundEffectsEnabled = "v7.soundEffectsEnabled"
        static let speakerRoutePreferred = "v7.speakerRoutePreferred"
        static let keepScreenAwake = "v7.keepScreenAwake"
        static let rpcEnabled = "v7.rpcEnabled"
        static let rpcAppName = "v7.rpcAppName"
        static let rpcDetails = "v7.rpcDetails"
        static let rpcState = "v7.rpcState"
        static let rpcActivityType = "v7.rpcActivityType"
        static let migratedV90Equibop = "v90.migratedEquibopPort"
        static let migratedV93CleanPill = "v93.migratedCleanPill"
    }

    @Published var releaseChannel: DiscordReleaseChannel {
        didSet {
            defaults.set(releaseChannel.rawValue, forKey: Keys.releaseChannel)
        }
    }

    @Published var scaleMode: ScaleMode {
        didSet {
            defaults.set(scaleMode.rawValue, forKey: Keys.scaleMode)
        }
    }

    @Published var customZoom: Double {
        didSet {
            let clamped = min(max(customZoom, 0.01), 5.00)
            if abs(clamped - customZoom) > 0.0001 {
                customZoom = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.customZoom)
        }
    }

    @Published var orientationMode: OrientationMode {
        didSet {
            defaults.set(orientationMode.rawValue, forKey: Keys.orientationMode)
            OrientationManager.shared.apply(orientationMode)
        }
    }

    @Published var fullDesktopNativeShim: Bool {
        didSet {
            defaults.set(fullDesktopNativeShim, forKey: Keys.fullDesktopNativeShim)
        }
    }

    @Published var equicordEnabled: Bool {
        didSet {
            defaults.set(equicordEnabled, forKey: Keys.equicordEnabled)
        }
    }

    @Published var showDesktopTitlebar: Bool {
        didSet {
            defaults.set(showDesktopTitlebar, forKey: Keys.showDesktopTitlebar)
        }
    }

    @Published var showOverlayHUD: Bool {
        didSet {
            defaults.set(showOverlayHUD, forKey: Keys.showOverlayHUD)
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_overlay2",
                status: showOverlayHUD ? .active : .standby,
                detail: showOverlayHUD
                    ? "HUD ProMotion 60–120 FPS visible con accesos rápidos"
                    : "HUD ProMotion listo (actívalo desde Controles o la barra PC)"
            )
        }
    }

    @Published var showFloatingControlPill: Bool {
        didSet {
            defaults.set(showFloatingControlPill, forKey: Keys.showFloatingControlPill)
        }
    }

    @Published var callAudioMode: CallAudioMode {
        didSet {
            defaults.set(callAudioMode.rawValue, forKey: Keys.callAudioMode)
            DiscordVoiceModule.shared.updateActiveCallPreferences(
                mode: callAudioMode,
                speakerPreferred: speakerRoutePreferred
            )
        }
    }

    @Published var krispEnabled: Bool {
        didSet {
            defaults.set(krispEnabled, forKey: Keys.krispEnabled)
            DiscordKrispModule.shared.applyConfiguration(
                enabled: krispEnabled,
                noiseGateDB: krispNoiseGateDB
            )
        }
    }

    @Published var krispNoiseGateDB: Double {
        didSet {
            let clamped = min(max(krispNoiseGateDB, -70.0), -10.0)
            if abs(clamped - krispNoiseGateDB) > 0.0001 {
                krispNoiseGateDB = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.krispNoiseGateDB)
            DiscordKrispModule.shared.applyConfiguration(
                enabled: krispEnabled,
                noiseGateDB: clamped
            )
        }
    }

    @Published var micInputGain: Double {
        didSet {
            let clamped = min(max(micInputGain, 0.25), 2.50)
            if abs(clamped - micInputGain) > 0.0001 {
                micInputGain = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.micInputGain)
        }
    }

    @Published var soundEffectsEnabled: Bool {
        didSet {
            defaults.set(soundEffectsEnabled, forKey: Keys.soundEffectsEnabled)
        }
    }

    @Published var speakerRoutePreferred: Bool {
        didSet {
            defaults.set(speakerRoutePreferred, forKey: Keys.speakerRoutePreferred)
            DiscordVoiceModule.shared.updateActiveCallPreferences(
                mode: callAudioMode,
                speakerPreferred: speakerRoutePreferred
            )
        }
    }

    @Published var keepScreenAwake: Bool {
        didSet {
            defaults.set(keepScreenAwake, forKey: Keys.keepScreenAwake)
            UIApplication.shared.isIdleTimerDisabled = keepScreenAwake
        }
    }

    @Published var rpcEnabled: Bool {
        didSet {
            defaults.set(rpcEnabled, forKey: Keys.rpcEnabled)
            NotificationCenter.default.post(name: .discordRPCDidChange, object: nil)
        }
    }

    @Published var rpcAppName: String {
        didSet {
            defaults.set(rpcAppName, forKey: Keys.rpcAppName)
        }
    }

    @Published var rpcDetails: String {
        didSet {
            defaults.set(rpcDetails, forKey: Keys.rpcDetails)
        }
    }

    @Published var rpcState: String {
        didSet {
            defaults.set(rpcState, forKey: Keys.rpcState)
        }
    }

    @Published var rpcActivityType: RPCActivityType {
        didSet {
            defaults.set(rpcActivityType.rawValue, forKey: Keys.rpcActivityType)
            NotificationCenter.default.post(name: .discordRPCDidChange, object: nil)
        }
    }

    private init() {
        let savedChannel = defaults.string(forKey: Keys.releaseChannel) ?? DiscordReleaseChannel.stable.rawValue
        self.releaseChannel = DiscordReleaseChannel(rawValue: savedChannel) ?? .stable

        let savedScale = defaults.string(forKey: Keys.scaleMode) ?? ScaleMode.auto.rawValue
        self.scaleMode = ScaleMode(rawValue: savedScale) ?? .auto

        let savedZoom = defaults.object(forKey: Keys.customZoom) as? Double ?? 0.65
        self.customZoom = min(max(savedZoom, 0.01), 5.00)

        let savedOrientation = defaults.string(forKey: Keys.orientationMode) ?? OrientationMode.auto.rawValue
        self.orientationMode = OrientationMode(rawValue: savedOrientation) ?? .auto

        let needsV9Migration = !defaults.bool(forKey: Keys.migratedV90Equibop)
        let needsV93CleanPillMigration = !defaults.bool(forKey: Keys.migratedV93CleanPill)

        self.fullDesktopNativeShim = defaults.object(forKey: Keys.fullDesktopNativeShim) as? Bool ?? true
        if needsV9Migration {
            self.equicordEnabled = true
            self.showDesktopTitlebar = false
            self.showFloatingControlPill = false
            self.soundEffectsEnabled = false
            defaults.set(true, forKey: Keys.equicordEnabled)
            defaults.set(false, forKey: Keys.showDesktopTitlebar)
            defaults.set(false, forKey: Keys.showFloatingControlPill)
            defaults.set(false, forKey: Keys.soundEffectsEnabled)
            defaults.set(true, forKey: Keys.migratedV90Equibop)
            defaults.set(true, forKey: Keys.migratedV93CleanPill)
        } else {
            self.equicordEnabled = defaults.object(forKey: Keys.equicordEnabled) as? Bool ?? true
            self.showDesktopTitlebar = defaults.object(forKey: Keys.showDesktopTitlebar) as? Bool ?? false
            if needsV93CleanPillMigration {
                self.showFloatingControlPill = false
                defaults.set(false, forKey: Keys.showFloatingControlPill)
                defaults.set(true, forKey: Keys.migratedV93CleanPill)
            } else {
                self.showFloatingControlPill = defaults.object(forKey: Keys.showFloatingControlPill) as? Bool ?? false
            }
            self.soundEffectsEnabled = defaults.object(forKey: Keys.soundEffectsEnabled) as? Bool ?? false
        }
        self.showOverlayHUD = defaults.object(forKey: Keys.showOverlayHUD) as? Bool ?? false

        let savedAudioMode = defaults.string(forKey: Keys.callAudioMode) ?? CallAudioMode.voiceChat.rawValue
        self.callAudioMode = CallAudioMode(rawValue: savedAudioMode) ?? .voiceChat

        self.krispEnabled = defaults.object(forKey: Keys.krispEnabled) as? Bool ?? true

        let savedGate = defaults.object(forKey: Keys.krispNoiseGateDB) as? Double ?? -45.0
        self.krispNoiseGateDB = min(max(savedGate, -70.0), -10.0)

        let savedGain = defaults.object(forKey: Keys.micInputGain) as? Double ?? 1.0
        self.micInputGain = min(max(savedGain, 0.25), 2.50)

        self.speakerRoutePreferred = defaults.object(forKey: Keys.speakerRoutePreferred) as? Bool ?? true
        self.keepScreenAwake = defaults.object(forKey: Keys.keepScreenAwake) as? Bool ?? true

        self.rpcEnabled = defaults.object(forKey: Keys.rpcEnabled) as? Bool ?? false
        self.rpcAppName = defaults.string(forKey: Keys.rpcAppName) ?? "Discord PC"
        self.rpcDetails = defaults.string(forKey: Keys.rpcDetails) ?? "Equibop iOS Port · Windows Client"
        self.rpcState = defaults.string(forKey: Keys.rpcState) ?? "En línea · Rust + WebRTC M159"

        let savedActivityRaw = defaults.object(forKey: Keys.rpcActivityType) as? Int ?? RPCActivityType.playing.rawValue
        self.rpcActivityType = RPCActivityType(rawValue: savedActivityRaw) ?? .playing
    }

    func resetDefaults() {
        releaseChannel = .stable
        scaleMode = .auto
        customZoom = 0.65
        orientationMode = .auto
        fullDesktopNativeShim = true
        equicordEnabled = true
        showDesktopTitlebar = false
        showOverlayHUD = false
        showFloatingControlPill = false
        callAudioMode = .voiceChat
        krispEnabled = true
        krispNoiseGateDB = -45.0
        micInputGain = 1.0
        soundEffectsEnabled = false
        speakerRoutePreferred = true
        keepScreenAwake = true
        rpcEnabled = false
        rpcAppName = "Discord PC"
        rpcDetails = "Equibop iOS Port · Windows Client"
        rpcState = "En línea · Rust + WebRTC M159"
        rpcActivityType = .playing
    }
}
