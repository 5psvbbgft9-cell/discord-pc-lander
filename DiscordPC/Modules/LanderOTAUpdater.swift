import Combine
import CryptoKit
import Foundation
import WebKit

/// Native Over-The-Air (OTA) Hot-Update Engine for Discord PC by lander.
/// Updates `lander_hook.js`, `ota_patch.js`, and `ota_patch.css` directly from GitHub
/// (or from local iOS Files) WITHOUT reinstalling the `.ipa`.
/// Features:
/// - SHA-256 verification via Apple CryptoKit before any file touches disk.
/// - Atomic staging so a partial/failed download never corrupts the active bundle.
/// - Semver `minNativeVersion` guard + `latestNativeVersion` IPA release notice.
/// - Anti-brick auto-rollback if WebKit WebContent crashes twice within 25s of an OTA apply.
@MainActor
final class LanderOTAUpdater: ObservableObject {
    static let shared = LanderOTAUpdater()

    static let defaultManifestURLString = "https://raw.githubusercontent.com/5psvbbgft9-cell/discord-pc-lander-ota/main/manifest.json"
    static let defaultIPAReleaseURLString = "https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/download/latest/DiscordPC-Lander.ipa"

    struct OTAManifest: Codable {
        struct FileEntry: Codable {
            let url: String
            let sha256: String?
            let minBytes: Int?
            let optional: Bool?
        }
        struct FilesMap: Codable {
            let hook: FileEntry?
            let patchJs: FileEntry?
            let patchCss: FileEntry?
        }

        let schema: Int?
        let otaVersion: String
        let minNativeVersion: String?
        let latestNativeVersion: String?
        let ipaDownloadUrl: String?
        let changelog: String?
        let updatedAt: String?
        let files: FilesMap?
    }

    enum OTAError: LocalizedError {
        case invalidManifestURL
        case badHTTPStatus(String, Int)
        case invalidManifestJSON
        case nativeIPAOutdated(required: String, current: String)
        case sha256Mismatch(file: String)
        case payloadTooSmall(file: String, got: Int, min: Int)
        case invalidLocalScript

        var errorDescription: String? {
            switch self {
            case .invalidManifestURL:
                return "URL de manifiesto OTA inválida."
            case .badHTTPStatus(let name, let code):
                return "Error HTTP \(code) descargando \(name)."
            case .invalidManifestJSON:
                return "El manifest.json OTA no es válido."
            case .nativeIPAOutdated(let required, let current):
                return "Esta actualización requiere IPA v\(required) (tienes v\(current))."
            case .sha256Mismatch(let file):
                return "Fallo de verificación SHA-256 en \(file). Actualización cancelada."
            case .payloadTooSmall(let file, let got, let min):
                return "\(file) incompleto (\(got) bytes, mínimo \(min))."
            case .invalidLocalScript:
                return "El archivo .js seleccionado está vacío o no es un Hook válido."
            }
        }
    }

    private enum DefaultsKey {
        static let activeVersion = "lander_ota_active_version"
        static let activeSource = "lander_ota_active_source"
        static let activeChangelog = "lander_ota_active_changelog"
        static let activeShaShort = "lander_ota_active_sha_short"
        static let lastCheckTimestamp = "lander_ota_last_check_ts"
        static let appliedAtTimestamp = "lander_ota_applied_at_ts"
        static let crashCounter = "lander_ota_crash_counter"
        static let autoCheckEnabled = "lander_ota_auto_check_enabled"
        static let customManifestURL = "lander_ota_custom_manifest_url"
    }

    // MARK: - Published UI State

    @Published private(set) var isChecking: Bool = false
    @Published private(set) var activeOTAVersion: String = ""
    @Published private(set) var activeSourceLabel: String = "Integrado (IPA)"
    @Published private(set) var activeChangelog: String = ""
    @Published private(set) var activeShaShort: String = ""
    @Published private(set) var hasOTAOverride: Bool = false
    @Published private(set) var hasPatchJS: Bool = false
    @Published private(set) var hasPatchCSS: Bool = false
    @Published private(set) var pendingReloadAfterSilentOTA: Bool = false
    @Published private(set) var pendingReloadVersion: String = ""
    @Published private(set) var nativeIPAUpdateAvailable: Bool = false
    @Published private(set) var latestNativeVersion: String = ""
    @Published private(set) var ipaDownloadURLString: String = LanderOTAUpdater.defaultIPAReleaseURLString
    @Published private(set) var lastStatusMessage: String = ""
    @Published private(set) var lastStatusIsError: Bool = false
    @Published private(set) var otaRevision: Int = 0

    @Published var autoCheckEnabled: Bool {
        didSet {
            UserDefaults.standard.set(autoCheckEnabled, forKey: DefaultsKey.autoCheckEnabled)
        }
    }

    @Published var customManifestURL: String {
        didSet {
            UserDefaults.standard.set(customManifestURL.trimmingCharacters(in: .whitespacesAndNewlines), forKey: DefaultsKey.customManifestURL)
        }
    }

    // MARK: - Paths

    private var otaDirURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("LanderOTA", isDirectory: true)
    }

    private var otaHookURL: URL { otaDirURL.appendingPathComponent("lander_hook.js") }
    private var otaPatchJSURL: URL { otaDirURL.appendingPathComponent("ota_patch.js") }
    private var otaPatchCSSURL: URL { otaDirURL.appendingPathComponent("ota_patch.css") }

    var currentNativeVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "10.38.0"
    }

    var effectiveManifestURLString: String {
        let trimmed = customManifestURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultManifestURLString : trimmed
    }

    private init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: DefaultsKey.autoCheckEnabled) == nil {
            self.autoCheckEnabled = true
        } else {
            self.autoCheckEnabled = defaults.bool(forKey: DefaultsKey.autoCheckEnabled)
        }
        self.customManifestURL = defaults.string(forKey: DefaultsKey.customManifestURL) ?? ""
        refreshLocalState()
    }

    // MARK: - Local State & Payload Loading

    func refreshLocalState() {
        let fm = FileManager.default
        let hookExists = fm.fileExists(atPath: otaHookURL.path)
            && ((try? fm.attributesOfItem(atPath: otaHookURL.path)[.size] as? NSNumber)?.intValue ?? 0) > 10_000
        let patchJSExists = fm.fileExists(atPath: otaPatchJSURL.path)
            && ((try? fm.attributesOfItem(atPath: otaPatchJSURL.path)[.size] as? NSNumber)?.intValue ?? 0) > 8
        let patchCSSExists = fm.fileExists(atPath: otaPatchCSSURL.path)
            && ((try? fm.attributesOfItem(atPath: otaPatchCSSURL.path)[.size] as? NSNumber)?.intValue ?? 0) > 4

        hasOTAOverride = hookExists || patchJSExists || patchCSSExists
        hasPatchJS = patchJSExists
        hasPatchCSS = patchCSSExists

        let defaults = UserDefaults.standard
        if hasOTAOverride {
            activeOTAVersion = defaults.string(forKey: DefaultsKey.activeVersion) ?? currentNativeVersion
            activeSourceLabel = defaults.string(forKey: DefaultsKey.activeSource) ?? "OTA (GitHub)"
            activeChangelog = defaults.string(forKey: DefaultsKey.activeChangelog) ?? ""
            activeShaShort = defaults.string(forKey: DefaultsKey.activeShaShort) ?? ""
        } else {
            activeOTAVersion = currentNativeVersion
            activeSourceLabel = "Integrado (IPA)"
            activeChangelog = ""
            activeShaShort = ""
        }
    }

    /// Returns the active `lander_hook.js` contents: OTA override if installed & valid, otherwise bundled in IPA.
    func activeHookJavaScript() -> String? {
        autoreleasepool {
            let fm = FileManager.default
            if fm.fileExists(atPath: otaHookURL.path),
               let otaJS = try? String(contentsOf: otaHookURL, encoding: .utf8),
               otaJS.utf8.count > 10_000 {
                return otaJS
            }
            guard let bundledURL = Bundle.main.url(forResource: "lander_hook", withExtension: "js", subdirectory: "Hook"),
                  let bundledJS = try? String(contentsOf: bundledURL, encoding: .utf8),
                  bundledJS.utf8.count > 10_000 else {
                return nil
            }
            return bundledJS
        }
    }

    /// Returns optional OTA hot-patch `WKUserScript`s (JS + CSS) injected at `.atDocumentStart` on Discord Web.
    func otaPatchUserScripts() -> [WKUserScript] {
        var scripts: [WKUserScript] = []
        let fm = FileManager.default
        let verEscaped = jsonStringLiteral(activeOTAVersion)
        let srcEscaped = jsonStringLiteral(activeSourceLabel)

        let metaScript = """
        window.__landerOTAInfo = {
            nativeVersion: \(jsonStringLiteral(currentNativeVersion)),
            otaVersion: \(verEscaped),
            source: \(srcEscaped),
            overrideActive: \(hasOTAOverride ? "true" : "false")
        };
        """
        scripts.append(WKUserScript(source: metaScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))

        if fm.fileExists(atPath: otaPatchCSSURL.path),
           let cssRaw = try? String(contentsOf: otaPatchCSSURL, encoding: .utf8),
           !cssRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let encodedCSS = jsonStringLiteral(cssRaw)
            let cssInjector = """
            (() => {
                "use strict";
                const h = (window.location && window.location.hostname || "").toLowerCase();
                if (!(h === "discord.com" || h.endsWith(".discord.com") || h === "discordapp.com" || h.endsWith(".discordapp.com"))) return;
                const cssText = \(encodedCSS);
                function applyOTACss() {
                    let el = document.getElementById("lander-ota-patch-css");
                    if (!el) {
                        el = document.createElement("style");
                        el.id = "lander-ota-patch-css";
                        (document.head || document.documentElement).appendChild(el);
                    }
                    if (el.textContent !== cssText) el.textContent = cssText;
                }
                applyOTACss();
                if (document.readyState === "loading") {
                    document.addEventListener("DOMContentLoaded", applyOTACss, { once: true });
                }
            })();
            """
            scripts.append(WKUserScript(source: cssInjector, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        if fm.fileExists(atPath: otaPatchJSURL.path),
           let patchJS = try? String(contentsOf: otaPatchJSURL, encoding: .utf8),
           !patchJS.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let guardedPatch = """
            if ((function() {
                var h = (window.location && window.location.hostname || "").toLowerCase();
                var isDiscord = h === "discord.com" || h.endsWith(".discord.com") || h === "discordapp.com" || h.endsWith(".discordapp.com");
                if (!isDiscord || window.__landerOTAPatchLoaded) return false;
                window.__landerOTAPatchLoaded = true;
                return true;
            })()) {
                try {
            \(patchJS)
                } catch (err) {
                    console.error("[DiscordPC OTA] ota_patch.js error:", err);
                }
            }
            """
            scripts.append(WKUserScript(source: guardedPatch, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        return scripts
    }

    // MARK: - Launch Auto-Check

    func scheduleSilentAutoCheckOnLaunch() {
        guard autoCheckEnabled else { return }
        Task { @MainActor [weak self] in
            // Wait 2.5s so Discord /app gets 100% network priority at cold boot
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard let self, self.autoCheckEnabled, !self.isChecking else { return }
            _ = try? await self.checkAndApplyOTA(silent: true, forceRedownload: false)
        }
    }

    // MARK: - Remote OTA Fetch + CryptoKit SHA-256 Verification

    @discardableResult
    func checkAndApplyOTA(silent: Bool = false, forceRedownload: Bool = false) async throws -> String {
        guard !isChecking else { return "Ya hay una verificación en curso..." }
        isChecking = true
        defer { isChecking = false }

        do {
            guard let manifestURL = makeCacheBustedURL(from: effectiveManifestURLString) else {
                throw OTAError.invalidManifestURL
            }
            var req = URLRequest(url: manifestURL)
            req.timeoutInterval = 18
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

            let (manifestData, manifestResp) = try await URLSession.shared.data(for: req)
            let statusCode = (manifestResp as? HTTPURLResponse)?.statusCode ?? 0
            guard (200...299).contains(statusCode) else {
                throw OTAError.badHTTPStatus("manifest.json", statusCode)
            }

            let manifest: OTAManifest
            do {
                manifest = try JSONDecoder().decode(OTAManifest.self, from: manifestData)
            } catch {
                throw OTAError.invalidManifestJSON
            }

            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: DefaultsKey.lastCheckTimestamp)

            // Track native IPA updates separately
            if let latestNative = manifest.latestNativeVersion, !latestNative.isEmpty {
                latestNativeVersion = latestNative
                nativeIPAUpdateAvailable = Self.compareSemver(latestNative, currentNativeVersion) > 0
            } else {
                nativeIPAUpdateAvailable = false
            }
            if let ipaURL = manifest.ipaDownloadUrl, !ipaURL.isEmpty {
                ipaDownloadURLString = ipaURL
            }

            // Guard minimum required native IPA version
            if let minNative = manifest.minNativeVersion, !minNative.isEmpty,
               Self.compareSemver(minNative, currentNativeVersion) > 0 {
                nativeIPAUpdateAvailable = true
                throw OTAError.nativeIPAOutdated(required: minNative, current: currentNativeVersion)
            }

            // Skip download if already up-to-date and not forcing re-download
            let alreadyInstalledVersion = hasOTAOverride ? activeOTAVersion : currentNativeVersion
            if !forceRedownload && Self.compareSemver(manifest.otaVersion, alreadyInstalledVersion) <= 0 {
                let msg = nativeIPAUpdateAvailable
                    ? "Hook OTA v\(alreadyInstalledVersion) al día · Hay nueva IPA nativa v\(latestNativeVersion)."
                    : "Ya tienes la última versión (v\(alreadyInstalledVersion))."
                if !silent {
                    lastStatusMessage = msg
                    lastStatusIsError = false
                }
                return msg
            }

            // Stage downloads in memory & verify SHA-256 BEFORE touching disk
            var stagedHook: Data? = nil
            var stagedPatchJS: Data? = nil
            var stagedPatchCSS: Data? = nil
            var primaryShaShort = ""

            if let hookEntry = manifest.files?.hook {
                let data = try await fetchAndVerify(entry: hookEntry, name: "lander_hook.js", defaultMinBytes: 10_000)
                stagedHook = data
                primaryShaShort = String(Self.sha256Hex(of: data).prefix(8))
            }
            if let patchJSEntry = manifest.files?.patchJs {
                do {
                    let data = try await fetchAndVerify(entry: patchJSEntry, name: "ota_patch.js", defaultMinBytes: 0)
                    stagedPatchJS = data
                    if primaryShaShort.isEmpty { primaryShaShort = String(Self.sha256Hex(of: data).prefix(8)) }
                } catch {
                    if patchJSEntry.optional != true { throw error }
                }
            }
            if let patchCSSEntry = manifest.files?.patchCss {
                do {
                    let data = try await fetchAndVerify(entry: patchCSSEntry, name: "ota_patch.css", defaultMinBytes: 0)
                    stagedPatchCSS = data
                    if primaryShaShort.isEmpty { primaryShaShort = String(Self.sha256Hex(of: data).prefix(8)) }
                } catch {
                    if patchCSSEntry.optional != true { throw error }
                }
            }

            // Commit atomically to Application Support/LanderOTA/
            let fm = FileManager.default
            try fm.createDirectory(at: otaDirURL, withIntermediateDirectories: true)

            if let hookData = stagedHook {
                try hookData.write(to: otaHookURL, options: .atomic)
            }
            if let jsData = stagedPatchJS {
                if jsData.isEmpty {
                    try? fm.removeItem(at: otaPatchJSURL)
                } else {
                    try jsData.write(to: otaPatchJSURL, options: .atomic)
                }
            } else if manifest.files?.patchJs == nil {
                try? fm.removeItem(at: otaPatchJSURL)
            }
            if let cssData = stagedPatchCSS {
                if cssData.isEmpty {
                    try? fm.removeItem(at: otaPatchCSSURL)
                } else {
                    try cssData.write(to: otaPatchCSSURL, options: .atomic)
                }
            } else if manifest.files?.patchCss == nil {
                try? fm.removeItem(at: otaPatchCSSURL)
            }

            let defaults = UserDefaults.standard
            defaults.set(manifest.otaVersion, forKey: DefaultsKey.activeVersion)
            defaults.set("OTA (GitHub)", forKey: DefaultsKey.activeSource)
            defaults.set(manifest.changelog ?? "", forKey: DefaultsKey.activeChangelog)
            defaults.set(primaryShaShort, forKey: DefaultsKey.activeShaShort)
            defaults.set(Date().timeIntervalSince1970, forKey: DefaultsKey.appliedAtTimestamp)
            defaults.set(0, forKey: DefaultsKey.crashCounter)

            refreshLocalState()

            let summary = "Actualizado en caliente a v\(manifest.otaVersion) (SHA-256 \(primaryShaShort))."
            lastStatusMessage = summary
            lastStatusIsError = false

            if silent {
                pendingReloadAfterSilentOTA = true
                pendingReloadVersion = manifest.otaVersion
            } else {
                pendingReloadAfterSilentOTA = false
                otaRevision += 1
            }

            return summary
        } catch {
            if !silent {
                lastStatusMessage = error.localizedDescription
                lastStatusIsError = true
            }
            throw error
        }
    }

    /// Applies a pending silent OTA update immediately by bumping `otaRevision`.
    func applyPendingSilentUpdateNow() {
        pendingReloadAfterSilentOTA = false
        pendingReloadVersion = ""
        otaRevision += 1
    }

    // MARK: - Local File Import (.js from iOS Files App)

    func importLocalHookJS(from sourceURL: URL) throws -> String {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }
        let data = try Data(contentsOf: sourceURL)
        guard data.count > 10_000,
              let text = String(data: data, encoding: .utf8),
              text.contains("function") || text.contains("=>") else {
            throw OTAError.invalidLocalScript
        }

        let fm = FileManager.default
        try fm.createDirectory(at: otaDirURL, withIntermediateDirectories: true)
        try data.write(to: otaHookURL, options: .atomic)

        let shaShort = String(Self.sha256Hex(of: data).prefix(8))
        let fileName = sourceURL.lastPathComponent
        let defaults = UserDefaults.standard
        defaults.set("\(currentNativeVersion)-local", forKey: DefaultsKey.activeVersion)
        defaults.set("Local (\(fileName))", forKey: DefaultsKey.activeSource)
        defaults.set("Importado manualmente desde Archivos (\(data.count / 1024) KB).", forKey: DefaultsKey.activeChangelog)
        defaults.set(shaShort, forKey: DefaultsKey.activeShaShort)
        defaults.set(Date().timeIntervalSince1970, forKey: DefaultsKey.appliedAtTimestamp)
        defaults.set(0, forKey: DefaultsKey.crashCounter)

        refreshLocalState()
        pendingReloadAfterSilentOTA = false
        otaRevision += 1

        let msg = "Hook importado (\(fileName) · \(data.count / 1024) KB · SHA \(shaShort))."
        lastStatusMessage = msg
        lastStatusIsError = false
        return msg
    }

    // MARK: - Restore Bundled Factory Version & Anti-Brick Auto-Rollback

    func restoreFactoryBundled(reason: String? = nil) {
        let fm = FileManager.default
        try? fm.removeItem(at: otaHookURL)
        try? fm.removeItem(at: otaPatchJSURL)
        try? fm.removeItem(at: otaPatchCSSURL)

        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: DefaultsKey.activeVersion)
        defaults.removeObject(forKey: DefaultsKey.activeSource)
        defaults.removeObject(forKey: DefaultsKey.activeChangelog)
        defaults.removeObject(forKey: DefaultsKey.activeShaShort)
        defaults.removeObject(forKey: DefaultsKey.appliedAtTimestamp)
        defaults.set(0, forKey: DefaultsKey.crashCounter)

        refreshLocalState()
        pendingReloadAfterSilentOTA = false
        pendingReloadVersion = ""
        otaRevision += 1

        lastStatusMessage = reason ?? "Restaurado al Hook integrado de fábrica (v\(currentNativeVersion))."
        lastStatusIsError = (reason != nil)
    }

    /// Called by WebViews on `webViewWebContentProcessDidTerminate`.
    /// If 2 crashes happen within 25 seconds of applying an OTA update, automatically rolls back to bundled factory files.
    func recordWebProcessCrash() {
        guard hasOTAOverride else { return }
        let defaults = UserDefaults.standard
        let appliedAt = defaults.double(forKey: DefaultsKey.appliedAtTimestamp)
        guard appliedAt > 0 else { return }
        let elapsed = Date().timeIntervalSince1970 - appliedAt
        guard elapsed >= 0 && elapsed <= 25.0 else { return }

        let nextCount = defaults.integer(forKey: DefaultsKey.crashCounter) + 1
        defaults.set(nextCount, forKey: DefaultsKey.crashCounter)
        if nextCount >= 2 {
            restoreFactoryBundled(reason: "Auto-Rollback: se detectaron 2 reinicios tras OTA; se restauró la versión de fábrica.")
        }
    }

    // MARK: - Helpers

    private func fetchAndVerify(entry: OTAManifest.FileEntry, name: String, defaultMinBytes: Int) async throws -> Data {
        guard let url = makeCacheBustedURL(from: entry.url) else {
            throw OTAError.invalidManifestURL
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 30
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(code) else {
            throw OTAError.badHTTPStatus(name, code)
        }

        let requiredMin = entry.minBytes ?? defaultMinBytes
        if data.count < requiredMin {
            throw OTAError.payloadTooSmall(file: name, got: data.count, min: requiredMin)
        }

        if let expected = entry.sha256?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !expected.isEmpty {
            let actual = Self.sha256Hex(of: data)
            guard actual == expected else {
                throw OTAError.sha256Mismatch(file: name)
            }
        }
        return data
    }

    private func makeCacheBustedURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var comps = URLComponents(string: trimmed),
              let scheme = comps.scheme?.lowercased(),
              (scheme == "https" || scheme == "http") else {
            return nil
        }
        var items = comps.queryItems ?? []
        items.append(URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970))))
        comps.queryItems = items
        return comps.url
    }

    nonisolated static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    nonisolated static func compareSemver(_ a: String, _ b: String) -> Int {
        func parts(_ s: String) -> [Int] {
            let clean = s.split(separator: "-").first.map(String.init) ?? s
            return clean.split(separator: ".").map { Int($0.trimmingCharacters(in: .whitespaces)) ?? 0 }
        }
        let pa = parts(a)
        let pb = parts(b)
        let n = max(pa.count, pb.count)
        for i in 0..<n {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va < vb ? -1 : 1 }
        }
        return 0
    }

    private func jsonStringLiteral(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let raw = String(data: data, encoding: .utf8),
              raw.count >= 2 else {
            return "\"\""
        }
        return String(raw.dropFirst().dropLast())
    }
}
