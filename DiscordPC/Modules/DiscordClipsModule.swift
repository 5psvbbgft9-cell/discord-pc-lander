import Combine
import Foundation
import ReplayKit
import UIKit

@MainActor
final class DiscordClipsModule: NSObject, ObservableObject {
    static let shared = DiscordClipsModule()

    @Published private(set) var isRecording: Bool = false
    @Published private(set) var recordingSeconds: Int = 0
    @Published private(set) var lastStatusMessage: String = "Listo para grabar clips"

    private var durationTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    func registerModule() {
        let available = RPScreenRecorder.shared().isAvailable
        let status: DiscordModuleStatus = isRecording ? .active : (available ? .standby : .unavailable)
        if !available && !isRecording {
            lastStatusMessage = "ReplayKit no disponible en este dispositivo"
        }

        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_clips",
                displayName: "Discord Clips & Capture",
                windowsBinary: "discord_clips.node",
                iosFramework: "ReplayKit.framework",
                version: DPCClientConstants.desktopVersion,
                status: status,
                detail: lastStatusMessage
            )
        )
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    func startRecording() {
        guard !isRecording else { return }

        let recorder = RPScreenRecorder.shared()
        guard recorder.isAvailable else {
            lastStatusMessage = "ReplayKit no disponible en este dispositivo"
            syncRegistry(status: .unavailable)
            return
        }

        recorder.isMicrophoneEnabled = true
        lastStatusMessage = "Iniciando grabación..."
        syncRegistry(status: .standby)

        Self.startReplayKitRecording()
    }

    func stopRecording() {
        let recorder = RPScreenRecorder.shared()
        guard isRecording || recorder.isRecording else { return }

        stopDurationCounter()
        lastStatusMessage = "Finalizando clip..."

        Self.stopReplayKitRecording()
    }

    private func handleStartRecordingResult(error: Error?) {
        if let error {
            isRecording = false
            recordingSeconds = 0
            lastStatusMessage = "Error al iniciar clip: \(error.localizedDescription)"
            syncRegistry(status: .standby)
            return
        }

        isRecording = true
        recordingSeconds = 0
        lastStatusMessage = "Grabando clip (00:00)"
        syncRegistry(status: .active)
        startDurationCounter()
    }

    private func handleStopRecordingResult(previewController: RPPreviewViewController?, error: Error?) {
        isRecording = false
        recordingSeconds = 0

        if let error {
            lastStatusMessage = "Error al guardar clip: \(error.localizedDescription)"
            syncRegistry(status: .standby)
            return
        }

        if let previewController {
            lastStatusMessage = "Vista previa de clip lista"
            syncRegistry(status: .standby)
            presentPreviewController(previewController)
        } else {
            lastStatusMessage = "Grabación finalizada"
            syncRegistry(status: .standby)
        }
    }

    private nonisolated static func startReplayKitRecording() {
        RPScreenRecorder.shared().startRecording { error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    DiscordClipsModule.shared.handleStartRecordingResult(error: error)
                }
            }
        }
    }

    private nonisolated static func stopReplayKitRecording() {
        RPScreenRecorder.shared().stopRecording { previewController, error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    DiscordClipsModule.shared.handleStopRecordingResult(
                        previewController: previewController,
                        error: error
                    )
                }
            }
        }
    }

    private func startDurationCounter() {
        stopDurationCounter()
        durationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self, self.isRecording else { break }
                self.recordingSeconds += 1
                self.lastStatusMessage = "Grabando clip (\(Self.formatDuration(self.recordingSeconds)))"
                self.syncRegistry(status: .active)
            }
        }
    }

    private func stopDurationCounter() {
        durationTask?.cancel()
        durationTask = nil
    }

    private func presentPreviewController(_ previewController: RPPreviewViewController) {
        guard let topController = Self.topMostViewController() else {
            lastStatusMessage = "No se encontró ventana activa para mostrar el clip"
            syncRegistry(status: .standby)
            return
        }

        previewController.previewControllerDelegate = self
        previewController.modalPresentationStyle = .fullScreen
        if let popover = previewController.popoverPresentationController {
            popover.sourceView = topController.view
            popover.sourceRect = CGRect(
                x: topController.view.bounds.midX,
                y: topController.view.bounds.midY,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }

        topController.present(previewController, animated: true)
    }

    private func syncRegistry(status: DiscordModuleStatus) {
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_clips",
            status: status,
            detail: lastStatusMessage
        )
    }

    private static func formatDuration(_ seconds: Int) -> String {
        let mins = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private static func topMostViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }

        let keyWindow = scenes
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first

        guard var top = keyWindow?.rootViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}

extension DiscordClipsModule: RPPreviewViewControllerDelegate {
    nonisolated func previewControllerDidFinish(_ previewController: RPPreviewViewController) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                previewController.dismiss(animated: true)
                DiscordClipsModule.shared.lastStatusMessage = "Listo para grabar clips"
                DiscordClipsModule.shared.syncRegistry(status: .standby)
            }
        }
    }

    nonisolated func previewController(
        _ previewController: RPPreviewViewController,
        didFinishWithActivityTypes activityTypes: Set<String>
    ) {
        let savedToPhotos = activityTypes.contains(UIActivity.ActivityType.saveToCameraRoll.rawValue)
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if savedToPhotos {
                    DiscordClipsModule.shared.lastStatusMessage = "Clip guardado en Fotos"
                    DiscordClipsModule.shared.syncRegistry(status: .standby)
                }
            }
        }
    }
}
