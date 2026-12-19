import AVFoundation
import CoreMedia
import Foundation
import UIKit
import UniformTypeIdentifiers

/// v10.15 Zero-JSC, Zero-RAM Pull-Based Disk Audio Streamer for 100 MB – 2 GB+ files.
///
/// Key architectural guarantees:
/// 1) Picking a 200 MB / 45-min+ file moves (`moveItem`) iOS's Inbox copy on APFS in O(1) with ZERO RAM
///    and ZERO duplicate temp files, inspecting tracks asynchronously without scanning full VBR tables.
/// 2) Playback is 100% PULL-DRIVEN via `WKScriptMessageHandlerWithReply` (`landerAudioPull`):
///    - ZERO `evaluateJavaScript` calls (JSC `CodeCache` never compiles inline base64 scripts!).
///    - ZERO background push threads or IPC backlogs — `AVAssetReader` advances ONLY when WebAudio pulls
///      the next 0.50s (24,000-frame) stereo slice (~2 pulls/sec) and pauses/frees instantly on STOP.
final class DiscordNativeAudioStreamer: NSObject {
    static let shared = DiscordNativeAudioStreamer()

    struct PickedTrackInfo {
        let slot: Int
        let fileURL: URL
        let fileName: String
        let fileSizeBytes: Int64
        let durationSeconds: Double
    }

    private final class SlotReaderSession {
        let url: URL
        var reader: AVAssetReader?
        var output: AVAssetReaderTrackOutput?
        var leftover = Data()
        var leftoverOffset: Int = 0
        var everProducedAudio: Bool = false

        init(url: URL) {
            self.url = url
            self.leftover.reserveCapacity(196_608)
        }

        func closeReader() {
            if let r = reader, r.status == .reading {
                r.cancelReading()
            }
            reader = nil
            output = nil
        }

        func resetAll() {
            closeReader()
            leftover.removeAll(keepingCapacity: false)
            leftoverOffset = 0
        }
    }

    /// Invoked on MainActor when a file is selected via the native iOS document picker.
    var onTrackPicked: ((PickedTrackInfo) -> Void)?

    /// Invoked on MainActor when picker is cancelled or fails.
    var onPickerStatus: ((Int, String) -> Void)?

    private let ioQueue = DispatchQueue(label: "com.lander.discordpc.nativeAudioPull", qos: .userInitiated)
    private let stateLock = NSLock()

    private var slotURLs: [Int: URL] = [:]
    private var slotInfo: [Int: PickedTrackInfo] = [:]
    private var sessions: [Int: SlotReaderSession] = [:]
    private var activePickerSlot: Int = 1
    private weak var activePicker: UIDocumentPickerViewController?

    private let targetSampleRate: Int = 48_000
    private let targetChannels: Int = 2
    // 0.50 s @ 48 kHz stereo Int16 = 24,000 frames * 4 bytes = 96,000 bytes (only 2 pull replies/sec!)
    private let chunkFrameCount: Int = 24_000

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

        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.overrideUserInterfaceStyle = .dark
        activePicker = picker
        presenter.present(picker, animated: true)
    }

    /// Resets the decode cursor to 0:00 for `slot` so the next pull starts cleanly from the beginning.
    func resetSession(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let url = self.slotURLs[safeSlot]
            self.stateLock.unlock()
            if let existing = self.sessions[safeSlot] {
                existing.resetAll()
            }
            if let url {
                self.sessions[safeSlot] = SlotReaderSession(url: url)
            } else {
                self.sessions.removeValue(forKey: safeSlot)
            }
        }
    }

    func stopStreaming(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else { return }
            if let existing = self.sessions.removeValue(forKey: safeSlot) {
                existing.resetAll()
            }
        }
    }

    func stopAll() {
        ioQueue.async { [weak self] in
            guard let self else { return }
            for (_, session) in self.sessions {
                session.resetAll()
            }
            self.sessions.removeAll()
        }
    }

    /// Pulls exactly one ~0.50s stereo 48kHz Int16 PCM slice on demand for `WKScriptMessageHandlerWithReply`.
    func pullNextPCMChunk(
        slot: Int,
        loop: Bool = true,
        completion: @escaping @Sendable ([String: Any]) -> Void
    ) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else {
                completion(["ok": false, "eof": true])
                return
            }
            let payload: [String: Any] = autoreleasepool {
                self.readNextChunkOnIOQueue(slot: safeSlot, loop: loop)
            }
            completion(payload)
        }
    }

    private func openReader(for session: SlotReaderSession) -> Bool {
        session.closeReader()
        let pcmSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: targetSampleRate,
            AVNumberOfChannelsKey: targetChannels,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let asset = AVURLAsset(url: session.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
        guard let track = asset.tracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else {
            return false
        }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: pcmSettings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return false }
        reader.add(output)
        guard reader.startReading() else { return false }
        session.reader = reader
        session.output = output
        return true
    }

    private func readNextChunkOnIOQueue(slot: Int, loop: Bool) -> [String: Any] {
        stateLock.lock()
        let targetURL = slotURLs[slot]
        stateLock.unlock()

        guard let url = targetURL, FileManager.default.fileExists(atPath: url.path) else {
            return ["ok": false, "eof": true]
        }

        let session: SlotReaderSession
        if let existing = sessions[slot], existing.url == url {
            session = existing
        } else {
            sessions[slot]?.resetAll()
            let fresh = SlotReaderSession(url: url)
            sessions[slot] = fresh
            session = fresh
        }

        let frameBytes = targetChannels * MemoryLayout<Int16>.size
        let chunkByteTarget = chunkFrameCount * frameBytes
        var outData = Data()
        outData.reserveCapacity(chunkByteTarget)
        var hitTerminalEOF = false
        var reopenAttempts = 0

        while outData.count < chunkByteTarget {
            let availableLeftover = session.leftover.count - session.leftoverOffset
            if availableLeftover > 0 {
                let needed = chunkByteTarget - outData.count
                let take = min(needed, availableLeftover)
                let start = session.leftoverOffset
                outData.append(session.leftover[start..<(start + take)])
                session.leftoverOffset += take
                if session.leftoverOffset >= session.leftover.count {
                    session.leftover.removeAll(keepingCapacity: true)
                    session.leftoverOffset = 0
                }
                if outData.count >= chunkByteTarget {
                    break
                }
            }

            if session.reader == nil || session.output == nil {
                if reopenAttempts >= 2 || !openReader(for: session) {
                    hitTerminalEOF = true
                    break
                }
                reopenAttempts += 1
            }

            guard let output = session.output else {
                hitTerminalEOF = true
                break
            }

            var gotSample = false
            autoreleasepool {
                guard let sampleBuffer = output.copyNextSampleBuffer() else {
                    return
                }
                defer { CMSampleBufferInvalidate(sampleBuffer) }

                guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else {
                    gotSample = true
                    return
                }
                let length = CMBlockBufferGetDataLength(blockBuffer)
                guard length > 0 else {
                    gotSample = true
                    return
                }

                let neededNow = chunkByteTarget - outData.count
                if length <= neededNow && session.leftoverOffset == session.leftover.count {
                    let prevCount = outData.count
                    outData.count = prevCount + length
                    let status = outData.withUnsafeMutableBytes { raw -> OSStatus in
                        guard let base = raw.baseAddress else { return -1 }
                        return CMBlockBufferCopyDataBytes(
                            blockBuffer,
                            atOffset: 0,
                            dataLength: length,
                            destination: base.advanced(by: prevCount)
                        )
                    }
                    if status == kCMBlockBufferNoErr {
                        session.everProducedAudio = true
                        gotSample = true
                    } else {
                        outData.count = prevCount
                    }
                } else {
                    if session.leftoverOffset >= session.leftover.count {
                        session.leftover.removeAll(keepingCapacity: true)
                        session.leftoverOffset = 0
                    } else if session.leftoverOffset > 65_536 {
                        session.leftover.removeSubrange(0..<session.leftoverOffset)
                        session.leftoverOffset = 0
                    }
                    let prevCount = session.leftover.count
                    session.leftover.count = prevCount + length
                    let status = session.leftover.withUnsafeMutableBytes { raw -> OSStatus in
                        guard let base = raw.baseAddress else { return -1 }
                        return CMBlockBufferCopyDataBytes(
                            blockBuffer,
                            atOffset: 0,
                            dataLength: length,
                            destination: base.advanced(by: prevCount)
                        )
                    }
                    if status == kCMBlockBufferNoErr {
                        session.everProducedAudio = true
                        gotSample = true
                    } else {
                        session.leftover.count = prevCount
                    }
                }
            }

            if !gotSample {
                // Current AVAssetReader reached EOF
                session.closeReader()
                if loop && session.everProducedAudio && reopenAttempts < 2 {
                    continue
                } else {
                    hitTerminalEOF = true
                    break
                }
            }
        }

        let alignedCount = outData.count - (outData.count % frameBytes)
        guard alignedCount > 0 else {
            return ["ok": false, "eof": true]
        }
        if alignedCount < outData.count {
            outData.count = alignedCount
        }
        let b64 = outData.base64EncodedString()
        return [
            "ok": true,
            "b64": b64,
            "sr": targetSampleRate,
            "ch": targetChannels,
            "eof": hitTerminalEOF
        ]
    }

    private func installPickedFile(from sourceURL: URL, slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        stopStreaming(slot: safeSlot)

        let originalName = sourceURL.lastPathComponent.isEmpty ? "audio_\(safeSlot).mp3" : sourceURL.lastPathComponent
        let ext = sourceURL.pathExtension.isEmpty ? "mp3" : sourceURL.pathExtension.lowercased()
        let destDir = storageDirectoryURL

        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            let fm = FileManager.default
            let didAccess = sourceURL.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    sourceURL.stopAccessingSecurityScopedResource()
                }
            }

            // Clean any previous cached file for this slot on disk
            if let existingFiles = try? fm.contentsOfDirectory(at: destDir, includingPropertiesForKeys: nil) {
                let prefix = "slot_\(safeSlot)_"
                for old in existingFiles where old.lastPathComponent.hasPrefix(prefix) {
                    try? fm.removeItem(at: old)
                }
            }

            let destURL = destDir.appendingPathComponent("slot_\(safeSlot)_\(Int(Date().timeIntervalSince1970)).\(ext)")
            do {
                if fm.fileExists(atPath: destURL.path) {
                    try fm.removeItem(at: destURL)
                }
                // Prefer O(1) zero-copy APFS move from UIDocumentPicker's temporary Inbox copy!
                do {
                    try fm.moveItem(at: sourceURL, to: destURL)
                } catch {
                    try fm.copyItem(at: sourceURL, to: destURL)
                    // Remove temporary Inbox duplicate if source lives inside our app sandbox tmp/Inbox
                    if sourceURL.path.contains("-Inbox/") || sourceURL.path.hasPrefix(fm.temporaryDirectory.path) {
                        try? fm.removeItem(at: sourceURL)
                    }
                }

                // Sweep any orphaned tmp/*-Inbox files so 200 MB+ picks never accumulate on disk
                let tmpDir = fm.temporaryDirectory
                if let tmpItems = try? fm.contentsOfDirectory(at: tmpDir, includingPropertiesForKeys: nil) {
                    for item in tmpItems where item.lastPathComponent.hasSuffix("-Inbox") {
                        if let inboxFiles = try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil) {
                            for f in inboxFiles {
                                try? fm.removeItem(at: f)
                            }
                        }
                    }
                }

                let attrs = try? fm.attributesOfItem(atPath: destURL.path)
                let sizeBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

                // Fast non-precise async inspection: avoids scanning 200 MB VBR MP3 frame tables!
                let asset = AVURLAsset(url: destURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
                let audioTracks = (try? await asset.load(.tracks))?.filter { $0.mediaType == .audio } ?? []
                guard !audioTracks.isEmpty else {
                    try? fm.removeItem(at: destURL)
                    await MainActor.run {
                        self.onPickerStatus?(safeSlot, "El archivo no contiene pista de audio compatible")
                    }
                    return
                }

                var cleanDuration = 0.0
                if let cmDur = try? await asset.load(.duration) {
                    let sec = CMTimeGetSeconds(cmDur)
                    if sec.isFinite && sec > 0 {
                        cleanDuration = sec
                    }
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
                self.resetSession(slot: safeSlot)

                await MainActor.run {
                    self.onTrackPicked?(info)
                }
            } catch {
                await MainActor.run {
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
