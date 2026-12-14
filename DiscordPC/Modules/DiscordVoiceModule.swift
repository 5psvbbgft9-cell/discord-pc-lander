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
    @Published private(set) var micAuthorized: Bool = false
    @Published private(set) var cameraAuthorized: Bool = false
    @Published private(set) var webRTCInitialized: Bool = false

    private var activeMode: CallAudioMode = .voiceChat
    private var activeSpeakerPreferred: Bool = true
    private var lastAppliedRawMeasurement: Bool = false
    private var hasActivatedSession: Bool = false
    private var isApplyingSession: Bool = false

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
                displayName: "Voice Modules x10b + Yeti X Hook",
                windowsBinary: "discord_voice.node (x10b)",
                iosFramework: "WebKit DSP Hook + x10b + Opus Stereo 510k + WebRTC M159",
                version: "x10b (1.0.9001)",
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

    func configureIdleAudio() {
        guard !isCallActive, !isMicTestActive else { return }
        let session = AVAudioSession.sharedInstance()
        isApplyingSession = true
        defer { isApplyingSession = false }

        do {
            try session.setCategory(
                .playback,
                mode: .default,
                options: [.mixWithOthers]
            )
            try session.setActive(true, options: [])
            hasActivatedSession = true
        } catch {
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true, options: [])
            hasActivatedSession = true
        }

        refreshActiveRouteName()
        syncRegistryStatus()
    }

    func beginCallAudio(mode: CallAudioMode, speakerPreferred: Bool) {
        if isMicTestActive {
            stopMicLevelTest()
        }
        let prefs = DiscordPreferences.shared
        let desiredRaw = (mode == .rawMeasurement) || (prefs.voiceX10Enabled && prefs.voiceX10BypassProcessing)
        if isCallActive && activeMode == mode && activeSpeakerPreferred == speakerPreferred && lastAppliedRawMeasurement == desiredRaw {
            return
        }
        isCallActive = true
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred)
        syncRegistryStatus()
    }

    func endCallAudio() {
        isCallActive = false
        let session = AVAudioSession.sharedInstance()
        isApplyingSession = true
        try? session.overrideOutputAudioPort(.none)
        isApplyingSession = false

        configureIdleAudio()
        syncRegistryStatus()
    }

    func updateActiveCallPreferences(mode: CallAudioMode, speakerPreferred: Bool) {
        activeMode = mode
        activeSpeakerPreferred = speakerPreferred
        guard isCallActive else { return }
        applyCallSession(mode: mode, speakerPreferred: speakerPreferred)
        syncRegistryStatus()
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

    private func applyCallSession(mode: CallAudioMode, speakerPreferred: Bool) {
        let session = AVAudioSession.sharedInstance()
        let prefs = DiscordPreferences.shared
        // When x10b Raw Boost is active, force AVAudioSession.Mode.measurement so Apple's built-in
        // hardware AGC/voice limiter never squashes the x10 microphone amplification.
        let useRawMeasurement = (mode == .rawMeasurement) || (prefs.voiceX10Enabled && prefs.voiceX10BypassProcessing)
        let sessionMode: AVAudioSession.Mode = useRawMeasurement ? .measurement : .voiceChat

        var options: AVAudioSession.CategoryOptions = [
            .allowBluetooth,
            .allowBluetoothA2DP
        ]
        if speakerPreferred {
            options.insert(.defaultToSpeaker)
        }

        isApplyingSession = true
        defer { isApplyingSession = false }

        do {
            try session.setCategory(.playAndRecord, mode: sessionMode, options: options)
            if useRawMeasurement {
                try? session.setPreferredSampleRate(48_000.0)
                try? session.setPreferredIOBufferDuration(0.010)
            }
            try session.setActive(true, options: [])
            if useRawMeasurement && session.isInputGainSettable {
                try? session.setInputGain(1.0)
            }
            lastAppliedRawMeasurement = useRawMeasurement
            hasActivatedSession = true
            if !hasExternalAudioRoute(session: session) {
                try? session.overrideOutputAudioPort(speakerPreferred ? .speaker : .none)
            } else {
                try? session.overrideOutputAudioPort(.none)
            }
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
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        guard let primary = outputs.first else {
            activeRouteName = "Altavoz"
            return
        }

        switch primary.portType {
        case .builtInSpeaker:
            activeRouteName = "Altavoz"
        case .builtInReceiver:
            activeRouteName = "Auricular"
        case .headphones:
            activeRouteName = primary.portName.isEmpty ? "Audífonos" : primary.portName
        case .bluetoothA2DP, .bluetoothHFP, .bluetoothLE:
            activeRouteName = primary.portName.isEmpty ? "Bluetooth" : primary.portName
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

        if isCallActive {
            let modeLabel = (activeMode == .rawMeasurement || (prefs.voiceX10Enabled && prefs.voiceX10BypassProcessing))
                ? "Raw"
                : "VoiceChat"
            return "En llamada (\(x10Tag) · \(modeLabel)) · \(activeRouteName)"
        }
        if isMicTestActive {
            return "Prueba de mic (\(x10Tag)) · \(activeRouteName)"
        }
        return "Listo (\(x10Tag)) · \(activeRouteName)"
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
                        self.applyCallSession(
                            mode: self.activeMode,
                            speakerPreferred: self.activeSpeakerPreferred
                        )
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

                switch reason {
                case .newDeviceAvailable, .oldDeviceUnavailable:
                    self.applyCallSession(
                        mode: self.activeMode,
                        speakerPreferred: self.activeSpeakerPreferred
                    )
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

