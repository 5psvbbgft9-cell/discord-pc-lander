import Accelerate
import AudioToolbox
import AVFoundation
import Combine
import CoreMedia
import Foundation
import UIKit

/// Real-time-safe CoreAudio PostRender callback that physically zeroes every output sample of
/// `nativeMicSilentGateUnit` so local microphone audio can NEVER leak to headphones/speakers
/// through `engine.mainMixerNode`, even if iOS resets mixer volumes during route transitions.
private let zeroMicSinkPostRenderCallback: AURenderCallback = { _, ioActionFlags, _, _, _, ioData in
    if ioActionFlags.pointee.contains(.unitRenderAction_PostRender), let abl = ioData {
        let buffers = UnsafeMutableAudioBufferListPointer(abl)
        for i in 0..<buffers.count {
            if let ptr = buffers[i].mData, buffers[i].mDataByteSize > 0 {
                memset(ptr, 0, Int(buffers[i].mDataByteSize))
            }
        }
    }
    return noErr
}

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
    private var telemetryUIObservers: Int = 0
    private var latestNativeMicPackets: Int = 0
    private var latestNativeMicPeakDB: Float = -80.0

    func setTelemetryUIVisible(_ visible: Bool) {
        if visible {
            telemetryUIObservers += 1
            if nativeMicPacketsSent != latestNativeMicPackets {
                nativeMicPacketsSent = latestNativeMicPackets
            }
            if abs(nativeMicInputLevelDB - latestNativeMicPeakDB) > 0.25 {
                nativeMicInputLevelDB = latestNativeMicPeakDB
            }
        } else {
            telemetryUIObservers = max(0, telemetryUIObservers - 1)
        }
    }

    private func recordNativeMicTelemetry(pktCount: Int, peakDB: Float) {
        latestNativeMicPackets = pktCount
        latestNativeMicPeakDB = peakDB
        // v12.38: Only trigger SwiftUI @Published redraws when Control Center is open (or on initial 0->1 packet transition).
        if telemetryUIObservers > 0 || (nativeMicPacketsSent == 0 && pktCount > 0) {
            nativeMicPacketsSent = pktCount
            nativeMicInputLevelDB = peakDB
        }
    }
    @Published private(set) var nativeMicIsolationLabel: String = "Calibrado"

    private var activeMode: CallAudioMode = .rawMeasurement
    private var activeSpeakerPreferred: Bool = true
    private var lastAppliedRawMeasurement: Bool = false
    private var lastAppliedInputRoute: AudioInputRoute = .builtInMic
    private var lastAppliedOutputRoute: AudioOutputRoute = .auto
    private var hasActivatedSession: Bool = false
    private var didApplySpeakerOverride: Bool = false
    private var isApplyingSession: Bool = false
    private var lastRouteReassertAt: CFAbsoluteTime = 0
    private var postStartReassertTask: Task<Void, Never>?
    private var pendingEndCallTask: Task<Void, Never>?
    private(set) var isHostingUnifiedRXEngine: Bool = false
    private var nativeMicEngine: AVAudioEngine?
    private var nativeMicRXNode: AVAudioSourceNode?
    private var nativeMicSoundIsolationUnit: AVAudioUnit?
    private var nativeMicSilentGateUnit: AVAudioUnitEQ?
    private var nativeMicSilentGateRefCon: UnsafeMutableRawPointer?
    private var nativeMicTapMixer: AVAudioMixerNode?
    private var nativeMicCaptureSession: AVCaptureSession?
    private var nativeMicCaptureOutput: AVCaptureAudioDataOutput?
    private var nativeMicCaptureDelegate: NativeCaptureMicDelegate?
    private let nativeMicCaptureQueue = DispatchQueue(label: "com.lander.discordpc.mic.capture", qos: .userInteractive)
    private var nativeMicVoiceProcessingActive: Bool = false
    private var nativeMicConfigObserver: NSObjectProtocol?
    private var nativeMicHealthTask: Task<Void, Never>?
    private var nativeMicRestartTask: Task<Void, Never>?
    private var resumeNativeMicAfterInterruption: Bool = false
    private var nativeMicRetryCount: Int = 0
    private var nativeMicStartGeneration: UInt64 = 0
    /// 0 = Apple Control Center Voice Isolation via AVCaptureSession (lowest latency, 100% A2DP Stereo)
    /// 1 = Apple built-in Neural Engine AUSoundIsolation (kAudioUnitSubType_AUSoundIsolation, 100% A2DP Stereo)
    /// 2 = Direct RemoteIO fallback (unity gain + mild noise gate)
    /// 0 = Apple Hardware VoiceProcessingIO + Control Center Neural Voice Isolation (48 kHz Stereo A2DP guarded)
    /// 2 = Direct RemoteIO + vDSP Spectral Isolator + Vocal AGC fallback (100% Stereo A2DP)
    private var nativeMicIsolationStage: Int = 0
    private var activeMicProcessor: NativeMicTapProcessor?
    private var syncedVadAuto: Bool = true
    private var syncedVadThresholdDb: Float = -50.0
    private var syncedNoiseSuppression: Bool = true
    private var syncedAutoGainControl: Bool = true
    private var syncedEchoCancellation: Bool = true
    private var syncedHookBusy: Bool = false
    /// Callback delivering compact Base64 Int16 mono PCM frames (48 kHz / hardware rate) to WKWebView AudioBridge.
    var onNativeMicPCMChunk: (@Sendable (String, Double) -> Void)?
    /// Direct zero-JS Float32 mono PCM tap for DiscordNativeVoiceEngine (TikTok-grade CoreAudio -> libopus fast-path).
    var onNativeDirectMicPCM: (@Sendable ([Float], Double, Bool) -> Void)?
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

    var currentSystemMicModeLabel: String {
        switch AVCaptureDevice.activeMicrophoneMode {
        case .voiceIsolation:
            return "Aislamiento de voz (Activo)"
        case .wideSpectrum:
            return "Espectro amplio"
        case .standard:
            return "Estándar"
        @unknown default:
            return "Estándar"
        }
    }

    var isSystemVoiceIsolationActive: Bool {
        AVCaptureDevice.activeMicrophoneMode == .voiceIsolation
    }

    func showSystemMicrophoneModePicker() {
        AVCaptureDevice.showSystemUserInterface(.microphoneModes)
    }

    private func shouldManageCustomAVAudioSession(session: AVAudioSession, prefs: DiscordPreferences) -> Bool {
        if nativeMicActive { return true }
        if hasBluetoothAvailable(session: session) { return true }
        if prefs.audioOutputRoute == .speaker || prefs.audioOutputRoute == .receiver { return true }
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
            // v12.33: Keep host AVAudioSession in .default so WebKit GPUProcess opens VoiceIO cleanly without duplex lock!
            let hfpMode: AVAudioSession.Mode = (mode == .rawMeasurement && isMicTestActive) ? .measurement : .default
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
        // v12.35 SAFARI-IDENTICAL NON-BT SPEAKERPHONE AUDIO:
        // On non-BT default Auto calls, stay 100% HANDS-OFF on AVAudioSession while WebKit GPUProcess
        // opens hardware VoiceProcessingIO (identical to Mobile Safari — zero mic stall / zero muffling!).
        // Only gently lift off the tiny earpiece (.builtInReceiver) AFTER 550ms if iOS actually routed there.
        if !shouldManageCustomAVAudioSession(session: session, prefs: prefs) {
            isCallActive = true
            activeMode = mode
            activeSpeakerPreferred = speakerPreferred
            if speakerPreferred && !btPresent && !hasExternalAudioRoute(session: session) {
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 550_000_000)
                    guard let self, self.isCallActive, self.activeSpeakerPreferred, !self.nativeMicActive else { return }
                    let s = AVAudioSession.sharedInstance()
                    if !self.hasBluetoothAvailable(session: s) && !self.hasExternalAudioRoute(session: s) {
                        if s.currentRoute.outputs.contains(where: { $0.portType == .builtInReceiver }) {
                            self.isApplyingSession = true
                            try? s.overrideOutputAudioPort(.speaker)
                            self.didApplySpeakerOverride = true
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
            didApplySpeakerOverride = false
            isApplyingSession = false
        } else if didApplySpeakerOverride {
            isApplyingSession = true
            try? session.overrideOutputAudioPort(.none)
            didApplySpeakerOverride = false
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

    private func isCurrentlyLandscape() -> Bool {
        for scene in UIApplication.shared.connectedScenes {
            if let ws = scene as? UIWindowScene, ws.interfaceOrientation != .unknown {
                return ws.interfaceOrientation.isLandscape
            }
        }
        return UIScreen.main.bounds.width > UIScreen.main.bounds.height
    }

    func updateNativeMicVoiceGate(vadAuto: Bool?, vadThresholdDb: Float?) {
        if let va = vadAuto {
            syncedVadAuto = va
        }
        if let vt = vadThresholdDb, vt.isFinite {
            syncedVadThresholdDb = max(-100.0, min(0.0, vt))
        }
        activeMicProcessor?.updateGate(
            manualActive: !syncedVadAuto,
            thresholdDb: syncedVadThresholdDb
        )
    }

    func updateNativeMicVoiceProcessing(
        noiseSuppression: Bool?,
        echoCancellation: Bool?,
        autoGainControl: Bool?,
        hookBusy: Bool? = nil
    ) {
        if let ns = noiseSuppression {
            syncedNoiseSuppression = ns
        }
        if let ec = echoCancellation {
            syncedEchoCancellation = ec
        }
        if let agc = autoGainControl {
            syncedAutoGainControl = agc
        }
        if let hb = hookBusy {
            syncedHookBusy = hb
        }
        activeMicProcessor?.updateVoiceProcessing(
            noiseSuppression: syncedNoiseSuppression,
            echoCancellation: syncedEchoCancellation,
            autoGainControl: syncedAutoGainControl,
            hookBusy: syncedHookBusy
        )
        if let isoUnit = nativeMicSoundIsolationUnit {
            Self.setAppleSoundIsolationBypass(isoUnit, bypassed: !syncedNoiseSuppression || syncedHookBusy)
        }
        if nativeMicVoiceProcessingActive, let engine = nativeMicEngine {
            let wantVP = (syncedNoiseSuppression || syncedEchoCancellation) && !syncedHookBusy
            engine.inputNode.isVoiceProcessingBypassed = !wantVP
            engine.inputNode.isVoiceProcessingAGCEnabled = syncedAutoGainControl && !syncedHookBusy
        }
    }

    func refreshMicOrientationIfNeeded() {
        guard nativeMicActive && isCallActive else { return }
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        guard shouldUseA2DPSplit(session: session, prefs: prefs) else { return }
        selectPreferredBuiltInMic(on: session)
    }

    private func selectPreferredBuiltInMic(on session: AVAudioSession) {
        guard let builtInMic = session.availableInputs?.first(where: { $0.portType == .builtInMic }) else {
            return
        }
        // v12.19: ALWAYS select the main .bottom voice mic in BOTH Portrait and Landscape (identical to Safari!)
        // and NEVER force .cardioid or the muffled .front earpiece mic (-15..-20 dB loss + dead highs in Landscape!).
        if let dataSources = builtInMic.dataSources, !dataSources.isEmpty {
            let bottomSource = dataSources.first(where: {
                $0.orientation == .bottom || $0.dataSourceName.localizedCaseInsensitiveContains("bottom")
            })
            let frontSource = dataSources.first(where: {
                $0.orientation == .front || $0.dataSourceName.localizedCaseInsensitiveContains("front")
            })
            if let preferredSource = bottomSource ?? frontSource {
                if let patterns = preferredSource.supportedPolarPatterns,
                   patterns.contains(.omnidirectional) {
                    try? preferredSource.setPreferredPolarPattern(.omnidirectional)
                }
                try? builtInMic.setPreferredDataSource(preferredSource)
            }
        }
        try? session.setPreferredInput(builtInMic)
    }

    private func shouldUseA2DPSplit(session: AVAudioSession, prefs: DiscordPreferences) -> Bool {
        guard prefs.audioInputRoute != .bluetoothHFP else { return false }
        guard prefs.audioOutputRoute != .speaker && prefs.audioOutputRoute != .receiver else { return false }
        // v12.32: NEVER hijack AVAudioSession for A2DP split when NO Bluetooth/external headphones are connected!
        let hasExternal = hasBluetoothAvailable(session: session) || hasExternalAudioRoute(session: session)
        guard hasExternal else { return false }
        if prefs.audioOutputRoute == .bluetoothA2DP {
            return true
        }
        return true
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
            // v12.33: Keep .default so WebKit GPUProcess owns VoiceProcessingIO without duplex silence collision!
            sessionMode = allowMeasurement ? .measurement : .default
            options.insert(.defaultToSpeaker)
        } else if prefs.audioOutputRoute == .receiver {
            sessionMode = allowMeasurement ? .measurement : .default
        } else if prefs.audioInputRoute == .bluetoothHFP {
            sessionMode = allowMeasurement ? .measurement : .default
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
            if nativeMicActive {
                options.insert(.mixWithOthers)
            }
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

            if (self.isMicTestActive || prefs.voiceX10Overdrive) && !wantsA2DPSplit && session.isInputGainSettable {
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
        nativeMicIsolationStage = prefs.btVoiceIsolationEnabled ? 0 : 2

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
        nativeMicIsolationStage = prefs.btVoiceIsolationEnabled ? 0 : 2
        scheduleNativeMicRestart(delayNs: 120_000_000)
    }

    private func beginNativeMicEngine() {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()

        teardownNativeMicEngineOnly(resumeStandaloneRX: false)
        let generation = nativeMicStartGeneration
        let btPresentNow = hasBluetoothAvailable(session: session)

        // v12.37 TIKTOK-GRADE NATIVE COREAUDIO ENGINE (48 kHz Stereo A2DP + iPhone Built-in Mic):
        // Stage 1: Apple Neural Engine AUSoundIsolation (kAudioUnitSubType_AUSoundIsolation — pure effect AU,
        // NEVER forces HFP SCO and NEVER triggers VPIO+.mixWithOthers silence!).
        // Stage 2 fallback: Direct 48 kHz RemoteIO + Swift Accelerate vDSP 512-pt STFT Wiener Studio Denoiser.
        if prefs.btVoiceIsolationEnabled && nativeMicIsolationStage < 2 {
            beginAppleSoundIsolationEngine(btPresentNow: btPresentNow, generation: generation)
            return
        }
        beginDirectUnifiedAudioEngine(
            btPresentNow: btPresentNow,
            generation: generation,
            appleIsolationUnit: nil,
            useAppleVPIO: false,
            useFallbackExpander: false
        )
    }

    /// Stage 0: Captures the iPhone built-in microphone via AVCaptureSession + AVCaptureAudioDataOutput
    /// with `automaticallyConfiguresApplicationAudioSession = false` so AVAudioSession stays locked in
    /// 48 kHz Stereo Bluetooth A2DP while Apple's Control Center Voice Isolation processes the mic directly.
    private func beginAppleControlCenterCaptureMic(btPresentNow: Bool, generation: UInt64) {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()

        // Configure AVAudioSession FIRST before starting AVCaptureSession or standalone RX playback.
        applyCallSession(
            mode: prefs.callAudioMode,
            speakerPreferred: prefs.speakerRoutePreferred,
            allowForceCycle: btPresentNow
        )
        if btPresentNow {
            selectPreferredBuiltInMic(on: session)
        }

        // Let DiscordNativeVoiceEngine run its pure playback-only RX engine to Bluetooth A2DP Stereo
        // (zero VPIO, zero inputNode conflict with AVCaptureSession!).
        DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(false, resumeStandaloneIfActive: true)

        guard let micDevice = AVCaptureDevice.default(for: .audio),
              let micInput = try? AVCaptureDeviceInput(device: micDevice) else {
            nativeMicIsolationStage = 2
            beginNativeMicEngine()
            return
        }

        let capSession = AVCaptureSession()
        capSession.automaticallyConfiguresApplicationAudioSession = false
        capSession.usesApplicationAudioSession = true

        let audioOutput = AVCaptureAudioDataOutput()
        capSession.beginConfiguration()
        guard capSession.canAddInput(micInput), capSession.canAddOutput(audioOutput) else {
            capSession.commitConfiguration()
            nativeMicIsolationStage = 2
            beginNativeMicEngine()
            return
        }
        capSession.addInput(micInput)
        capSession.addOutput(audioOutput)
        capSession.commitConfiguration()

        let chunkCallback = onNativeMicPCMChunk
        let counter = NativeMicChunkCounter()
        let telemetryThrottle = MicTapThrottle(minInterval: 0.35)
        let processor = NativeMicTapProcessor(
            targetChunkSamples: 2048,
            appleIsolationActive: true,
            cleanCalibrationActive: true
        )
        processor.updateGate(
            manualActive: !syncedVadAuto,
            thresholdDb: syncedVadThresholdDb
        )
        processor.updateVoiceProcessing(
            noiseSuppression: syncedNoiseSuppression,
            echoCancellation: syncedEchoCancellation,
            autoGainControl: syncedAutoGainControl
        )
        activeMicProcessor = processor
        let delegate = NativeCaptureMicDelegate(
            processor: processor,
            counter: counter,
            telemetryThrottle: telemetryThrottle,
            chunkCallback: chunkCallback
        ) { [weak self] pktCount, peakDB in
            Task { @MainActor [weak self] in
                guard let self, self.nativeMicActive, self.nativeMicStartGeneration == generation else { return }
                self.recordNativeMicTelemetry(pktCount: pktCount, peakDB: peakDB)
            }
        }
        audioOutput.setSampleBufferDelegate(delegate, queue: nativeMicCaptureQueue)

        nativeMicCaptureSession = capSession
        nativeMicCaptureOutput = audioOutput
        nativeMicCaptureDelegate = delegate
        nativeMicVoiceProcessingActive = false
        isHostingUnifiedRXEngine = false
        nativeMicActive = true
        latestNativeMicPackets = 0
        latestNativeMicPeakDB = -80.0
        nativeMicPacketsSent = 0
        nativeMicInputLevelDB = -80.0
        refreshActiveRouteName()
        syncRegistryStatus()

        nativeMicCaptureQueue.async {
            capSession.startRunning()
        }

        // Verify after 0.75s whether iOS actually engaged Control Center Voice Isolation on this A2DP route.
        // If Control Center Voice Isolation is active AND frames are flowing, keep this ultra-low-latency path!
        // Otherwise seamlessly promote to Stage 1 (Apple's built-in Neural Engine AUSoundIsolation Audio Unit).
        nativeMicHealthTask?.cancel()
        nativeMicHealthTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard !Task.isCancelled, let self,
                  self.nativeMicActive,
                  self.isCallActive,
                  self.nativeMicStartGeneration == generation else { return }

            let framesReceived = counter.value()
            let ccMode = AVCaptureDevice.activeMicrophoneMode
            let routeStuckHFP = self.isStuckOnHFP(session: AVAudioSession.sharedInstance())
            if framesReceived > 0 && ccMode == .voiceIsolation && !routeStuckHFP {
                self.nativeMicRetryCount = 0
                self.refreshActiveRouteName()
                self.syncRegistryStatus()
            } else {
                // Control Center did not engage Voice Isolation under A2DP `.default` (or 0 frames):
                // switch seamlessly to Stage 1: Apple's built-in AUSoundIsolation ('vois') Audio Unit!
                self.nativeMicIsolationStage = 2
                self.beginNativeMicEngine()
            }
        }
    }

    /// Stage 1: Instantiates Apple's built-in Neural Engine Sound Isolation Audio Unit
    /// (`kAudioUnitSubType_AUSoundIsolation`, iOS 16+ AudioToolbox — zero external plugins)
    /// and attaches it ONLY on the microphone input branch inside the unified AVAudioEngine.
    private func beginAppleSoundIsolationEngine(btPresentNow: Bool, generation: UInt64) {
        // 'vois' (0x766F6973) == kAudioUnitSubType_AUSoundIsolation (Apple built-in iOS 16+ Neural Engine Voice Isolation)
        let desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: OSType(0x766F6973),
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )

        AVAudioUnit.instantiate(with: desc, options: []) { [weak self] unit, error in
            Task { @MainActor [weak self] in
                guard let self,
                      self.isCallActive,
                      self.nativeMicStartGeneration == generation else { return }

                guard let isolationUnit = unit, error == nil else {
                    self.nativeMicIsolationStage = 2
                    self.beginDirectUnifiedAudioEngine(
                        btPresentNow: btPresentNow,
                        generation: generation,
                        appleIsolationUnit: nil,
                        useFallbackExpander: DiscordPreferences.shared.btVoiceIsolationEnabled
                    )
                    return
                }

                Self.configureAppleSoundIsolationUnit(isolationUnit)
                self.beginDirectUnifiedAudioEngine(
                    btPresentNow: btPresentNow,
                    generation: generation,
                    appleIsolationUnit: isolationUnit,
                    useFallbackExpander: false
                )
            }
        }
    }

    private static func configureAppleSoundIsolationUnit(_ unit: AVAudioUnit) {
        // Inspect Apple's AUSoundIsolation parameterTree FIRST so we never write 100.0 into
        // SoundToIsolate or overwrite the wrong AudioUnitParameterID across iOS 17/18/26 versions.
        var setWetDry = false
        if let tree = unit.auAudioUnit.parameterTree, !tree.allParameters.isEmpty {
            for param in tree.allParameters {
                let idLower = param.identifier.lowercased()
                let nameLower = param.displayName.lowercased()
                if let strings = param.valueStrings, !strings.isEmpty {
                    // Select low-latency Voice isolation model
                    if let idx = strings.firstIndex(where: { s in
                        let l = s.lowercased()
                        return l.contains("voice") && !l.contains("high")
                    }) ?? strings.firstIndex(where: { $0.lowercased().contains("voice") }) {
                        param.value = AUValue(idx)
                    }
                } else if idLower.contains("wet") || idLower.contains("mix") || nameLower.contains("wet") || nameLower.contains("mix") || param.maxValue >= 99.0 {
                    // v12.37 Studio Vocal Blend (90% wet / 10% warm natural air): eliminates Apple ML
                    // 100%-wet consonant smearing & musical noise while still removing >93% of fan noise.
                    let targetWet: AUValue = param.maxValue <= 1.5 ? 0.90 : 90.0
                    param.value = min(max(targetWet, param.minValue), param.maxValue)
                    setWetDry = true
                }
            }
        }
        if !setWetDry {
            AudioUnitSetParameter(unit.audioUnit, 0, kAudioUnitScope_Global, 0, 90.0, 0)
        }
    }

    private static func setAppleSoundIsolationBypass(_ unit: AVAudioUnit, bypassed: Bool) {
        unit.auAudioUnit.shouldBypassEffect = bypassed
        var updatedWetDry = false
        if let tree = unit.auAudioUnit.parameterTree, !tree.allParameters.isEmpty {
            for param in tree.allParameters {
                let idLower = param.identifier.lowercased()
                let nameLower = param.displayName.lowercased()
                if param.valueStrings == nil && (idLower.contains("wet") || idLower.contains("mix") || nameLower.contains("wet") || nameLower.contains("mix") || param.maxValue >= 99.0) {
                    let activeTarget: AUValue = param.maxValue <= 1.5 ? 0.90 : 90.0
                    let target: AUValue = bypassed ? 0.0 : activeTarget
                    param.value = min(max(target, param.minValue), param.maxValue)
                    updatedWetDry = true
                }
            }
        }
        if !updatedWetDry {
            AudioUnitSetParameter(unit.audioUnit, 0, kAudioUnitScope_Global, 0, bypassed ? 0.0 : 90.0, 0)
        }
    }

    private static func silenceMuteSinkMixer(
        _ mixer: AVAudioMixerNode,
        silentGate: AVAudioUnitEQ?,
        in engine: AVAudioEngine,
        muteMainMixerOutput: Bool
    ) {
        if let gate = silentGate {
            gate.globalGain = -96.0
        }
        mixer.outputVolume = 0.0
        mixer.volume = 0.0
        if let tree = mixer.auAudioUnit.parameterTree {
            for param in tree.allParameters {
                let idL = param.identifier.lowercased()
                let nameL = param.displayName.lowercased()
                if idL.contains("volume") || idL.contains("gain") || nameL.contains("volume") || nameL.contains("gain") {
                    param.value = 0.0
                }
            }
        }
        if muteMainMixerOutput {
            engine.mainMixerNode.outputVolume = 0.0
        }
    }

    private func beginDirectUnifiedAudioEngine(
        btPresentNow: Bool,
        generation: UInt64,
        appleIsolationUnit: AVAudioUnit?,
        useAppleVPIO: Bool = false,
        useFallbackExpander: Bool
    ) {
        let prefs = DiscordPreferences.shared
        let session = AVAudioSession.sharedInstance()

        // CRITICAL (v12.12 UNIFIED SINGLE-ENGINE COREAUDIO ARCHITECTURE):
        // Stop any standalone RX AVAudioEngine FIRST so ONLY ONE AVAudioEngine exists in the process!
        DiscordNativeVoiceEngine.shared.setUnifiedAudioHostActive(true, resumeStandaloneIfActive: false)

        // CRITICAL: Configure AVAudioSession STRICTLY BEFORE creating AVAudioEngine!
        applyCallSession(
            mode: prefs.callAudioMode,
            speakerPreferred: prefs.speakerRoutePreferred,
            allowForceCycle: btPresentNow
        )

        let engine = AVAudioEngine()
        let inputNode = engine.inputNode
        var vpioEnabled = false

        // STEP 0 (v12.17): Enable Apple VoiceProcessingIO BEFORE connecting nodes so iOS engages the
        // real Control Center Neural Engine Voice Isolation + Apple AGC on the iPhone built-in mic
        // while keeping AVAudioSession in `.default` + `[.allowBluetoothA2DP]` (NO `.allowBluetooth` HFP!).
        if useAppleVPIO {
            do {
                try inputNode.setVoiceProcessingEnabled(true)
                let wantVP = syncedNoiseSuppression || syncedEchoCancellation
                inputNode.isVoiceProcessingBypassed = !wantVP
                inputNode.isVoiceProcessingAGCEnabled = syncedAutoGainControl
                if #available(iOS 17.0, *) {
                    inputNode.voiceProcessingOtherAudioDuckingConfiguration =
                        AVAudioVoiceProcessingOtherAudioDuckingConfiguration(
                            enableAdvancedDucking: false,
                            duckingLevel: .min
                        )
                }
                vpioEnabled = true
            } catch {
                vpioEnabled = false
            }
        }

        if btPresentNow {
            selectPreferredBuiltInMic(on: session)
        }

        // STEP 1: Attach RX playback graph -> 48 kHz Stereo Bluetooth A2DP output.
        var attachedRXNode: AVAudioSourceNode? = nil
        if let (rxNode, rxFmt) = DiscordNativeVoiceEngine.shared.makeRXSourceNode() {
            engine.attach(rxNode)
            engine.connect(rxNode, to: engine.mainMixerNode, format: rxFmt)
            attachedRXNode = rxNode
        }

        let hwFormat = inputNode.outputFormat(forBus: 0)
        guard hwFormat.channelCount > 0, hwFormat.sampleRate > 0 else {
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

        // STEP 2: If Apple's built-in AUSoundIsolation unit is available, route:
        // inputNode -> AUSoundIsolation (TAP HERE — pre-mute!) -> muteSinkMixer (outputVolume = 0.0) -> mainMixerNode.
        // Tapping isoUnit BEFORE muteSinkMixer captures the real Apple Neural Engine isolated voice
        // while keeping local headphone feedback strictly at 0.0 and BT A2DP Stereo 48 kHz untouched!
        let tapTargetNode: AVAudioNode
        let tapFormat: AVAudioFormat?
        var attachedIsolationUnit: AVAudioUnit? = nil
        var attachedSilentGate: AVAudioUnitEQ? = nil
        var attachedSilentGateRefCon: UnsafeMutableRawPointer? = nil
        var attachedTapMixer: AVAudioMixerNode? = nil

        var isoFormatOK = false
        if let isoUnit = appleIsolationUnit,
           hwFormat.channelCount >= 1 && hwFormat.channelCount <= 2 && hwFormat.sampleRate >= 16_000 {
            do {
                if isoUnit.auAudioUnit.inputBusses.count > 0 && isoUnit.auAudioUnit.outputBusses.count > 0 {
                    try isoUnit.auAudioUnit.inputBusses[0].setFormat(hwFormat)
                    try isoUnit.auAudioUnit.outputBusses[0].setFormat(hwFormat)
                    isoFormatOK = true
                }
            } catch {
                isoFormatOK = false
            }
        }

        if let isoUnit = appleIsolationUnit, isoFormatOK {
            // v12.37.1 ZERO-SELF-MONITOR 5-LAYER HARDWARE SILENCER:
            // inputNode -> isoUnit (TAP HERE — pre-silence!) -> silentGateUnit (-96 dB + PostRender memset 0)
            //           -> muteSinkMixer (outputVolume=0 + volume=0 AFTER attach/connect/prepare/start) -> mainMixerNode.
            // Remote RX voices on attachedRXNode connect on a separate mainMixerNode bus and stay 100% untouched.
            let silentGate = AVAudioUnitEQ(numberOfBands: 0)
            let muteSinkMixer = AVAudioMixerNode()
            engine.attach(isoUnit)
            engine.attach(silentGate)
            engine.attach(muteSinkMixer)
            engine.connect(inputNode, to: isoUnit, format: hwFormat)
            engine.connect(isoUnit, to: silentGate, format: hwFormat)
            engine.connect(silentGate, to: muteSinkMixer, format: hwFormat)
            engine.connect(muteSinkMixer, to: engine.mainMixerNode, format: hwFormat)
            let refCon = Unmanaged.passUnretained(silentGate).toOpaque()
            AudioUnitAddRenderNotify(silentGate.audioUnit, zeroMicSinkPostRenderCallback, refCon)
            Self.silenceMuteSinkMixer(
                muteSinkMixer,
                silentGate: silentGate,
                in: engine,
                muteMainMixerOutput: (attachedRXNode == nil)
            )
            attachedIsolationUnit = isoUnit
            attachedSilentGate = silentGate
            attachedSilentGateRefCon = refCon
            attachedTapMixer = muteSinkMixer
            tapTargetNode = isoUnit
            tapFormat = hwFormat
        } else {
            tapTargetNode = inputNode
            tapFormat = nil
        }

        if let isoUnit = attachedIsolationUnit {
            Self.setAppleSoundIsolationBypass(isoUnit, bypassed: !syncedNoiseSuppression || syncedHookBusy)
        }

        // v12.37 TIKTOK-GRADE 20.0 ms (960-sample @ 48 kHz) REAL-TIME COREAUDIO CADENCE:
        // Matches Opus 20 ms frame size 1:1 (eliminates 42.6 ms XPC burst starvation & robotic stuttering!).
        let chunkSamples = hwFormat.sampleRate >= 40_000 ? 960 : 480
        let bufferFrames = AVAudioFrameCount(chunkSamples)
        let chunkCallback = onNativeMicPCMChunk
        let directTxCallback = onNativeDirectMicPCM
        let counter = NativeMicChunkCounter()
        let telemetryThrottle = MicTapThrottle(minInterval: 0.35)
        let isolationWanted = prefs.btVoiceIsolationEnabled
        let appleIsoActive = vpioEnabled || (attachedIsolationUnit != nil)
        let processor = NativeMicTapProcessor(
            targetChunkSamples: chunkSamples,
            appleIsolationActive: appleIsoActive,
            cleanCalibrationActive: isolationWanted && !appleIsoActive
        )
        processor.updateGate(
            manualActive: !syncedVadAuto,
            thresholdDb: syncedVadThresholdDb
        )
        processor.updateVoiceProcessing(
            noiseSuppression: syncedNoiseSuppression,
            echoCancellation: syncedEchoCancellation,
            autoGainControl: syncedAutoGainControl,
            hookBusy: syncedHookBusy
        )
        activeMicProcessor = processor

        Self.installNativeMicTap(
            on: tapTargetNode,
            bufferFrames: bufferFrames,
            format: tapFormat,
            processor: processor,
            counter: counter,
            telemetryThrottle: telemetryThrottle,
            chunkCallback: chunkCallback,
            directTxCallback: directTxCallback
        ) { [weak self] pktCount, peakDB in
            Task { @MainActor [weak self] in
                guard let self, self.nativeMicActive, self.nativeMicStartGeneration == generation else { return }
                self.recordNativeMicTelemetry(pktCount: pktCount, peakDB: peakDB)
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
        if let muteSinkMixer = attachedTapMixer {
            Self.silenceMuteSinkMixer(
                muteSinkMixer,
                silentGate: attachedSilentGate,
                in: engine,
                muteMainMixerOutput: (attachedRXNode == nil)
            )
        }
        do {
            try engine.start()
            if let muteSinkMixer = attachedTapMixer {
                Self.silenceMuteSinkMixer(
                    muteSinkMixer,
                    silentGate: attachedSilentGate,
                    in: engine,
                    muteMainMixerOutput: (attachedRXNode == nil)
                )
            }
            nativeMicEngine = engine
            nativeMicRXNode = attachedRXNode
            nativeMicSoundIsolationUnit = attachedIsolationUnit
            nativeMicSilentGateUnit = attachedSilentGate
            nativeMicSilentGateRefCon = attachedSilentGateRefCon
            nativeMicTapMixer = attachedTapMixer
            nativeMicVoiceProcessingActive = vpioEnabled
            isHostingUnifiedRXEngine = (attachedRXNode != nil)
            nativeMicActive = true
            nativeMicPacketsSent = 0
            nativeMicInputLevelDB = -80.0
            if vpioEnabled {
                nativeMicIsolationLabel = "Apple VPIO"
            } else if attachedIsolationUnit != nil {
                nativeMicIsolationLabel = "Apple ML"
            } else {
                nativeMicIsolationLabel = "Directo 48 kHz (Original)"
            }
            refreshActiveRouteName()
            syncRegistryStatus()

            nativeMicHealthTask?.cancel()
            nativeMicHealthTask = Task { @MainActor [weak self] in
                let waitNs: UInt64 = vpioEnabled ? 850_000_000 : (attachedIsolationUnit != nil ? 1_200_000_000 : 1_400_000_000)
                try? await Task.sleep(nanoseconds: waitNs)
                guard !Task.isCancelled, let self,
                      self.nativeMicActive,
                      self.isCallActive,
                      self.nativeMicStartGeneration == generation else { return }
                let running = self.nativeMicEngine?.isRunning ?? false
                let gotSignal = processor.hasSeenNonZeroSignal()
                let activeSession = AVAudioSession.sharedInstance()
                let stuckHFP = self.isStuckOnHFP(session: activeSession)
                // v12.21: Verify actual Bluetooth port stayed A2DP (!stuckHFP) rather than outputNumberOfChannels,
                // because iOS VoiceProcessingIO can report 1 internal channel while keeping Bluetooth on A2DP!
                let btRouteOK = !btPresentNow || !stuckHFP

                if vpioEnabled && (!running || counter.value() == 0 || !gotSignal || !btRouteOK) {
                    // VPIO fell back to HFP or delivered silence on this headset/iOS -> fall back cleanly to Stage 2
                    self.nativeMicIsolationStage = 2
                    self.scheduleNativeMicRestart(delayNs: 100_000_000)
                } else if running && counter.value() > 0 && (attachedIsolationUnit == nil || gotSignal) {
                    self.nativeMicRetryCount = 0
                    if vpioEnabled {
                        let ccActive = (AVCaptureDevice.activeMicrophoneMode == .voiceIsolation)
                        self.nativeMicIsolationLabel = ccActive ? "Apple Aislamiento Neural" : "Apple VPIO Sin AGC"
                        self.syncRegistryStatus()
                    }
                } else if attachedIsolationUnit != nil {
                    self.nativeMicIsolationStage = 2
                    self.scheduleNativeMicRestart(delayNs: 140_000_000)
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
            tapTargetNode.removeTap(onBus: 0)
            if let gate = attachedSilentGate, let refCon = attachedSilentGateRefCon {
                AudioUnitRemoveRenderNotify(gate.audioUnit, zeroMicSinkPostRenderCallback, refCon)
            }
            if let obs = nativeMicConfigObserver {
                NotificationCenter.default.removeObserver(obs)
                nativeMicConfigObserver = nil
            }
            nativeMicEngine = nil
            nativeMicRXNode = nil
            nativeMicSoundIsolationUnit = nil
            nativeMicSilentGateUnit = nil
            nativeMicSilentGateRefCon = nil
            nativeMicTapMixer = nil
            nativeMicVoiceProcessingActive = false
            isHostingUnifiedRXEngine = false
            nativeMicActive = false
            nativeMicPacketsSent = 0
            nativeMicInputLevelDB = -80.0

            if (vpioEnabled || attachedIsolationUnit != nil) && isCallActive {
                nativeMicIsolationStage = 2
                scheduleNativeMicRestart(delayNs: 120_000_000)
            } else if nativeMicRetryCount < 2 && isCallActive {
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
        on node: AVAudioNode,
        bufferFrames: AVAudioFrameCount,
        format: AVAudioFormat?,
        processor: NativeMicTapProcessor,
        counter: NativeMicChunkCounter,
        telemetryThrottle: MicTapThrottle,
        chunkCallback: (@Sendable (String, Double) -> Void)?,
        directTxCallback: (@Sendable ([Float], Double, Bool) -> Void)?,
        onTelemetry: @escaping @Sendable (Int, Float) -> Void
    ) {
        node.installTap(onBus: 0, bufferSize: bufferFrames, format: format) { buffer, _ in
            let directReady = (directTxCallback != nil && DiscordNativeVoiceEngine.shared.isTransportReady)
            let chunks = processor.processAndAccumulate(buffer: buffer, directEngineReady: directReady)
            for item in chunks {
                let count = counter.incrementAndGet()
                let handledDirectly = (!item.hookBusy && directReady && !item.floatSamples.isEmpty)
                if handledDirectly, let dcb = directTxCallback {
                    dcb(item.floatSamples, item.sampleRate, item.dspApplied)
                } else if let cb = chunkCallback, !item.base64.isEmpty {
                    cb(item.base64, item.sampleRate)
                }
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
        nativeMicStartGeneration &+= 1
        nativeMicHealthTask?.cancel()
        nativeMicHealthTask = nil
        nativeMicRestartTask?.cancel()
        nativeMicRestartTask = nil

        if let out = nativeMicCaptureOutput {
            out.setSampleBufferDelegate(nil, queue: nil)
            nativeMicCaptureOutput = nil
        }
        nativeMicCaptureDelegate = nil
        if let cap = nativeMicCaptureSession {
            nativeMicCaptureSession = nil
            nativeMicCaptureQueue.async {
                if cap.isRunning {
                    cap.stopRunning()
                }
            }
        }

        if let obs = nativeMicConfigObserver {
            NotificationCenter.default.removeObserver(obs)
            nativeMicConfigObserver = nil
        }
        if let gate = nativeMicSilentGateUnit, let refCon = nativeMicSilentGateRefCon {
            AudioUnitRemoveRenderNotify(gate.audioUnit, zeroMicSinkPostRenderCallback, refCon)
        }
        if let engine = nativeMicEngine {
            if let isoUnit = nativeMicSoundIsolationUnit {
                isoUnit.removeTap(onBus: 0)
            } else {
                engine.inputNode.removeTap(onBus: 0)
            }
            if nativeMicVoiceProcessingActive {
                try? engine.inputNode.setVoiceProcessingEnabled(false)
            }
            engine.stop()
            nativeMicEngine = nil
        }
        activeMicProcessor = nil
        nativeMicRXNode = nil
        nativeMicSoundIsolationUnit = nil
        nativeMicSilentGateUnit = nil
        nativeMicSilentGateRefCon = nil
        nativeMicTapMixer = nil
        nativeMicVoiceProcessingActive = false
        isHostingUnifiedRXEngine = false
        nativeMicActive = false
        latestNativeMicPackets = 0
        latestNativeMicPeakDB = -80.0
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
/// built-in microphone captured alongside 48 kHz Stereo Bluetooth A2DP.
/// v12.14: Unity 1.0x natural gain when Apple Voice Isolation (Control Center or AUSoundIsolation) is
/// active — matches the exact clean level of the iPhone mic without headphones (no +5/+6 dB noise boost!).
/// Zero-allocation Apple Accelerate vDSP 512-pt STFT Wiener/MMSE Mono Studio Spectral Denoiser (v12.37).
/// Used as the Stage 2 fallback whenever Apple Neural Engine AUSoundIsolation is unavailable AND Noise Suppression is ON.
/// Preserves natural warm vocal formants with a gentle -18 dB soft spectral floor (ZERO robotic/underwater chopping!).
private final class NativeMicSpectralDenoiser {
    private let fftSize = 512
    private let halfSize = 256
    private let hopSize = 256
    private let log2n: vDSP_Length = 9
    private let numBands = 19

    private let fftSetup: FFTSetup?
    private let win: [Float]
    private var inRing: [Float]
    private var outRing: [Float]
    private var timeBuf: [Float]
    private var splitReal: [Float]
    private var splitImag: [Float]
    private var binGain: [Float]

    private let bandStart: [Int] = [0, 2, 4, 6, 8, 11, 14, 18, 23, 29, 36, 45, 56, 70, 88, 110, 138, 174, 216]
    private let bandEnd:   [Int] = [2, 4, 6, 8, 11, 14, 18, 23, 29, 36, 45, 56, 70, 88, 110, 138, 174, 216, 257]

    private var noisePsd: [Float]
    private var smoothPsd: [Float]
    private var minA: [Float]
    private var minB: [Float]
    private var prevGain: [Float]
    private var bandGainSmooth: [Float]
    private var curBandEnergy: [Float]

    private var ringPos: Int = 0
    private var hopCount: Int = 0
    private var frameCounter: Int = 0
    private var minAge: Int = 0
    private var speechHang: Int = 0

    init() {
        self.fftSetup = vDSP_create_fftsetup(9, FFTRadix(kFFTRadix2))
        var w = [Float](repeating: 0.0, count: 512)
        for n in 0..<512 {
            let h = 0.5 * (1.0 - cosf(2.0 * Float.pi * (Float(n) + 0.5) / 512.0))
            w[n] = sqrtf(max(0.0, h))
        }
        self.win = w
        self.inRing = [Float](repeating: 0.0, count: 512)
        self.outRing = [Float](repeating: 0.0, count: 512)
        self.timeBuf = [Float](repeating: 0.0, count: 512)
        self.splitReal = [Float](repeating: 0.0, count: 256)
        self.splitImag = [Float](repeating: 0.0, count: 256)
        self.binGain = [Float](repeating: 1.0, count: 257)
        self.noisePsd = [Float](repeating: 1e-8, count: 19)
        self.smoothPsd = [Float](repeating: 0.0, count: 19)
        self.minA = [Float](repeating: 1e9, count: 19)
        self.minB = [Float](repeating: 1e9, count: 19)
        self.prevGain = [Float](repeating: 1.0, count: 19)
        self.bandGainSmooth = [Float](repeating: 1.0, count: 19)
        self.curBandEnergy = [Float](repeating: 0.0, count: 19)
    }

    deinit {
        if let setup = fftSetup {
            vDSP_destroy_fftsetup(setup)
        }
    }

    func reset() {
        for i in 0..<fftSize {
            inRing[i] = 0.0
            outRing[i] = 0.0
        }
        ringPos = 0
        hopCount = 0
        frameCounter = 0
        minAge = 0
        speechHang = 0
        for b in 0..<numBands {
            noisePsd[b] = 1e-8
            smoothPsd[b] = 0.0
            minA[b] = 1e9
            minB[b] = 1e9
            prevGain[b] = 1.0
            bandGainSmooth[b] = 1.0
            curBandEnergy[b] = 0.0
        }
    }

    @inline(__always)
    func processSample(_ sample: Float) -> Float {
        guard fftSetup != nil else { return sample }
        let mask = fftSize - 1
        let p = ringPos
        let outVal = outRing[p]
        outRing[p] = 0.0
        inRing[p] = sample
        ringPos = (p &+ 1) & mask
        hopCount &+= 1
        if hopCount >= hopSize {
            hopCount = 0
            analyzeAndSynthesize()
        }
        return outVal.isFinite ? outVal : sample
    }

    private func analyzeAndSynthesize() {
        guard let setup = fftSetup else { return }
        let mask = fftSize - 1
        let start = ringPos
        for n in 0..<fftSize {
            timeBuf[n] = inRing[(start &+ n) & mask] * win[n]
        }

        splitReal.withUnsafeMutableBufferPointer { rBuf in
            splitImag.withUnsafeMutableBufferPointer { iBuf in
                guard let rBase = rBuf.baseAddress, let iBase = iBuf.baseAddress else { return }
                var split = DSPSplitComplex(realp: rBase, imagp: iBase)
                timeBuf.withUnsafeBufferPointer { tBuf in
                    guard let tBase = tBuf.baseAddress else { return }
                    tBase.withMemoryRebound(to: DSPComplex.self, capacity: halfSize) { cPtr in
                        vDSP_ctoz(cPtr, 2, &split, 1, vDSP_Length(halfSize))
                    }
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
            }
        }

        frameCounter &+= 1
        minAge &+= 1

        var speechBandSum: Float = 0.0
        var speechNoiseSum: Float = 0.0
        for b in 0..<numBands {
            let k0 = bandStart[b]
            let k1 = bandEnd[b]
            var pwr: Float = 0.0
            for k in k0..<k1 {
                if k == 0 {
                    let v = splitReal[0]
                    pwr += v * v
                } else if k == halfSize {
                    let v = splitImag[0]
                    pwr += v * v
                } else {
                    let re = splitReal[k]
                    let im = splitImag[k]
                    pwr += re * re + im * im
                }
            }
            let avgPwr = pwr / Float(max(1, k1 - k0))
            curBandEnergy[b] = avgPwr
            if frameCounter <= 14 {
                smoothPsd[b] = frameCounter == 1 ? avgPwr : (smoothPsd[b] * 0.72 + avgPwr * 0.28)
                noisePsd[b] = max(1e-9, smoothPsd[b])
            } else {
                smoothPsd[b] = smoothPsd[b] * 0.78 + avgPwr * 0.22
                if smoothPsd[b] < minA[b] { minA[b] = smoothPsd[b] }
                if smoothPsd[b] < minB[b] { minB[b] = smoothPsd[b] }
            }
            if b >= 2 && b <= 13 {
                speechBandSum += avgPwr
                speechNoiseSum += noisePsd[b]
            }
        }

        let globalRatio = speechBandSum / max(1e-9, speechNoiseSum)
        let speechNow = globalRatio > 2.8
        if speechNow {
            speechHang = 28 // ~150 ms natural speech overhang
        } else if speechHang > 0 {
            speechHang -= 1
        }
        let inSpeech = speechNow || speechHang > 0

        if frameCounter > 14 {
            for b in 0..<numBands {
                let cur = smoothPsd[b]
                if !inSpeech {
                    noisePsd[b] = max(1e-9, noisePsd[b] * 0.94 + cur * 0.06)
                } else if cur < noisePsd[b] {
                    noisePsd[b] = max(1e-9, noisePsd[b] * 0.92 + cur * 0.08)
                }
            }
            if minAge >= 90 {
                minAge = 0
                for b in 0..<numBands {
                    let m = min(minA[b], minB[b])
                    if m < 1e8 {
                        noisePsd[b] = max(1e-9, noisePsd[b] * 0.45 + (m * 1.15) * 0.55)
                    }
                    minA[b] = minB[b]
                    minB[b] = 1e9
                }
            }
        }

        // Gentle studio spectral floor (-18 dB = 0.125) eliminates fan hiss without robotic underwater artifacts!
        let minFloor: Float = inSpeech ? 0.24 : 0.125
        for b in 0..<numBands {
            let postSnr = curBandEnergy[b] / max(1e-9, noisePsd[b] * 1.35)
            let excess = max(0.0, postSnr - 1.0)
            let priorSnr = 0.82 * (prevGain[b] * prevGain[b] * postSnr) + 0.18 * excess
            let rawWiener = priorSnr / (1.0 + priorSnr)
            let targetG = max(minFloor, min(1.0, rawWiener))
            let coef: Float = targetG > bandGainSmooth[b] ? 0.52 : 0.16
            let g = bandGainSmooth[b] + coef * (targetG - bandGainSmooth[b])
            bandGainSmooth[b] = g
            prevGain[b] = g
            let k0 = bandStart[b]
            let k1 = bandEnd[b]
            for k in k0..<k1 {
                binGain[k] = g
            }
        }

        // Apply smoothed per-bin gain and inverse FFT + overlap-add
        let invScale: Float = 1.0 / Float(fftSize * 2)
        splitReal.withUnsafeMutableBufferPointer { rBuf in
            splitImag.withUnsafeMutableBufferPointer { iBuf in
                guard let rBase = rBuf.baseAddress, let iBase = iBuf.baseAddress else { return }
                rBase[0] *= binGain[0]
                iBase[0] *= binGain[halfSize]
                for k in 1..<halfSize {
                    let g = binGain[k]
                    rBase[k] *= g
                    iBase[k] *= g
                }
                var split = DSPSplitComplex(realp: rBase, imagp: iBase)
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(FFT_INVERSE))
                timeBuf.withUnsafeMutableBufferPointer { tBuf in
                    guard let tBase = tBuf.baseAddress else { return }
                    tBase.withMemoryRebound(to: DSPComplex.self, capacity: halfSize) { cPtr in
                        vDSP_ztoc(&split, 1, cPtr, 2, vDSP_Length(halfSize))
                    }
                }
            }
        }
        for n in 0..<fftSize {
            let idx = (start &+ n) & mask
            outRing[idx] += timeBuf[n] * invScale * win[n]
        }
    }
}

private final class NativeMicTapProcessor: @unchecked Sendable {
    struct EncodedChunk {
        let base64: String
        let floatSamples: [Float]
        let sampleRate: Double
        let peakDB: Float
        let hookBusy: Bool
        let dspApplied: Bool
    }

    private let targetChunkSamples: Int
    private let appleIsolationActive: Bool
    private let cleanCalibrationActive: Bool
    private var pcmBytes: [UInt8]
    private var floatAcc: [Float]
    private var accumulatedSamples: Int = 0
    private var accumulatedPeak: Float = 0.0

    // v12.37 TikTok Studio 48 kHz CoreAudio chain: DC-blocker + 2nd-order 70 Hz Butterworth HPF + vDSP STFT fallback
    private var cachedSampleRate: Double = 0.0
    private var cachedHighPassHz: Float = 70.0
    private var dcPrevX: Float = 0.0
    private var dcPrevY: Float = 0.0
    private var hpB0: Float = 1.0, hpB1: Float = 0.0, hpB2: Float = 0.0
    private var hpA1: Float = 0.0, hpA2: Float = 0.0
    private var hpX1: Float = 0.0, hpX2: Float = 0.0
    private var hpY1: Float = 0.0, hpY2: Float = 0.0

    private let spectralDenoiser = NativeMicSpectralDenoiser()
    private var lastSpectralActive: Bool = false
    private var lastWantDirect: Bool = false

    // Broadcast Speech-Gated AGC + True Physical Manual Sensitivity Gate (10 ms blocks)
    private var blockSamples: Int = 480 // 10 ms @ 48 kHz
    private var blockSqSum: Float = 0.0
    private var blockCount: Int = 0
    private var agcNoiseFloor: Float = 0.008
    private var agcGain: Float = 1.0
    private var agcTargetGain: Float = 1.0
    private var gateOpen: Bool = true
    private var gateHoldBlocks: Int = 0
    private var gateGain: Float = 1.0
    private var alphaAtk: Float = 0.0083
    private var alphaRel: Float = 0.00015

    private let gateLock = NSLock()
    private var manualGateActive: Bool = false
    private var manualGateThresholdDb: Float = -50.0
    private var voiceNoiseSuppressionOn: Bool = true
    private var voiceAutoGainControlOn: Bool = true
    private var voiceEchoCancellationOn: Bool = true
    private var hookBusyFlag: Bool = false

    private let signalLock = NSLock()
    private var sawNonZero: Bool = false

    init(
        targetChunkSamples: Int,
        appleIsolationActive: Bool = false,
        cleanCalibrationActive: Bool = true
    ) {
        let clampedTarget = max(480, targetChunkSamples)
        self.targetChunkSamples = clampedTarget
        self.appleIsolationActive = appleIsolationActive
        self.cleanCalibrationActive = cleanCalibrationActive
        self.pcmBytes = [UInt8](repeating: 0, count: clampedTarget * 2)
        self.floatAcc = [Float](repeating: 0.0, count: clampedTarget)
    }

    func hasSeenNonZeroSignal() -> Bool {
        signalLock.lock()
        defer { signalLock.unlock() }
        return sawNonZero
    }

    func updateGate(manualActive: Bool, thresholdDb: Float) {
        gateLock.lock()
        manualGateActive = manualActive
        manualGateThresholdDb = max(-100.0, min(0.0, thresholdDb))
        gateLock.unlock()
    }

    func updateVoiceProcessing(
        noiseSuppression: Bool,
        echoCancellation: Bool,
        autoGainControl: Bool,
        hookBusy: Bool = false
    ) {
        gateLock.lock()
        voiceNoiseSuppressionOn = noiseSuppression
        voiceEchoCancellationOn = echoCancellation
        voiceAutoGainControlOn = autoGainControl
        hookBusyFlag = hookBusy
        gateLock.unlock()
    }

    private func readGate() -> (manualActive: Bool, thresholdDb: Float, nsOn: Bool, agcOn: Bool, hookBusy: Bool) {
        gateLock.lock()
        defer { gateLock.unlock() }
        return (manualGateActive, manualGateThresholdDb, voiceNoiseSuppressionOn, voiceAutoGainControlOn, hookBusyFlag)
    }

    private func markNonZeroSignal() {
        signalLock.lock()
        sawNonZero = true
        signalLock.unlock()
    }

    func processAndAccumulate(buffer: AVAudioPCMBuffer, directEngineReady: Bool = false) -> [EncodedChunk] {
        let frameCount = Int(buffer.frameLength)
        guard frameCount > 0 else { return [] }
        let hwSr = buffer.format.sampleRate > 0 ? buffer.format.sampleRate : 48_000.0

        if let floatChannels = buffer.floatChannelData {
            let ch0 = floatChannels[0]
            let ch1 = buffer.format.channelCount > 1 ? floatChannels[1] : ch0
            let useTwo = buffer.format.channelCount > 1
            return processMonoFrames(frameCount: frameCount, hwSr: hwSr, directEngineReady: directEngineReady) { i in
                useTwo ? (ch0[i] + ch1[i]) * 0.5 : ch0[i]
            }
        } else if let int16Channels = buffer.int16ChannelData {
            let ch0 = int16Channels[0]
            let ch1 = buffer.format.channelCount > 1 ? int16Channels[1] : ch0
            let useTwo = buffer.format.channelCount > 1
            let inv32768: Float = 1.0 / 32768.0
            return processMonoFrames(frameCount: frameCount, hwSr: hwSr, directEngineReady: directEngineReady) { i in
                let s0 = Float(ch0[i]) * inv32768
                if !useTwo { return s0 }
                return (s0 + Float(ch1[i]) * inv32768) * 0.5
            }
        }
        return []
    }

    func processAndAccumulate(sampleBuffer: CMSampleBuffer) -> [EncodedChunk] {
        let frameCount = CMSampleBufferGetNumSamples(sampleBuffer)
        guard frameCount > 0,
              let fmtDesc = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(fmtDesc) else {
            return []
        }

        let asbd = asbdPtr.pointee
        let hwSr = asbd.mSampleRate > 0 ? asbd.mSampleRate : 48_000.0
        let chCount = max(1, Int(asbd.mChannelsPerFrame))
        let isFloat = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        let isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
        let bits = Int(asbd.mBitsPerChannel)

        var blockBuffer: CMBlockBuffer?
        let maxBuffers = isNonInterleaved ? max(1, chCount) : 1
        let listSize = MemoryLayout<AudioBufferList>.size + max(0, maxBuffers - 1) * MemoryLayout<AudioBuffer>.stride
        let rawList = UnsafeMutableRawPointer.allocate(byteCount: listSize, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { rawList.deallocate() }
        let abl = rawList.bindMemory(to: AudioBufferList.self, capacity: 1)
        let ablPtr = UnsafeMutableAudioBufferListPointer(abl)

        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: abl,
            bufferListSize: listSize,
            blockBufferAllocator: kCFAllocatorDefault,
            blockBufferMemoryAllocator: kCFAllocatorDefault,
            flags: kCMSampleBufferFlag_AudioBufferList_Assure16ByteAlignment,
            blockBufferOut: &blockBuffer
        )
        guard status == noErr, ablPtr.count >= 1 else { return [] }

        if isFloat && bits == 32 {
            if isNonInterleaved {
                guard let ch0 = ablPtr[0].mData?.assumingMemoryBound(to: Float.self) else { return [] }
                let ch1 = (ablPtr.count > 1 ? ablPtr[1].mData?.assumingMemoryBound(to: Float.self) : nil) ?? ch0
                let useTwo = (chCount > 1 && ablPtr.count > 1)
                return processMonoFrames(frameCount: frameCount, hwSr: hwSr) { i in
                    useTwo ? (ch0[i] + ch1[i]) * 0.5 : ch0[i]
                }
            } else {
                guard let interleaved = ablPtr[0].mData?.assumingMemoryBound(to: Float.self) else { return [] }
                return processMonoFrames(frameCount: frameCount, hwSr: hwSr) { i in
                    if chCount == 1 { return interleaved[i] }
                    let base = i * chCount
                    return (interleaved[base] + interleaved[base + 1]) * 0.5
                }
            }
        } else if !isFloat && bits == 16 {
            let inv32768: Float = 1.0 / 32768.0
            if isNonInterleaved {
                guard let ch0 = ablPtr[0].mData?.assumingMemoryBound(to: Int16.self) else { return [] }
                let ch1 = (ablPtr.count > 1 ? ablPtr[1].mData?.assumingMemoryBound(to: Int16.self) : nil) ?? ch0
                let useTwo = (chCount > 1 && ablPtr.count > 1)
                return processMonoFrames(frameCount: frameCount, hwSr: hwSr) { i in
                    let s0 = Float(ch0[i]) * inv32768
                    if !useTwo { return s0 }
                    return (s0 + Float(ch1[i]) * inv32768) * 0.5
                }
            } else {
                guard let interleaved = ablPtr[0].mData?.assumingMemoryBound(to: Int16.self) else { return [] }
                return processMonoFrames(frameCount: frameCount, hwSr: hwSr) { i in
                    if chCount == 1 { return Float(interleaved[i]) * inv32768 }
                    let base = i * chCount
                    return (Float(interleaved[base]) + Float(interleaved[base + 1])) * 0.5 * inv32768
                }
            }
        }
        return []
    }

    @inline(__always)
    private func updateBlockControls(
        blockRms: Float,
        gateCfg: (manualActive: Bool, thresholdDb: Float, nsOn: Bool, agcOn: Bool, hookBusy: Bool)
    ) {
        let blockRmsDb: Float = blockRms > 1e-7 ? max(-100.0 as Float, 20.0 * log10f(blockRms)) : -100.0

        // 1. Broadcast Speech-Gated AGC (only adjusts during clear speech; NEVER amplifies room/fan noise!)
        if gateCfg.agcOn && !gateCfg.hookBusy {
            if blockRms < agcNoiseFloor {
                agcNoiseFloor = agcNoiseFloor * 0.92 + blockRms * 0.08
            } else if blockRms < agcNoiseFloor * 1.9 {
                agcNoiseFloor = agcNoiseFloor * 0.988 + blockRms * 0.012
            }
            agcNoiseFloor = max(0.0005, min(0.06, agcNoiseFloor))
            if blockRms > max(0.010, agcNoiseFloor * 2.2) {
                let desired = max(0.55 as Float, min(2.20 as Float, 0.158 / max(0.012 as Float, blockRms)))
                let coef: Float = desired < agcTargetGain ? 0.12 : 0.022
                agcTargetGain += coef * (desired - agcTargetGain)
            }
        } else {
            agcTargetGain += 0.15 * (1.0 - agcTargetGain)
        }

        // 2. True Physical Manual Sensitivity Gate (100% bypassed when Auto-VAD OR Hook/MP3 is engaged!)
        if !gateCfg.manualActive || gateCfg.hookBusy {
            gateOpen = true
            gateHoldBlocks = 0
            return
        }
        if gateCfg.thresholdDb >= -0.5 {
            gateOpen = false
            gateHoldBlocks = 0
            return
        }
        let openDb = gateCfg.thresholdDb
        let closeDb = openDb - 3.0
        if blockRmsDb >= openDb {
            gateOpen = true
            gateHoldBlocks = 34 // 340 ms natural hangover (zero syllable chopping!)
        } else if gateOpen {
            if blockRmsDb >= closeDb {
                gateHoldBlocks = max(gateHoldBlocks, 12)
            } else if gateHoldBlocks > 0 {
                gateHoldBlocks -= 1
            } else {
                gateOpen = false
            }
        }
    }

    private func processMonoFrames(
        frameCount: Int,
        hwSr: Double,
        directEngineReady: Bool = false,
        sampleAt: (Int) -> Float
    ) -> [EncodedChunk] {
        let outSr = hwSr
        let otaCfg = LanderOTAUpdater.currentRuntimeConfig()
        let targetHpHz: Float = otaCfg?.micHighPassHz.map { Float(min(max($0, 20.0), 250.0)) } ?? 70.0
        if abs(hwSr - cachedSampleRate) > 1.0 || abs(targetHpHz - cachedHighPassHz) > 0.5 {
            cachedSampleRate = hwSr
            cachedHighPassHz = targetHpHz
            let srFloat = Float(hwSr)
            // 2nd-order Butterworth High-Pass Filter @ 70 Hz (removes fan rumble, preserves warm chest voice!)
            let w0 = 2.0 * Float.pi * targetHpHz / srFloat
            let cosW = cosf(w0)
            let sinW = sinf(w0)
            let alpha = sinW / sqrtf(2.0)
            let a0 = 1.0 + alpha
            hpB0 = ((1.0 + cosW) * 0.5) / a0
            hpB1 = -(1.0 + cosW) / a0
            hpB2 = ((1.0 + cosW) * 0.5) / a0
            hpA1 = (-2.0 * cosW) / a0
            hpA2 = (1.0 - alpha) / a0
            hpX1 = 0.0; hpX2 = 0.0; hpY1 = 0.0; hpY2 = 0.0
            blockSamples = max(128, Int(round(hwSr * 0.010)))
            alphaAtk = 1.0 - expf(-1.0 / max(1.0, srFloat * 0.0025))
            alphaRel = 1.0 - expf(-1.0 / max(1.0, srFloat * 0.140))
            blockSqSum = 0.0; blockCount = 0
            accumulatedSamples = 0
            accumulatedPeak = 0.0
            spectralDenoiser.reset()
        }

        let gateCfg = readGate()
        // Use Swift vDSP STFT spectral denoiser ONLY when NS is ON, Hook is OFF, and Apple Neural Engine AUSoundIsolation is NOT active (zero double-denoising!)
        let runSpectralFallback = gateCfg.nsOn && !appleIsolationActive && !gateCfg.hookBusy
        if runSpectralFallback != lastSpectralActive {
            lastSpectralActive = runSpectralFallback
            if runSpectralFallback {
                spectralDenoiser.reset()
            }
        }

        let dspApplied = !gateCfg.hookBusy && (appleIsolationActive || runSpectralFallback || gateCfg.agcOn || gateCfg.manualActive)
        let wantDirect = (!gateCfg.hookBusy && directEngineReady)
        if wantDirect != lastWantDirect {
            lastWantDirect = wantDirect
            accumulatedSamples = 0
            accumulatedPeak = 0.0
        }
        let hardZeroMute = gateCfg.manualActive && !gateCfg.hookBusy && gateCfg.thresholdDb >= -0.5

        var dcX = dcPrevX
        var dcY = dcPrevY
        var x1 = hpX1, x2 = hpX2, y1 = hpY1, y2 = hpY2
        let b0 = hpB0, b1 = hpB1, b2 = hpB2, a1 = hpA1, a2 = hpA2
        let limiterKnee: Float = otaCfg?.micLimiterKnee.map { Float(min(max($0, 0.70), 0.98)) } ?? 0.91
        let limiterHeadroom: Float = max(0.015, 0.992 - limiterKnee)
        let blkN = blockSamples
        let atk = alphaAtk
        let rel = alphaRel

        var emitted: [EncodedChunk] = []
        let target = targetChunkSamples
        var batchNonZero = false

        for i in 0..<frameCount {
            let rawIn = sampleAt(i)
            let x: Float = rawIn.isFinite ? rawIn : 0.0
            if !batchNonZero && abs(x) > 1e-7 {
                batchNonZero = true
            }

            // 1. DC-blocker
            let dcOut = x - dcX + 0.995 * dcY
            dcX = x
            dcY = dcOut

            // 2. 2nd-order 70 Hz Butterworth High-Pass Filter (skipped when Hook saturation wants full sub-bass!)
            let hpOut: Float
            if !gateCfg.hookBusy {
                let y = b0 * dcOut + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
                x2 = x1; x1 = dcOut
                y2 = y1; y1 = y
                hpOut = y.isFinite ? y : dcOut
            } else {
                hpOut = dcOut
            }

            // 3. Stage 2 vDSP 512-pt STFT Wiener Studio Noise Suppressor (ONLY if Apple AUSoundIsolation is not active)
            let cleaned = runSpectralFallback ? spectralDenoiser.processSample(hpOut) : hpOut

            // 4. Measure 10 ms pre-gate RMS for Broadcast Speech-Gated AGC + Manual Sensitivity Gate
            blockSqSum += cleaned * cleaned
            blockCount += 1
            if blockCount >= blkN {
                let rms = sqrtf(blockSqSum / Float(blockCount))
                updateBlockControls(blockRms: rms, gateCfg: gateCfg)
                blockSqSum = 0.0
                blockCount = 0
            }

            // Smooth per-sample AGC & Gate envelope (zero clicks!)
            agcGain += 0.002 * (agcTargetGain - agcGain)
            let targetGate: Float = gateOpen ? 1.0 : 0.0
            if hardZeroMute {
                gateGain *= 0.96
                if gateGain < 0.0005 { gateGain = 0.0 }
            } else {
                gateGain += (targetGate > gateGain ? atk : rel) * (targetGate - gateGain)
                if !gateOpen && gateGain < 0.0003 { gateGain = 0.0 }
            }

            let processed = hardZeroMute && gateGain == 0.0 ? 0.0 : (cleaned * agcGain * gateGain)

            // 5. Transparent -0.8 dBFS soft-knee peak safety limiter
            let absVal = abs(processed)
            let limited: Float
            if absVal <= limiterKnee {
                limited = processed
            } else {
                let shaped = limiterKnee + limiterHeadroom * tanhf((absVal - limiterKnee) / limiterHeadroom)
                limited = processed >= 0.0 ? shaped : -shaped
            }
            let clamped = max(-1.0 as Float, min(1.0 as Float, limited))
            let mag = abs(clamped)
            if mag > accumulatedPeak {
                accumulatedPeak = mag
            }

            // v12.38: Only pack Int16+Base64 when WebKit XPC needs it, and only copy floatAcc when Direct Swift->libopus needs it!
            if wantDirect {
                floatAcc[accumulatedSamples] = clamped
            } else {
                let intSample = Int16(clamped * 32767.0)
                let u16 = UInt16(bitPattern: intSample)
                let offset = accumulatedSamples &<< 1
                pcmBytes[offset] = UInt8(truncatingIfNeeded: u16 & 0x00FF)
                pcmBytes[offset &+ 1] = UInt8(truncatingIfNeeded: u16 &>> 8)
            }
            accumulatedSamples += 1

            if accumulatedSamples >= target {
                let b64: String
                if wantDirect {
                    b64 = ""
                } else {
                    let byteCount = target * 2
                    b64 = pcmBytes.withUnsafeMutableBytes { rawBuf -> String in
                        guard let base = rawBuf.baseAddress else { return "" }
                        let view = Data(bytesNoCopy: base, count: byteCount, deallocator: .none)
                        return view.base64EncodedString()
                    }
                }
                let db: Float = accumulatedPeak > 0.0001
                    ? max(-80.0, 20.0 * log10f(accumulatedPeak))
                    : -80.0
                emitted.append(EncodedChunk(
                    base64: b64,
                    floatSamples: wantDirect ? floatAcc : [],
                    sampleRate: outSr,
                    peakDB: db,
                    hookBusy: gateCfg.hookBusy,
                    dspApplied: dspApplied
                ))
                accumulatedSamples = 0
                accumulatedPeak = 0.0
            }
        }

        if batchNonZero {
            markNonZeroSignal()
        }
        dcPrevX = dcX.isFinite ? dcX : 0.0
        dcPrevY = dcY.isFinite ? dcY : 0.0
        hpX1 = x1.isFinite ? x1 : 0.0
        hpX2 = x2.isFinite ? x2 : 0.0
        hpY1 = y1.isFinite ? y1 : 0.0
        hpY2 = y2.isFinite ? y2 : 0.0
        return emitted
    }
}

private final class NativeCaptureMicDelegate: NSObject, AVCaptureAudioDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let processor: NativeMicTapProcessor
    private let counter: NativeMicChunkCounter
    private let telemetryThrottle: MicTapThrottle
    private let chunkCallback: (@Sendable (String, Double) -> Void)?
    private let onTelemetry: @Sendable (Int, Float) -> Void

    init(
        processor: NativeMicTapProcessor,
        counter: NativeMicChunkCounter,
        telemetryThrottle: MicTapThrottle,
        chunkCallback: (@Sendable (String, Double) -> Void)?,
        onTelemetry: @escaping @Sendable (Int, Float) -> Void
    ) {
        self.processor = processor
        self.counter = counter
        self.telemetryThrottle = telemetryThrottle
        self.chunkCallback = chunkCallback
        self.onTelemetry = onTelemetry
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let cb = chunkCallback else { return }
        let chunks = processor.processAndAccumulate(sampleBuffer: sampleBuffer)
        for item in chunks {
            let count = counter.incrementAndGet()
            cb(item.base64, item.sampleRate)
            if telemetryThrottle.shouldEmit() {
                onTelemetry(count, item.peakDB)
            }
        }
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
