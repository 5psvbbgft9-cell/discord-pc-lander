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
        let isWebFallback: Bool
        let mimeType: String
    }

    private final class SlotReaderSession {
        let url: URL
        var reader: AVAssetReader?
        var output: AVAssetReaderTrackOutput?
        var audioFile: AVAudioFile?
        var audioConverter: AVAudioConverter?
        var targetFormat: AVAudioFormat?
        var leftover = Data()
        var leftoverOffset: Int = 0
        var everProducedAudio: Bool = false
        var startTimeSeconds: Double = 0.0
        var emittedFrames: Int64 = 0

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
            audioFile = nil
            audioConverter = nil
            targetFormat = nil
        }

        func resetAll() {
            closeReader()
            leftover.removeAll(keepingCapacity: false)
            leftoverOffset = 0
            startTimeSeconds = 0.0
            emittedFrames = 0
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
    private var slotPlaying: [Int: Bool] = [1: false, 2: false]
    private var slotLastPos: [Int: Double] = [1: 0.0, 2: 0.0]
    private var slotLastUpdatedAt: [Int: Double] = [1: 0.0, 2: 0.0]
    private var pendingSeekTarget: [Int: Double] = [:]
    private var pendingSeekSetAt: [Int: Double] = [:]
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

    func isAnySlotPlaying() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return (slotPlaying[1] == true) || (slotPlaying[2] == true)
    }

    /// v12.30 Live Spotify-style player state snapshot for StealthHookWebView (100% OTA-proof!).
    func playerSnapshotJSON() -> String {
        stateLock.lock()
        let now = CFAbsoluteTimeGetCurrent()
        func makeSlotDict(_ slot: Int) -> [String: Any] {
            guard let info = slotInfo[slot] else {
                return ["loaded": false, "name": "", "pos": 0.0, "dur": 0.0, "playing": false]
            }
            let playing = slotPlaying[slot] == true
            var pos = slotLastPos[slot] ?? 0.0
            let updatedAt = slotLastUpdatedAt[slot] ?? 0.0
            if playing && updatedAt > 0 {
                let elapsed = max(0.0, min(1.5, now - updatedAt))
                pos += elapsed
            }
            let dur = info.durationSeconds
            if dur > 0.1 {
                pos = max(0.0, min(dur, pos))
            } else {
                pos = max(0.0, pos)
            }
            return [
                "loaded": true,
                "name": info.fileName,
                "pos": (pos * 10.0).rounded() / 10.0,
                "dur": (dur * 10.0).rounded() / 10.0,
                "playing": playing
            ]
        }
        let obj: [String: Any] = [
            "s1": makeSlotDict(1),
            "s2": makeSlotDict(2)
        ]
        stateLock.unlock()
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let str = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return str
    }

    @MainActor
    func presentPicker(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        activePickerSlot = safeSlot

        guard let presenter = Self.topViewController() else {
            onPickerStatus?(safeSlot, "No se pudo abrir el selector de archivos")
            return
        }

        // v10.23 UNIVERSAL AUDIO PICKER: place .item/.data FIRST so iOS Files/WhatsApp/Telegram/Downloads
        // NEVER grey out ANY audio/video format (MP3, WAV, M4A, AAC, FLAC, OGG, OPUS, WEBM, CAF, AIFF, AMR, MP4, MOV)
        // of ANY size (from 1 KB sound effects to 2 GB+ tracks, streamed from disk with ZERO RAM crash!).
        var contentTypes: [UTType] = [.item, .data, .audio, .movie, .mp3, .wav, .mpeg4Audio, .aiff, .mpeg4Movie, .quickTimeMovie]
        for ext in ["flac", "ogg", "opus", "m4a", "aac", "caf", "webm", "amr", "m4r", "wma", "mkv"] {
            if let ut = UTType(filenameExtension: ext), !contentTypes.contains(ut) {
                contentTypes.append(ut)
            }
        }

        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.overrideUserInterfaceStyle = .dark
        activePicker = picker
        presenter.present(picker, animated: true)
    }

    /// Resets the decode cursor for `slot` (honoring any freshly armed `pendingSeekTarget` for OTA Hook seek!).
    func resetSession(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let url = self.slotURLs[safeSlot]
            let now = CFAbsoluteTimeGetCurrent()
            let pendingTarget: Double?
            if let t = self.pendingSeekTarget[safeSlot],
               let setAt = self.pendingSeekSetAt[safeSlot],
               (now - setAt) < 4.0 {
                pendingTarget = t
                self.pendingSeekTarget.removeValue(forKey: safeSlot)
                self.pendingSeekSetAt.removeValue(forKey: safeSlot)
            } else {
                pendingTarget = nil
                self.pendingSeekTarget.removeValue(forKey: safeSlot)
                self.pendingSeekSetAt.removeValue(forKey: safeSlot)
            }
            self.slotLastPos[safeSlot] = pendingTarget ?? 0.0
            self.slotLastUpdatedAt[safeSlot] = now
            self.stateLock.unlock()
            if let existing = self.sessions[safeSlot] {
                existing.resetAll()
            }
            if let url {
                let fresh = SlotReaderSession(url: url)
                if let target = pendingTarget, target > 0.001 {
                    fresh.startTimeSeconds = target
                }
                self.sessions[safeSlot] = fresh
            } else {
                self.sessions.removeValue(forKey: safeSlot)
            }
        }
    }

    /// v12.30 Instant seek (forward/backward) for `slot` to `toSeconds` using AVAssetReader timeRange / AVAudioFile framePosition.
    /// Also arms `pendingSeekTarget` so even legacy OTA Hooks that seek via stop->play start at `clamped`!
    func seekSession(
        slot: Int,
        toSeconds: Double,
        armPending: Bool = true,
        completion: (@Sendable ([String: Any]) -> Void)? = nil
    ) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else {
                completion?(["ok": false, "pos": 0.0, "dur": 0.0])
                return
            }
            self.stateLock.lock()
            let url = self.slotURLs[safeSlot]
            let dur = self.slotInfo[safeSlot]?.durationSeconds ?? 0.0
            guard let url else {
                self.stateLock.unlock()
                completion?(["ok": false, "pos": 0.0, "dur": dur])
                return
            }
            let safeSec = toSeconds.isFinite ? max(0.0, toSeconds) : 0.0
            let maxSeek = dur > 0.25 ? max(0.0, dur - 0.15) : safeSec
            let clamped = max(0.0, min(maxSeek, safeSec))
            let now = CFAbsoluteTimeGetCurrent()
            self.slotLastPos[safeSlot] = clamped
            self.slotLastUpdatedAt[safeSlot] = now
            if armPending {
                self.pendingSeekTarget[safeSlot] = clamped
                self.pendingSeekSetAt[safeSlot] = now
            }
            self.stateLock.unlock()
            if let existing = self.sessions[safeSlot] {
                existing.resetAll()
            }
            let fresh = SlotReaderSession(url: url)
            fresh.startTimeSeconds = clamped
            fresh.emittedFrames = 0
            self.sessions[safeSlot] = fresh
            completion?(["ok": true, "pos": clamped, "dur": dur])
        }
    }

    func stopStreaming(slot: Int) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let now = CFAbsoluteTimeGetCurrent()
            self.slotPlaying[safeSlot] = false
            // Preserve freshly armed seek target during OTA stop->play flush (< 1.5s), otherwise clear it
            if let setAt = self.pendingSeekSetAt[safeSlot], (now - setAt) >= 1.5 {
                self.pendingSeekTarget.removeValue(forKey: safeSlot)
                self.pendingSeekSetAt.removeValue(forKey: safeSlot)
            }
            self.stateLock.unlock()
            if let existing = self.sessions.removeValue(forKey: safeSlot) {
                existing.resetAll()
            }
        }
    }

    func stopAll() {
        ioQueue.async { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            self.slotPlaying[1] = false
            self.slotPlaying[2] = false
            self.pendingSeekTarget.removeAll()
            self.pendingSeekSetAt.removeAll()
            self.stateLock.unlock()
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

    /// Serves raw base64 ONLY for <= 25 MB WebKit-only containers (.ogg/.opus/.webm) that Apple's AVFoundation cannot parse.
    func readRawFileForWebFallback(
        slot: Int,
        completion: @escaping @Sendable ([String: Any]) -> Void
    ) {
        let safeSlot = (slot == 2) ? 2 : 1
        ioQueue.async { [weak self] in
            guard let self else {
                completion(["ok": false])
                return
            }
            self.stateLock.lock()
            let info = self.slotInfo[safeSlot]
            self.stateLock.unlock()
            guard let info, info.isWebFallback,
                  info.fileSizeBytes > 0,
                  info.fileSizeBytes <= 25 * 1024 * 1024 else {
                completion(["ok": false])
                return
            }
            let payload: [String: Any] = autoreleasepool {
                guard let data = try? Data(contentsOf: info.fileURL, options: [.mappedIfSafe]) else {
                    return ["ok": false]
                }
                return [
                    "ok": true,
                    "b64": data.base64EncodedString(),
                    "mime": info.mimeType,
                    "name": info.fileName
                ]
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
        // Tier 1: AVAssetReader (MP3, M4A, AAC, MP4, MOV, WAV, AIFF, CAF, FLAC, ALAC, AMR, 3GP)
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: session.url.path)[.size] as? NSNumber)?.int64Value ?? 0
        let needPreciseTiming = (session.startTimeSeconds > 0.001) && (fileSize > 0 && fileSize < 80 * 1024 * 1024)
        let asset = AVURLAsset(url: session.url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: needPreciseTiming])
        if let track = asset.tracks(withMediaType: .audio).first,
           let reader = try? AVAssetReader(asset: asset) {
            if session.startTimeSeconds > 0.001 {
                let startCM = CMTime(seconds: session.startTimeSeconds, preferredTimescale: 48_000)
                reader.timeRange = CMTimeRange(start: startCM, duration: .positiveInfinity)
            }
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: pcmSettings)
            output.alwaysCopiesSampleData = false
            if reader.canAdd(output) {
                reader.add(output)
                if reader.startReading() {
                    session.reader = reader
                    session.output = output
                    return true
                }
            }
        }
        // Tier 2: CoreAudio AVAudioFile + AVAudioConverter fallback (24/32-bit float WAV, ADPCM, CAF, exotic FLAC/MP3 headers)
        if let file = try? AVAudioFile(forReading: session.url),
           let outFmt = AVAudioFormat(
               commonFormat: .pcmFormatInt16,
               sampleRate: Double(targetSampleRate),
               channels: AVAudioChannelCount(targetChannels),
               interleaved: true
           ),
           let converter = AVAudioConverter(from: file.processingFormat, to: outFmt) {
            if session.startTimeSeconds > 0.001 {
                let sr = file.processingFormat.sampleRate
                let targetFrame = AVAudioFramePosition(session.startTimeSeconds * sr)
                file.framePosition = max(0, min(max(0, file.length - 1), targetFrame))
            }
            session.audioFile = file
            session.audioConverter = converter
            session.targetFormat = outFmt
            return true
        }
        return false
    }

    private func readNextChunkOnIOQueue(slot: Int, loop: Bool) -> [String: Any] {
        stateLock.lock()
        let targetURL = slotURLs[slot]
        let trackDur = slotInfo[slot]?.durationSeconds ?? 0.0
        stateLock.unlock()

        guard let url = targetURL, FileManager.default.fileExists(atPath: url.path) else {
            return ["ok": false, "eof": true, "pos": 0.0, "dur": 0.0]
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

            if (session.reader == nil || session.output == nil) && session.audioFile == nil {
                if reopenAttempts >= 2 || !openReader(for: session) {
                    hitTerminalEOF = true
                    break
                }
                reopenAttempts += 1
            }

            // Tier 2 streaming read path via AVAudioFile + AVAudioConverter (zero RAM spike!)
            if session.output == nil,
               let file = session.audioFile,
               let converter = session.audioConverter,
               let outFmt = session.targetFormat {
                var gotConverted = false
                autoreleasepool {
                    let framesWanted = AVAudioFrameCount(max(1024, (chunkByteTarget - outData.count) / frameBytes))
                    guard let outBuf = AVAudioPCMBuffer(pcmFormat: outFmt, frameCapacity: framesWanted) else { return }
                    var hitEOF = false
                    var convErr: NSError?
                    let inFmt = file.processingFormat
                    let status = converter.convert(to: outBuf, error: &convErr) { inPacketCount, outStatus in
                        if hitEOF {
                            outStatus.pointee = .endOfStream
                            return nil
                        }
                        let cap = max(AVAudioFrameCount(4096), inPacketCount)
                        guard let inBuf = AVAudioPCMBuffer(pcmFormat: inFmt, frameCapacity: cap) else {
                            outStatus.pointee = .endOfStream
                            hitEOF = true
                            return nil
                        }
                        do {
                            try file.read(into: inBuf, frameCount: cap)
                            if inBuf.frameLength == 0 {
                                hitEOF = true
                                outStatus.pointee = .endOfStream
                                return nil
                            }
                            outStatus.pointee = .haveData
                            return inBuf
                        } catch {
                            hitEOF = true
                            outStatus.pointee = .endOfStream
                            return nil
                        }
                    }
                    if (status == .haveData || status == .inputRanDry || status == .endOfStream),
                       outBuf.frameLength > 0,
                       let int16Ptr = outBuf.int16ChannelData?[0] {
                        let byteCount = Int(outBuf.frameLength) * frameBytes
                        outData.append(UnsafeBufferPointer(start: UnsafeRawPointer(int16Ptr).assumingMemoryBound(to: UInt8.self), count: byteCount))
                        session.everProducedAudio = true
                        gotConverted = true
                    }
                }
                if !gotConverted {
                    session.closeReader()
                    if loop && session.everProducedAudio && reopenAttempts < 2 {
                        session.startTimeSeconds = 0.0
                        session.emittedFrames = 0
                        continue
                    } else {
                        hitTerminalEOF = true
                        break
                    }
                }
                continue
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
                    session.startTimeSeconds = 0.0
                    session.emittedFrames = 0
                    continue
                } else {
                    hitTerminalEOF = true
                    break
                }
            }
        }

        let alignedCount = outData.count - (outData.count % frameBytes)
        guard alignedCount > 0 else {
            stateLock.lock()
            slotPlaying[slot] = false
            stateLock.unlock()
            return ["ok": false, "eof": true, "pos": 0.0, "dur": trackDur]
        }
        if alignedCount < outData.count {
            outData.count = alignedCount
        }
        let framesOut = alignedCount / frameBytes
        let chunkStartPos = session.startTimeSeconds + Double(session.emittedFrames) / Double(targetSampleRate)
        session.emittedFrames += Int64(framesOut)
        stateLock.lock()
        slotPlaying[slot] = !hitTerminalEOF
        slotLastPos[slot] = chunkStartPos
        slotLastUpdatedAt[slot] = CFAbsoluteTimeGetCurrent()
        // Consume any stale pending target once streaming is actively pulling chunks
        pendingSeekTarget.removeValue(forKey: slot)
        pendingSeekSetAt.removeValue(forKey: slot)
        stateLock.unlock()
        let b64 = outData.base64EncodedString()
        return [
            "ok": true,
            "b64": b64,
            "sr": targetSampleRate,
            "ch": targetChannels,
            "eof": hitTerminalEOF,
            "pos": chunkStartPos,
            "dur": trackDur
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

            var destURL = destDir.appendingPathComponent("slot_\(safeSlot)_\(Int(Date().timeIntervalSince1970)).\(ext)")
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

                // v10.23 MAGIC-BYTE CONTAINER SNIFFING:
                // Many YouTube/TikTok/Telegram audios saved as ".mp3" are actually M4A/MP4/WAV/FLAC/OGG/WebM!
                // Rename in O(1) on APFS to the true extension so AVAssetReader / AVAudioFile opens them cleanly.
                let sniffed = Self.sniffAudioContainer(at: destURL, fallbackExt: ext)
                if sniffed.ext != ext {
                    let correctedURL = destDir.appendingPathComponent("slot_\(safeSlot)_\(Int(Date().timeIntervalSince1970)).\(sniffed.ext)")
                    if fm.fileExists(atPath: correctedURL.path) {
                        try? fm.removeItem(at: correctedURL)
                    }
                    if (try? fm.moveItem(at: destURL, to: correctedURL)) != nil {
                        destURL = correctedURL
                    }
                }

                let attrs = try? fm.attributesOfItem(atPath: destURL.path)
                let sizeBytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0

                // Tier 1: Fast non-precise AVURLAsset inspection (0 RAM, works from 1 KB to 2 GB+)
                let asset = AVURLAsset(url: destURL, options: [AVURLAssetPreferPreciseDurationAndTimingKey: false])
                let audioTracks = (try? await asset.load(.tracks))?.filter { $0.mediaType == .audio } ?? []
                var cleanDuration = 0.0
                var nativeSupported = !audioTracks.isEmpty
                if nativeSupported {
                    if let cmDur = try? await asset.load(.duration) {
                        let sec = CMTimeGetSeconds(cmDur)
                        if sec.isFinite && sec > 0 {
                            cleanDuration = sec
                        }
                    }
                    // Fallback duration probe for VBR MP3s whose non-precise AVURLAsset header omits duration
                    if cleanDuration <= 0.05, let af = try? AVAudioFile(forReading: destURL) {
                        let sr = af.fileFormat.sampleRate
                        if sr > 0 && af.length > 0 {
                            cleanDuration = Double(af.length) / sr
                        }
                    }
                } else if let af = try? AVAudioFile(forReading: destURL) {
                    // Tier 2: CoreAudio AVAudioFile fallback (24/32-bit float WAV, ADPCM, CAF, exotic headers)
                    nativeSupported = true
                    let sr = af.fileFormat.sampleRate
                    if sr > 0 && af.length > 0 {
                        cleanDuration = Double(af.length) / sr
                    }
                }

                var isWebFallback = false
                if !nativeSupported {
                    // Tier 3: OGG / Opus / WebM containers (played natively by iOS WebKit, safely capped <= 25 MB!)
                    let isWebAudioExt = ["ogg", "opus", "webm", "oga", "mka"].contains(sniffed.ext)
                    if isWebAudioExt && sizeBytes > 0 && sizeBytes <= 25 * 1024 * 1024 {
                        isWebFallback = true
                    } else if isWebAudioExt && sizeBytes > 25 * 1024 * 1024 {
                        try? fm.removeItem(at: destURL)
                        await MainActor.run {
                            self.onPickerStatus?(safeSlot, "OGG/WebM >25 MB: usa MP3/M4A/WAV/FLAC para sin límite")
                        }
                        return
                    } else {
                        try? fm.removeItem(at: destURL)
                        await MainActor.run {
                            self.onPickerStatus?(safeSlot, "El archivo no contiene pista de audio compatible")
                        }
                        return
                    }
                }

                let info = PickedTrackInfo(
                    slot: safeSlot,
                    fileURL: destURL,
                    fileName: originalName,
                    fileSizeBytes: sizeBytes,
                    durationSeconds: cleanDuration,
                    isWebFallback: isWebFallback,
                    mimeType: sniffed.mime
                )
                self.stateLock.lock()
                self.slotURLs[safeSlot] = destURL
                self.slotInfo[safeSlot] = info
                self.slotPlaying[safeSlot] = false
                self.slotLastPos[safeSlot] = 0.0
                self.slotLastUpdatedAt[safeSlot] = CFAbsoluteTimeGetCurrent()
                self.pendingSeekTarget.removeValue(forKey: safeSlot)
                self.pendingSeekSetAt.removeValue(forKey: safeSlot)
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

    private static func sniffAudioContainer(at url: URL, fallbackExt: String) -> (ext: String, mime: String) {
        var header = Data()
        if let fh = try? FileHandle(forReadingFrom: url) {
            defer { try? fh.close() }
            if let chunk = try? fh.read(upToCount: 32) {
                header = chunk
            }
        }
        let b = [UInt8](header)
        if b.count >= 12 {
            // RIFF....WAVE
            if b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
               b[8] == 0x57 && b[9] == 0x41 && b[10] == 0x56 && b[11] == 0x45 {
                return ("wav", "audio/wav")
            }
            // FORM....AIFF / AIFC
            if b[0] == 0x46 && b[1] == 0x4F && b[2] == 0x52 && b[3] == 0x4D {
                return ("aiff", "audio/aiff")
            }
            // ....ftyp (MP4 / M4A / MOV / 3GP)
            if b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70 {
                let keepExt = ["m4a", "mp4", "mov", "m4r", "m4b", "3gp"].contains(fallbackExt) ? fallbackExt : "m4a"
                return (keepExt, keepExt == "mp4" ? "video/mp4" : "audio/mp4")
            }
        }
        if b.count >= 4 {
            // fLaC
            if b[0] == 0x66 && b[1] == 0x4C && b[2] == 0x61 && b[3] == 0x43 {
                return ("flac", "audio/flac")
            }
            // OggS
            if b[0] == 0x4F && b[1] == 0x67 && b[2] == 0x67 && b[3] == 0x53 {
                return ("ogg", "audio/ogg")
            }
            // EBML (WebM / Matroska)
            if b[0] == 0x1A && b[1] == 0x45 && b[2] == 0xDF && b[3] == 0xA3 {
                return ("webm", "audio/webm")
            }
            // caff
            if b[0] == 0x63 && b[1] == 0x61 && b[2] == 0x66 && b[3] == 0x66 {
                return ("caf", "audio/x-caf")
            }
            // #!AMR
            if b[0] == 0x23 && b[1] == 0x21 && b[2] == 0x41 && b[3] == 0x4D {
                return ("amr", "audio/amr")
            }
            // ID3 or MPEG sync
            if (b[0] == 0x49 && b[1] == 0x44 && b[2] == 0x33) ||
               (b[0] == 0xFF && (b[1] & 0xE0) == 0xE0) {
                return ("mp3", "audio/mpeg")
            }
        }
        let cleanExt = fallbackExt.isEmpty ? "mp3" : fallbackExt
        let mimeMap: [String: String] = [
            "mp3": "audio/mpeg", "wav": "audio/wav", "m4a": "audio/mp4", "aac": "audio/aac",
            "flac": "audio/flac", "ogg": "audio/ogg", "opus": "audio/ogg", "webm": "audio/webm",
            "aiff": "audio/aiff", "caf": "audio/x-caf", "mp4": "video/mp4", "mov": "video/quicktime"
        ]
        return (cleanExt, mimeMap[cleanExt] ?? "audio/mpeg")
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
