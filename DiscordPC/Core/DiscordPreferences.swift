import Combine
import Foundation
import UIKit

extension Notification.Name {
    static let discordDeepLinkReceived = Notification.Name("DiscordPC.deepLinkReceived")
    static let discordRPCDidChange = Notification.Name("DiscordPC.rpcDidChange")
    static let discordDeviceDidShake = Notification.Name("DiscordPC.deviceDidShake")
    static let discordVoiceX10DidChange = Notification.Name("DiscordPC.voiceX10DidChange")
    static let discordHookVisibilityDidChange = Notification.Name("DiscordPC.hookVisibilityDidChange")
    static let discordStreamModeDidChange = Notification.Name("DiscordPC.streamModeDidChange")
    static let discordAudioRouteDidChange = Notification.Name("DiscordPC.audioRouteDidChange")
    static let discordSafeAreaPrefDidChange = Notification.Name("DiscordPC.safeAreaPrefDidChange")
    static let discordTitlebarPrefDidChange = Notification.Name("DiscordPC.titlebarPrefDidChange")
    static let discordRemoteVoiceBoostDidChange = Notification.Name("DiscordPC.remoteVoiceBoostDidChange")
    static let discordHookScaleDidChange = Notification.Name("DiscordPC.hookScaleDidChange")
    static let discordThemeDidChange = Notification.Name("DiscordPC.themeDidChange")
    static let discordKrispDidChange = Notification.Name("DiscordPC.krispDidChange")
}

enum DiscordBackgroundDisplayMode: String, CaseIterable, Identifiable {
    case off
    case full
    case banner
    case ambient

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Apagado"
        case .full: return "Fondo Total"
        case .banner: return "Banner Top"
        case .ambient: return "Aura Pro"
        }
    }
}

enum DiscordBackgroundMediaKind: String, CaseIterable, Identifiable {
    case none
    case image
    case video
    case url

    var id: String { rawValue }
}

enum DiscordBackgroundFitMode: String, CaseIterable, Identifiable {
    case cover
    case contain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cover: return "Cubrir"
        case .contain: return "Contener"
        }
    }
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
            return "Monitor virtual 820px vertical / 1360px horizontal (100% nativo)"
        case .compact:
            return "720px vertical / 1120px horizontal (texto más grande)"
        case .desktop1280:
            return "Monitor PC ancho 1680px nativo sin recortes"
        case .custom:
            return "Zoom nativo fluido 45% – 500% por GPU + Rust"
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
            return isLandscape ? 1360 : 820
        case .compact:
            return isLandscape ? 1120 : 720
        case .desktop1280:
            return 1680
        case .custom:
            return 1360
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
            return "Audio balanceado (con Bluetooth A2DP usa modo Hi-Fi sin HFP)"
        case .rawMeasurement:
            return "Modo Measurement sin AGC ni compresión de voz de iOS"
        }
    }
}

enum AudioInputRoute: String, CaseIterable, Identifiable {
    case builtInMic
    case auto
    case bluetoothHFP

    var id: String { rawValue }

    var title: String {
        switch self {
        case .builtInMic:
            return "Mic iPhone"
        case .auto:
            return "Auto"
        case .bluetoothHFP:
            return "Mic BT (HFP)"
        }
    }

    var subtitle: String {
        switch self {
        case .builtInMic:
            return "Usa el micrófono del iPhone y mantiene audífonos Bluetooth en Stereo Hi-Fi (A2DP)"
        case .auto:
            return "Prioriza Mic iPhone + Bluetooth A2DP Stereo automáticamente al detectar audífonos"
        case .bluetoothHFP:
            return "Usa el micrófono de los audífonos Bluetooth (modo HFP de baja calidad)"
        }
    }
}

enum AudioOutputRoute: String, CaseIterable, Identifiable {
    case auto
    case bluetoothA2DP
    case speaker
    case receiver

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            return "Auto (BT/Altavoz)"
        case .bluetoothA2DP:
            return "Audífonos BT Hi-Fi"
        case .speaker:
            return "Altavoz iPhone"
        case .receiver:
            return "Auricular"
        }
    }

    var subtitle: String {
        switch self {
        case .auto:
            return "Audífonos Bluetooth en A2DP Estéreo si están conectados; si no, altavoz"
        case .bluetoothA2DP:
            return "Bloquea salida en Audífonos Bluetooth Stereo A2DP sin caer al altavoz del iPhone"
        case .speaker:
            return "Fuerza la salida al altavoz externo del iPhone"
        case .receiver:
            return "Fuerza la salida al auricular superior del iPhone"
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
        static let customZoomHeight = "v108.customZoomHeight"
        static let lockZoomAspect = "v108.lockZoomAspect"
        static let orientationMode = "v7.orientationMode"
        static let fullDesktopNativeShim = "v7.fullDesktopNativeShim"
        static let equicordEnabled = "v7.equicordEnabled"
        static let showDesktopTitlebar = "v7.showDesktopTitlebar"
        static let showOverlayHUD = "v7.showOverlayHUD"
        static let showFloatingControlPill = "v7.showFloatingControlPill"
        static let callAudioMode = "v7.callAudioMode"
        static let audioInputRoute = "v97.audioInputRoute"
        static let audioOutputRoute = "v97.audioOutputRoute"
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
        static let voiceX10Enabled = "v94.voiceX10Enabled"
        static let voiceX10Gain = "v94.voiceX10Gain"
        static let voiceX10Stereo = "v94.voiceX10Stereo"
        static let voiceX10BypassProcessing = "v94.voiceX10BypassProcessing"
        static let voiceX10Overdrive = "v94.voiceX10Overdrive"
        static let hookEnabled = "v95.hookEnabled"
        static let hookVisible = "v96.hookVisible"
        static let hookNativeStealthUI = "v97.hookNativeStealthUI"
        static let hookScale = "v1027.hookScale"
        static let streamProofMode = "v96.streamProofMode"
        static let hideKeyboardWhileRecording = "v96.hideKeyboardWhileRecording"
        static let respectHorizontalSafeArea = "v102.respectHorizontalSafeArea"
        static let pcAspectFit16x9 = "v1211.pcAspectFit16x9"
        static let btVoiceIsolationEnabled = "v1211.btVoiceIsolationEnabled"
        static let remoteVoiceBoostPercent = "v1011.remoteVoiceBoostPercent"
        static let migratedV90Equibop = "v90.migratedEquibopDefaults"
        static let migratedV93CleanPill = "v93.migratedCleanPill"
        static let migratedV94VoiceX10 = "v94.migratedVoiceX10"
        static let migratedV95PCBarAndHook = "v95.migratedPCBarAndHook"
        static let migratedV96StealthClean = "v96.migratedStealthClean"
        static let migratedV97TrueModulesAndBT = "v97.migratedTrueModulesAndBT"
        static let migratedV107AntiCrash = "v107.migratedAntiCrash"
        static let migratedV109RestoreQuality = "v109.migratedRestoreQuality"
        static let migratedV1011ZeroCrash = "v1011.migratedZeroCrash"
        static let migratedV1012CleanAudio = "v1012.migratedCleanAudio"
        static let migratedV1218SafariCleanMic = "v1218.migratedSafariCleanMic"
        static let shakazNativeUDPEnabled = "v1231.shakazNativeUDPEnabled"
        static let migratedV1231SafariWebRTCDefault = "v1231.migratedSafariWebRTCDefault"
        static let migratedV1232SafariVoiceIsolation = "v1232.migratedSafariVoiceIsolation"
        static let bgDisplayMode = "v1034.bgDisplayMode"
        static let bgMediaKind = "v1034.bgMediaKind"
        static let bgLocalFileName = "v1034.bgLocalFileName"
        static let bgRemoteURL = "v1034.bgRemoteURL"
        static let bgOpacity = "v1034.bgOpacity"
        static let bgPanelOpacity = "v1034.bgPanelOpacity"
        static let bgCardOpacity = "v1034.bgCardOpacity"
        static let bgContrast = "v1034.bgContrast"
        static let bgBrightness = "v1034.bgBrightness"
        static let bgSaturation = "v1034.bgSaturation"
        static let bgBlur = "v1034.bgBlur"
        static let bgHueDegrees = "v1034.bgHueDegrees"
        static let bgTintHex = "v1034.bgTintHex"
        static let bgTintOpacity = "v1034.bgTintOpacity"
        static let bgBaseHex = "v1034.bgBaseHex"
        static let bgAccentHex = "v1034.bgAccentHex"
        static let bgBorderHex = "v1034.bgBorderHex"
        static let bgBorderOpacity = "v1034.bgBorderOpacity"
        static let bgVignette = "v1034.bgVignette"
        static let bgZoom = "v1034.bgZoom"
        static let bgOffsetX = "v1034.bgOffsetX"
        static let bgOffsetY = "v1034.bgOffsetY"
        static let bgVideoSpeed = "v1034.bgVideoSpeed"
        static let bgVideoPaused = "v1034.bgVideoPaused"
        static let bgBannerHeight = "v1034.bgBannerHeight"
        static let bgFitMode = "v1034.bgFitMode"
        static let bgPresetName = "v1034.bgPresetName"
    }

    private var isBatchUpdatingTheme: Bool = false

    private func notifyThemeChanged() {
        guard !isBatchUpdatingTheme else { return }
        NotificationCenter.default.post(name: .discordThemeDidChange, object: nil)
    }

    @Published var bgDisplayMode: DiscordBackgroundDisplayMode {
        didSet {
            defaults.set(bgDisplayMode.rawValue, forKey: Keys.bgDisplayMode)
            notifyThemeChanged()
        }
    }

    @Published var bgMediaKind: DiscordBackgroundMediaKind {
        didSet {
            defaults.set(bgMediaKind.rawValue, forKey: Keys.bgMediaKind)
            notifyThemeChanged()
        }
    }

    @Published var bgLocalFileName: String {
        didSet {
            defaults.set(bgLocalFileName, forKey: Keys.bgLocalFileName)
            notifyThemeChanged()
        }
    }

    @Published var bgRemoteURL: String {
        didSet {
            defaults.set(bgRemoteURL, forKey: Keys.bgRemoteURL)
            notifyThemeChanged()
        }
    }

    @Published var bgOpacity: Double {
        didSet {
            let c = min(max(bgOpacity, 0.0), 1.0)
            if abs(c - bgOpacity) > 0.0001 { bgOpacity = c; return }
            defaults.set(c, forKey: Keys.bgOpacity)
            notifyThemeChanged()
        }
    }

    @Published var bgPanelOpacity: Double {
        didSet {
            let c = min(max(bgPanelOpacity, 0.08), 0.96)
            if abs(c - bgPanelOpacity) > 0.0001 { bgPanelOpacity = c; return }
            defaults.set(c, forKey: Keys.bgPanelOpacity)
            notifyThemeChanged()
        }
    }

    @Published var bgCardOpacity: Double {
        didSet {
            let c = min(max(bgCardOpacity, 0.04), 0.90)
            if abs(c - bgCardOpacity) > 0.0001 { bgCardOpacity = c; return }
            defaults.set(c, forKey: Keys.bgCardOpacity)
            notifyThemeChanged()
        }
    }

    @Published var bgContrast: Double {
        didSet {
            let c = min(max(bgContrast, 0.50), 2.00)
            if abs(c - bgContrast) > 0.0001 { bgContrast = c; return }
            defaults.set(c, forKey: Keys.bgContrast)
            notifyThemeChanged()
        }
    }

    @Published var bgBrightness: Double {
        didSet {
            let c = min(max(bgBrightness, 0.20), 1.80)
            if abs(c - bgBrightness) > 0.0001 { bgBrightness = c; return }
            defaults.set(c, forKey: Keys.bgBrightness)
            notifyThemeChanged()
        }
    }

    @Published var bgSaturation: Double {
        didSet {
            let c = min(max(bgSaturation, 0.00), 2.00)
            if abs(c - bgSaturation) > 0.0001 { bgSaturation = c; return }
            defaults.set(c, forKey: Keys.bgSaturation)
            notifyThemeChanged()
        }
    }

    @Published var bgBlur: Double {
        didSet {
            let c = min(max(bgBlur, 0.0), 32.0)
            if abs(c - bgBlur) > 0.0001 { bgBlur = c; return }
            defaults.set(c, forKey: Keys.bgBlur)
            notifyThemeChanged()
        }
    }

    @Published var bgHueDegrees: Double {
        didSet {
            let c = min(max(bgHueDegrees, -180.0), 180.0)
            if abs(c - bgHueDegrees) > 0.001 { bgHueDegrees = c; return }
            defaults.set(c, forKey: Keys.bgHueDegrees)
            notifyThemeChanged()
        }
    }

    @Published var bgTintHex: String {
        didSet {
            defaults.set(bgTintHex, forKey: Keys.bgTintHex)
            notifyThemeChanged()
        }
    }

    @Published var bgTintOpacity: Double {
        didSet {
            let c = min(max(bgTintOpacity, 0.0), 0.85)
            if abs(c - bgTintOpacity) > 0.0001 { bgTintOpacity = c; return }
            defaults.set(c, forKey: Keys.bgTintOpacity)
            notifyThemeChanged()
        }
    }

    @Published var bgBaseHex: String {
        didSet {
            defaults.set(bgBaseHex, forKey: Keys.bgBaseHex)
            notifyThemeChanged()
        }
    }

    @Published var bgAccentHex: String {
        didSet {
            defaults.set(bgAccentHex, forKey: Keys.bgAccentHex)
            notifyThemeChanged()
        }
    }

    @Published var bgBorderHex: String {
        didSet {
            defaults.set(bgBorderHex, forKey: Keys.bgBorderHex)
            notifyThemeChanged()
        }
    }

    @Published var bgBorderOpacity: Double {
        didSet {
            let c = min(max(bgBorderOpacity, 0.0), 0.45)
            if abs(c - bgBorderOpacity) > 0.0001 { bgBorderOpacity = c; return }
            defaults.set(c, forKey: Keys.bgBorderOpacity)
            notifyThemeChanged()
        }
    }

    @Published var bgVignette: Double {
        didSet {
            let c = min(max(bgVignette, 0.0), 1.0)
            if abs(c - bgVignette) > 0.0001 { bgVignette = c; return }
            defaults.set(c, forKey: Keys.bgVignette)
            notifyThemeChanged()
        }
    }

    @Published var bgZoom: Double {
        didSet {
            let c = min(max(bgZoom, 1.0), 2.5)
            if abs(c - bgZoom) > 0.0001 { bgZoom = c; return }
            defaults.set(c, forKey: Keys.bgZoom)
            notifyThemeChanged()
        }
    }

    @Published var bgOffsetX: Double {
        didSet {
            let c = min(max(bgOffsetX, -0.5), 0.5)
            if abs(c - bgOffsetX) > 0.0001 { bgOffsetX = c; return }
            defaults.set(c, forKey: Keys.bgOffsetX)
            notifyThemeChanged()
        }
    }

    @Published var bgOffsetY: Double {
        didSet {
            let c = min(max(bgOffsetY, -0.5), 0.5)
            if abs(c - bgOffsetY) > 0.0001 { bgOffsetY = c; return }
            defaults.set(c, forKey: Keys.bgOffsetY)
            notifyThemeChanged()
        }
    }

    @Published var bgVideoSpeed: Double {
        didSet {
            let c = min(max(bgVideoSpeed, 0.25), 2.0)
            if abs(c - bgVideoSpeed) > 0.0001 { bgVideoSpeed = c; return }
            defaults.set(c, forKey: Keys.bgVideoSpeed)
            notifyThemeChanged()
        }
    }

    @Published var bgVideoPaused: Bool {
        didSet {
            defaults.set(bgVideoPaused, forKey: Keys.bgVideoPaused)
            notifyThemeChanged()
        }
    }

    @Published var bgBannerHeight: Double {
        didSet {
            let c = min(max(bgBannerHeight, 100.0), 460.0)
            if abs(c - bgBannerHeight) > 0.01 { bgBannerHeight = c; return }
            defaults.set(c, forKey: Keys.bgBannerHeight)
            notifyThemeChanged()
        }
    }

    @Published var bgFitMode: DiscordBackgroundFitMode {
        didSet {
            defaults.set(bgFitMode.rawValue, forKey: Keys.bgFitMode)
            notifyThemeChanged()
        }
    }

    @Published var bgPresetName: String {
        didSet {
            defaults.set(bgPresetName, forKey: Keys.bgPresetName)
        }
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

    @Published var customZoomHeight: Double {
        didSet {
            let clamped = min(max(customZoomHeight, 0.01), 5.00)
            if abs(clamped - customZoomHeight) > 0.0001 {
                customZoomHeight = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.customZoomHeight)
        }
    }

    @Published var lockZoomAspect: Bool {
        didSet {
            defaults.set(lockZoomAspect, forKey: Keys.lockZoomAspect)
        }
    }

    @Published var respectHorizontalSafeArea: Bool {
        didSet {
            defaults.set(respectHorizontalSafeArea, forKey: Keys.respectHorizontalSafeArea)
            NotificationCenter.default.post(name: .discordSafeAreaPrefDidChange, object: nil)
        }
    }

    @Published var pcAspectFit16x9: Bool {
        didSet {
            defaults.set(pcAspectFit16x9, forKey: Keys.pcAspectFit16x9)
            NotificationCenter.default.post(name: .discordSafeAreaPrefDidChange, object: nil)
        }
    }

    @Published var btVoiceIsolationEnabled: Bool {
        didSet {
            defaults.set(btVoiceIsolationEnabled, forKey: Keys.btVoiceIsolationEnabled)
            if DiscordVoiceModule.shared.isCallActive {
                DiscordVoiceModule.shared.restartNativeMicForVoiceIsolationToggle()
            }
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
            NotificationCenter.default.post(name: .discordTitlebarPrefDidChange, object: nil)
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
                    : "HUD ProMotion listo (actívalo desde Controles)"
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
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
        }
    }

    private var isBatchUpdatingAudioRoute: Bool = false

    @Published var audioInputRoute: AudioInputRoute {
        didSet {
            guard audioInputRoute != oldValue else { return }
            defaults.set(audioInputRoute.rawValue, forKey: Keys.audioInputRoute)
            guard !isBatchUpdatingAudioRoute else { return }
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
            NotificationCenter.default.post(name: .discordAudioRouteDidChange, object: nil)
        }
    }

    @Published var audioOutputRoute: AudioOutputRoute {
        didSet {
            guard audioOutputRoute != oldValue else { return }
            defaults.set(audioOutputRoute.rawValue, forKey: Keys.audioOutputRoute)
            if audioOutputRoute == .speaker && !speakerRoutePreferred {
                let prevBatch = isBatchUpdatingAudioRoute
                isBatchUpdatingAudioRoute = true
                speakerRoutePreferred = true
                isBatchUpdatingAudioRoute = prevBatch
            } else if audioOutputRoute == .receiver && speakerRoutePreferred {
                let prevBatch = isBatchUpdatingAudioRoute
                isBatchUpdatingAudioRoute = true
                speakerRoutePreferred = false
                isBatchUpdatingAudioRoute = prevBatch
            }
            guard !isBatchUpdatingAudioRoute else { return }
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
            NotificationCenter.default.post(name: .discordAudioRouteDidChange, object: nil)
        }
    }

    @Published var krispEnabled: Bool {
        didSet {
            defaults.set(krispEnabled, forKey: Keys.krispEnabled)
            DiscordKrispModule.shared.applyConfiguration(
                enabled: krispEnabled,
                noiseGateDB: krispNoiseGateDB
            )
            NotificationCenter.default.post(name: .discordKrispDidChange, object: nil)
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
            NotificationCenter.default.post(name: .discordKrispDidChange, object: nil)
        }
    }

    @Published var micInputGain: Double {
        didSet {
            let clamped = min(max(micInputGain, 0.25), 10.0)
            if abs(clamped - micInputGain) > 0.0001 {
                micInputGain = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.micInputGain)
        }
    }

    @Published var shakazNativeUDPEnabled: Bool {
        didSet {
            defaults.set(shakazNativeUDPEnabled, forKey: Keys.shakazNativeUDPEnabled)
            if !shakazNativeUDPEnabled {
                DiscordNativeVoiceEngine.shared.stop()
            }
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var voiceX10Enabled: Bool {
        didSet {
            defaults.set(voiceX10Enabled, forKey: Keys.voiceX10Enabled)
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var voiceX10Gain: Double {
        didSet {
            let clamped = min(max(voiceX10Gain, 1.0), 10.0)
            if abs(clamped - voiceX10Gain) > 0.0001 {
                voiceX10Gain = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.voiceX10Gain)
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var voiceX10Stereo: Bool {
        didSet {
            defaults.set(voiceX10Stereo, forKey: Keys.voiceX10Stereo)
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var voiceX10BypassProcessing: Bool {
        didSet {
            defaults.set(voiceX10BypassProcessing, forKey: Keys.voiceX10BypassProcessing)
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var voiceX10Overdrive: Bool {
        didSet {
            defaults.set(voiceX10Overdrive, forKey: Keys.voiceX10Overdrive)
            NotificationCenter.default.post(name: .discordVoiceX10DidChange, object: nil)
            DiscordVoiceModule.shared.syncX10ModuleStatus()
        }
    }

    @Published var hookEnabled: Bool {
        didSet {
            defaults.set(hookEnabled, forKey: Keys.hookEnabled)
        }
    }

    @Published var hookVisible: Bool {
        didSet {
            defaults.set(hookVisible, forKey: Keys.hookVisible)
            NotificationCenter.default.post(name: .discordHookVisibilityDidChange, object: nil)
        }
    }

    @Published var hookNativeStealthUI: Bool {
        didSet {
            defaults.set(hookNativeStealthUI, forKey: Keys.hookNativeStealthUI)
            NotificationCenter.default.post(name: .discordHookVisibilityDidChange, object: nil)
            NotificationCenter.default.post(name: .discordStreamModeDidChange, object: nil)
        }
    }

    @Published var hookScale: Double {
        didSet {
            let clamped = min(max(hookScale, 0.50), 1.10)
            if abs(clamped - hookScale) > 0.0001 {
                hookScale = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.hookScale)
            NotificationCenter.default.post(name: .discordHookScaleDidChange, object: nil)
        }
    }

    @Published var streamProofMode: Bool {
        didSet {
            defaults.set(streamProofMode, forKey: Keys.streamProofMode)
            NotificationCenter.default.post(name: .discordStreamModeDidChange, object: nil)
        }
    }

    @Published var hideKeyboardWhileRecording: Bool {
        didSet {
            defaults.set(hideKeyboardWhileRecording, forKey: Keys.hideKeyboardWhileRecording)
            NotificationCenter.default.post(name: .discordStreamModeDidChange, object: nil)
        }
    }

    @Published var soundEffectsEnabled: Bool {
        didSet {
            defaults.set(soundEffectsEnabled, forKey: Keys.soundEffectsEnabled)
        }
    }

    @Published var speakerRoutePreferred: Bool {
        didSet {
            guard speakerRoutePreferred != oldValue else { return }
            defaults.set(speakerRoutePreferred, forKey: Keys.speakerRoutePreferred)
            guard !isBatchUpdatingAudioRoute else { return }
            DiscordVoiceModule.shared.applyCurrentRoutePreferences()
        }
    }

    @Published var remoteVoiceBoostPercent: Double {
        didSet {
            let clamped = min(max(remoteVoiceBoostPercent, 50.0), 300.0)
            if abs(clamped - remoteVoiceBoostPercent) > 0.01 {
                remoteVoiceBoostPercent = clamped
                return
            }
            defaults.set(clamped, forKey: Keys.remoteVoiceBoostPercent)
            NotificationCenter.default.post(name: .discordRemoteVoiceBoostDidChange, object: nil)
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
            NotificationCenter.default.post(name: .discordRPCDidChange, object: nil)
        }
    }

    @Published var rpcDetails: String {
        didSet {
            defaults.set(rpcDetails, forKey: Keys.rpcDetails)
            NotificationCenter.default.post(name: .discordRPCDidChange, object: nil)
        }
    }

    @Published var rpcState: String {
        didSet {
            defaults.set(rpcState, forKey: Keys.rpcState)
            NotificationCenter.default.post(name: .discordRPCDidChange, object: nil)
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

        let needsV9Migration = !defaults.bool(forKey: Keys.migratedV90Equibop)
        let needsV93CleanPillMigration = !defaults.bool(forKey: Keys.migratedV93CleanPill)
        let needsV95Migration = !defaults.bool(forKey: Keys.migratedV95PCBarAndHook)
        let needsV96Migration = !defaults.bool(forKey: Keys.migratedV96StealthClean)
        let needsV97Migration = !defaults.bool(forKey: Keys.migratedV97TrueModulesAndBT)
        let needsV107Migration = !defaults.bool(forKey: Keys.migratedV107AntiCrash)
        let needsV109Migration = !defaults.bool(forKey: Keys.migratedV109RestoreQuality)
        let needsV1011Migration = !defaults.bool(forKey: Keys.migratedV1011ZeroCrash)
        let needsV1012Migration = !defaults.bool(forKey: Keys.migratedV1012CleanAudio)
        let needsV1218SafariMicMigration = !defaults.bool(forKey: Keys.migratedV1218SafariCleanMic)
        let needsV1231SafariWebRTCMigration = !defaults.bool(forKey: Keys.migratedV1231SafariWebRTCDefault)
        let needsV1232VoiceIsolationMigration = !defaults.bool(forKey: Keys.migratedV1232SafariVoiceIsolation)

        let savedScale = defaults.string(forKey: Keys.scaleMode) ?? ScaleMode.auto.rawValue
        let parsedScale = ScaleMode(rawValue: savedScale) ?? .auto
        let savedZoom = defaults.object(forKey: Keys.customZoom) as? Double ?? 0.65
        let clampedZoom = min(max(savedZoom, 0.01), 5.00)
        let savedZoomH = defaults.object(forKey: Keys.customZoomHeight) as? Double ?? clampedZoom
        let clampedZoomH = min(max(savedZoomH, 0.01), 5.00)

        if needsV107Migration && !needsV9Migration && parsedScale == .custom && clampedZoom < 0.45 {
            self.scaleMode = .auto
            defaults.set(ScaleMode.auto.rawValue, forKey: Keys.scaleMode)
        } else {
            self.scaleMode = parsedScale
        }
        self.customZoom = clampedZoom
        self.customZoomHeight = clampedZoomH
        self.lockZoomAspect = defaults.object(forKey: Keys.lockZoomAspect) as? Bool ?? false

        let savedOrientation = defaults.string(forKey: Keys.orientationMode) ?? OrientationMode.auto.rawValue
        self.orientationMode = OrientationMode(rawValue: savedOrientation) ?? .auto

        self.respectHorizontalSafeArea = defaults.object(forKey: Keys.respectHorizontalSafeArea) as? Bool ?? false
        self.pcAspectFit16x9 = defaults.object(forKey: Keys.pcAspectFit16x9) as? Bool ?? true
        self.btVoiceIsolationEnabled = defaults.object(forKey: Keys.btVoiceIsolationEnabled) as? Bool ?? true
        self.fullDesktopNativeShim = defaults.object(forKey: Keys.fullDesktopNativeShim) as? Bool ?? true
        if needsV9Migration {
            // v10.11: Equicord OFF by default (saves ~160 MB WebContent RAM everywhere — stops restarts outside & inside VC!).
            // Go Live stream quality selector (720p/1080p/Source & 30/60fps) + FluxDispatcher now run natively in 3 KB!
            self.equicordEnabled = false
            self.showDesktopTitlebar = true
            self.showFloatingControlPill = false
            self.soundEffectsEnabled = false
            defaults.set(false, forKey: Keys.equicordEnabled)
            defaults.set(true, forKey: Keys.showDesktopTitlebar)
            defaults.set(false, forKey: Keys.showFloatingControlPill)
            defaults.set(false, forKey: Keys.soundEffectsEnabled)
            defaults.set(true, forKey: Keys.migratedV90Equibop)
            defaults.set(true, forKey: Keys.migratedV93CleanPill)
            defaults.set(true, forKey: Keys.migratedV107AntiCrash)
            defaults.set(true, forKey: Keys.migratedV109RestoreQuality)
            defaults.set(true, forKey: Keys.migratedV1011ZeroCrash)
        } else {
            if needsV1011Migration {
                // v10.11 Zero-Crash Migration: disable 160 MB Equicord bloat (Go Live quality picker now works natively!)
                self.equicordEnabled = false
                defaults.set(false, forKey: Keys.equicordEnabled)
                defaults.set(true, forKey: Keys.migratedV107AntiCrash)
                defaults.set(true, forKey: Keys.migratedV109RestoreQuality)
                defaults.set(true, forKey: Keys.migratedV1011ZeroCrash)
            } else {
                self.equicordEnabled = defaults.object(forKey: Keys.equicordEnabled) as? Bool ?? false
            }
            if needsV95Migration {
                self.showDesktopTitlebar = true
                defaults.set(true, forKey: Keys.showDesktopTitlebar)
            } else {
                self.showDesktopTitlebar = defaults.object(forKey: Keys.showDesktopTitlebar) as? Bool ?? true
            }
            if needsV93CleanPillMigration || needsV96Migration {
                self.showFloatingControlPill = false
                defaults.set(false, forKey: Keys.showFloatingControlPill)
                defaults.set(true, forKey: Keys.migratedV93CleanPill)
            } else {
                self.showFloatingControlPill = defaults.object(forKey: Keys.showFloatingControlPill) as? Bool ?? false
            }
            self.soundEffectsEnabled = defaults.object(forKey: Keys.soundEffectsEnabled) as? Bool ?? false
        }

        if needsV95Migration {
            self.hookEnabled = true
            defaults.set(true, forKey: Keys.hookEnabled)
            defaults.set(true, forKey: Keys.migratedV95PCBarAndHook)
        } else {
            self.hookEnabled = defaults.object(forKey: Keys.hookEnabled) as? Bool ?? true
        }

        if needsV96Migration {
            self.hookVisible = false
            self.streamProofMode = true
            self.hideKeyboardWhileRecording = true
            defaults.set(false, forKey: Keys.hookVisible)
            defaults.set(true, forKey: Keys.streamProofMode)
            defaults.set(true, forKey: Keys.hideKeyboardWhileRecording)
            defaults.set(true, forKey: Keys.migratedV96StealthClean)
        } else {
            self.hookVisible = defaults.object(forKey: Keys.hookVisible) as? Bool ?? false
            self.streamProofMode = defaults.object(forKey: Keys.streamProofMode) as? Bool ?? true
            self.hideKeyboardWhileRecording = defaults.object(forKey: Keys.hideKeyboardWhileRecording) as? Bool ?? true
        }

        let savedHookScale = defaults.object(forKey: Keys.hookScale) as? Double ?? 1.0
        self.hookScale = min(max(savedHookScale, 0.50), 1.10)

        self.showOverlayHUD = defaults.object(forKey: Keys.showOverlayHUD) as? Bool ?? false

        if needsV97Migration {
            self.callAudioMode = .voiceChat
            self.audioInputRoute = .builtInMic
            self.audioOutputRoute = .auto
            self.voiceX10Enabled = true
            self.voiceX10Gain = 1.0
            self.voiceX10Stereo = true
            self.voiceX10BypassProcessing = false
            self.voiceX10Overdrive = false
            self.hookNativeStealthUI = true
            self.streamProofMode = true
            defaults.set(CallAudioMode.voiceChat.rawValue, forKey: Keys.callAudioMode)
            defaults.set(AudioInputRoute.builtInMic.rawValue, forKey: Keys.audioInputRoute)
            defaults.set(AudioOutputRoute.auto.rawValue, forKey: Keys.audioOutputRoute)
            defaults.set(true, forKey: Keys.voiceX10Enabled)
            defaults.set(1.0, forKey: Keys.voiceX10Gain)
            defaults.set(true, forKey: Keys.voiceX10Stereo)
            defaults.set(false, forKey: Keys.voiceX10BypassProcessing)
            defaults.set(false, forKey: Keys.voiceX10Overdrive)
            defaults.set(true, forKey: Keys.hookNativeStealthUI)
            defaults.set(true, forKey: Keys.streamProofMode)
            defaults.set(true, forKey: Keys.migratedV94VoiceX10)
            defaults.set(true, forKey: Keys.migratedV97TrueModulesAndBT)
            defaults.set(true, forKey: Keys.migratedV1218SafariCleanMic)
            defaults.set(true, forKey: Keys.migratedV1232SafariVoiceIsolation)
        } else {
            let savedAudioMode = defaults.string(forKey: Keys.callAudioMode) ?? CallAudioMode.voiceChat.rawValue
            self.callAudioMode = CallAudioMode(rawValue: savedAudioMode) ?? .voiceChat

            let savedInRoute = defaults.string(forKey: Keys.audioInputRoute) ?? AudioInputRoute.builtInMic.rawValue
            self.audioInputRoute = AudioInputRoute(rawValue: savedInRoute) ?? .builtInMic

            let savedOutRoute = defaults.string(forKey: Keys.audioOutputRoute) ?? AudioOutputRoute.auto.rawValue
            self.audioOutputRoute = AudioOutputRoute(rawValue: savedOutRoute) ?? .auto

            self.voiceX10Enabled = defaults.object(forKey: Keys.voiceX10Enabled) as? Bool ?? true
            let savedX10Gain = defaults.object(forKey: Keys.voiceX10Gain) as? Double ?? 1.0
            self.voiceX10Gain = min(max(savedX10Gain, 1.0), 10.0)
            self.voiceX10Stereo = defaults.object(forKey: Keys.voiceX10Stereo) as? Bool ?? true
            if needsV1218SafariMicMigration {
                // v12.18 SAFARI-IDENTICAL CLEAN MIC MIGRATION:
                // Stop stripping WebKit's native noiseSuppression/echoCancellation/AGC by default!
                self.voiceX10BypassProcessing = false
                defaults.set(false, forKey: Keys.voiceX10BypassProcessing)
                defaults.set(true, forKey: Keys.migratedV1218SafariCleanMic)
            } else {
                self.voiceX10BypassProcessing = defaults.object(forKey: Keys.voiceX10BypassProcessing) as? Bool ?? false
            }
            self.voiceX10Overdrive = defaults.object(forKey: Keys.voiceX10Overdrive) as? Bool ?? false
            self.hookNativeStealthUI = defaults.object(forKey: Keys.hookNativeStealthUI) as? Bool ?? true
        }

        if needsV1232VoiceIsolationMigration {
            // v12.32 SAFARI VOICE ISOLATION MIGRATION:
            // Switch callAudioMode from .rawMeasurement -> .voiceChat so Apple Voice Isolation + AEC work
            // identically to Safari on speaker, wired, BT A2DP Split, and BT HFP! Also release stuck .bluetoothA2DP.
            self.callAudioMode = .voiceChat
            self.btVoiceIsolationEnabled = true
            defaults.set(CallAudioMode.voiceChat.rawValue, forKey: Keys.callAudioMode)
            defaults.set(true, forKey: Keys.btVoiceIsolationEnabled)
            if defaults.string(forKey: Keys.audioOutputRoute) == AudioOutputRoute.bluetoothA2DP.rawValue {
                self.audioOutputRoute = .auto
                defaults.set(AudioOutputRoute.auto.rawValue, forKey: Keys.audioOutputRoute)
            }
            defaults.set(true, forKey: Keys.migratedV1232SafariVoiceIsolation)
        }

        if needsV1231SafariWebRTCMigration {
            // v12.31 SAFARI-REAL WEBRTC DEFAULT:
            // Talk normally via real Discord WebRTC (real Krisp, real Echo Cancellation, real Input Sensitivity).
            // Users can toggle Shakaz UDP (>0 dBFS) on-demand in one tap from Hook HUD or Control Center!
            self.shakazNativeUDPEnabled = false
            self.voiceX10BypassProcessing = false
            self.voiceX10Overdrive = false
            self.voiceX10Gain = 1.0
            defaults.set(false, forKey: Keys.shakazNativeUDPEnabled)
            defaults.set(false, forKey: Keys.voiceX10BypassProcessing)
            defaults.set(false, forKey: Keys.voiceX10Overdrive)
            defaults.set(1.0, forKey: Keys.voiceX10Gain)
            defaults.set(true, forKey: Keys.migratedV1231SafariWebRTCDefault)
        } else {
            self.shakazNativeUDPEnabled = defaults.object(forKey: Keys.shakazNativeUDPEnabled) as? Bool ?? false
        }

        self.krispEnabled = defaults.object(forKey: Keys.krispEnabled) as? Bool ?? false

        let savedGate = defaults.object(forKey: Keys.krispNoiseGateDB) as? Double ?? -45.0
        self.krispNoiseGateDB = min(max(savedGate, -70.0), -10.0)

        let savedGain = defaults.object(forKey: Keys.micInputGain) as? Double ?? 1.0
        self.micInputGain = min(max(savedGain, 0.25), 10.0)

        self.speakerRoutePreferred = defaults.object(forKey: Keys.speakerRoutePreferred) as? Bool ?? true
        if needsV1012Migration {
            // v10.12 ZERO-ECHO DEFAULT: 100% pure native single-stream remote audio (loudspeaker routing handles volume cleanly!)
            self.remoteVoiceBoostPercent = 100.0
            defaults.set(100.0, forKey: Keys.remoteVoiceBoostPercent)
            defaults.set(true, forKey: Keys.migratedV1012CleanAudio)
        } else {
            let savedRemoteBoost = defaults.object(forKey: Keys.remoteVoiceBoostPercent) as? Double ?? 100.0
            self.remoteVoiceBoostPercent = min(max(savedRemoteBoost, 50.0), 300.0)
        }
        self.keepScreenAwake = defaults.object(forKey: Keys.keepScreenAwake) as? Bool ?? true

        self.rpcEnabled = defaults.object(forKey: Keys.rpcEnabled) as? Bool ?? false
        self.rpcAppName = defaults.string(forKey: Keys.rpcAppName) ?? "Discord PC"
        self.rpcDetails = defaults.string(forKey: Keys.rpcDetails) ?? "Equibop iOS Port · Windows Client"
        self.rpcState = defaults.string(forKey: Keys.rpcState) ?? "En línea · Rust + Shakaz 510k"

        let savedActivityRaw = defaults.object(forKey: Keys.rpcActivityType) as? Int ?? RPCActivityType.playing.rawValue
        self.rpcActivityType = RPCActivityType(rawValue: savedActivityRaw) ?? .playing

        self.bgDisplayMode = DiscordBackgroundDisplayMode(rawValue: defaults.string(forKey: Keys.bgDisplayMode) ?? "") ?? .off
        self.bgMediaKind = DiscordBackgroundMediaKind(rawValue: defaults.string(forKey: Keys.bgMediaKind) ?? "") ?? .none
        self.bgLocalFileName = defaults.string(forKey: Keys.bgLocalFileName) ?? ""
        self.bgRemoteURL = defaults.string(forKey: Keys.bgRemoteURL) ?? ""
        self.bgOpacity = min(max(defaults.object(forKey: Keys.bgOpacity) as? Double ?? 0.86, 0.0), 1.0)
        self.bgPanelOpacity = min(max(defaults.object(forKey: Keys.bgPanelOpacity) as? Double ?? 0.68, 0.08), 0.96)
        self.bgCardOpacity = min(max(defaults.object(forKey: Keys.bgCardOpacity) as? Double ?? 0.20, 0.04), 0.90)
        self.bgContrast = min(max(defaults.object(forKey: Keys.bgContrast) as? Double ?? 1.08, 0.50), 2.00)
        self.bgBrightness = min(max(defaults.object(forKey: Keys.bgBrightness) as? Double ?? 0.92, 0.20), 1.80)
        self.bgSaturation = min(max(defaults.object(forKey: Keys.bgSaturation) as? Double ?? 1.12, 0.00), 2.00)
        self.bgBlur = min(max(defaults.object(forKey: Keys.bgBlur) as? Double ?? 0.0, 0.0), 32.0)
        self.bgHueDegrees = min(max(defaults.object(forKey: Keys.bgHueDegrees) as? Double ?? 0.0, -180.0), 180.0)
        self.bgTintHex = defaults.string(forKey: Keys.bgTintHex) ?? "#5865f2"
        self.bgTintOpacity = min(max(defaults.object(forKey: Keys.bgTintOpacity) as? Double ?? 0.14, 0.0), 0.85)
        self.bgBaseHex = defaults.string(forKey: Keys.bgBaseHex) ?? "#0d1017"
        self.bgAccentHex = defaults.string(forKey: Keys.bgAccentHex) ?? "#5865f2"
        self.bgBorderHex = defaults.string(forKey: Keys.bgBorderHex) ?? "#ffffff"
        self.bgBorderOpacity = min(max(defaults.object(forKey: Keys.bgBorderOpacity) as? Double ?? 0.12, 0.0), 0.45)
        self.bgVignette = min(max(defaults.object(forKey: Keys.bgVignette) as? Double ?? 0.28, 0.0), 1.0)
        self.bgZoom = min(max(defaults.object(forKey: Keys.bgZoom) as? Double ?? 1.0, 1.0), 2.5)
        self.bgOffsetX = min(max(defaults.object(forKey: Keys.bgOffsetX) as? Double ?? 0.0, -0.5), 0.5)
        self.bgOffsetY = min(max(defaults.object(forKey: Keys.bgOffsetY) as? Double ?? 0.0, -0.5), 0.5)
        self.bgVideoSpeed = min(max(defaults.object(forKey: Keys.bgVideoSpeed) as? Double ?? 1.0, 0.25), 2.0)
        self.bgVideoPaused = defaults.object(forKey: Keys.bgVideoPaused) as? Bool ?? false
        self.bgBannerHeight = min(max(defaults.object(forKey: Keys.bgBannerHeight) as? Double ?? 220.0, 100.0), 460.0)
        self.bgFitMode = DiscordBackgroundFitMode(rawValue: defaults.string(forKey: Keys.bgFitMode) ?? "") ?? .cover
        self.bgPresetName = defaults.string(forKey: Keys.bgPresetName) ?? "Cristal Pro"
    }

    func applyBackgroundPreset(_ preset: String) {
        isBatchUpdatingTheme = true
        defer {
            isBatchUpdatingTheme = false
            NotificationCenter.default.post(name: .discordThemeDidChange, object: nil)
        }
        bgPresetName = preset
        switch preset {
        case "Cristal Pro":
            bgBaseHex = "#0d1017"
            bgAccentHex = "#5865f2"
            bgTintHex = "#5865f2"
            bgBorderHex = "#ffffff"
            bgPanelOpacity = 0.64
            bgCardOpacity = 0.22
            bgOpacity = 0.88
            bgContrast = 1.10
            bgBrightness = 0.92
            bgSaturation = 1.15
            bgBlur = 0.0
            bgTintOpacity = 0.12
            bgVignette = 0.28
        case "Cyber Neon":
            bgBaseHex = "#090b16"
            bgAccentHex = "#00e5ff"
            bgTintHex = "#7c3aed"
            bgBorderHex = "#38bdf8"
            bgPanelOpacity = 0.56
            bgCardOpacity = 0.24
            bgOpacity = 0.94
            bgContrast = 1.24
            bgBrightness = 0.96
            bgSaturation = 1.38
            bgBlur = 0.0
            bgTintOpacity = 0.22
            bgVignette = 0.36
        case "Crimson Dark":
            bgBaseHex = "#14090d"
            bgAccentHex = "#f43f5e"
            bgTintHex = "#be123c"
            bgBorderHex = "#fda4af"
            bgPanelOpacity = 0.62
            bgCardOpacity = 0.22
            bgOpacity = 0.90
            bgContrast = 1.18
            bgBrightness = 0.88
            bgSaturation = 1.22
            bgBlur = 2.0
            bgTintOpacity = 0.20
            bgVignette = 0.42
        case "Esmeralda":
            bgBaseHex = "#081411"
            bgAccentHex = "#10b981"
            bgTintHex = "#059669"
            bgBorderHex = "#6ee7b7"
            bgPanelOpacity = 0.60
            bgCardOpacity = 0.20
            bgOpacity = 0.88
            bgContrast = 1.12
            bgBrightness = 0.94
            bgSaturation = 1.18
            bgBlur = 1.5
            bgTintOpacity = 0.16
            bgVignette = 0.30
        case "Banner Limpio":
            if bgDisplayMode == .off { bgDisplayMode = .banner }
            else { bgDisplayMode = .banner }
            bgBannerHeight = 230.0
            bgBaseHex = "#11131a"
            bgAccentHex = "#5865f2"
            bgTintHex = "#1e293b"
            bgBorderHex = "#ffffff"
            bgPanelOpacity = 0.82
            bgOpacity = 0.94
            bgContrast = 1.10
            bgBrightness = 0.95
            bgSaturation = 1.10
            bgBlur = 0.0
            bgTintOpacity = 0.10
            bgVignette = 0.24
        default:
            break
        }
        if bgDisplayMode == .off {
            bgDisplayMode = (bgMediaKind == .none && bgRemoteURL.isEmpty) ? .ambient : .full
        }
    }

    func voiceX10ConfigJSON() -> String {
        let payload: [String: Any] = [
            "enabled": voiceX10Enabled,
            "nativeUdpEnabled": shakazNativeUDPEnabled,
            "gain": min(max(voiceX10Gain, 1.0), 10.0),
            "stereo": voiceX10Stereo,
            "bypassProcessing": voiceX10BypassProcessing,
            "overdrive": voiceX10Overdrive,
            "bitrateKbps": 510,
            "baseBitratePerChKbps": 192,
            "engineProfile": "shakaz",
            "moduleName": "Shakaz Voice Engine 510k"
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else {
            return "{\"enabled\":true,\"nativeUdpEnabled\":false,\"gain\":1,\"stereo\":true,\"bypassProcessing\":false,\"overdrive\":false,\"bitrateKbps\":510,\"baseBitratePerChKbps\":192,\"engineProfile\":\"shakaz\",\"moduleName\":\"Shakaz Voice Engine 510k\"}"
        }
        return json
    }

    func applyBluetoothA2DPSplitPreset() {
        let prevBatch = isBatchUpdatingAudioRoute
        isBatchUpdatingAudioRoute = true
        audioOutputRoute = .bluetoothA2DP
        audioInputRoute = .builtInMic
        isBatchUpdatingAudioRoute = prevBatch
        DiscordVoiceModule.shared.applyCurrentRoutePreferences()
        NotificationCenter.default.post(name: .discordAudioRouteDidChange, object: nil)
    }

    func applyBluetoothHFPPreset() {
        let prevBatch = isBatchUpdatingAudioRoute
        isBatchUpdatingAudioRoute = true
        audioOutputRoute = .auto
        audioInputRoute = .bluetoothHFP
        isBatchUpdatingAudioRoute = prevBatch
        DiscordVoiceModule.shared.applyCurrentRoutePreferences()
        NotificationCenter.default.post(name: .discordAudioRouteDidChange, object: nil)
    }

    func resetDefaults() {
        releaseChannel = .stable
        scaleMode = .auto
        customZoom = 0.65
        customZoomHeight = 0.65
        lockZoomAspect = false
        respectHorizontalSafeArea = false
        pcAspectFit16x9 = true
        btVoiceIsolationEnabled = true
        orientationMode = .auto
        fullDesktopNativeShim = true
        equicordEnabled = false
        showDesktopTitlebar = true
        showOverlayHUD = false
        showFloatingControlPill = false
        callAudioMode = .voiceChat
        audioInputRoute = .builtInMic
        audioOutputRoute = .auto
        shakazNativeUDPEnabled = false
        voiceX10Enabled = true
        voiceX10Gain = 1.0
        voiceX10Stereo = true
        voiceX10BypassProcessing = false
        voiceX10Overdrive = false
        hookEnabled = true
        hookVisible = false
        hookNativeStealthUI = true
        hookScale = 1.0
        streamProofMode = true
        hideKeyboardWhileRecording = true
        krispEnabled = false
        krispNoiseGateDB = -45.0
        micInputGain = 1.0
        soundEffectsEnabled = false
        speakerRoutePreferred = true
        remoteVoiceBoostPercent = 100.0
        keepScreenAwake = true
        rpcEnabled = false
        rpcAppName = "Discord PC"
        rpcDetails = "Equibop iOS Port · Windows Client"
        rpcState = "En línea · Rust + Shakaz 510k"
        rpcActivityType = .playing
        resetBackgroundDefaults()
    }

    func resetBackgroundDefaults() {
        isBatchUpdatingTheme = true
        defer {
            isBatchUpdatingTheme = false
            NotificationCenter.default.post(name: .discordThemeDidChange, object: nil)
        }
        bgDisplayMode = .off
        bgMediaKind = .none
        bgLocalFileName = ""
        bgRemoteURL = ""
        bgOpacity = 0.86
        bgPanelOpacity = 0.68
        bgCardOpacity = 0.20
        bgContrast = 1.08
        bgBrightness = 0.92
        bgSaturation = 1.12
        bgBlur = 0.0
        bgHueDegrees = 0.0
        bgTintHex = "#5865f2"
        bgTintOpacity = 0.14
        bgBaseHex = "#0d1017"
        bgAccentHex = "#5865f2"
        bgBorderHex = "#ffffff"
        bgBorderOpacity = 0.12
        bgVignette = 0.28
        bgZoom = 1.0
        bgOffsetX = 0.0
        bgOffsetY = 0.0
        bgVideoSpeed = 1.0
        bgVideoPaused = false
        bgBannerHeight = 220.0
        bgFitMode = .cover
        bgPresetName = "Cristal Pro"
    }
}
