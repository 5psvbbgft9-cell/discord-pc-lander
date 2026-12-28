import Combine
import Foundation
import WebKit

final class DiscordUpdaterModule: ObservableObject {
    static let shared = DiscordUpdaterModule()

    struct BundleAssets {
        let js: String
        let css: String
        let sourceLabel: String
        let jsSizeKB: Int
        let cssSizeKB: Int
    }

    enum UpdateError: LocalizedError {
        case invalidHTTPStatus(Int, Int)
        case invalidBundleSignature

        var errorDescription: String? {
            switch self {
            case .invalidHTTPStatus(let jsCode, let cssCode):
                return "Respuesta HTTP inválida de GitHub (JS: \(jsCode), CSS: \(cssCode))."
            case .invalidBundleSignature:
                return "No se pudo verificar la firma oficial del paquete browser.js de Equicord."
            }
        }
    }

    @Published private(set) var commitSha: String = "bundle"
    @Published private(set) var sourceLabel: String = "Integrado"
    @Published private(set) var jsSizeKB: Int = 0
    @Published private(set) var cssSizeKB: Int = 0
    @Published private(set) var isUpdating: Bool = false
    @Published private(set) var revision: Int = 0

    private let jsRemoteURL = URL(string: "https://github.com/Equicord/Equicord/releases/latest/download/browser.js")!
    private let cssRemoteURL = URL(string: "https://github.com/Equicord/Equicord/releases/latest/download/browser.css")!
    private let stateLock = NSLock()
    private var cachedStatusSummary: String = "Verificando..."
    private var cacheGeneration: Int = 0
    private var cachedAssetsLoaded: Bool = false
    private var cachedAssets: BundleAssets?
    @MainActor private var cachedScriptsGeneration: Int = -1
    @MainActor private var cachedInjectionScripts: [WKUserScript]?

    private var cachedDirURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("Equicord", isDirectory: true)
    }

    private var cachedJsURL: URL { cachedDirURL.appendingPathComponent("browser.js") }
    private var cachedCssURL: URL { cachedDirURL.appendingPathComponent("browser.css") }

    private init() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.refreshMetadata(incrementRevision: false)
        }
    }

    func prewarmAssetsInBackground() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            _ = self?.loadAssets()
        }
    }

    @MainActor
    func releaseTransientMemory() {
        cachedInjectionScripts = nil
        cachedScriptsGeneration = -1
        stateLock.lock()
        cachedAssets = nil
        cachedAssetsLoaded = false
        stateLock.unlock()
    }

    var statusSummary: String {
        stateLock.lock()
        defer { stateLock.unlock() }
        return cachedStatusSummary
    }

    @MainActor
    func registerModule() {
        let summary = statusSummary
        DiscordModuleRegistry.shared.register(
            DiscordModuleInfo(
                id: "discord_updater",
                displayName: "Discord Updater & Equicord OTA",
                windowsBinary: "discord_updater.node",
                iosFramework: "URLSession + URLCache + WKUserScript",
                version: "1.0.9256",
                status: isUpdating ? .active : .standby,
                detail: summary
            )
        )
    }

    private func currentCacheGeneration() -> Int {
        stateLock.lock()
        defer { stateLock.unlock() }
        return cacheGeneration
    }

    private func invalidateCache() {
        stateLock.lock()
        cacheGeneration &+= 1
        cachedAssetsLoaded = false
        cachedAssets = nil
        stateLock.unlock()
    }

    func loadAssets() -> BundleAssets? {
        stateLock.lock()
        if cachedAssetsLoaded {
            let existing = cachedAssets
            stateLock.unlock()
            return existing
        }
        let expectedGeneration = cacheGeneration
        stateLock.unlock()

        let loaded = loadAssetsFromDisk()

        stateLock.lock()
        if cacheGeneration == expectedGeneration {
            cachedAssets = loaded
            cachedAssetsLoaded = true
        }
        stateLock.unlock()
        return loaded
    }

    private func loadAssetsFromDisk() -> BundleAssets? {
        let fm = FileManager.default
        if fm.fileExists(atPath: cachedJsURL.path),
           let js = try? String(contentsOf: cachedJsURL, encoding: .utf8),
           js.utf8.count > 100_000 {
            let css = (try? String(contentsOf: cachedCssURL, encoding: .utf8)) ?? ""
            return BundleAssets(
                js: js,
                css: css,
                sourceLabel: "Actualizado (GitHub)",
                jsSizeKB: max(1, js.utf8.count / 1024),
                cssSizeKB: css.utf8.count / 1024
            )
        }

        guard let bundledJsURL = Bundle.main.url(forResource: "browser", withExtension: "js", subdirectory: "Equicord"),
              let js = try? String(contentsOf: bundledJsURL, encoding: .utf8),
              js.utf8.count > 100_000 else {
            return nil
        }

        let bundledCssURL = Bundle.main.url(forResource: "browser", withExtension: "css", subdirectory: "Equicord")
        let css = bundledCssURL.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        return BundleAssets(
            js: js,
            css: css,
            sourceLabel: "Integrado",
            jsSizeKB: max(1, js.utf8.count / 1024),
            cssSizeKB: css.utf8.count / 1024
        )
    }

    @MainActor
    func injectionUserScripts() -> [WKUserScript] {
        let expectedGeneration = currentCacheGeneration()
        if cachedScriptsGeneration == expectedGeneration, let existing = cachedInjectionScripts {
            return existing
        }

        guard let assets = loadAssets() else {
            return []
        }

        var scripts: [WKUserScript] = []

        if !assets.css.isEmpty {
            let encodedCSS = jsonEncodedString(assets.css)
            let cssInjector = """
            (() => {
                "use strict";
                const h = (window.location && window.location.hostname || "").toLowerCase();
                const isDiscord =
                    h === "discord.com" ||
                    h.endsWith(".discord.com") ||
                    h === "discordapp.com" ||
                    h.endsWith(".discordapp.com");
                if (!isDiscord) return;

                const cssText = \(encodedCSS);
                function ensureStyle() {
                    if (document.getElementById("equicord-browser-css")) return;
                    const parent = document.head || document.documentElement;
                    if (!parent) return;
                    const style = document.createElement("style");
                    style.id = "equicord-browser-css";
                    style.textContent = cssText;
                    parent.appendChild(style);
                }

                ensureStyle();
                if (document.readyState === "loading") {
                    document.addEventListener("DOMContentLoaded", ensureStyle, { once: true });
                }
            })();
            """
            scripts.append(WKUserScript(source: cssInjector, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        // Top-level host guard (not an IIFE around assets.js) so top-level `var Vencord` hoists to `window`.
        let guardedJS = """
        if ((function() {
            var h = (window.location && window.location.hostname || "").toLowerCase();
            var isDiscord =
                h === "discord.com" ||
                h.endsWith(".discord.com") ||
                h === "discordapp.com" ||
                h.endsWith(".discordapp.com");
            if (!isDiscord || window.__landerEquicordLoaded) return false;
            window.__landerEquicordLoaded = true;
            return true;
        })()) {
            try {
        \(assets.js)
                if (typeof Vencord !== "undefined" && !window.Vencord) {
                    window.Vencord = Vencord;
                }
            } catch (err) {
                console.error("[DiscordPC] Equicord bootstrap error:", err);
            }
        }
        """
        scripts.append(WKUserScript(source: guardedJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        if currentCacheGeneration() == expectedGeneration {
            cachedInjectionScripts = scripts
            cachedScriptsGeneration = expectedGeneration
        }

        // Release raw multi-MB JS/CSS strings immediately after WKUserScript takes ownership to save ~15 MB RAM.
        stateLock.lock()
        if cacheGeneration == expectedGeneration {
            cachedAssets = nil
            cachedAssetsLoaded = false
        }
        stateLock.unlock()

        return scripts
    }

    @MainActor
    func hookUserScript(streamHiddenInitially: Bool, userVisibleInitially: Bool, engineOnly: Bool = false) -> WKUserScript? {
        guard let rawJS = LanderOTAUpdater.shared.activeHookJavaScript(),
              rawJS.utf8.count > 10_000 else {
            return nil
        }

        let streamFlag = streamHiddenInitially ? "true" : "false"
        let visibleFlag = userVisibleInitially ? "true" : "false"
        let engineFlag = engineOnly ? "true" : "false"

        let guardedHook = """
        if ((function() {
            var h = (window.location && window.location.hostname || "").toLowerCase();
            var isDiscord =
                h === "discord.com" ||
                h.endsWith(".discord.com") ||
                h === "discordapp.com" ||
                h.endsWith(".discordapp.com");
            if (!isDiscord || window.__landerHookBootstrapped) return false;
            window.__landerHookBootstrapped = true;
            window.__landerHookEngineOnly = \(engineFlag);
            window.__landerHookStreamHidden = \(streamFlag);
            window.__landerHookUserVisible = \(visibleFlag);
            return true;
        })()) {
            try {
        \(rawJS)
            } catch (err) {
                console.error("[DiscordPC] Audio Hook bootstrap error:", err);
            }
        }
        """

        return WKUserScript(
            source: guardedHook,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
    }

    @MainActor
    func stealthHookUIUserScript() -> WKUserScript? {
        guard let rawJS = LanderOTAUpdater.shared.activeHookJavaScript(),
              rawJS.utf8.count > 10_000 else {
            return nil
        }
        let guardedStealthUI = """
        if (!window.__landerStealthUIBootstrapped) {
            window.__landerStealthUIBootstrapped = true;
            window.__landerHookUIMode = "stealth-ui";
            window.__landerHookStreamHidden = false;
            window.__landerHookUserVisible = true;
            try {
        \(rawJS)
            } catch (err) {
                console.error("[DiscordPC] Stealth Hook UI bootstrap error:", err);
            }
        }
        """
        return WKUserScript(
            source: guardedStealthUI,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
    }

    /// Extracts an optional DC #2 (Clean Multi) OTA block delimited by
    /// /*__LANDER_DC2_OTA_START__*/ ... /*__LANDER_DC2_OTA_END__*/
    /// from the encrypted RAM-only Lander Guard payload so BOTH DC #1 and DC #2
    /// can be updated via 1-click OTA without ever reinstalling another IPA.
    @MainActor
    func cleanMultiOTAScript() -> WKUserScript? {
        guard let rawJS = LanderOTAUpdater.shared.activeHookJavaScript(),
              !rawJS.isEmpty else {
            return nil
        }
        let startMarker = "/*__LANDER_DC2_OTA_START__*/"
        let endMarker = "/*__LANDER_DC2_OTA_END__*/"
        guard let startRange = rawJS.range(of: startMarker),
              let endRange = rawJS.range(of: endMarker, range: startRange.upperBound..<rawJS.endIndex) else {
            return nil
        }
        let body = rawJS[startRange.upperBound..<endRange.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else {
            return nil
        }
        let wrapped = """
        if ((function() {
            var h = (window.location && window.location.hostname || "").toLowerCase();
            var isDiscord =
                h === "discord.com" ||
                h.endsWith(".discord.com") ||
                h === "discordapp.com" ||
                h.endsWith(".discordapp.com");
            if (!isDiscord || window.__landerDC2OTABootstrapped) return false;
            window.__landerDC2OTABootstrapped = true;
            return true;
        })()) {
            try {
        \(body)
            } catch (err) {
                console.error("[DiscordPC] DC2 OTA error:", err);
            }
        }
        """
        return WKUserScript(
            source: wrapped,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        )
    }

    func updateEquicordFromGitHub() async throws -> String {
        await MainActor.run {
            self.isUpdating = true
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_updater",
                status: .active,
                detail: "Descargando Equicord desde GitHub..."
            )
        }
        defer {
            let finalSummary = self.statusSummary
            Task { @MainActor in
                self.isUpdating = false
                DiscordModuleRegistry.shared.updateStatus(
                    id: "discord_updater",
                    status: .standby,
                    detail: finalSummary
                )
            }
        }

        var jsReq = URLRequest(url: jsRemoteURL)
        jsReq.timeoutInterval = 35
        jsReq.cachePolicy = .reloadIgnoringLocalCacheData

        var cssReq = URLRequest(url: cssRemoteURL)
        cssReq.timeoutInterval = 25
        cssReq.cachePolicy = .reloadIgnoringLocalCacheData

        async let jsFetch = URLSession.shared.data(for: jsReq)
        async let cssFetch = URLSession.shared.data(for: cssReq)
        let ((jsData, jsResp), (cssData, cssResp)) = try await (jsFetch, cssFetch)

        let jsStatus = (jsResp as? HTTPURLResponse)?.statusCode ?? 0
        let cssStatus = (cssResp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(jsStatus), (200...299).contains(cssStatus) else {
            throw UpdateError.invalidHTTPStatus(jsStatus, cssStatus)
        }

        guard let verification = DiscordRustBridge.shared.verifyEquicordBundle(jsData: jsData, cssData: cssData),
              verification.valid else {
            throw UpdateError.invalidBundleSignature
        }

        try FileManager.default.createDirectory(at: cachedDirURL, withIntermediateDirectories: true)
        try jsData.write(to: cachedJsURL, options: .atomic)
        try cssData.write(to: cachedCssURL, options: .atomic)

        invalidateCache()
        let (sha, jsKB, cssKB) = refreshMetadata(incrementRevision: true)
        return "Equicord \(sha) verificado por Rust (SHA256 \(verification.sha256Short)) · \(jsKB) KB JS, \(cssKB) KB CSS."
    }

    func resetEquicordToBundled() {
        let fm = FileManager.default
        try? fm.removeItem(at: cachedJsURL)
        try? fm.removeItem(at: cachedCssURL)
        invalidateCache()
        refreshMetadata(incrementRevision: true)
    }

    func diskCacheSummary() -> String {
        let diskBytes = Int64(URLCache.shared.currentDiskUsage)
        let memBytes = Int64(URLCache.shared.currentMemoryUsage)
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        let diskStr = formatter.string(fromByteCount: diskBytes)
        let memStr = formatter.string(fromByteCount: memBytes)
        return "Disco: \(diskStr) · Memoria: \(memStr)"
    }

    func clearDiskCache() {
        URLCache.shared.removeAllCachedResponses()
        let downloadsDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiscordDownloads", isDirectory: true)
        try? FileManager.default.removeItem(at: downloadsDir)

        let summary = statusSummary
        Task { @MainActor in
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_updater",
                status: .standby,
                detail: "\(summary) · Caché limpia"
            )
        }
    }

    private func inspectAssetMetadataWithoutLoading() -> (sourceLabel: String, jsKB: Int, cssKB: Int, sha: String)? {
        let fm = FileManager.default
        let candidates: [(jsURL: URL?, cssURL: URL?, label: String)] = [
            (
                fm.fileExists(atPath: cachedJsURL.path) ? cachedJsURL : nil,
                fm.fileExists(atPath: cachedCssURL.path) ? cachedCssURL : nil,
                "Actualizado (GitHub)"
            ),
            (
                Bundle.main.url(forResource: "browser", withExtension: "js", subdirectory: "Equicord"),
                Bundle.main.url(forResource: "browser", withExtension: "css", subdirectory: "Equicord"),
                "Integrado"
            )
        ]

        for item in candidates {
            guard let jsURL = item.jsURL,
                  let jsAttrs = try? fm.attributesOfItem(atPath: jsURL.path),
                  let jsBytes = (jsAttrs[.size] as? NSNumber)?.intValue,
                  jsBytes > 100_000 else {
                continue
            }
            var cssBytes = 0
            if let cssURL = item.cssURL,
               let cssAttrs = try? fm.attributesOfItem(atPath: cssURL.path),
               let cSize = (cssAttrs[.size] as? NSNumber)?.intValue {
                cssBytes = cSize
            }
            var headerPrefix = ""
            if let fh = try? FileHandle(forReadingFrom: jsURL) {
                defer { try? fh.close() }
                if let headData = try? fh.read(upToCount: 256) {
                    headerPrefix = String(decoding: headData, as: UTF8.self)
                }
            }
            return (
                sourceLabel: item.label,
                jsKB: max(1, jsBytes / 1024),
                cssKB: cssBytes / 1024,
                sha: extractCommitSha(from: headerPrefix)
            )
        }
        return nil
    }

    @discardableResult
    private func refreshMetadata(incrementRevision: Bool) -> (sha: String, jsKB: Int, cssKB: Int) {
        let nextSource: String
        let nextJsKB: Int
        let nextCssKB: Int
        let nextSha: String
        let nextSummary: String

        if let meta = inspectAssetMetadataWithoutLoading() {
            nextSource = meta.sourceLabel
            nextJsKB = meta.jsKB
            nextCssKB = meta.cssKB
            nextSha = meta.sha
            nextSummary = "\(nextSource) (\(nextSha)) · \(nextJsKB) KB JS · \(nextCssKB) KB CSS"
        } else {
            nextSource = "No disponible"
            nextJsKB = 0
            nextCssKB = 0
            nextSha = "pendiente"
            nextSummary = "No disponible (usa Actualizar desde GitHub)"
        }

        stateLock.lock()
        cachedStatusSummary = nextSummary
        stateLock.unlock()

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.sourceLabel = nextSource
            self.jsSizeKB = nextJsKB
            self.cssSizeKB = nextCssKB
            self.commitSha = nextSha
            if incrementRevision {
                self.revision += 1
            }
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_updater",
                status: self.isUpdating ? .active : .standby,
                detail: nextSummary
            )
        }

        return (nextSha, nextJsKB, nextCssKB)
    }

    private func extractCommitSha(from js: String) -> String {
        let prefix = String(js.prefix(240))
        if let range = prefix.range(of: "// Equicord ") {
            let tail = prefix[range.upperBound...]
            let sha = tail.prefix { $0.isHexDigit }
            if !sha.isEmpty {
                return String(sha.prefix(10))
            }
        }
        return "oficial"
    }

    private func jsonEncodedString(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let raw = String(data: data, encoding: .utf8),
              raw.count >= 2 else {
            return "\"\""
        }
        return String(raw.dropFirst().dropLast())
    }
}
