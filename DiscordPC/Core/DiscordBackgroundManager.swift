import AVFoundation
import Combine
import Foundation
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension Color {
    init(hexString: String, fallback: Color = Color(red: 13 / 255, green: 16 / 255, blue: 23 / 255)) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") {
            cleaned.removeFirst()
        }
        if cleaned.count == 3 {
            let chars = Array(cleaned)
            cleaned = "\(chars[0])\(chars[0])\(chars[1])\(chars[1])\(chars[2])\(chars[2])"
        }
        guard cleaned.count == 6, let val = UInt64(cleaned, radix: 16) else {
            self = fallback
            return
        }
        let r = Double((val >> 16) & 0xFF) / 255.0
        let g = Double((val >> 8) & 0xFF) / 255.0
        let b = Double(val & 0xFF) / 255.0
        self = Color(red: r, green: g, blue: b)
    }

    func toHexString() -> String {
        let ui = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return "#5865f2"
        }
        return String(
            format: "#%02x%02x%02x",
            max(0, min(255, Int(round(r * 255)))),
            max(0, min(255, Int(round(g * 255)))),
            max(0, min(255, Int(round(b * 255))))
        )
    }
}

@MainActor
final class DiscordBackgroundManager: ObservableObject {
    static let shared = DiscordBackgroundManager()

    @Published private(set) var loadedImage: UIImage?
    @Published private(set) var animatedGifURL: URL?
    @Published private(set) var activeVideoURL: URL?
    @Published private(set) var statusMessage: String = "Sin medio cargado (usa Aura Pro o sube Foto/GIF/Video)"
    @Published private(set) var isBusy: Bool = false

    private let fileManager = FileManager.default
    private var downloadTask: URLSessionDataTask?

    private var storageDirectory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let dir = base.appendingPathComponent("DiscordPCBackground", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private init() {
        restoreFromPreferences()
    }

    func restoreFromPreferences() {
        let prefs = DiscordPreferences.shared
        let fileName = prefs.bgLocalFileName
        if !fileName.isEmpty {
            let localURL = storageDirectory.appendingPathComponent(fileName)
            if fileManager.fileExists(atPath: localURL.path) {
                loadMediaFromLocalURL(localURL, kind: prefs.bgMediaKind)
                return
            }
        }
        if prefs.bgMediaKind == .url, !prefs.bgRemoteURL.isEmpty {
            applyRemoteURL(prefs.bgRemoteURL, autoEnable: false)
        }
    }

    func importPickedFile(at sourceURL: URL) {
        isBusy = true
        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { sourceURL.stopAccessingSecurityScopedResource() }
        }
        let ext = sourceURL.pathExtension.lowercased()
        let isVideo = ["mp4", "mov", "m4v", "webm"].contains(ext)
        let isGif = ext == "gif"

        do {
            clearOldMediaFiles()
            if isVideo {
                let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).\(ext.isEmpty ? "mp4" : ext)"
                let destURL = storageDirectory.appendingPathComponent(targetName)
                try fileManager.copyItem(at: sourceURL, to: destURL)
                activateLocalVideo(url: destURL, fileName: targetName)
            } else if isGif {
                let data = try Data(contentsOf: sourceURL)
                let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).gif"
                let destURL = storageDirectory.appendingPathComponent(targetName)
                try data.write(to: destURL, options: [.atomic])
                activateLocalGif(url: destURL, fileName: targetName)
            } else {
                let data = try Data(contentsOf: sourceURL)
                saveDownscaledImageData(data)
            }
        } catch {
            statusMessage = "Error cargando archivo: \(error.localizedDescription)"
            isBusy = false
        }
    }

    func importImageData(_ data: Data, suggestedExtension: String = "jpg") {
        isBusy = true
        let ext = suggestedExtension.lowercased()
        clearOldMediaFiles()
        if ext == "gif" || (data.count > 6 && String(decoding: data.prefix(6), as: UTF8.self).hasPrefix("GIF8")) {
            let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).gif"
            let destURL = storageDirectory.appendingPathComponent(targetName)
            do {
                try data.write(to: destURL, options: [.atomic])
                activateLocalGif(url: destURL, fileName: targetName)
            } catch {
                statusMessage = "Error guardando GIF: \(error.localizedDescription)"
                isBusy = false
            }
            return
        }
        saveDownscaledImageData(data)
    }

    func importPickedVideoFile(at tempURL: URL, ext: String = "mp4") {
        isBusy = true
        clearOldMediaFiles()
        let safeExt = ext.isEmpty ? "mp4" : ext.lowercased()
        let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).\(safeExt)"
        let destURL = storageDirectory.appendingPathComponent(targetName)
        do {
            if fileManager.fileExists(atPath: destURL.path) {
                try fileManager.removeItem(at: destURL)
            }
            try fileManager.copyItem(at: tempURL, to: destURL)
            activateLocalVideo(url: destURL, fileName: targetName)
        } catch {
            statusMessage = "Error copiando video: \(error.localizedDescription)"
            isBusy = false
        }
    }

    func applyRemoteURL(_ rawURL: String, autoEnable: Bool = true) {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            statusMessage = "URL inválida (usa https://...)"
            return
        }
        downloadTask?.cancel()
        let prefs = DiscordPreferences.shared
        prefs.bgRemoteURL = trimmed
        let lowerPath = url.path.lowercased()

        if lowerPath.hasSuffix(".mp4") || lowerPath.hasSuffix(".mov") || lowerPath.hasSuffix(".m4v") {
            loadedImage = nil
            animatedGifURL = nil
            activeVideoURL = url
            prefs.bgMediaKind = .url
            if autoEnable && prefs.bgDisplayMode == .off {
                prefs.bgDisplayMode = .full
            }
            statusMessage = "Video remoto en vivo (\(url.lastPathComponent))"
            isBusy = false
            return
        }

        isBusy = true
        statusMessage = "Descargando fondo..."
        let req = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 18)
        downloadTask = URLSession.shared.dataTask(with: req) { [weak self] data, _, err in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isBusy = false
                if let err {
                    self.statusMessage = "Error URL: \(err.localizedDescription)"
                    return
                }
                guard let data, !data.isEmpty else {
                    self.statusMessage = "La URL no devolvió imagen válida"
                    return
                }
                self.clearOldMediaFiles()
                if lowerPath.hasSuffix(".gif") || (data.count > 6 && String(decoding: data.prefix(6), as: UTF8.self).hasPrefix("GIF8")) {
                    let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).gif"
                    let destURL = self.storageDirectory.appendingPathComponent(targetName)
                    if (try? data.write(to: destURL, options: [.atomic])) != nil {
                        self.activateLocalGif(url: destURL, fileName: targetName)
                        return
                    }
                }
                self.saveDownscaledImageData(data, autoEnable: autoEnable)
            }
        }
        downloadTask?.resume()
    }

    func clearMedia(disableBackground: Bool = false) {
        downloadTask?.cancel()
        clearOldMediaFiles()
        loadedImage = nil
        animatedGifURL = nil
        activeVideoURL = nil
        let prefs = DiscordPreferences.shared
        prefs.bgLocalFileName = ""
        prefs.bgRemoteURL = ""
        prefs.bgMediaKind = .none
        if disableBackground {
            prefs.bgDisplayMode = .off
        }
        statusMessage = "Fondo limpio (solo Aura Pro o tema de color)"
    }

    private func loadMediaFromLocalURL(_ url: URL, kind: DiscordBackgroundMediaKind) {
        let ext = url.pathExtension.lowercased()
        if kind == .video || ["mp4", "mov", "m4v"].contains(ext) {
            loadedImage = nil
            animatedGifURL = nil
            activeVideoURL = url
            statusMessage = "Video activo: \(url.lastPathComponent)"
        } else if ext == "gif" {
            activeVideoURL = nil
            loadedImage = nil
            animatedGifURL = url
            statusMessage = "GIF animado activo: \(url.lastPathComponent)"
        } else if let img = downscaleImageFile(at: url, maxDimension: 1920) {
            activeVideoURL = nil
            animatedGifURL = nil
            loadedImage = img
            statusMessage = "Imagen cargada (\(Int(img.size.width))×\(Int(img.size.height)))"
        }
    }

    private func saveDownscaledImageData(_ data: Data, autoEnable: Bool = true) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            statusMessage = "No se pudo leer la imagen"
            isBusy = false
            return
        }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1920
        ]
        guard let cgImg = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else {
            statusMessage = "Formato de imagen no compatible"
            isBusy = false
            return
        }
        let uiImg = UIImage(cgImage: cgImg)
        let targetName = "discord_bg_\(Int(Date().timeIntervalSince1970)).jpg"
        let destURL = storageDirectory.appendingPathComponent(targetName)
        guard let jpegData = uiImg.jpegData(compressionQuality: 0.88) else {
            isBusy = false
            return
        }
        do {
            try jpegData.write(to: destURL, options: [.atomic])
            activeVideoURL = nil
            animatedGifURL = nil
            loadedImage = uiImg
            let prefs = DiscordPreferences.shared
            prefs.bgLocalFileName = targetName
            prefs.bgMediaKind = .image
            if autoEnable && prefs.bgDisplayMode == .off {
                prefs.bgDisplayMode = .full
            }
            let kb = jpegData.count / 1024
            statusMessage = "Imagen lista (\(Int(uiImg.size.width))×\(Int(uiImg.size.height)) · \(kb) KB)"
        } catch {
            statusMessage = "Error guardando imagen: \(error.localizedDescription)"
        }
        isBusy = false
    }

    private func activateLocalGif(url: URL, fileName: String) {
        activeVideoURL = nil
        loadedImage = nil
        animatedGifURL = url
        let prefs = DiscordPreferences.shared
        prefs.bgLocalFileName = fileName
        prefs.bgMediaKind = .image
        if prefs.bgDisplayMode == .off {
            prefs.bgDisplayMode = .full
        }
        statusMessage = "GIF animado listo (\(fileName))"
        isBusy = false
    }

    private func activateLocalVideo(url: URL, fileName: String) {
        loadedImage = nil
        animatedGifURL = nil
        activeVideoURL = url
        let prefs = DiscordPreferences.shared
        prefs.bgLocalFileName = fileName
        prefs.bgMediaKind = .video
        if prefs.bgDisplayMode == .off {
            prefs.bgDisplayMode = .full
        }
        statusMessage = "Video 60fps listo (\(fileName))"
        isBusy = false
    }

    private func downscaleImageFile(at url: URL, maxDimension: CGFloat) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: false,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxDimension)
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
            return UIImage(contentsOfFile: url.path)
        }
        return UIImage(cgImage: cg)
    }

    private func clearOldMediaFiles() {
        let items = (try? fileManager.contentsOfDirectory(at: storageDirectory, includingPropertiesForKeys: nil)) ?? []
        for item in items {
            try? fileManager.removeItem(at: item)
        }
    }
}

// MARK: - GPU-Accelerated Looping Video Background View (Zero WebContent RAM)

struct DiscordLoopingVideoView: UIViewRepresentable {
    let url: URL
    let fitMode: DiscordBackgroundFitMode
    let speed: Double
    let isPaused: Bool

    final class PlayerContainerView: UIView {
        private var queuePlayer: AVQueuePlayer?
        private var looper: AVPlayerLooper?
        private var playerLayer: AVPlayerLayer?
        private var currentURL: URL?

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            clipsToBounds = true
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            playerLayer?.frame = bounds
        }

        func configure(url: URL, fitMode: DiscordBackgroundFitMode, speed: Double, isPaused: Bool) {
            if currentURL != url {
                currentURL = url
                looper = nil
                queuePlayer?.pause()
                playerLayer?.removeFromSuperlayer()

                let item = AVPlayerItem(url: url)
                item.preferredForwardBufferDuration = 1.5
                let qp = AVQueuePlayer(playerItem: item)
                qp.isMuted = true
                qp.allowsExternalPlayback = false
                qp.preventsDisplaySleepDuringVideoPlayback = false
                qp.actionAtItemEnd = .none

                let lp = AVPlayerLooper(player: qp, templateItem: item)
                let layer = AVPlayerLayer(player: qp)
                layer.frame = bounds
                layer.videoGravity = (fitMode == .contain) ? .resizeAspect : .resizeAspectFill
                self.layer.addSublayer(layer)

                self.queuePlayer = qp
                self.looper = lp
                self.playerLayer = layer
            }

            playerLayer?.videoGravity = (fitMode == .contain) ? .resizeAspect : .resizeAspectFill
            if isPaused {
                queuePlayer?.pause()
            } else {
                let targetRate = Float(min(max(speed, 0.25), 2.0))
                if queuePlayer?.timeControlStatus != .playing || abs((queuePlayer?.rate ?? 0) - targetRate) > 0.02 {
                    queuePlayer?.playImmediately(atRate: targetRate)
                }
            }
        }
    }

    func makeUIView(context: Context) -> PlayerContainerView {
        let v = PlayerContainerView()
        v.configure(url: url, fitMode: fitMode, speed: speed, isPaused: isPaused)
        return v
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.configure(url: url, fitMode: fitMode, speed: speed, isPaused: isPaused)
    }
}

// MARK: - Animated GIF Layer (Memory-Capped Frames)

struct DiscordAnimatedGifView: UIViewRepresentable {
    let url: URL
    let fitMode: DiscordBackgroundFitMode

    func makeUIView(context: Context) -> UIImageView {
        let iv = UIImageView()
        iv.clipsToBounds = true
        iv.backgroundColor = .clear
        iv.contentMode = (fitMode == .contain) ? .scaleAspectFit : .scaleAspectFill
        loadGif(into: iv, url: url)
        return iv
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.contentMode = (fitMode == .contain) ? .scaleAspectFit : .scaleAspectFill
        if uiView.accessibilityIdentifier != url.path {
            loadGif(into: uiView, url: url)
        }
    }

    private func loadGif(into iv: UIImageView, url: URL) {
        iv.accessibilityIdentifier = url.path
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return }
        let total = CGImageSourceGetCount(src)
        let maxFrames = min(total, 90)
        let step = max(1, total / max(1, maxFrames))
        var imgs: [UIImage] = []
        var dur: Double = 0
        let thumbOpts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 960
        ]
        for idx in stride(from: 0, to: total, by: step) {
            if let cg = CGImageSourceCreateThumbnailAtIndex(src, idx, thumbOpts as CFDictionary) {
                imgs.append(UIImage(cgImage: cg))
                let props = CGImageSourceCopyPropertiesAtIndex(src, idx, nil) as? [CFString: Any]
                let gifDict = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
                let delay = (gifDict?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                    ?? (gifDict?[kCGImagePropertyGIFDelayTime] as? Double)
                    ?? 0.08
                dur += max(0.03, delay) * Double(step)
            }
        }
        iv.animationImages = imgs
        iv.animationDuration = max(0.3, dur)
        iv.image = imgs.first
        if imgs.count > 1 {
            iv.startAnimating()
        }
    }
}

// MARK: - Root GPU Background & Banner Layer (Renders Behind Translucent Discord)

struct DiscordBackgroundLayer: View {
    @ObservedObject var preferences: DiscordPreferences
    var manager: DiscordBackgroundManager

    var body: some View {
        // v12.38: When custom background is OFF (default), render a single zero-overhead Color with
        // ZERO GeometryReader and ZERO voiceModule/manager SwiftUI observations!
        if preferences.bgDisplayMode == .off {
            (preferences.pcAspectFit16x9 ? Color.black : Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255))
                .ignoresSafeArea()
                .allowsHitTesting(false)
        } else {
            DiscordActiveBackgroundMediaLayer(preferences: preferences, manager: manager)
        }
    }
}

private struct DiscordActiveBackgroundMediaLayer: View {
    @ObservedObject var preferences: DiscordPreferences
    @ObservedObject var manager: DiscordBackgroundManager
    @ObservedObject private var voiceModule = DiscordVoiceModule.shared

    var body: some View {
        let baseColor = Color(hexString: preferences.bgBaseHex)
        let tintColor = Color(hexString: preferences.bgTintHex)
        let accentColor = Color(hexString: preferences.bgAccentHex)
        let pauseMediaForVC = preferences.bgVideoPaused || voiceModule.isCallActive

        GeometryReader { geo in
            ZStack(alignment: .top) {
                baseColor.ignoresSafeArea()

                if preferences.bgDisplayMode != .off {
                    let mediaView = ZStack {
                        if let videoURL = manager.activeVideoURL, preferences.bgDisplayMode != .ambient {
                            DiscordLoopingVideoView(
                                url: videoURL,
                                fitMode: preferences.bgFitMode,
                                speed: preferences.bgVideoSpeed,
                                isPaused: pauseMediaForVC
                            )
                        } else if let gifURL = manager.animatedGifURL, preferences.bgDisplayMode != .ambient {
                            if pauseMediaForVC, let firstFrame = manager.loadedImage {
                                Image(uiImage: firstFrame)
                                    .resizable()
                                    .aspectRatio(contentMode: preferences.bgFitMode == .contain ? .fit : .fill)
                            } else {
                                DiscordAnimatedGifView(url: gifURL, fitMode: preferences.bgFitMode)
                            }
                        } else if let img = manager.loadedImage, preferences.bgDisplayMode != .ambient {
                            Image(uiImage: img)
                                .resizable()
                                .aspectRatio(contentMode: preferences.bgFitMode == .contain ? .fit : .fill)
                        } else {
                            // Aura Pro dynamic multi-stop studio gradient
                            LinearGradient(
                                colors: [
                                    accentColor.opacity(0.62),
                                    tintColor.opacity(0.45),
                                    baseColor
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            RadialGradient(
                                colors: [accentColor.opacity(0.55), .clear],
                                center: .topTrailing,
                                startRadius: 10,
                                endRadius: max(geo.size.width, geo.size.height) * 0.72
                            )
                        }
                    }
                    .frame(
                        width: geo.size.width,
                        height: preferences.bgDisplayMode == .banner
                            ? min(geo.size.height, CGFloat(preferences.bgBannerHeight) + geo.safeAreaInsets.top)
                            : geo.size.height
                    )
                    .scaleEffect(preferences.bgZoom)
                    .offset(
                        x: CGFloat(preferences.bgOffsetX) * geo.size.width * 0.35,
                        y: CGFloat(preferences.bgOffsetY) * geo.size.height * 0.35
                    )
                    .clipped()
                    .brightness(preferences.bgBrightness - 1.0)
                    .contrast(preferences.bgContrast)
                    .saturation(preferences.bgSaturation)
                    .hueRotation(.degrees(preferences.bgHueDegrees))
                    .blur(radius: preferences.bgBlur)
                    .opacity(preferences.bgOpacity)
                    .overlay(tintColor.opacity(preferences.bgTintOpacity))
                    .overlay(
                        RadialGradient(
                            colors: [.clear, Color.black.opacity(preferences.bgVignette * 0.85)],
                            center: .center,
                            startRadius: geo.size.width * 0.25,
                            endRadius: max(geo.size.width, geo.size.height) * 0.75
                        )
                    )
                    .mask(
                        Group {
                            if preferences.bgDisplayMode == .banner {
                                LinearGradient(
                                    stops: [
                                        .init(color: .white, location: 0.0),
                                        .init(color: .white, location: 0.65),
                                        .init(color: .clear, location: 1.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            } else {
                                Color.white
                            }
                        }
                    )

                    mediaView
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
