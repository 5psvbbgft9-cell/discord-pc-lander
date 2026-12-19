import AVFoundation
import Combine
import CoreGraphics
import CoreMedia
import CoreVideo
import Foundation
import Photos
import UIKit
import WebKit

/// Full-screen, keyboard-free Discord PC Clip Recorder.
/// Captures frames directly from WKWebView's GPU compositor via `takeSnapshot`,
/// so the iOS keyboard (UIRemoteKeyboardWindow) and floating zoom pill NEVER appear in recordings,
/// and the recorded clip always stays 100% full-screen even while typing.
@MainActor
final class DiscordClipsModule: NSObject, ObservableObject {
    static let shared = DiscordClipsModule()

    @Published private(set) var isRecording: Bool = false
    @Published private(set) var recordingSeconds: Int = 0
    @Published private(set) var lastStatusMessage: String = "Listo para grabar clips (sin teclado)"

    private weak var targetWebView: WKWebView?
    private var durationTask: Task<Void, Never>?
    private var captureTask: Task<Void, Never>?
    private var writerQueue = DispatchQueue(label: "com.lander.discordpc.clips.writer", qos: .userInitiated)

    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var outputURL: URL?
    private var videoWidth: Int = 1280
    private var videoHeight: Int = 720
    private var recordingStartTime: CFAbsoluteTime = 0
    private var lastPresentationPts: CMTime = .invalid
    private var isStopping: Bool = false

    private override init() {
        super.init()
    }

    func attachWebView(_ webView: WKWebView?) {
        targetWebView = webView
    }

    func registerModule() {
        let status: DiscordModuleStatus = isRecording ? .active : .standby
        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_clips",
                displayName: "Discord Clips & Full-Screen Capture",
                windowsBinary: "discord_clips.node",
                iosFramework: "AVAssetWriter H.264 + WKWebView GPU Compositor (Sin Teclado)",
                version: "1.0.9256",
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
        guard !isRecording, !isStopping else { return }
        guard let webView = targetWebView else {
            lastStatusMessage = "Espera a que cargue Discord PC para grabar"
            syncRegistry(status: .standby)
            return
        }

        let bounds = webView.bounds.size
        let isLandscape = bounds.width >= bounds.height
        let aspect = max(0.4, min(2.6, Double(bounds.width / max(bounds.height, 1.0))))
        let rawW: Double = isLandscape ? 960.0 : max(360.0, 960.0 * aspect)
        let rawH: Double = isLandscape ? max(360.0, 960.0 / aspect) : 960.0
        let evenW = max(320, min(1280, Int(rawW) - (Int(rawW) % 2)))
        let evenH = max(320, min(1280, Int(rawH) - (Int(rawH) % 2)))

        let clipsDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiscordClips", isDirectory: true)
        try? FileManager.default.createDirectory(at: clipsDir, withIntermediateDirectories: true)

        let fileName = "DiscordPC-Clip-\(Int(Date().timeIntervalSince1970)).mp4"
        let fileURL = clipsDir.appendingPathComponent(fileName)
        try? FileManager.default.removeItem(at: fileURL)

        do {
            let writer = try AVAssetWriter(outputURL: fileURL, fileType: .mp4)
            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: evenW,
                AVVideoHeightKey: evenH,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: 3_200_000,
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    AVVideoMaxKeyFrameIntervalKey: 30
                ]
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
            input.expectsMediaDataInRealTime = true

            let sourceAttrs: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: evenW,
                kCVPixelBufferHeightKey as String: evenH,
                kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
                kCVPixelBufferCGImageCompatibilityKey as String: true
            ]
            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: input,
                sourcePixelBufferAttributes: sourceAttrs
            )

            guard writer.canAdd(input) else {
                lastStatusMessage = "No se pudo inicializar el codificador H.264"
                syncRegistry(status: .standby)
                return
            }
            writer.add(input)
            guard writer.startWriting() else {
                lastStatusMessage = "Error al iniciar escritura: \(writer.error?.localizedDescription ?? "desconocido")"
                syncRegistry(status: .standby)
                return
            }
            writer.startSession(atSourceTime: .zero)

            self.assetWriter = writer
            self.videoInput = input
            self.pixelBufferAdaptor = adaptor
            self.outputURL = fileURL
            self.videoWidth = evenW
            self.videoHeight = evenH
            self.recordingStartTime = CFAbsoluteTimeGetCurrent()
            self.lastPresentationPts = .invalid
            self.isRecording = true
            self.recordingSeconds = 0
            self.lastStatusMessage = "Grabando pantalla completa sin teclado (00:00)"
            UIApplication.shared.isIdleTimerDisabled = true
            NotificationCenter.default.post(name: .discordStreamModeDidChange, object: nil)
            syncRegistry(status: .active)

            startDurationCounter()
            startCaptureLoop()
        } catch {
            lastStatusMessage = "Error al iniciar clip: \(error.localizedDescription)"
            syncRegistry(status: .standby)
        }
    }

    func stopRecording() {
        guard isRecording, !isStopping else { return }
        isStopping = true
        isRecording = false
        NotificationCenter.default.post(name: .discordStreamModeDidChange, object: nil)
        stopDurationCounter()
        captureTask?.cancel()
        captureTask = nil
        lastStatusMessage = "Guardando clip MP4..."
        syncRegistry(status: .standby)

        let writer = assetWriter
        let input = videoInput
        let savedURL = outputURL
        assetWriter = nil
        videoInput = nil
        pixelBufferAdaptor = nil
        outputURL = nil

        UIApplication.shared.isIdleTimerDisabled = DiscordPreferences.shared.keepScreenAwake

        writerQueue.async { [weak self] in
            input?.markAsFinished()
            guard let writer else {
                Task { @MainActor [weak self] in
                    self?.isStopping = false
                    self?.lastStatusMessage = "Grabación finalizada"
                    self?.syncRegistry(status: .standby)
                }
                return
            }
            writer.finishWriting {
                let status = writer.status
                let errDesc = writer.error?.localizedDescription
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isStopping = false
                    self.recordingSeconds = 0
                    if status == .completed, let savedURL {
                        self.lastStatusMessage = "Clip sin teclado listo (\(savedURL.lastPathComponent))"
                        self.syncRegistry(status: .standby)
                        self.presentSavedClipOptions(url: savedURL)
                    } else {
                        self.lastStatusMessage = "Error al finalizar clip: \(errDesc ?? "cancelado")"
                        self.syncRegistry(status: .standby)
                    }
                }
            }
        }
    }

    private func startCaptureLoop() {
        captureTask?.cancel()
        let targetWidth = videoWidth
        let targetHeight = videoHeight
        let startTime = recordingStartTime

        captureTask = Task { @MainActor [weak self] in
            let frameIntervalNs: UInt64 = 66_000_000 // ~15 FPS smooth full-screen clip
            while !Task.isCancelled {
                guard let self, self.isRecording, let webView = self.targetWebView else { break }
                let tickStart = CFAbsoluteTimeGetCurrent()

                let config = WKSnapshotConfiguration()
                config.afterScreenUpdates = false
                config.snapshotWidth = NSNumber(value: targetWidth)

                let snapshot: UIImage? = await withCheckedContinuation { continuation in
                    webView.takeSnapshot(with: config) { image, _ in
                        continuation.resume(returning: image)
                    }
                }

                if Task.isCancelled || !self.isRecording { break }

                if let cgImage = snapshot?.cgImage,
                   let input = self.videoInput,
                   let adaptor = self.pixelBufferAdaptor {
                    let elapsed = max(0.0, CFAbsoluteTimeGetCurrent() - startTime)
                    let pts = CMTime(seconds: elapsed, preferredTimescale: 600)
                    let prevPts = self.lastPresentationPts
                    if !prevPts.isValid || CMTimeCompare(pts, prevPts) > 0 {
                        self.lastPresentationPts = pts
                        self.writerQueue.async {
                            guard input.isReadyForMoreMediaData else { return }
                            if let buffer = Self.makePixelBuffer(
                                from: cgImage,
                                width: targetWidth,
                                height: targetHeight,
                                pool: adaptor.pixelBufferPool
                            ) {
                                adaptor.append(buffer, withPresentationTime: pts)
                            }
                        }
                    }
                }

                let spentNs = UInt64(max(0.0, (CFAbsoluteTimeGetCurrent() - tickStart) * 1_000_000_000))
                if spentNs < frameIntervalNs {
                    try? await Task.sleep(nanoseconds: frameIntervalNs - spentNs)
                } else {
                    await Task.yield()
                }
            }
        }
    }

    private nonisolated static func makePixelBuffer(
        from cgImage: CGImage,
        width: Int,
        height: Int,
        pool: CVPixelBufferPool?
    ) -> CVPixelBuffer? {
        var pixelBuffer: CVPixelBuffer?
        let status: CVReturn
        if let pool {
            status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
        } else {
            let attrs: [CFString: Any] = [
                kCVPixelBufferCGImageCompatibilityKey: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey: true
            ]
            status = CVPixelBufferCreate(
                kCFAllocatorDefault,
                width,
                height,
                kCVPixelFormatType_32BGRA,
                attrs as CFDictionary,
                &pixelBuffer
            )
        }

        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(buffer) else {
            return nil
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let context = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        // Fill Discord dark background
        context.setFillColor(red: 30.0 / 255.0, green: 31.0 / 255.0, blue: 34.0 / 255.0, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        let imgW = CGFloat(max(1, cgImage.width))
        let imgH = CGFloat(max(1, cgImage.height))
        let targetW = CGFloat(width)
        let targetH = CGFloat(height)
        let scale = min(targetW / imgW, targetH / imgH)
        let drawW = imgW * scale
        let drawH = imgH * scale
        let drawX = (targetW - drawW) * 0.5
        let drawY = (targetH - drawH) * 0.5

        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: drawX, y: drawY, width: drawW, height: drawH))
        return buffer
    }

    private func presentSavedClipOptions(url: URL) {
        guard let presenter = Self.topMostViewController() else { return }

        let sheet = UIAlertController(
            title: "Clip de Discord PC grabado",
            message: "Video grabado en pantalla completa sin teclado.",
            preferredStyle: .actionSheet
        )
        sheet.overrideUserInterfaceStyle = .dark

        sheet.addAction(UIAlertAction(title: "Guardar en Fotos", style: .default) { [weak self] _ in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { auth in
                guard auth == .authorized || auth == .limited else {
                    Task { @MainActor [weak self] in
                        self?.lastStatusMessage = "Permiso de Fotos denegado"
                        self?.syncRegistry(status: .standby)
                    }
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                }) { success, error in
                    Task { @MainActor [weak self] in
                        if success {
                            self?.lastStatusMessage = "Clip guardado en Fotos"
                        } else {
                            self?.lastStatusMessage = "Error al guardar: \(error?.localizedDescription ?? "desconocido")"
                        }
                        self?.syncRegistry(status: .standby)
                    }
                }
            }
        })

        sheet.addAction(UIAlertAction(title: "Compartir / Enviar", style: .default) { _ in
            DiscordMediaModule.shared.presentShareSheet(for: url, from: presenter.view)
        })

        sheet.addAction(UIAlertAction(title: "Cerrar", style: .cancel))

        if let popover = sheet.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 1,
                height: 1
            )
            popover.permittedArrowDirections = []
        }

        presenter.present(sheet, animated: true)
    }

    private func startDurationCounter() {
        stopDurationCounter()
        durationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard !Task.isCancelled, let self, self.isRecording else { break }
                self.recordingSeconds += 1
                self.lastStatusMessage = "Grabando sin teclado (\(Self.formatDuration(self.recordingSeconds)))"
                self.syncRegistry(status: .active)
            }
        }
    }

    private func stopDurationCounter() {
        durationTask?.cancel()
        durationTask = nil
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
