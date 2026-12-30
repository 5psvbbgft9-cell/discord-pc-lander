import AVFoundation
import Combine
import Foundation
import UIKit

enum DiscordSoundEffect: String {
    case mute
    case unmute
    case deafen
    case undeafen
    case callJoin
    case callLeave
}

@MainActor
final class OrientationManager: ObservableObject {
    static let shared = OrientationManager()

    @Published private(set) var currentMode: OrientationMode = .auto

    var supportedMask: UIInterfaceOrientationMask {
        switch currentMode {
        case .auto:
            return [.portrait, .landscapeLeft, .landscapeRight]
        case .landscape:
            return [.landscapeLeft, .landscapeRight]
        case .portrait:
            return .portrait
        }
    }

    private init() {}

    func apply(_ mode: OrientationMode) {
        currentMode = mode
        let targetMask = supportedMask

        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            let preferences = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: targetMask)
            windowScene.requestGeometryUpdate(preferences) { _ in }
        }
    }
}

@MainActor
final class DiscordVoiceModule: ObservableObject {
    static let shared = DiscordVoiceModule()

    @Published private(set) var isCallActive: Bool = false
    @Published private(set) var isMicTestActive: Bool = false
    @Published private(set) var currentMicLevelDB: Float = -80.0
    @Published private(set) var activeRouteName: String = "Altavoz"
    @Published private(set) var activeInputRouteName: String = "Micrófono iPhone"
    @Published private(set) var isBluetoothConnected: Bool = false
    @Published private(set) var isA2DPSplitActive: Bool = false
    @Published private(set) var micAuthorized: Bool = false
    @Published private(set) var cameraAuthorized: Bool = false
    @Published private(set) var webRTCInitialized: Bool = true
    @Published private(set) var nativeMicActive: Bool = false
    @Published private(set) var nativeMicPacketsSent: Int = 0
    @Published private(set) var nativeMicInputLevelDB: Float = -80.0

    private var activeMode: CallAudioMode = .rawMeasurement
    private var activeSpeakerPreferred: Bool = true
    private var lastAppliedRawMeasurement: Bool = false
    private var lastAppliedInputRoute: AudioInputRoute = .builtInMic
    private var lastAppliedOutputRoute: AudioOutputRoute = .auto
    private var hasActivatedSession: Bool = false
    private var isApplyingSession: Bool = false
    private var lastRouteReassertAt: CFAbsoluteTime = 0
    private var postStartReassertTask: Task<Void, Never>?
    private var pendingEndCallTask: Task<Void, Never>?
    private(set) var isHostingUnifiedRXEngine: Bool = false
    private var nativeMicEngine: AVAudioEngine?
    private var nativeMicRXNode: AVAudioSourceNode?
    private var nativeMicVoiceProcessingActive: Bool = false
    private var nativeMicConfigObserver: NSObjectProtocol?
    private var nativeMicHealthTask: Task<Void, Never>?
    private var nativeMicRestartTask: Task<Void, Never>?
    private var resumeNativeMicAfterInterruption: Bool = false
    private var nativeMicRetryCount: Int = 0
    /// Callback delivering compact Base64 Int16 mono PCM frames (48 kHz / hardware rate) to WKWebView AudioBridge.
    var onNativeMicPCMChunk: (@Sendable (String, Double) -> Void)?
    var onNativeMicFailed: (@MainActor () -> Void)?
    var onBluetoothStateChanged: (@MainActor (Bool) -> Void)?

    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?

    private var micTestEngine: AVAudioEngine?
    private var sfxPlayer: AVAudioPlayer?
    private var cachedSFXBuffers: [DiscordSoundEffect: Data] = [:]

    private init() {
        // v10.6: Do NOT touch RTCAudioSession.sharedInstance() in host process —
        // avoids ~30 MB libwebrtc AudioDeviceModule RAM overhead and AVAudioSession fights with WKWebView.
        webRTCInitialized = true
        refreshPermissionStatus()
        refreshActiveRouteName()
        installAudioObservers()
    }

    func registerModule() {
        refreshPermissionStatus()
        refreshActiveRouteName()
        let prefs = DiscordPreferences.shared
        let status: DiscordModuleStatus = (isCallActive || isMicTestActive || prefs.voiceX10Enabled) ? .active : .standby
        let detail = currentStatusDetail()
        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_voice",
                displayName: "Shakaz Voice Engine 510k + Audio A2DP",
                windowsBinary: "shakaz/discord_voice.node (510k)",
                iosFramework: "AVAudioSession A2DP Split + Native 48kHz Mic Tap + Opus 510k Stereo",
                version: "Shakaz 510k (10.25.0)",
                status: status,
                detail: detail
            )
        )
    }

    func syncX10ModuleStatus() {
        syncRegistryStatus()
    }

    func clearSFXCache() {
        cachedSFXBuffers.removeAll(keepingCapacity: false)
    }

    func refreshPermissionStatus() {
        micAuthorized = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        cameraAuthorized = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
    }

    func requestMediaPermissionsIfNeeded() {
        if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshPermissionStatus()
                }
            }
        }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refreshPermissionStatus()
                }
            }
        }
    }

    /// v10.5 HANDS-OFF IDLE AUDIO:
    /// Do NOT force AVAudioSession.setCategory(.ambient, .mixWithOthers) at launch or call end!
    /// Leaving AVAudioSession untouched lets WKWebView GPUProcess configure CoreAudio VoiceIO
    /// cleanly on its own (100% identical to Mobile Safari) with zero category collision.
    func configureIdleAudio() {
        guard !isCallActive, !isMicTestActive else { return }
        refreshActiveRouteName()
        syncRegistryStatus()
    }

    private func shouldManageCustomAVAudioSession(session: AVAudioSession, prefs: DiscordPreferences) -> Bool {
        if nativeMicActive { return true }
        if hasBluetoothAvailable(session: session) { return true }
        if prefs.audioOutputRoute != .auto { return true }
        if prefs.audioInputRoute == .bluetoothHFP { return true }
        return false
    }

    /// Called synchronously BEFORE WebKit grants getUserMedia so AVAudioSession is already in
    /// `.playAndRecord` BEFORE GPUProcess opens VoiceIO — zero category collision or mic silence!
    func prepareAndBeginCallAudio(mode: CallAudioMode, speakerPreferred: Bool) {
        pendingEndCallTask?.cancel()
        pendingEndCallTask = nil
        if isMicTestActive {
            stopMicLevelTest()
        }
        if nativeMicActive && isCallActive {
            syncRegistryStatus()
            return
        }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        let btPresent = hasBluetoothAvailable(session: session)
            || prefs.audioOutputRoute == .bluetoothA2DP
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        isCallActive = true
        // v10.6 HANDS-OFF SAFARI-IDENTICAL NON-BT AUDIO:
        // Without Bluetooth or explicit user route override, NEVER hijack AVAudioSession from
        // WKWebView GPUProcess! Let iOS WebKit open VoiceIO natively just like Safari!
        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred, allowForceCycle: false)
        if btPresent {
            schedulePostStartRouteGuard()
        }
        syncRegistryStatus()
    }

    /// Called exclusively when WKUIDelegate grants WebKit's own `origGetUserMedia` permission.
    /// Ensures Bluetooth HFP (`.allowBluetooth`) is available whenever Bluetooth is connected
    /// so WebKit GPUProcess NEVER rejects `getUserMedia` with `NotFoundError` ("Micrófono no encontrado").
    func prepareAndBeginCallAudioForWebKit(mode: CallAudioMode, speakerPreferred: Bool) {
        pendingEndCallTask?.cancel()
        pendingEndCallTask = nil
        if isMicTestActive {
            stopMicLevelTest()
        }
        if nativeMicActive && isCallActive {
            syncRegistryStatus()
            return
        }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        isCallActive = true

        let btPresent = hasBluetoothAvailable(session: session)
        if btPresent {
            isApplyingSession = true
            lastRouteReassertAt = CFAbsoluteTimeGetCurrent()
            defer { isApplyingSession = false }
            let options: AVAudioSession.CategoryOptions = [.allowBluetooth, .allowBluetoothA2DP]
            let hfpMode: AVAudioSession.Mode = (mode == .rawMeasurement) ? .default : .voiceChat
            do {
                try session.setCategory(.playAndRecord, mode: hfpMode, options: options)
                if prefs.audioInputRoute == .bluetoothHFP,
                   let hfpMic = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP }) {
                    try? session.setPreferredInput(hfpMic)
                } else {
                    try? session.setPreferredInput(nil)
                }
                try session.setActive(true, options: [])
                hasActivatedSession = true
            } catch {
                // Allow WebKit to claim CoreAudio cleanly on transient errors.
            }
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }

        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred, allowForceCycle: false)
        syncRegistryStatus()
    }

    func beginCallAudio(mode: CallAudioMode, speakerPreferred: Bool) {
        pendingEndCallTask?.cancel()
        pendingEndCallTask = nil
        if isMicTestActive {
            stopMicLevelTest()
        }
        // If Native AVAudioEngine Mic Bridge is already running, do NOT re-call setCategory()
        // on top of a running AVAudioEngine!
        if nativeMicActive && isCallActive {
            syncRegistryStatus()
            return
        }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        let btPresent = hasBluetoothAvailable(session: session)
            || prefs.audioOutputRoute == .bluetoothA2DP
        // v10.11 LOUD SPEAKER FIX FOR NON-BT CALLS:
        // On non-BT default Auto calls, NEVER hijack AVAudioSession category/mixWithOthers from WebKit
        // (keeps hardware mic 100% alive), BUT gently route playback from iOS's tiny earpiece
        // (`.builtInReceiver`, ~20% volume) to the full-power loudspeaker (`.speaker`) when preferred!
        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            isCallActive = true
            activeMode = mode
            activeSpeakerPreferred = speakerPreferred
            if speakerPreferred && !btPresent && !hasExternalAudioRoute(session: session) {
                isApplyingSession = true
                try? session.overrideOutputAudioPort(.speaker)
                isApplyingSession = false
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard let self, self.isCallActive, self.activeSpeakerPreferred else { return }
                    let s = AVAudioSession.sharedInstance()
                    if !self.hasBluetoothAvailable(session: s) && !self.hasExternalAudioRoute(session: s) {
                        if s.currentRoute.outputs.contains(where: { $0.portType == .builtInReceiver }) {
                            self.isApplyingSession = true
                            try? s.overrideOutputAudioPort(.speaker)
                            self.isApplyingSession = false
                            self.refreshActiveRouteName()
                            self.syncRegistryStatus()
                        }
                    }
                }
            }
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }
        let desiredRaw = (mode == .rawMeasurement) || (prefs.voiceX10Enabled && prefs.voiceX10BypassProcessing)
        let sameConfig = isCallActive
            && activeMode == mode
            && activeSpeakerPreferred == speakerPreferred
            && lastAppliedRawMeasurement == desiredRaw
            && lastAppliedInputRoute == prefs.audioInputRoute
            && lastAppliedOutputRoute == prefs.audioOutputRoute
            && !needsRouteCorrection(session: session)
        if sameConfig {
            return
        }

        isCallActive = true
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred, allowForceCycle: false)
        if btPresent {
            schedulePostStartRouteGuard()
        }
        syncRegistryStatus()
    }

    func endCallAudio() {
        // v10.21 VC-SWITCH GRACE WINDOW (2.2s):
        // Rapidly switching across multiple VCs fires callEnded -> callStarted back-to-back.
        // Coalescing teardown prevents tearing down & rebuilding CoreAudio / AVAudioSession 4x in 5s!
        pendingEndCallTask?.cancel()
        pendingEndCallTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled, let self else { return }
            self.pendingEndCallTask = nil
            self.performImmediateEndCallAudio()
        }
    }

    private func performImmediateEndCallAudio() {
        stopNativeMicCapture()
        isCallActive = false
        postStartReassertTask?.cancel()
        postStartReassertTask = nil

        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        if shouldManageCustomAVAudioSession(session: session, prefs: prefs) || hasActivatedSession {
            isApplyingSession = true
            try? session.setPreferredInput(nil)
            try? session.overrideOutputAudioPort(.none)
            isApplyingSession = false
        } else if activeSpeakerPreferred {
            isApplyingSession = true
            try? session.overrideOutputAudioPort(.none)
            isApplyingSession = false
        }

        configureIdleAudio()
        syncRegistryStatus()
    }

    func updateActiveCallPreferences(mode: CallAudioMode, speakerPreferred: Bool) {
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        guard isCallActive else {
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        if shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            applyCallSession(mode: mode, speakerPreferred: speakerPreferred, allowForceCycle: false)
        } else {
            refreshActiveRouteName()
        }
        syncRegistryStatus()
    }

    func applyCurrentRoutePreferences() {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()
        activeMode = prefs.callAudioMode
        activeSpeakerPreferred = prefs.speakerRoutePreferred
        if isMicTestActive {
            applyCallSession(mode: prefs.callAudioMode, speakerPreferred: prefs.speakerRoutePreferred, allowForceCycle: true)
        } else if isCallActive {
            // Guard non-BT default calls so changing preferences NEVER hijacks WebKit's native VoiceIO!
            if shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
                applyCallSession(
                    mode: prefs.callAudioMode,
                    speakerPreferred: prefs.speakerRoutePreferred,
                    allowForceCycle: !nativeMicActive
                )
                if hasBluetoothAvailable(session: session) || prefs.audioOutputRoute == .bluetoothA2DP {
                    schedulePostStartRouteGuard()
                }
            } else {
                refreshActiveRouteName()
            }
        } else {
            refreshActiveRouteName()
        }
        syncRegistryStatus()
    }

    func reassertAudioRouteNow() {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()
        if nativeMicActive && isCallActive {
            startNativeMicCapture()
            syncRegistryStatus()
            return
        }
        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) && !isCallActive {
            refreshActiveRouteName()
            syncRegistryStatus()
            return
        }
        applyCallSession(mode: prefs.callAudioMode, speakerPreferred: prefs.speakerRoutePreferred, allowForceCycle: true)
        if isCallActive {
            schedulePostStartRouteGuard()
        }
        syncRegistryStatus()
    }

    /// Returns real iOS AVAudioSession input devices (iPhone mic, Bluetooth HFP/AirPods, wired/USB mics)
    /// so Discord Desktop mic selector submenu can list & switch every physical input natively.
    func availableInputDevicesJSON() -> String {
        let session = AVAudioSession.sharedInstance()
        let inputs = session.availableInputs ?? []
        var items: [[String: Any]] = []
        for port in inputs {
            let isBT = (port.portType == .bluetoothHFP || port.portType == .bluetoothA2DP || port.portType == .bluetoothLE)
            let isBuiltIn = (port.portType == .builtInMic)
            let isWired = (port.portType == .headsetMic || port.portType == .usbAudio || port.portType == .lineIn)
            let tag: String
            if isBT {
                tag = "bt"
            } else if isWired {
                tag = "wired"
            } else if isBuiltIn {
                tag = "builtin"
            } else {
                tag = "other"
            }
            items.append([
                "uid": port.uid,
                "name": port.portName,
                "portType": port.portType.rawValue,
                "tag": tag
            ])
        }
        if let data = try? JSONSerialization.data(withJSONObject: items),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return "[]"
    }

    func handleDiscordDeviceSelection(inputHint: String?, outputHint: String?) {
        let prefs = DiscordPreferences.shared
        if let rawHint = inputHint, !rawHint.isEmpty {
            let inputHintLower = rawHint.lowercased()
            let session = AVAudioSession.sharedInstance()
            if let exactPort = session.availableInputs?.first(where: {
                $0.uid == rawHint || $0.portName.lowercased() == inputHintLower
            }) {
                try? session.setPreferredInput(exactPort)
                if exactPort.portType == .bluetoothHFP {
                    if prefs.audioInputRoute != .bluetoothHFP { prefs.audioInputRoute = .bluetoothHFP }
                } else if exactPort.portType == .builtInMic {
                    if prefs.audioInputRoute != .builtInMic { prefs.audioInputRoute = .builtInMic }
                }
                refreshActiveRouteName()
                syncRegistryStatus()
            } else if inputHintLower.contains("iphone") || inputHintLower.contains("builtin") || inputHintLower.contains("integrado") || inputHintLower.contains("yeti") || inputHintLower.contains("shakaz") {
                if prefs.audioInputRoute != .builtInMic {
                    prefs.audioInputRoute = .builtInMic
                } else {
                    applyCurrentRoutePreferences()
                }
            } else if inputHintLower.contains("bluetooth") || inputHintLower.contains("hfp") || inputHintLower.contains("airpods") || inputHintLower.contains("headset") || inputHintLower.contains("usb") {
                if prefs.audioInputRoute != .bluetoothHFP {
                    prefs.audioInputRoute = .bluetoothHFP
                } else {
                    applyCurrentRoutePreferences()
                }
            }
        }

        if let outputHint = outputHint?.lowercased(), !outputHint.isEmpty {
            if outputHint.contains("bluetooth") || outputHint.contains("a2dp") || outputHint.contains("airpods") || outputHint.contains("audífono") || outputHint.contains("headphone") {
                if prefs.audioOutputRoute != .bluetoothA2DP {
                    prefs.audioOutputRoute = .bluetoothA2DP
                } else {
                    applyCurrentRoutePreferences()
                }
            } else if outputHint.contains("speaker") || outputHint.contains("altavoz") {
                if prefs.audioOutputRoute != .speaker {
                    prefs.audioOutputRoute = .speaker
                } else {
                    applyCurrentRoutePreferences()
                }
            } else if outputHint.contains("receiver") || outputHint.contains("auricular") {
                if prefs.audioOutputRoute != .receiver {
                    prefs.audioOutputRoute = .receiver
                } else {
                    applyCurrentRoutePreferences()
                }
            }
        }
    }

    func startMicLevelTest() {
        guard !isMicTestActive else { return }

        let authStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if authStatus == .notDetermined {
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.refreshPermissionStatus()
                    if granted {
                        self.startMicLevelTest()
                    }
                }
            }
            return
        }

        guard authStatus == .authorized else {
            refreshPermissionStatus()
            currentMicLevelDB = -80.0
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_voice",
                status: .unavailable,
                detail: "Permiso de micrófono denegado"
            )
            return
        }

        let prefs = DiscordPreferences.shared
        applyCallSession(mode: prefs.callAudioMode, speakerPreferred: prefs.speakerRoutePreferred)

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        guard format.channelCount > 0, format.sampleRate > 0 else {
            currentMicLevelDB = -80.0
            return
        }

        let throttle = MicTapThrottle(minInterval: 0.045)
        let krispEnabled = prefs.krispEnabled
        let noiseGateDB = Float(prefs.krispNoiseGateDB)
        let effectiveGain = prefs.voiceX10Enabled ? prefs.voiceX10Gain : prefs.micInputGain
        let micGain = Float(max(0.1, min(10.0, effectiveGain)))
        let sampleRate = Float(format.sampleRate)

        Self.installMicTap(
            on: inputNode,
            format: format,
            throttle: throttle,
            sampleRate: sampleRate,
            krispEnabled: krispEnabled,
            noiseGateDB: noiseGateDB,
            inputGain: micGain
        ) { [weak self] db in
            Task { @MainActor [weak self] in
                guard let self, self.isMicTestActive else { return }
                self.currentMicLevelDB = db
            }
        }

        do {
            engine.prepare()
            try engine.start()
            micTestEngine = engine
            isMicTestActive = true
            currentMicLevelDB = -80.0
            refreshActiveRouteName()
            syncRegistryStatus()
        } catch {
            inputNode.removeTap(onBus: 0)
            engine.stop()
            micTestEngine = nil
            isMicTestActive = false
            currentMicLevelDB = -80.0
            if !isCallActive {
                configureIdleAudio()
            }
        }
    }

    func stopMicLevelTest() {
        if let engine = micTestEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            micTestEngine = nil
        }

        let wasActive = isMicTestActive
        isMicTestActive = false
        currentMicLevelDB = -80.0

        guard wasActive else { return }

        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        if isCallActive {
            if shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
                applyCallSession(
                    mode: activeMode,
                    speakerPreferred: activeSpeakerPreferred,
                    allowForceCycle: !nativeMicActive
                )
            } else {
                refreshActiveRouteName()
            }
        } else {
            if shouldManageCustomAVAudioSession(session: session, prefs: prefs) || hasActivatedSession {
                isApplyingSession = true
                try? session.setPreferredInput(nil)
                try? session.overrideOutputAudioPort(.none)
                isApplyingSession = false
            }
            configureIdleAudio()
        }
        syncRegistryStatus()
    }

    func playSoundEffect(_ effect: DiscordSoundEffect) {
        guard DiscordPreferences.shared.soundEffectsEnabled else { return }

        if !hasActivatedSession && !isCallActive && !isMicTestActive {
            configureIdleAudio()
        }

        let wavData: Data
        if let cached = cachedSFXBuffers[effect] {
            wavData = cached
        } else {
            let synthesized = Self.synthesizeWAV(for: effect)
            cachedSFXBuffers[effect] = synthesized
            wavData = synthesized
        }

        guard !wavData.isEmpty else { return }

        do {
            let player = try AVAudioPlayer(data: wavData, fileTypeHint: AVFileType.wav.rawValue)
            player.volume = 0.65
            player.prepareToPlay()
            player.play()
            sfxPlayer = player
        } catch {
            // Ignore transient audio playback errors cleanly.
        }
    }

    // MARK: - CoreAudio Route Engine (Bluetooth A2DP Hi-Fi + iPhone Mic Split Fix)

    private func schedulePostStartRouteGuard() {
        postStartReassertTask?.cancel()
        postStartReassertTask = Task { @MainActor [weak self] in
            let delaysNs: [UInt64] = [250_000_000, 500_000_000, 850_000_000, 1_600_000_000]
            for delay in delaysNs {
                try? await Task.sleep(nanoseconds: delay)
                guard !Task.isCancelled, let self, self.isCallActive else { return }
                let session = AVAudioSession.sharedInstance()
                let prefs = DiscordPreferences.shared
                guard self.shouldManageCustomAVAudioSession(session: session, prefs: prefs) else {
                    self.refreshActiveRouteName()
                    return
                }
                if self.nativeMicActive && self.shouldUseA2DPSplit(session: session, prefs: prefs) && self.isStuckOnHFP(session: session) {
                    self.scheduleNativeMicRestart(delayNs: 180_000_000)
                    return
                }
                if self.needsRouteCorrection(session: session) {
                    self.applyCallSession(
                        mode: self.activeMode,
                        speakerPreferred: self.activeSpeakerPreferred,
                        allowForceCycle: !self.nativeMicActive
                    )
                    self.syncRegistryStatus()
                } else {
                    self.refreshActiveRouteName()
                }
            }
        }
    }

    private func hasBluetoothAvailable(session: AVAudioSession) -> Bool {
        let btOutputPorts: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothHFP, .bluetoothLE]
        if session.currentRoute.outputs.contains(where: { btOutputPorts.contains($0.portType) }) {
            return true
        }
        if let inputs = session.availableInputs,
           inputs.contains(where: { $0.portType == .bluetoothHFP || $0.portType == .bluetoothLE }) {
            return true
        }
        return false
    }

    private func isStuckOnHFP(session: AVAudioSession) -> Bool {
        session.currentRoute.outputs.contains(where: { $0.portType == .bluetoothHFP })
            || session.currentRoute.inputs.contains(where: { $0.portType == .bluetoothHFP })
    }

    private func selectPreferredBuiltInMic(on session: AVAudioSession) {
        guard let builtInMic = session.availableInputs?.first(where: { $0.portType == .builtInMic }) else {
            return
        }
        if let dataSources = builtInMic.dataSources, !dataSources.isEmpty {
            let preferredSource =
                dataSources.first(where: {
                    $0.orientation == .bottom || $0.dataSourceName.localizedCaseInsensitiveContains("bottom")
                })
                ?? dataSources.first(where: {
                    $0.orientation == .front || $0.dataSourceName.localizedCaseInsensitiveContains("front")
                })
            if let preferredSource {
                // v12.13: Apple hardware directional beamforming rejects room noise behind/around the phone.
                if DiscordPreferences.shared.btVoiceIsolationEnabled,
                   let patterns = preferredSource.supportedPolarPatterns,
                   patterns.contains(.cardioid) {
                    try? preferredSource.setPreferredPolarPattern(.cardioid)
                }
                try? builtInMic.setPreferredDataSource(preferredSource)
            }
        }
        try? session.setPreferredInput(builtInMic)
    }

    private func shouldUseA2DPSplit(session: AVAudioSession, prefs: DiscordPreferences) -> Bool {
        guard prefs.audioInputRoute != .bluetoothHFP else { return false }
        guard prefs.audioOutputRoute != .speaker && prefs.audioOutputRoute != .receiver else { return false }
        if prefs.audioOutputRoute == .bluetoothA2DP {
            return true
        }
        return hasBluetoothAvailable(session: session) || hasExternalAudioRoute(session: session)
    }

    private func needsRouteCorrection(session: AVAudioSession) -> Bool {
        let prefs = DiscordPreferences.shared
        let wantsA2DPSplit = shouldUseA2DPSplit(session: session, prefs: prefs)

        if wantsA2DPSplit {
            if session.mode == .voiceChat {
                return true
            }
            if isStuckOnHFP(session: session) {
                return true
            }
            if hasBluetoothAvailable(session: session) &&
                session.currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker || $0.portType == .builtInReceiver }) {
                return true
            }
        } else if prefs.audioOutputRoute == .speaker {
            if !session.currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker }) {
                return true
            }
        } else if prefs.audioOutputRoute == .receiver {
            if !session.currentRoute.outputs.contains(where: { $0.portType == .builtInReceiver }) {
                return true
            }
        } else if prefs.audioInputRoute == .bluetoothHFP {
            let hasHFPInput = session.availableInputs?.contains(where: { $0.portType == .bluetoothHFP }) ?? false
            if hasHFPInput && !session.currentRoute.inputs.contains(where: { $0.portType == .bluetoothHFP }) {
                return true
            }
        }
        return false
    }

    private func applyCallSession(mode: CallAudioMode, speakerPreferred: Bool, allowForceCycle: Bool = false) {
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        let useRawMeasurement = (mode == .rawMeasurement) || (prefs.voiceX10Enabled && prefs.voiceX10BypassProcessing)
        let wantsA2DPSplit = shouldUseA2DPSplit(session: session, prefs: prefs)
        let btAvailable = hasBluetoothAvailable(session: session)

        let sessionMode: AVAudioSession.Mode
        // CRITICAL iOS 17/18/26 FIX (v10.6): NEVER put `.mixWithOthers` on `.playAndRecord`!
        // `.mixWithOthers` tells CoreAudio to treat the app as a passive mixer and causes
        // WKWebView's GPUProcess getUserMedia microphone capture to deliver all-zero silence!
        var options: AVAudioSession.CategoryOptions = []

        let allowMeasurement = useRawMeasurement && isMicTestActive
        if prefs.audioOutputRoute == .speaker {
            sessionMode = allowMeasurement ? .measurement : .default
            options.insert(.defaultToSpeaker)
        } else if prefs.audioOutputRoute == .receiver {
            sessionMode = allowMeasurement ? .measurement : .voiceChat
        } else if prefs.audioInputRoute == .bluetoothHFP {
            sessionMode = allowMeasurement ? .measurement : .voiceChat
            options.insert(.allowBluetooth)
            options.insert(.allowBluetoothA2DP)
        } else if wantsA2DPSplit {
            // v10.9 CROSS-PROCESS BT A2DP + iPHONE MIC FIX:
            // Host App runs AVAudioEngine (iPhone built-in mic) while WebKit GPUProcess plays Discord
            // voice to Bluetooth 48 kHz Stereo A2DP (`navigator.audioSession.type = "playback"`).
            // `.mixWithOthers` is MANDATORY here so GPUProcess playback and Host AVAudioEngine NEVER
            // interrupt each other in CoreAudio, while omitting `.allowBluetooth` prevents HFP SCO!
            sessionMode = .default
            options = [.allowBluetoothA2DP, .mixWithOthers]
        } else {
            sessionMode = allowMeasurement ? .measurement : .default
            options.insert(.allowBluetoothA2DP)
            if speakerPreferred && !btAvailable && !hasExternalAudioRoute(session: session) {
                options.insert(.defaultToSpeaker)
            }
        }

        isApplyingSession = true
        lastRouteReassertAt = CFAbsoluteTimeGetCurrent()
        defer { isApplyingSession = false }

        let applyInputsAndOutputs = {
            if prefs.audioInputRoute == .bluetoothHFP {
                if let hfpMic = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP }) {
                    try? session.setPreferredInput(hfpMic)
                }
            } else if btAvailable || wantsA2DPSplit {
                self.selectPreferredBuiltInMic(on: session)
            }

            if useRawMeasurement && !wantsA2DPSplit && session.isInputGainSettable {
                try? session.setInputGain(1.0)
            }

            if prefs.audioOutputRoute == .speaker {
                try? session.overrideOutputAudioPort(.speaker)
            } else if prefs.audioOutputRoute == .receiver {
                try? session.overrideOutputAudioPort(.none)
            } else if wantsA2DPSplit || self.hasExternalAudioRoute(session: session) || btAvailable {
                try? session.overrideOutputAudioPort(.none)
            } else {
                try? session.overrideOutputAudioPort(speakerPreferred ? .speaker : .none)
            }
        }

        do {
            try session.setCategory(.playAndRecord, mode: sessionMode, options: options)
            // Set 48 kHz + 20 ms IO buffer BEFORE setActive(true) so AVAudioEngine matches WebAudio 48 kHz cleanly.
            try? session.setPreferredSampleRate(48_000.0)
            try? session.setPreferredIOBufferDuration(wantsA2DPSplit ? 0.020 : 0.010)
            applyInputsAndOutputs()
            try session.setActive(true, options: [])
            applyInputsAndOutputs()

            // Only allow session.setActive(false) force-cycle when NOT running AVAudioEngine
            // AND current route actually fell into low-quality Bluetooth HFP SCO.
            if allowForceCycle && !nativeMicActive && wantsA2DPSplit && isStuckOnHFP(session: session) {
                try? session.setActive(false, options: [])
                try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetoothA2DP, .mixWithOthers])
                try? session.setPreferredSampleRate(48_000.0)
                try? session.setPreferredIOBufferDuration(0.020)
                applyInputsAndOutputs()
                try session.setActive(true, options: [])
                applyInputsAndOutputs()
            }

            lastAppliedRawMeasurement = useRawMeasurement
            lastAppliedInputRoute = prefs.audioInputRoute
            lastAppliedOutputRoute = prefs.audioOutputRoute
            hasActivatedSession = true
        } catch {
            // Keep idle audio hands-off; do not force .ambient/.mixWithOthers on transient errors.
        }

        refreshActiveRouteName()
        if !isHostingUnifiedRXEngine && DiscordNativeVoiceEngine.shared.isActive {
            DiscordNativeVoiceEngine.shared.ensureAudioOutputRunning()
        }
    }

    private func hasExternalAudioRoute(session: AVAudioSession) -> Bool {
        let externalPortTypes: Set<AVAudioSession.Port> = [
            .headphones,
            .bluetoothA2DP,
            .bluetoothHFP,
            .bluetoothLE,
            .airPlay,
            .usbAudio,
            .carAudio,
            .HDMI
        ]
        return session.currentRoute.outputs.contains { externalPortTypes.contains($0.portType) }
    }

    private func refreshActiveRouteName() {
        let session = AVAudioSession.sharedInstance()
        let outputs = session.currentRoute.outputs
        let inputs = session.currentRoute.inputs

        let prevBT = isBluetoothConnected
        let nextBT = hasBluetoothAvailable(session: session)
        isBluetoothConnected = nextBT
        if prevBT != nextBT {
            onBluetoothStateChanged?(nextBT)
        }

        if let primaryIn = inputs.first {
            switch primaryIn.portType {
            case .builtInMic:
                activeInputRouteName = "Micrófono iPhone"
            case .bluetoothHFP:
                activeInputRouteName = primaryIn.portName.isEmpty ? "Mic Bluetooth (HFP)" : "\(primaryIn.portName) (HFP)"
            case .headsetMic:
                activeInputRouteName = "Mic Audífonos (Cable)"
            case .usbAudio:
                activeInputRouteName = primaryIn.portName.isEmpty ? "Mic USB" : primaryIn.portName
            default:
                activeInputRouteName = primaryIn.portName.isEmpty ? "Micrófono" : primaryIn.portName
            }
        } else {
            activeInputRouteName = "Micrófono iPhone"
        }

        guard let primary = outputs.first else {
            activeRouteName = "Altavoz"
            isA2DPSplitActive = false
            return
        }

        let inputIsBuiltIn = inputs.first?.portType == .builtInMic
        isA2DPSplitActive = (primary.portType == .bluetoothA2DP || primary.portType == .bluetoothLE) && inputIsBuiltIn

        switch primary.portType {
        case .builtInSpeaker:
            activeRouteName = "Altavoz"
        case .builtInReceiver:
            activeRouteName = "Auricular"
        case .headphones:
            activeRouteName = primary.portName.isEmpty ? "Audífonos" : primary.portName
        case .bluetoothA2DP:
            let base = primary.portName.isEmpty ? "Bluetooth" : primary.portName
            activeRouteName = "\(base) (A2DP Hi-Fi)"
        case .bluetoothHFP:
            let base = primary.portName.isEmpty ? "Bluetooth" : primary.portName
            activeRouteName = "\(base) (HFP)"
        case .bluetoothLE:
            let base = primary.portName.isEmpty ? "Bluetooth LE" : primary.portName
            activeRouteName = "\(base) (LE Audio)"
        case .airPlay:
            activeRouteName = primary.portName.isEmpty ? "AirPlay" : primary.portName
        case .usbAudio:
            activeRouteName = primary.portName.isEmpty ? "Audio USB" : primary.portName
        case .carAudio:
            activeRouteName = primary.portName.isEmpty ? "CarPlay" : primary.portName
        default:
            activeRouteName = primary.portName.isEmpty ? "Salida de audio" : primary.portName
        }
    }

    private func currentStatusDetail() -> String {
        let prefs = DiscordPreferences.shared
        let x10Tag: String
        if prefs.voiceX10Enabled {
            let gainText = String(format: "%.1fx", prefs.voiceX10Gain)
            let stereoText = prefs.voiceX10Stereo ? "Stereo 510k" : "Mono"
            x10Tag = "Shakaz \(gainText) · \(stereoText)"
        } else {
            x10Tag = "Estándar"
        }

        let routeLabel = isA2DPSplitActive
            ? "\(activeRouteName) + \(activeInputRouteName)"
            : activeRouteName

        if isCallActive {
            return "En llamada (\(x10Tag)) · \(routeLabel)"
        }
        if isMicTestActive {
            return "Prueba de mic (\(x10Tag)) · \(routeLabel)"
        }
        return "Listo (\(x10Tag)) · \(routeLabel)"
    }

    private func syncRegistryStatus() {
        let prefs = DiscordPreferences.shared
        let status: DiscordModuleStatus = (isCallActive || isMicTestActive || prefs.voiceX10Enabled) ? .active : .standby
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_voice",
            status: status,
            detail: currentStatusDetail()
        )
    }

    private func installAudioObservers() {
        let nc = NotificationCenter.default

        interruptionObserver = nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let typeValue = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsValue = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, let typeValue,
                      let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                    return
                }
                if type == .began {
                    if self.nativeMicActive {
                        self.resumeNativeMicAfterInterruption = true
                        self.teardownNativeMicEngineOnly()
                    }
                    self.refreshActiveRouteName()
                    self.syncRegistryStatus()
                } else if type == .ended {
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue ?? 0)
                    let session = AVAudioSession.sharedInstance()
                    let prefs = DiscordPreferences.shared
                    if self.isCallActive {
                        if self.resumeNativeMicAfterInterruption || self.nativeMicActive {
                            self.resumeNativeMicAfterInterruption = false
                            self.scheduleNativeMicRestart(delayNs: 200_000_000)
                        } else if self.shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
                            self.applyCallSession(
                                mode: self.activeMode,
                                speakerPreferred: self.activeSpeakerPreferred,
                                allowForceCycle: false
                            )
                            if self.hasBluetoothAvailable(session: session) || prefs.audioOutputRoute == .bluetoothA2DP {
                                self.schedulePostStartRouteGuard()
                            }
                        } else {
                            self.refreshActiveRouteName()
                        }
                        self.syncRegistryStatus()
                    } else if options.contains(.shouldResume) && self.hasActivatedSession {
                        self.configureIdleAudio()
                    }
                }
            }
        }

        routeChangeObserver = nc.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let reasonValue = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.refreshActiveRouteName()

                guard !self.isApplyingSession,
                      self.isCallActive,
                      let reasonValue,
                      let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else {
                    self.syncRegistryStatus()
                    return
                }

                let session = AVAudioSession.sharedInstance()
                let prefs = DiscordPreferences.shared
                // Guard with shouldManageCustomAVAudioSession so non-BT default calls NEVER hijack WebKit VoiceIO.
                guard self.shouldManageCustomAVAudioSession(session: session, prefs: prefs) else {
                    self.syncRegistryStatus()
                    return
                }

                let now = CFAbsoluteTimeGetCurrent()
                let canReassert = (now - self.lastRouteReassertAt) > 0.25

                switch reason {
                case .newDeviceAvailable, .oldDeviceUnavailable:
                    if self.nativeMicActive {
                        let wantsA2DP = self.shouldUseA2DPSplit(session: session, prefs: prefs)
                        let engineStopped = !(self.nativeMicEngine?.isRunning ?? false)
                        if engineStopped || (wantsA2DP && (self.isStuckOnHFP(session: session) || self.needsRouteCorrection(session: session))) {
                            self.scheduleNativeMicRestart(delayNs: 220_000_000)
                        }
                    } else if canReassert {
                        self.applyCallSession(
                            mode: self.activeMode,
                            speakerPreferred: self.activeSpeakerPreferred,
                            allowForceCycle: false
                        )
                    }
                case .categoryChange, .override, .routeConfigurationChange:
                    let wantsA2DP = self.shouldUseA2DPSplit(session: session, prefs: prefs)
                    if self.nativeMicActive {
                        let engineStopped = !(self.nativeMicEngine?.isRunning ?? false)
                        if engineStopped || (wantsA2DP && self.isStuckOnHFP(session: session)) {
                            self.scheduleNativeMicRestart(delayNs: 200_000_000)
                        } else if wantsA2DP && canReassert && self.needsRouteCorrection(session: session) {
                            // Re-apply route preferences without killing the running AVAudioEngine.
                            self.applyCallSession(
                                mode: self.activeMode,
                                speakerPreferred: self.activeSpeakerPreferred,
                                allowForceCycle: false
                            )
                        }
                    } else if wantsA2DP && canReassert && self.needsRouteCorrection(session: session) {
                        self.applyCallSession(
                            mode: self.activeMode,
                            speakerPreferred: self.activeSpeakerPreferred,
                            allowForceCycle: true
                        )
                    }
                default:
                    break
                }

                self.syncRegistryStatus()
            }
        }
    }

    private nonisolated static func installMicTap(
        on inputNode: AVAudioInputNode,
        format: AVAudioFormat,
        throttle: MicTapThrottle,
        sampleRate: Float,
        krispEnabled: Bool,
        noiseGateDB: Float,
        inputGain: Float,
        onLevelDB: @escaping @Sendable (Float) -> Void
    ) {
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            guard throttle.shouldEmit() else { return }
            let db = processBufferWithRustDSP(
                buffer,
                sampleRate: sampleRate,
                krispEnabled: krispEnabled,
                noiseGateDB: noiseGateDB,
                inputGain: inputGain
            )
            onLevelDB(db)
        }
    }

    private nonisolated static func processBufferWithRustDSP(
        _ buffer: AVAudioPCMBuffer,
        sampleRate: Float,
        krispEnabled: Bool,
        noiseGateDB: Float,
        inputGain: Float
    ) -> Float {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0, let channelData = buffer.floatChannelData else {
            return -80.0
        }
        return DiscordRustBridge.shared.processAudioPCM(
            samples: channelData[0],
            count: frameCount,
            sampleRate: sampleRate,
            krispEnabled: krispEnabled,
            noiseGateDB: noiseGateDB,
            inputGain: inputGain
        )
    }

    // MARK: - Synthesized PCM WAV Discord PC Sound Effects

    private struct ToneSegment {
        let frequencyHz: Double
        let durationSec: Double
        let amplitude: Double
        let gapAfterSec: Double
    }

    private static func toneSequence(for effect: DiscordSoundEffect) -> [ToneSegment] {
        switch effect {
        case .mute:
            return [
                ToneSegment(frequencyHz: 523.25, durationSec: 0.060, amplitude: 0.40, gapAfterSec: 0.012),
                ToneSegment(frequencyHz: 369.99, durationSec: 0.080, amplitude: 0.38, gapAfterSec: 0.0)
            ]
        case .unmute:
            return [
                ToneSegment(frequencyHz: 392.00, durationSec: 0.060, amplitude: 0.38, gapAfterSec: 0.012),
                ToneSegment(frequencyHz: 587.33, durationSec: 0.085, amplitude: 0.42, gapAfterSec: 0.0)
            ]
        case .deafen:
            return [
                ToneSegment(frequencyHz: 440.00, durationSec: 0.070, amplitude: 0.42, gapAfterSec: 0.015),
                ToneSegment(frequencyHz: 277.18, durationSec: 0.095, amplitude: 0.40, gapAfterSec: 0.0)
            ]
        case .undeafen:
            return [
                ToneSegment(frequencyHz: 329.63, durationSec: 0.070, amplitude: 0.38, gapAfterSec: 0.015),
                ToneSegment(frequencyHz: 523.25, durationSec: 0.095, amplitude: 0.44, gapAfterSec: 0.0)
            ]
        case .callJoin:
            return [
                ToneSegment(frequencyHz: 440.00, durationSec: 0.065, amplitude: 0.38, gapAfterSec: 0.010),
                ToneSegment(frequencyHz: 554.37, durationSec: 0.065, amplitude: 0.40, gapAfterSec: 0.010),
                ToneSegment(frequencyHz: 659.25, durationSec: 0.110, amplitude: 0.44, gapAfterSec: 0.0)
            ]
        case .callLeave:
            return [
                ToneSegment(frequencyHz: 523.25, durationSec: 0.070, amplitude: 0.40, gapAfterSec: 0.014),
                ToneSegment(frequencyHz: 349.23, durationSec: 0.115, amplitude: 0.38, gapAfterSec: 0.0)
            ]
        }
    }

    private static func synthesizeWAV(for effect: DiscordSoundEffect) -> Data {
        let sampleRate: Double = 44_100.0
        let segments = toneSequence(for: effect)
        var pcmSamples: [Int16] = []

        for segment in segments {
            let toneCount = max(1, Int(segment.durationSec * sampleRate))
            let fadeSamples = max(1, min(toneCount / 4, Int(0.010 * sampleRate)))
            let twoPiFreq = 2.0 * Double.pi * segment.frequencyHz

            for i in 0..<toneCount {
                let t = Double(i) / sampleRate
                var env = 1.0
                if i < fadeSamples {
                    env = 0.5 * (1.0 - cos(Double.pi * Double(i) / Double(fadeSamples)))
                } else if i >= toneCount - fadeSamples {
                    let tailIndex = toneCount - 1 - i
                    env = 0.5 * (1.0 - cos(Double.pi * Double(tailIndex) / Double(fadeSamples)))
                }

                // Fundamental sine + subtle second harmonic for a crisp desktop chime.
                let wave = sin(twoPiFreq * t) * 0.85 + sin(twoPiFreq * 2.0 * t) * 0.15
                let scaled = max(-1.0, min(1.0, wave * segment.amplitude * env))
                pcmSamples.append(Int16(scaled * Double(Int16.max)))
            }

            let gapCount = Int(segment.gapAfterSec * sampleRate)
            if gapCount > 0 {
                pcmSamples.append(contentsOf: repeatElement(Int16(0), count: gapCount))
            }
        }

        let dataSize = UInt32(pcmSamples.count * MemoryLayout<Int16>.size)
        let riffSize = UInt32(36) + dataSize
        let sampleRateU32 = UInt32(sampleRate)
        let byteRate = sampleRateU32 * 2

        var wav = Data(capacity: 44 + Int(dataSize))
        wav.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLittleEndian(riffSize, to: &wav)
        wav.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        wav.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLittleEndian(UInt32(16), to: &wav)         // PCM chunk size
        appendLittleEndian(UInt16(1), to: &wav)          // PCM audio format
        appendLittleEndian(UInt16(1), to: &wav)          // Mono
        appendLittleEndian(sampleRateU32, to: &wav)      // Sample rate
        appendLittleEndian(byteRate, to: &wav)           // Byte rate
        appendLittleEndian(UInt16(2), to: &wav)          // Block align
        appendLittleEndian(UInt16(16), to: &wav)         // Bits per sample
        wav.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLittleEndian(dataSize, to: &wav)

        for sample in pcmSamples {
            appendLittleEndian(sample, to: &wav)
        }

        return wav
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { bytes in
            data.append(contentsOf: bytes)
        }
    }

    // MARK: - Native AVAudioEngine iPhone Mic Bridge (Keeps Bluetooth Locked in 48 kHz Stereo A2DP!)

    /// Captures the iPhone's built-in microphone natively via AVAudioEngine while keeping
    /// AVAudioSession in `.playAndRecord` + `.default` + `[.allowBluetoothA2DP]`
    /// (STRICTLY WITHOUT `.allowBluetooth` HFP and WITHOUT `.mixWithOthers`).
    /// Because WKWebView never opens `getUserMedia` in WebKit's GPUProcess when Bluetooth A2DP
    /// Split is active, Bluetooth headphones NEVER degrade from 48 kHz Stereo A2DP to 8 kHz HFP mono.
    func startNativeMicCapture() {
        if isMicTestActive {
            stopMicLevelTest()
        }
        let prefs = DiscordPreferences.shared
        isCallActive = true
        activeMode = prefs.callAudioMode
        activeSpeakerPreferred = prefs.speakerRoutePreferred
        resumeNativeMicAfterInterruption = false

        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            beginNativeMicEngine()
        case .undetermined:
            session.requestRecordPermission { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.refreshPermissionStatus()
                    if granted {
                        self.beginNativeMicEngine()
                    } else {
                        self.onNativeMicFailed?()
                    }
                }
            }
        case .denied:
            onNativeMicFailed?()
        @unknown default:
            beginNativeMicEngine()
        }
    }

    func restartNativeMicForVoiceIsolationToggle() {
        guard isCallActive else { return }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        guard nativeMicActive || shouldUseA2DPSplit(session: session, prefs: prefs) else { return }
        nativeMicRetryCount = 0
        scheduleNativeMicRestart(delayNs: 120_000_000)
    }

    private func beginNativeMicEngine() {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()
        teardownNativeMicEngineOnly(resumeStandaloneRX: false)

        // CRITICAL (v12.12 UNIFIED SINGLE-ENGINE COREAUDIO ARCHITECTURE):
        // Stop any standalone RX AVAudioEngine FIRST so ONLY ONE AVAudioEngine exists in the process!
        // Running VoiceProcessingIO in engine #1 alongside RemoteIO in engine #2 kills both on iOS.
        DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(true, resumeStandaloneIfActive: false)

        // CRITICAL: Configure & force-cycle AVAudioSession STRICTLY BEFORE creating AVAudioEngine!
        // Never call session.setActive(false) after engine.start() — doing so immediately kills
        // AVAudioEngine's hardware IO unit and silences the mic tap!
        let btPresentNow = hasBluetoothAvailable(session: session)
        applyCallSession(
            mode: prefs.callAudioMode,
            speakerPreferred: prefs.speakerRoutePreferred,
            allowForceCycle: btPresentNow
        )

        let engine = AVAudioEngine()

        // STEP 1 (APPLE REQUIRED ORDER): Attach RX playback graph FIRST before enabling VoiceProcessingIO!
        // Both incoming Discord voices (Rust per-SSRC mixer) and outgoing iPhone mic capture share this
        // single AVAudioEngine -> zero CoreAudio HAL collision, zero muted playback, zero dropped mic.
        var attachedRXNode: AVAudioSourceNode? = nil
        if let (rxNode, rxFmt) = DiscordNativeVoiceEngine.shared.makeRXSourceNode() {
            engine.attach(rxNode)
            engine.connect(rxNode, to: engine.mainMixerNode, format: rxFmt)
            attachedRXNode = rxNode
        }

        let inputNode = engine.inputNode

        // STEP 2 (v12.13): VoiceProcessingIO is NEVER enabled. iOS CoreAudio's VPIO cannot render to
        // BluetoothA2DPOutput: it silently zeroes BOTH the mic and the engine output (nobody hears you,
        // you hear nobody). Clean voice isolation is done natively instead: Apple hardware cardioid
        // mic beamforming + a studio noise-floor expander inside NativeMicTapProcessor.
        let vpioEnabled = false
        if btPresentNow {
            selectPreferredBuiltInMic(on: session)
        }

        // STEP 3: Read hardware format AFTER enabling VoiceProcessingIO (VPIO may change input rate/channels).
        let hwFormat = inputNode.outputFormat(forBus: 0)
        guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else {
            if vpioEnabled {
                try? inputNode.setVoiceProcessingEnabled(false)
            }
            if nativeMicRetryCount < 2 && isCallActive {
                nativeMicRetryCount += 1
                scheduleNativeMicRestart(delayNs: 180_000_000)
                return
            }
            nativeMicActive = false
            isHostingUnifiedRXEngine = false
            nativeMicRetryCount = 0
            DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(false, resumeStandaloneIfActive: true)
            prepareWebKitFallbackAudioSession()
            onNativeMicFailed?()
            return
        }

        // v10.7 ZERO-LAG HD VOICE BRIDGE:
        // Capture 2048 hardware frames (~42.6 ms @ 48 kHz) and decimate/batch cleanly to 24 kHz mono
        // 2048-sample chunks (~85.3 ms = ONLY ~11.7 IPC calls/sec — 4x fewer XPC calls & 50% smaller payload!).
        let bufferFrames: AVAudioFrameCount = 2048
        let chunkCallback = onNativeMicPCMChunk
        let counter = NativeMicChunkCounter()
        let telemetryThrottle = MicTapThrottle(minInterval: 0.30)
        let processor = NativeMicTapProcessor(targetChunkSamples: 2048, isolation: prefs.btVoiceIsolationEnabled)

        // Install CoreAudio render-thread tap inside a `nonisolated static` helper to prevent
        // Xcode 16 / Swift 6 `@MainActor` closure isolation crashes on CoreAudio's IO thread!
        Self.installNativeMicTap(
            on: inputNode,
            bufferFrames: bufferFrames,
            processor: processor,
            counter: counter,
            telemetryThrottle: telemetryThrottle,
            chunkCallback: chunkCallback
        ) { [weak self] pktCount, peakDB in
            Task { @MainActor [weak self] in
                guard let self, self.nativeMicActive else { return }
                self.nativeMicPacketsSent = pktCount
                self.nativeMicInputLevelDB = peakDB
            }
        }

        nativeMicConfigObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.nativeMicActive, self.isCallActive else { return }
                let stopped = !(self.nativeMicEngine?.isRunning ?? false)
                let activeSession = AVAudioSession.sharedInstance()
                if stopped || self.isStuckOnHFP(session: activeSession) {
                    self.scheduleNativeMicRestart(delayNs: 220_000_000)
                }
            }
        }

        engine.prepare()
        do {
            try engine.start()
            nativeMicEngine = engine
            nativeMicRXNode = attachedRXNode
            nativeMicVoiceProcessingActive = vpioEnabled
            isHostingUnifiedRXEngine = (attachedRXNode != nil)
            nativeMicActive = true
            nativeMicPacketsSent = 0
            nativeMicInputLevelDB = -80.0
            refreshActiveRouteName()
            syncRegistryStatus()

            // 1.4s hardware tap health watchdog: if VPIO delivers 0 callbacks on attempt 0,
            // immediately rebuild as unified RemoteIO on attempt 1 so mic & RX NEVER stay silent!
            nativeMicHealthTask?.cancel()
            nativeMicHealthTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 1_400_000_000)
                guard !Task.isCancelled, let self, self.nativeMicActive, self.isCallActive else { return }
                let running = self.nativeMicEngine?.isRunning ?? false
                if running && counter.value() > 0 {
                    self.nativeMicRetryCount = 0
                } else if self.nativeMicRetryCount < 2 {
                    self.nativeMicRetryCount += 1
                    self.scheduleNativeMicRestart(delayNs: 160_000_000)
                } else {
                    self.teardownNativeMicEngineOnly(resumeStandaloneRX: true)
                    self.nativeMicRetryCount = 0
                    self.prepareWebKitFallbackAudioSession()
                    self.onNativeMicFailed?()
                }
            }
        } catch {
            inputNode.removeTap(onBus: 0)
            if vpioEnabled {
                try? inputNode.setVoiceProcessingEnabled(false)
            }
            if let obs = nativeMicConfigObserver {
                NotificationCenter.default.removeObserver(obs)
                nativeMicConfigObserver = nil
            }
            nativeMicEngine = nil
            nativeMicRXNode = nil
            nativeMicVoiceProcessingActive = false
            isHostingUnifiedRXEngine = false
            nativeMicActive = false
            nativeMicPacketsSent = 0
            nativeMicInputLevelDB = -80.0
            if nativeMicRetryCount < 2 && isCallActive {
                nativeMicRetryCount += 1
                scheduleNativeMicRestart(delayNs: 180_000_000)
            } else {
                nativeMicRetryCount = 0
                DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(false, resumeStandaloneIfActive: true)
                prepareWebKitFallbackAudioSession()
                onNativeMicFailed?()
            }
        }
    }

    private func prepareWebKitFallbackAudioSession() {
        let session = AVAudioSession.sharedInstance()
        isApplyingSession = true
        lastRouteReassertAt = CFAbsoluteTimeGetCurrent()
        defer { isApplyingSession = false }
        do {
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth, .allowBluetoothA2DP])
            try? session.setPreferredInput(nil)
            try? session.overrideOutputAudioPort(.none)
            try session.setActive(true, options: [])
            hasActivatedSession = true
        } catch {
            // Best-effort fallback session before WebKit getUserMedia runs.
        }
        refreshActiveRouteName()
    }

    private nonisolated static func installNativeMicTap(
        on inputNode: AVAudioInputNode,
        bufferFrames: AVAudioFrameCount,
        processor: NativeMicTapProcessor,
        counter: NativeMicChunkCounter,
        telemetryThrottle: MicTapThrottle,
        chunkCallback: (@Sendable (String, Double) -> Void)?,
        onTelemetry: @escaping @Sendable (Int, Float) -> Void
    ) {
        // Pass format: nil so CoreAudio always uses the hardware inputNode format cleanly
        // without throwing format-mismatch exceptions across Bluetooth/sample-rate transitions.
        inputNode.installTap(onBus: 0, bufferSize: bufferFrames, format: nil) { buffer, _ in
            guard let cb = chunkCallback else { return }
            let chunks = processor.processAndAccumulate(buffer: buffer)
            for item in chunks {
                let count = counter.incrementAndGet()
                cb(item.base64, item.sampleRate)
                if telemetryThrottle.shouldEmit() {
                    onTelemetry(count, item.peakDB)
                }
            }
        }
    }

    private func scheduleNativeMicRestart(delayNs: UInt64) {
        nativeMicRestartTask?.cancel()
        nativeMicRestartTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled, let self, self.isCallActive else { return }
            self.beginNativeMicEngine()
        }
    }

    private func teardownNativeMicEngineOnly(resumeStandaloneRX: Bool = true) {
        nativeMicHealthTask?.cancel()
        nativeMicHealthTask = nil
        nativeMicRestartTask?.cancel()
        nativeMicRestartTask = nil
        if let obs = nativeMicConfigObserver {
            NotificationCenter.default.removeObserver(obs)
            nativeMicConfigObserver = nil
        }
        if let engine = nativeMicEngine {
            engine.inputNode.removeTap(onBus: 0)
            // CRITICAL (iOS 18+ safety): Disable VoiceProcessingIO BEFORE stopping AVAudioEngine
            // to prevent AURemoteIO teardown glitches / stuck audio HAL state.
            if nativeMicVoiceProcessingActive {
                try? engine.inputNode.setVoiceProcessingEnabled(false)
            }
            engine.stop()
            nativeMicEngine = nil
        }
        nativeMicRXNode = nil
        nativeMicVoiceProcessingActive = false
        isHostingUnifiedRXEngine = false
        nativeMicActive = false
        nativeMicPacketsSent = 0
        nativeMicInputLevelDB = -80.0
        DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(false, resumeStandaloneIfActive: resumeStandaloneRX)
    }

    func stopNativeMicCapture(keepCallActive: Bool = false) {
        resumeNativeMicAfterInterruption = false
        if !keepCallActive {
            nativeMicRetryCount = 0
        }
        teardownNativeMicEngineOnly(resumeStandaloneRX: keepCallActive)
        if !keepCallActive {
            refreshActiveRouteName()
        }
    }

}

/// Real-time safe, zero-heap-thrash voice conditioning & 24 kHz mono batching processor for iPhone's
/// built-in microphone captured in AVAudioSession `.default` mode alongside 48 kHz Stereo Bluetooth A2DP.
/// Accumulates 2048 samples (~85 ms @ 24 kHz -> ~11.7 IPC calls/sec) for ultra-low CPU & zero UI lag.
private final class NativeMicTapProcessor: @unchecked Sendable {
    struct EncodedChunk {
        let base64: String
        let sampleRate: Double
        let peakDB: Float
    }

    // High-pass / DC-blocker state: y[n] = x[n] - x[n-1] + 0.995 * y[n-1]
    private var dcPrevX: Float = 0.0
    private var dcPrevY: Float = 0.0

    // 80 Hz 1st-order high-pass rumble filter state
    private var hpPrevX: Float = 0.0
    private var hpPrevY: Float = 0.0

    // Gentle voice presence lift (~1.8 kHz high-shelf) 1-pole low-pass state
    private var presenceLP: Float = 0.0

    // v12.13 studio noise-floor expander (voice isolation): adaptive floor tracker + hysteresis gate
    private let isolation: Bool
    private var nfEnv: Float = 0.0
    private var nfFloor: Float = 0.003
    private var nfGain: Float = 1.0
    private var nfOpen: Bool = false
    private var nfHoldSamples: Int = 0
    private var nfEnvAtk: Float = 0.01
    private var nfEnvRel: Float = 0.0004
    private var nfFloorDown: Float = 0.0004
    private var nfFloorUp: Float = 0.0000026
    private var nfGainAtk: Float = 0.005
    private var nfGainRel: Float = 0.00014
    private var nfHoldMax: Int = 8640

    // 2:1 anti-alias pair state when hardware rate >= 40 kHz -> 24 kHz output
    private var decimatePending: Bool = false
    private var decimateCarry: Float = 0.0

    // Sample-rate dependent filter coefficients (updated only when hardware SR changes)
    private var cachedSampleRate: Double = 0.0
    private var hpAlpha: Float = 0.989636
    private var lpAlpha: Float = 0.210

    // Reusable little-endian Int16 PCM accumulator (emits exactly targetChunkSamples per IPC call)
    private let targetChunkSamples: Int
    private var pcmBytes: [UInt8]
    private var accumulatedSamples: Int = 0
    private var accumulatedPeak: Float = 0.0

    init(targetChunkSamples: Int = 2048, isolation: Bool = false) {
        self.isolation = isolation
        let cap = max(512, targetChunkSamples)
        self.targetChunkSamples = cap
        self.pcmBytes = [UInt8](repeating: 0, count: cap * 2)
    }

    func processAndAccumulate(buffer: AVAudioPCMBuffer) -> [EncodedChunk] {
        guard let floatData = buffer.floatChannelData else { return [] }
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return [] }

        let hwSr = buffer.format.sampleRate > 8_000.0 ? buffer.format.sampleRate : 48_000.0
        let shouldDecimate2x = hwSr >= 40_000.0
        let outSr = shouldDecimate2x ? (hwSr * 0.5) : hwSr

        if abs(hwSr - cachedSampleRate) > 1.0 {
            cachedSampleRate = hwSr
            let srFloat = Float(hwSr)
            hpAlpha = 1.0 / (1.0 + (2.0 * Float.pi * 80.0) / srFloat)
            lpAlpha = 1.0 - expf((-2.0 * Float.pi * 1_800.0) / srFloat)
            nfEnvAtk = 1.0 - expf(-1.0 / (0.003 * srFloat))
            nfEnvRel = 1.0 - expf(-1.0 / (0.050 * srFloat))
            nfFloorDown = 1.0 - expf(-1.0 / (0.060 * srFloat))
            nfFloorUp = 1.0 - expf(-1.0 / (8.0 * srFloat))
            nfGainAtk = 1.0 - expf(-1.0 / (0.004 * srFloat))
            nfGainRel = 1.0 - expf(-1.0 / (0.140 * srFloat))
            nfHoldMax = Int(0.18 * srFloat)
            decimatePending = false
            decimateCarry = 0.0
            accumulatedSamples = 0
            accumulatedPeak = 0.0
        }

        let chCount = max(1, Int(buffer.format.channelCount))
        let ch0 = floatData[0]
        let ch1 = chCount > 1 ? floatData[1] : ch0

        var dcX = dcPrevX
        var dcY = dcPrevY
        var hpX = hpPrevX
        var hpY = hpPrevY
        var lp = presenceLP
        let hpA = hpAlpha
        let lpA = lpAlpha

        // Shakaz ARM64 raw capture baseline: clean +6.5 dB headroom lift with transparent ceiling
        // (mirrors shakaz/discord_voice.node Patch #1 limiter bypass + Patch #5/#6 float32 boost)
        // With voice isolation ON the room-noise amplification is removed: lower makeup gain + softer
        // presence shelf (the old +6.2 dB / +1.8 kHz lift boosted hiss by ~8 dB).
        let iso = isolation
        let baseGain: Float = iso ? 1.75 : 2.05
        let presenceBoost: Float = iso ? 0.10 : 0.26
        var env = nfEnv
        var floorV = nfFloor
        var gGain = nfGain
        var gOpen = nfOpen
        var hold = nfHoldSamples
        let envAtk = nfEnvAtk, envRel = nfEnvRel, floorDown = nfFloorDown, floorUp = nfFloorUp
        let gainAtk = nfGainAtk, gainRel = nfGainRel, holdMax = nfHoldMax
        let limiterKnee: Float = 0.90
        let limiterHeadroom: Float = 0.095 // Transparent high-headroom ceiling at 0.995 (less premature BT compression)

        var emitted: [EncodedChunk] = []
        let target = targetChunkSamples

        for i in 0..<frameCount {
            let rawIn: Float = chCount == 1 ? ch0[i] : (ch0[i] + ch1[i]) * 0.5
            let x: Float = rawIn.isFinite ? rawIn : 0.0

            // 1. DC-blocker: y[n] = x[n] - x[n-1] + 0.995 * y[n-1]
            let dcOut = x - dcX + 0.995 * dcY
            dcX = x
            dcY = dcOut

            // 2. 80 Hz high-pass filter to clear handling/breath rumble
            let hpOut = hpA * (hpY + dcOut - hpX)
            hpX = dcOut
            hpY = hpOut

            // 2b. Studio noise-floor expander (only when Voice Isolation is on): tracks the room floor and
            // smoothly closes (-15 dB) between words while speech passes at unity (zero artifacts >0 dBFS).
            var gated = hpOut
            if iso {
                let a = abs(hpOut)
                env += (a > env ? envAtk : envRel) * (a - env)
                if env < floorV {
                    floorV += floorDown * (env - floorV)
                } else {
                    floorV += floorUp * (env - floorV)
                }
                if floorV < 0.0004 { floorV = 0.0004 } else if floorV > 0.012 { floorV = 0.012 }
                if env > floorV * 2.8 {
                    gOpen = true
                    hold = holdMax
                } else if gOpen && env < floorV * 1.8 {
                    if hold > 0 { hold -= 1 } else { gOpen = false }
                }
                let targetG: Float = gOpen ? 1.0 : 0.18
                gGain += (targetG > gGain ? gainAtk : gainRel) * (targetG - gGain)
                gated = hpOut * gGain
            }

            // 3. Clean voice presence lift (+1.8 dB clarity shelf above ~1.8 kHz)
            lp += lpA * (gated - lp)
            let present = gated + presenceBoost * (gated - lp)

            // 4. 1.85x baseline boost + smooth soft-knee tanh peak limiter
            let boosted = present * baseGain
            let absVal = abs(boosted)
            let limited: Float
            if absVal <= limiterKnee {
                limited = boosted
            } else {
                let shaped = limiterKnee + limiterHeadroom * tanhf((absVal - limiterKnee) / limiterHeadroom)
                limited = boosted >= 0.0 ? shaped : -shaped
            }

            let outSample: Float
            if shouldDecimate2x {
                if !decimatePending {
                    decimateCarry = limited
                    decimatePending = true
                    continue
                } else {
                    outSample = (decimateCarry + limited) * 0.5
                    decimatePending = false
                }
            } else {
                outSample = limited
            }

            let clamped = max(-1.0 as Float, min(1.0 as Float, outSample))
            let mag = abs(clamped)
            if mag > accumulatedPeak {
                accumulatedPeak = mag
            }

            let intSample = Int16(clamped * 32767.0)
            let u16 = UInt16(bitPattern: intSample)
            let offset = accumulatedSamples &<< 1
            pcmBytes[offset] = UInt8(truncatingIfNeeded: u16 & 0x00FF)
            pcmBytes[offset &+ 1] = UInt8(truncatingIfNeeded: u16 &>> 8)
            accumulatedSamples += 1

            if accumulatedSamples >= target {
                let byteCount = target * 2
                let b64 = pcmBytes.withUnsafeMutableBytes { rawBuf -> String in
                    guard let base = rawBuf.baseAddress else { return "" }
                    let view = Data(bytesNoCopy: base, count: byteCount, deallocator: .none)
                    return view.base64EncodedString()
                }
                let db: Float = accumulatedPeak > 0.0001
                    ? max(-80.0, 20.0 * log10f(accumulatedPeak))
                    : -80.0
                emitted.append(EncodedChunk(base64: b64, sampleRate: outSr, peakDB: db))
                accumulatedSamples = 0
                accumulatedPeak = 0.0
            }
        }

        dcPrevX = dcX.isFinite ? dcX : 0.0
        dcPrevY = dcY.isFinite ? dcY : 0.0
        hpPrevX = hpX.isFinite ? hpX : 0.0
        hpPrevY = hpY.isFinite ? hpY : 0.0
        presenceLP = lp.isFinite ? lp : 0.0
        nfEnv = env.isFinite ? env : 0.0
        nfFloor = floorV.isFinite ? floorV : 0.003
        nfGain = gGain.isFinite ? gGain : 1.0
        nfOpen = gOpen
        nfHoldSamples = hold

        return emitted
    }
}

private final class NativeMicChunkCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count: Int = 0

    func incrementAndGet() -> Int {
        lock.lock()
        count += 1
        let val = count
        lock.unlock()
        return val
    }

    func value() -> Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}

private final class MicTapThrottle: @unchecked Sendable {
    private let lock = NSLock()
    private let minInterval: CFAbsoluteTime
    private var lastEmitTime: CFAbsoluteTime = 0

    init(minInterval: CFAbsoluteTime) {
        self.minInterval = minInterval
    }

    func shouldEmit() -> Bool {
        let now = CFAbsoluteTimeGetCurrent()
        lock.lock()
        defer { lock.unlock() }
        if (now - lastEmitTime) >= minInterval {
            lastEmitTime = now
            return true
        }
        return false
    }

}
