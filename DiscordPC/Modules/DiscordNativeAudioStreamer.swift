import AVFoundation
import CoreMedia
import Foundation
import UIKit
import UniformTypeIdentifiers

/// Zero-RAM Disk-Streaming Audio Player for 100 MB – 2 GB+ MP3 / WAV / M4A / FLAC / AAC / MP4 files.
///
/// Instead of loading large audio files into WKWebView JS memory (`FileReader` / `Blob` -> 200+ MB Jetsam crash),
/// this engine opens the user's file directly via native `UIDocumentPickerViewController` and streams
/// 48 kHz stereo Int16 PCM from disk via `AVAssetReader` in tiny ~240 ms slices (~46 KB RAM) into
/// `lander_hook.js` (`C.mp3InputNode` / `C.mp3InputNode2`), so ALL Hook DSP, panning, Reverb, VSTs,
/// Self-Monitor, and Discord VC transmission work identically with < 2 MB total RAM!
final class DiscordNativeAudioStreamer: NSObject {
    static let shared = DiscordNativeAudioStreamer()

    struct PickedTrackInfo {
        let slot: Int
        let fileURL: URL
        let fileName: String
        let fileSizeBytes: Int64
        let durationSeconds: Double
    }

    /// Invoked on MainActor whenever a 240ms stereo 48kHz Int16 PCM chunk is ready for `slot` (1 or 2).
    /// Parameters: `(slot, base64Int16StereoPCM, sampleRate, channels)`
    var onPCMChunk: ((Int, String, Int, Int) -> Void)?

    /// Invoked on MainActor when a file is selected via the native iOS document picker.
    var onTrackPicked: ((PickedTrackInfo) -> Void)?

    /// Invoked on MainActor when picker is cancelled or fails.
    var onPickerStatus: ((Int, String) -> Void)?

    private let ioQueue = DispatchQueue(label: "com.lander.discordpc.nativeAudioStreamer", qos: .userInitiated)
    private let stateLock = NSLock()

    private var slotURLs: [Int: URL] = [:]
    private var slotInfo: [Int: PickedTrackInfo] = [:]
    private var slotPlaying: [Int: Bool] = [1: false, 2: false]
    private var slotGeneration: [Int: UInt64] = [1: 0, 2: 0]
    private var activePickerSlot: Int = 1
    private weak var activePicker: UIDocumentPickerViewController?

    private let targetSampleRate: Int = 48_000
    private let targetChannels: Int = 2
    // 240 ms @ 48 kHz stereo Int16 = 11,520 frames * 4 bytes = 46,080 bytes (~61 KB base64), only ~4 IPC calls/sec!
    private let chunkDurationSeconds: Double = 0.24
    private let chunkFrameCount: Int = 11_520

    private override init() {
        super.init()
    }

    private var storageDirectoryURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = caches.appendingPathComponent("LanderNativeAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func hasLoadedTrack(slot: Int) -> Bool {
        let safeSlot = (slot == 2) ? 2 : 1
        stateLock.lock()
        defer { stateLock.unlock() }
        return slotURLs[safeSlot] != nil
    }

    func trackInfo(slot: Int) -> PickedTrackInfo? {
        let safeSlot = (slot == 2) ? 2 : 1
        stateLock.lock()
        defer { stateLock.unlock() }
        return slotInfo[safeSlot]
    }

    @MainActor
    func presentPicker(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        activePickerSlot = safeSlot

        guard let presenter = Self.topViewController() else {
            onPickerStatus?(safeSlot, "No se pudo abrir el selector de archivos")
            return
        }

        var contentTypes: [UTType] = [.audio, .mp3, .wav, .mpeg4Audio, .aiff, .movie, .mpeg4Movie, .quickTimeMovie]
        if let flac = UTType(filenameExtension: "flac") { contentTypes.append(flac) }
        if let ogg = UTType(filenameExtension: "ogg") { contentTypes.append(ogg) }
        if let opus = UTType(filenameExtension: "opus") { contentTypes.append(opus) }
        if let m4a = UTType(filenameExtension: "m4a") { contentTypes.append(m4a) }
        contentTypes.append(.item)

        // asCopy: true lets iOS stream-copy on disk into our inbox (ZERO RAM spike even for 500 MB+ files!)
        // and guarantees persistent read access after the picker closes without security-scoped expiry.
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.overrideUserInterfaceStyle = .dark
        activePicker = picker
        presenter.present(picker, animated: true)
    }

    func startStreaming(slot: Int, loop: Bool = true) {
        let safeSlot = (slot == 2) ? 2 : 1
        let fileURL: URL?
        let generation: UInt64

        stateLock.lock()
        fileURL = slotURLs[safeSlot]
        guard fileURL != nil else {
            stateLock.unlock()
            return
        }
        slotGeneration[safeSlot] = (slotGeneration[safeSlot] ?? 0) &+ 1
        generation = slotGeneration[safeSlot]!
        slotPlaying[safeSlot] = true
        stateLock.unlock()

        guard let targetURL = fileURL else { return }

        ioQueue.async { [weak self] in
            self?.streamLoop(slot: safeSlot, url: targetURL, generation: generation, loop: loop)
        }
    }

    func stopStreaming(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        stateLock.lock()
        slotPlaying[safeSlot] = false
        slotGeneration[safeSlot] = (slotGeneration[safeSlot] ?? 0) &+ 1
        stateLock.unlock()
    }

    func stopAll() {
        stateLock.lock()
        slotPlaying[1] = false
        slotPlaying[2] = false
        slotGeneration[1] = (slotGeneration[1] ?? 0) &+ 1
        slotGeneration[2] = (slotGeneration[2] ?? 0) &+ 1
        stateLock.unlock()
    }

    private func isStillActive(slot: Int, generation: UInt64) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return slotPlaying[slot] == true && slotGeneration[slot] == generation
    }

    private func streamLoop(slot: Int, url: URL, generation: UInt64, loop: Bool) {
        let chunkByteTarget = chunkFrameCount * targetChannels * MemoryLayout<Int16>.size
        let pcmSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: targetSampleRate,
            AVNumberOfChannelsKey: targetChannels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]

        var playbackClockOrigin = CFAbsoluteTimeGetCurrent()
        var totalSentSeconds: Double = 0.0
        var pcmAccumulator = Data()
        pcmAccumulator.reserveCapacity(chunkByteTarget * 2)

        while isStillActive(slot: slot, generation: generation) {
            var didProduceAnyAudio = false

            autoreleasepool {
                let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
                guard let track = asset.tracks(withMediaType: .audio).first,
                      let reader = try? AVAssetReader(asset: asset) else {
                    return
                }
                let output = AVAssetReaderTrackOutput(track: track, outputSettings: pcmSettings)
                output.alwaysCopiesSampleData = false
                guard reader.canAdd(output) else { return }
                reader.add(output)
                guard reader.startReading() else { return }

                defer {
                    if reader.status == .reading {
                        reader.cancelReading()
                    }
                }

                while isStillActive(slot: slot, generation: generation) {
                    var exhausted = false
                    autoreleasepool {
                        guard let sampleBuffer = output.copyNextSampleBuffer() else {
                            exhausted = true
                            return
                        }
                        defer { CMSampleBufferInvalidate(sampleBuffer) }

                        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { return }
                        let length = CMBlockBufferGetDataLength(blockBuffer)
                        guard length > 0 else { return }

                        var temp = Data(count: length)
                        let copyStatus = temp.withUnsafeMutableBytes { dst -> OSStatus in
                            guard let base = dst.baseAddress else { return -1 }
                            return CMBlockBufferCopyDataBytes(blockBuffer, atOffset: 0, dataLength: length, destination: base)
                        }
                        guard copyStatus == kCMBlockBufferNoErr else { return }

                        pcmAccumulator.append(temp)
                        didProduceAnyAudio = true

                        while pcmAccumulator.count >= chunkByteTarget && isStillActive(slot: slot, generation: generation) {
                            let slice = pcmAccumulator.prefix(chunkByteTarget)
                            let b64 = slice.base64EncodedString()
                            pcmAccumulator.removeSubrange(0..<chunkByteTarget)

                            let framesInChunk = chunkByteTarget / (targetChannels * MemoryLayout<Int16>.size)
                            let sliceDuration = Double(framesInChunk) / Double(targetSampleRate)

                            // Real-time pacing: stay ~0.48s ahead of playback clock so WebAudio never underruns
                            // AND never accumulates buffered AudioBuffers in WKWebView RAM!
                            let now = CFAbsoluteTimeGetCurrent()
                            let elapsed = now - playbackClockOrigin
                            let lead = totalSentSeconds - elapsed
                            if lead > 0.50 {
                                let sleepSec = min(0.35, lead - 0.36)
                                if sleepSec > 0.005 {
                                    Thread.sleep(forTimeInterval: sleepSec)
                                }
                            } else if lead < -0.50 {
                                // Resync clock if app was paused or resumed
                                playbackClockOrigin = now
                                totalSentSeconds = 0.0
                            }

                            guard isStillActive(slot: slot, generation: generation) else { return }

                            totalSentSeconds += sliceDuration
                            DispatchQueue.main.async { [weak self] in
                                self?.onPCMChunk?(slot, b64, self?.targetSampleRate ?? 48_000, self?.targetChannels ?? 2)
                            }
                        }
                    }
                    if exhausted {
                        break
                    }
                }

                // Flush trailing partial PCM tail at EOF
                if !pcmAccumulator.isEmpty && isStillActive(slot: slot, generation: generation) {
                    let alignedLen = pcmAccumulator.count - (pcmAccumulator.count % (targetChannels * MemoryLayout<Int16>.size))
                    if alignedLen > 0 {
                        let tail = pcmAccumulator.prefix(alignedLen)
                        let b64 = tail.base64EncodedString()
                        let framesInTail = alignedLen / (targetChannels * MemoryLayout<Int16>.size)
                        totalSentSeconds += Double(framesInTail) / Double(targetSampleRate)
                        DispatchQueue.main.async { [weak self] in
                            self?.onPCMChunk?(slot, b64, self?.targetSampleRate ?? 48_000, self?.targetChannels ?? 2)
                        }
                    }
                    pcmAccumulator.removeAll(keepingCapacity: true)
                }
            }

            if !loop || !didProduceAnyAudio {
                break
            }
        }

        stateLock.lock()
        if slotGeneration[slot] == generation {
            slotPlaying[slot] = false
        }
        stateLock.unlock()
    }

    private func installPickedFile(from sourceURL: URL, slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        stopStreaming(slot: safeSlot)

        let originalName = sourceURL.lastPathComponent.isEmpty ? "audio_\(safeSlot).mp3" : sourceURL.lastPathComponent
        let ext = sourceURL.pathExtension.isEmpty ? "mp3" : sourceURL.pathExtension.lowercased()
        let destDir = storageDirectoryURL

        ioQueue.async { [weak self] in
            guard let self else { return }
            let didAccess = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            // Clean any previous cached file for this slot on disk
            if let existingFiles = try? FileManager.default.contentsOfDirectory(at: destDir, includingPropertiesForKeys: nil) {
                let prefix = "slot_\(safeSlot)_"
                for old in existingFiles where old.lastPathComponent.hasPrefix(prefix) {
                    try? FileManager.default.removeItem(at: old)
                }
            }

            let destURL = destDir.appendingPathComponent("slot_\(safeSlot)_\(Int(Date().timeIntervalSince1970)).\(ext)")
            do {
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                // FileManager.copyItem streams directly at OS/APFS level (clones on APFS -> 0 RAM, instant even for 500 MB!)
                try FileManager.default.copyItem(at: sourceURL, to: destURL)

                let attrs = try? FileManager.default.attributesOfItem(atPath: destURL.path)
                let sizeBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

                let asset = AVURLAsset(url: destURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
                let durationSec = CMTimeGetSeconds(asset.duration)
                let cleanDuration = (durationSec.isFinite && durationSec > 0) ? durationSec : 0.0

                let hasAudioTrack = !asset.tracks(withMediaType: .audio).isEmpty
                guard hasAudioTrack else {
                    try? FileManager.default.removeItem(at: destURL)
                    DispatchQueue.main.async {
                        self.onPickerStatus?(safeSlot, "El archivo no contiene pista de audio compatible")
                    }
                    return
                }

                let info = PickedTrackInfo(
                    slot: safeSlot,
                    fileURL: destURL,
                    fileName: originalName,
                    fileSizeBytes: sizeBytes,
                    durationSeconds: cleanDuration
                )
                self.stateLock.lock()
                self.slotURLs[safeSlot] = destURL
                self.slotInfo[safeSlot] = info
                self.stateLock.unlock()

                DispatchQueue.main.async {
                    self.onTrackPicked?(info)
                }
            } catch {
                DispatchQueue.main.async {
                    self.onPickerStatus?(safeSlot, "No se pudo abrir el audio: \(error.localizedDescription)")
                }
            }
        }
    }

    @MainActor
    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let activeScene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        let keyWindow = activeScene?.windows.first(where: { $0.isKeyWindow }) ?? activeScene?.windows.first
        var current = keyWindow?.rootViewController
        while let presented = current?.presentedViewController {
            current = presented
        }
        return current
    }
}

extension DiscordNativeAudioStreamer: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        let slot = activePickerSlot
        activePicker = nil
        guard let first = urls.first else {
            onPickerStatus?(slot, "Sin archivo seleccionado")
            return
        }
        installPickedFile(from: first, slot: slot)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        let slot = activePickerSlot
        activePicker = nil
        onPickerStatus?(slot, "cancel")
    }
}
