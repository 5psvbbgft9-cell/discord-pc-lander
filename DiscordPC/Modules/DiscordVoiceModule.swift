import AVFoundation
import Combine
import Foundation
import UIKit
import WebRTC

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
    @Published private(set) var webRTCInitialized: Bool = false

    private var activeMode: CallAudioMode = .rawMeasurement
    private var activeSpeakerPreferred: Bool = true
    private var lastAppliedRawMeasurement: Bool = false
    private var lastAppliedInputRoute: AudioInputRoute = .builtInMic
    private var lastAppliedOutputRoute: AudioOutputRoute = .auto
    private var hasActivatedSession: Bool = false
    private var isApplyingSession: Bool = false
    private var lastRouteReassertAt: CFAbsoluteTime = 0
    private var postStartReassertTask: Task<Void, Never>?
    private var nativeMicEngine: AVAudioEngine?
    private var nativeMicActive: Bool = false
    private var nativeMicConfigObserver: NSObjectProtocol?
    private var nativeMicHealthTask: Task<Void, Never>?
    private var nativeMicRestartTask: Task<Void, Never>?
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
        let rtcAudio = RTCAudioSession.sharedInstance()
        rtcAudio.useManualAudio = true
        rtcAudio.isAudioEnabled = false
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
                displayName: "Voice Modules x10b + Audio A2DP",
                windowsBinary: "discord_voice.node (x10b)",
                iosFramework: "AVAudioSession A2DP Split + Opus 510k Stereo + WebRTC M159",
                version: "x10b (10.5.0)",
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
        if prefs.audioInputRoute != .builtInMic { return true }
        return false
    }

    /// Called synchronously BEFORE WebKit grants getUserMedia so AVAudioSession is already in
    /// `.playAndRecord` BEFORE GPUProcess opens VoiceIO — zero category collision or mic silence!
    func prepareAndBeginCallAudio(mode: CallAudioMode, speakerPreferred: Bool) {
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
        // v10.5 HANDS-OFF SAFARI-IDENTICAL NON-BT AUDIO:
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

    func beginCallAudio(mode: CallAudioMode, speakerPreferred: Bool) {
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
        // v10.5 HANDS-OFF SAFARI-IDENTICAL NON-BT AUDIO:
        // Never touch AVAudioSession during non-BT default Auto calls so WKWebView GPUProcess
        // keeps live hardware mic capture intact (zero silence, zero Error 3002!).
        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            isCallActive = true
            activeMode = mode
            activeSpeakerPreferred = speakerPreferred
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
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred)
        syncRegistryStatus()
    }

    func applyCurrentRoutePreferences() {
        let prefs = DiscordPreferences.shared
        activeMode = prefs.callAudioMode
        activeSpeakerPreferred = prefs.speakerRoutePreferred
        if isCallActive || isMicTestActive {
            applyCallSession(mode: prefs.callAudioMode, speakerPreferred: prefs.speakerRoutePreferred, allowForceCycle: true)
            if isCallActive {
                schedulePostStartRouteGuard()
            }
        } else {
            refreshActiveRouteName()
        }
        syncRegistryStatus()
    }

    func reassertAudioRouteNow() {
        let prefs = DiscordPreferences.shared
        applyCallSession(mode: prefs.callAudioMode, speakerPreferred: prefs.speakerRoutePreferred, allowForceCycle: true)
        if isCallActive {
            schedulePostStartRouteGuard()
        }
        syncRegistryStatus()
    }

    func handleDiscordDeviceSelection(inputHint: String?, outputHint: String?) {
        let prefs = DiscordPreferences.shared
        if let inputHint = inputHint?.lowercased(), !inputHint.isEmpty {
            if inputHint.contains("iphone") || inputHint.contains("builtin") || inputHint.contains("integrado") || inputHint.contains("yeti") {
                if prefs.audioInputRoute != .builtInMic {
                    prefs.audioInputRoute = .builtInMic
                } else {
                    applyCurrentRoutePreferences()
                }
            } else if inputHint.contains("bluetooth") || inputHint.contains("hfp") || inputHint.contains("airpods") || inputHint.contains("headset") {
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

        if isCallActive {
            applyCallSession(mode: activeMode, speakerPreferred: activeSpeakerPreferred)
        } else {
            let session = AVAudioSession.sharedInstance()
            isApplyingSession = true
            try? session.setPreferredInput(nil)
            try? session.overrideOutputAudioPort(.none)
            isApplyingSession = false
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
            if session.currentRoute.outputs.contains(where: { $0.portType == .bluetoothHFP }) {
                return true
            }
            if session.currentRoute.inputs.contains(where: { $0.portType == .bluetoothHFP }) {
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
        // CRITICAL iOS 17/18/26 FIX (v10.4): NEVER put `.mixWithOthers` on `.playAndRecord`!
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
            // Keeps Bluetooth headphones in 48kHz Stereo A2DP while capturing from iPhone's built-in mic
            sessionMode = .default
            options.insert(.allowBluetoothA2DP)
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
                if let builtInMic = session.availableInputs?.first(where: { $0.portType == .builtInMic }) {
                    try? session.setPreferredInput(builtInMic)
                }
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
            try? session.setPreferredSampleRate(48_000.0)
            try? session.setPreferredIOBufferDuration(wantsA2DPSplit ? 0.015 : 0.010)
            applyInputsAndOutputs()
            try session.setActive(true, options: [])
            applyInputsAndOutputs()

            // If WebKit GPUProcess left iOS stuck on low-quality Bluetooth HFP SCO or builtInSpeaker
            // while user wants A2DP Hi-Fi + iPhone Mic, force a clean deactivate/reactivate cycle.
            if allowForceCycle && !nativeMicActive && wantsA2DPSplit {
                let stuckOnHFP = session.currentRoute.outputs.contains(where: { $0.portType == .bluetoothHFP })
                    || session.currentRoute.inputs.contains(where: { $0.portType == .bluetoothHFP })
                let stuckOnSpeaker = btAvailable
                    && session.currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker || $0.portType == .builtInReceiver })
                if stuckOnHFP || stuckOnSpeaker {
                    try? session.setActive(false, options: [])
                    try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetoothA2DP])
                    try? session.setPreferredSampleRate(48_000.0)
                    applyInputsAndOutputs()
                    try session.setActive(true, options: [])
                    applyInputsAndOutputs()
                }
            }

            lastAppliedRawMeasurement = useRawMeasurement
            lastAppliedInputRoute = prefs.audioInputRoute
            lastAppliedOutputRoute = prefs.audioOutputRoute
            hasActivatedSession = true
        } catch {
            if !isCallActive && !isMicTestActive {
                try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
                try? session.setActive(true, options: [])
                hasActivatedSession = true
            }
        }

        refreshActiveRouteName()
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
            x10Tag = "x10b \(gainText) · \(stereoText)"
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
                if type == .ended {
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue ?? 0)
                    if self.isCallActive {
                        if self.nativeMicActive {
                            self.startNativeMicCapture()
                        } else {
                            self.applyCallSession(
                                mode: self.activeMode,
                                speakerPreferred: self.activeSpeakerPreferred
                            )
                            self.schedulePostStartRouteGuard()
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

                let now = CFAbsoluteTimeGetCurrent()
                let canReassert = (now - self.lastRouteReassertAt) > 0.25

                switch reason {
                case .newDeviceAvailable, .oldDeviceUnavailable:
                    if canReassert {
                        self.applyCallSession(
                            mode: self.activeMode,
                            speakerPreferred: self.activeSpeakerPreferred
                        )
                    }
                case .categoryChange, .override, .routeConfigurationChange:
                    let session = AVAudioSession.sharedInstance()
                    let wantsA2DP = self.shouldUseA2DPSplit(session: session, prefs: DiscordPreferences.shared)
                    if wantsA2DP && canReassert && self.needsRouteCorrection(session: session) {
                        self.applyCallSession(
                            mode: self.activeMode,
                            speakerPreferred: self.activeSpeakerPreferred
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
    /// AVAudioSession in `.playAndRecord` + `.default` + `[.allowBluetoothA2DP, .mixWithOthers]`
    /// (STRICTLY WITHOUT `.allowBluetooth` HFP). Because WKWebView never opens `getUserMedia`
    /// in WebKit's GPUProcess when Bluetooth A2DP Split is active, Bluetooth headphones NEVER
    /// degrade from 48 kHz Stereo A2DP to 8 kHz HFP mono!
    func startNativeMicCapture() {
        if isMicTestActive {
            stopMicLevelTest()
        }
        let prefs = DiscordPreferences.shared
        isCallActive = true
        activeMode = prefs.callAudioMode
        activeSpeakerPreferred = prefs.speakerRoutePreferred

        let session = AVAudioSession.sharedInstance()
        let beginEngine: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            self.stopNativeMicCapture(keepCallActive: true)

            // CRITICAL: Configure & force-cycle AVAudioSession STRICTLY BEFORE creating AVAudioEngine!
            // Never call session.setActive(false) after engine.start() — doing so immediately kills
            // AVAudioEngine's hardware IO unit and silences the mic tap!
            let btPresentNow = self.hasBluetoothAvailable(session: session)
            self.applyCallSession(
                mode: prefs.callAudioMode,
                speakerPreferred: prefs.speakerRoutePreferred,
                allowForceCycle: btPresentNow
            )

            let engine = AVAudioEngine()
            let inputNode = engine.inputNode
            let hwFormat = inputNode.outputFormat(forBus: 0)
            guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else {
                self.nativeMicActive = false
                self.onNativeMicFailed?()
                return
            }
            // ~85ms buffer @ 48 kHz (~11 packets/sec) -> crisp voice + 55% less WebKit IPC load
            let bufferFrames: AVAudioFrameCount = 4096
            let chunkCallback = self.onNativeMicPCMChunk
            let counter = NativeMicChunkCounter()

            // Pass format: nil so CoreAudio always uses the hardware inputNode format cleanly
            // without throwing format-mismatch exceptions across Bluetooth/sample-rate transitions.
            inputNode.installTap(onBus: 0, bufferSize: bufferFrames, format: nil) { buffer, _ in
                guard let cb = chunkCallback,
                      let floatData = buffer.floatChannelData else {
                    return
                }
                let frameCount = Int(buffer.frameLength)
                guard frameCount > 0 else { return }
                let sr = buffer.format.sampleRate > 8000 ? buffer.format.sampleRate : 48_000.0
                let chCount = max(1, Int(buffer.format.channelCount))
                var pcm16 = [Int16](repeating: 0, count: frameCount)
                if chCount == 1 {
                    let ch0 = floatData[0]
                    for i in 0..<frameCount {
                        let s = max(-1.0, min(1.0, ch0[i]))
                        pcm16[i] = Int16(s * 32767.0)
                    }
                } else {
                    let ch0 = floatData[0]
                    let ch1 = floatData[1]
                    for i in 0..<frameCount {
                        let s = max(-1.0, min(1.0, (ch0[i] + ch1[i]) * 0.5))
                        pcm16[i] = Int16(s * 32767.0)
                    }
                }
                counter.increment()
                let b64 = pcm16.withUnsafeBytes { rawBuf in
                    Data(rawBuf).base64EncodedString()
                }
                cb(b64, sr)
            }

            self.nativeMicConfigObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: engine,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.nativeMicActive, self.isCallActive else { return }
                    if let current = self.nativeMicEngine, !current.isRunning {
                        self.nativeMicRestartTask?.cancel()
                        self.nativeMicRestartTask = Task { @MainActor [weak self] in
                            try? await Task.sleep(nanoseconds: 250_000_000)
                            guard !Task.isCancelled, let self, self.nativeMicActive, self.isCallActive else { return }
                            self.startNativeMicCapture()
                        }
                    }
                }
            }

            engine.prepare()
            do {
                try engine.start()
                self.nativeMicEngine = engine
                self.nativeMicActive = true
                self.refreshActiveRouteName()
                self.syncRegistryStatus()

                // 1.5s hardware tap health watchdog: if iOS blocked or stalled AVAudioEngine capture
                // (zero PCM packets delivered), fail cleanly so JS falls back to native getUserMedia.
                self.nativeMicHealthTask?.cancel()
                self.nativeMicHealthTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    guard !Task.isCancelled, let self, self.nativeMicActive else { return }
                    let running = self.nativeMicEngine?.isRunning ?? false
                    if !running || counter.value() == 0 {
                        self.stopNativeMicCapture(keepCallActive: true)
                        self.onNativeMicFailed?()
                    }
                }
            } catch {
                inputNode.removeTap(onBus: 0)
                if let obs = self.nativeMicConfigObserver {
                    NotificationCenter.default.removeObserver(obs)
                    self.nativeMicConfigObserver = nil
                }
                self.nativeMicEngine = nil
                self.nativeMicActive = false
                self.onNativeMicFailed?()
            }
        }

        switch session.recordPermission {
        case .granted:
            beginEngine()
        case .undetermined:
            session.requestRecordPermission { [weak self] granted in
                Task { @MainActor in
                    if granted {
                        beginEngine()
                    } else {
                        self?.onNativeMicFailed?()
                    }
                }
            }
        case .denied:
            onNativeMicFailed?()
        @unknown default:
            beginEngine()
        }
    }

    func stopNativeMicCapture(keepCallActive: Bool = false) {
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
            engine.stop()
            nativeMicEngine = nil
        }
        nativeMicActive = false
        if !keepCallActive {
            refreshActiveRouteName()
        }
    }

}

private final class NativeMicChunkCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count: Int = 0

    func increment() {
        lock.lock()
        count += 1
        lock.unlock()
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
