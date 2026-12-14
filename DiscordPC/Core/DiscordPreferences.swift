import Combine
import Foundation
import UIKit

extension Notification.Name {
    static let discordDeepLinkReceived = Notification.Name("DiscordPC.deepLinkReceived")
    static let discordRPCDidChange = Notification.Name("DiscordPC.rpcDidChange")
}

enum DiscordReleaseChannel: String, CaseIterable, Identifiable {
    case stable
    case ptb
    case canary

    var id: String { rawValue }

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
        rawValue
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
            return "Cancelación de eco y ruido nativa de iOS"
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

    static let minZoomPercent: Double = 1.0
    static let maxZoomPercent: Double = 500.0
    static let defaultZoomPercent: Double = 75.0
    static let zoomPresets: [Double] = [25, 50, 75, 100, 150, 250, 500]

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let zoomPercent = "v8.zoomPercent"
        static let releaseChannel = "v8.releaseChannel"
        static let orientationMode = "v8.orientationMode"
        static let showDesktopTitlebar = "v8.showDesktopTitlebar"
        static let showMemberList = "v8.showMemberList"
        static let showOverlayHUD = "v8.showOverlayHUD"
        static let showFloatingControlPill = "v8.showFloatingControlPill"
        static let callAudioMode = "v8.callAudioMode"
        static let krispEnabled = "v8.krispEnabled"
        static let krispNoiseGateDB = "v8.krispNoiseGateDB"
        static let micInputGain = "v8.micInputGain"
        static let soundEffectsEnabled = "v8.soundEffectsEnabled"
        static let speakerRoutePreferred = "v8.speakerRoutePreferred"
        static let keepScreenAwake = "v8.keepScreenAwake"
        static let rpcEnabled = "v8.rpcEnabled"
        static let rpcAppName = "v8.rpcAppName"
        static let rpcDetails = "v8.rpcDetails"
        static let rpcState = "v8.rpcState"
        static let rpcActivityType = "v8.rpcActivityType"
        static let compactMessages = "v8.compactMessages"
    }

    @Published var zoomPercent: Double {
        didSet {
            let clamped = Self.clampZoomPercent(zoomPercent)
            if abs(clamped - zoomPercent) > 0.0001 {
                zoomPercent = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.zoomPercent)
        }
    }

    var zoomScale: CGFloat {
        CGFloat(Self.clampZoomPercent(zoomPercent) / 100.0)
    }

    @Published var releaseChannel: DiscordReleaseChannel {
        didSet {
            defaults.set(releaseChannel.rawValue, forKey: Keys.releaseChannel)
        }
    }

    @Published var orientationMode: OrientationMode {
        didSet {
            defaults.set(orientationMode.rawValue, forKey: Keys.orientationMode)
            OrientationManager.shared.apply(orientationMode)
        }
    }

    @Published var showDesktopTitlebar: Bool {
        didSet {
            defaults.set(showDesktopTitlebar, forKey: Keys.showDesktopTitlebar)
        }
    }

    @Published var showMemberList: Bool {
        didSet {
            defaults.set(showMemberList, forKey: Keys.showMemberList)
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
            DiscordVoiceModule.shared.updateDSPParameters(
                gain: Float(clamped),
                gateDB: krispEnabled ? Float(krispNoiseGateDB) : -80.0
            )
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

    @Published var compactMessages: Bool {
        didSet {
            defaults.set(compactMessages, forKey: Keys.compactMessages)
        }
    }

    private init() {
        let savedZoom = defaults.object(forKey: Keys.zoomPercent) as? Double ?? Self.defaultZoomPercent
        self.zoomPercent = Self.clampZoomPercent(savedZoom)

        let savedChannel = defaults.string(forKey: Keys.releaseChannel) ?? DiscordReleaseChannel.stable.rawValue
        self.releaseChannel = DiscordReleaseChannel(rawValue: savedChannel) ?? .stable

        let savedOrientation = defaults.string(forKey: Keys.orientationMode) ?? OrientationMode.auto.rawValue
        self.orientationMode = OrientationMode(rawValue: savedOrientation) ?? .auto

        self.showDesktopTitlebar = defaults.object(forKey: Keys.showDesktopTitlebar) as? Bool ?? true
        self.showMemberList = defaults.object(forKey: Keys.showMemberList) as? Bool ?? true
        self.showOverlayHUD = defaults.object(forKey: Keys.showOverlayHUD) as? Bool ?? false
        self.showFloatingControlPill = defaults.object(forKey: Keys.showFloatingControlPill) as? Bool ?? true

        let savedAudioMode = defaults.string(forKey: Keys.callAudioMode) ?? CallAudioMode.voiceChat.rawValue
        self.callAudioMode = CallAudioMode(rawValue: savedAudioMode) ?? .voiceChat

        self.krispEnabled = defaults.object(forKey: Keys.krispEnabled) as? Bool ?? true

        let savedGate = defaults.object(forKey: Keys.krispNoiseGateDB) as? Double ?? -45.0
        self.krispNoiseGateDB = min(max(savedGate, -70.0), -10.0)

        let savedGain = defaults.object(forKey: Keys.micInputGain) as? Double ?? 1.0
        self.micInputGain = min(max(savedGain, 0.25), 2.50)

        self.soundEffectsEnabled = defaults.object(forKey: Keys.soundEffectsEnabled) as? Bool ?? true
        self.speakerRoutePreferred = defaults.object(forKey: Keys.speakerRoutePreferred) as? Bool ?? true
        self.keepScreenAwake = defaults.object(forKey: Keys.keepScreenAwake) as? Bool ?? true

        self.rpcEnabled = defaults.object(forKey: Keys.rpcEnabled) as? Bool ?? false
        self.rpcAppName = defaults.string(forKey: Keys.rpcAppName) ?? "Discord PC"
        self.rpcDetails = defaults.string(forKey: Keys.rpcDetails) ?? "Cliente Nativo Rust + Swift"
        self.rpcState = defaults.string(forKey: Keys.rpcState) ?? "En línea · Windows Client"

        let savedActivityRaw = defaults.object(forKey: Keys.rpcActivityType) as? Int ?? RPCActivityType.playing.rawValue
        self.rpcActivityType = RPCActivityType(rawValue: savedActivityRaw) ?? .playing

        self.compactMessages = defaults.object(forKey: Keys.compactMessages) as? Bool ?? false
    }

    func setZoomPercent(_ value: Double) {
        let clamped = Self.clampZoomPercent(value)
        if abs(clamped - zoomPercent) > 0.0001 {
            zoomPercent = clamped
        }
    }

    func stepZoom(by delta: Double) {
        setZoomPercent((zoomPercent + delta).rounded())
    }

    func resetDefaults() {
        zoomPercent = Self.defaultZoomPercent
        releaseChannel = .stable
        orientationMode = .auto
        showDesktopTitlebar = true
        showMemberList = true
        showOverlayHUD = false
        showFloatingControlPill = true
        callAudioMode = .voiceChat
        krispEnabled = true
        krispNoiseGateDB = -45.0
        micInputGain = 1.0
        soundEffectsEnabled = true
        speakerRoutePreferred = true
        keepScreenAwake = true
        rpcEnabled = false
        rpcAppName = "Discord PC"
        rpcDetails = "Cliente Nativo Rust + Swift"
        rpcState = "En línea · Windows Client"
        rpcActivityType = .playing
        compactMessages = false
    }

    private static func clampZoomPercent(_ value: Double) -> Double {
        guard value.isFinite else { return defaultZoomPercent }
        return min(max(value, minZoomPercent), maxZoomPercent)
    }
}
