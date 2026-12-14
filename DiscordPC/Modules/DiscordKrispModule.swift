import AVFoundation
import Combine
import Foundation

@MainActor
final class DiscordKrispModule: ObservableObject {
    static let shared = DiscordKrispModule()

    @Published private(set) var isVoiceIsolationAvailable: Bool = false
    @Published private(set) var activeModeDescription: String = "Inicializando DSP..."
    @Published private(set) var isEnabled: Bool = true
    @Published private(set) var noiseGateDB: Double = -45.0

    private init() {
        refreshHardwareAvailability()
        updateModeDescription()
    }

    func registerModule() {
        let prefs = DiscordPreferences.shared
        isEnabled = prefs.krispEnabled
        noiseGateDB = clampGateDB(prefs.krispNoiseGateDB)
        refreshHardwareAvailability()
        updateModeDescription()
        DiscordVoiceModule.shared.updateDSPParameters(
            gain: Float(prefs.micInputGain),
            gateDB: isEnabled ? Float(noiseGateDB) : -80.0
        )

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_krisp",
                displayName: "Krisp Noise Suppression",
                windowsBinary: "discord_krisp.node",
                iosFramework: "Voice Isolation + Rust Noise Gate",
                version: DPCClientConstants.desktopVersion,
                status: isEnabled ? .active : .standby,
                detail: activeModeDescription
            )
        )
    }

    func applyConfiguration(enabled: Bool, noiseGateDB: Double) {
        isEnabled = enabled
        self.noiseGateDB = clampGateDB(noiseGateDB)
        refreshHardwareAvailability()
        updateModeDescription()
        DiscordVoiceModule.shared.updateDSPParameters(
            gain: Float(DiscordPreferences.shared.micInputGain),
            gateDB: isEnabled ? Float(self.noiseGateDB) : -80.0
        )

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_krisp",
            status: enabled ? .active : .standby,
            detail: activeModeDescription
        )
    }

    func evaluateGate(levelDB: Float) -> Bool {
        guard isEnabled else { return true }
        return Double(levelDB) >= noiseGateDB
    }

    private func refreshHardwareAvailability() {
        let hasAudioInput = AVCaptureDevice.default(for: .audio) != nil
        let preferredMode = AVCaptureDevice.preferredMicrophoneMode
        let activeMode = AVCaptureDevice.activeMicrophoneMode
        isVoiceIsolationAvailable = hasAudioInput || preferredMode == .voiceIsolation || activeMode == .voiceIsolation
    }

    private func updateModeDescription() {
        guard isEnabled else {
            activeModeDescription = "Desactivado (captura directa)"
            return
        }

        let gateText = "\(Int(noiseGateDB.rounded())) dB"
        let activeMode = AVCaptureDevice.activeMicrophoneMode
        let preferredMode = AVCaptureDevice.preferredMicrophoneMode

        if activeMode == .voiceIsolation || preferredMode == .voiceIsolation {
            activeModeDescription = "Voice Isolation iOS + Gate \(gateText)"
        } else if isVoiceIsolationAvailable {
            activeModeDescription = "DSP VoiceChat + Gate \(gateText) (Aislamiento iOS disponible)"
        } else {
            activeModeDescription = "DSP Noise Gate \(gateText)"
        }
    }

    private func clampGateDB(_ value: Double) -> Double {
        max(-80.0, min(0.0, value))
    }
}
