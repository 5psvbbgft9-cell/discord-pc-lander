import Combine
import CryptoKit
import Foundation
import JavaScriptCore
import WebKit

/// Remote native runtime overrides delivered via `runtime_config.json` in OTA Pro v2.
/// All fields are optional: when nil or absent, Swift/Rust uses its exact factory defaults bit-for-bit.
struct OTARuntimeConfig: Codable, Sendable {
    let micBaseGain: Double?
    let micAgcGain: Double?
    let micPresenceBoost: Double?
    let micHighPassHz: Double?
    let micLimiterKnee: Double?
    let defaultBitrateKbps: Int?
    let featureFlags: [String: Bool]?
}

/// Thread-safe lock-protected store so CoreAudio render threads and nonisolated script builders
/// can read active OTA runtime config and validated script overrides with zero MainActor hops.
final class OTARuntimeConfigStore: @unchecked Sendable {
    static let shared = OTARuntimeConfigStore()

    private let lock = NSLock()
    private var config: OTARuntimeConfig?
    private var rawJSON: String = "{}"

    private init() {}

    func update(config: OTARuntimeConfig?, rawJSON: String) {
        lock.lock()
        self.config = config
        self.rawJSON = rawJSON.isEmpty ? "{}" : rawJSON
        lock.unlock()
    }

    func clear() {
        lock.lock()
        self.config = nil
        self.rawJSON = "{}"
        lock.unlock()
    }

    func currentConfig() -> OTARuntimeConfig? {
        lock.lock()
        defer { lock.unlock() }
        return config
    }

    func currentRawJSON() -> String {
        lock.lock()
        defer { lock.unlock() }
        return rawJSON
    }
}

/// Native Over-The-Air (OTA) Pro v2 Hot-Update Engine for Discord PC by lander.
/// Updates ALL JS/CSS/Config layers directly from GitHub (or local iOS Files) WITHOUT reinstalling `.ipa`:
/// - `identity_bootstrap.js` (Core WebRTC, Voice, Sensibilidad, Native Bridge, Audio Routing, Discord Store)
/// - `desktop_ux.js` (Desktop UX, Keyboard, Modals, Layout Helpers, Shortcuts)
/// - `clean_multi_bootstrap.js` (DC #2 Clean Multi engine)
/// - `stealth_meter.js` (Stealth Hook Real Meter, Shakaz UDP switcher & MP3 scrubber)
/// - `lander_hook.js` (Lander Guard AES-256 gated DSP Hook)
/// - `ota_patch.js` + `ota_patch.css` (Additional Discord Web JS/CSS hot-patches)
/// - `runtime_config.json` (Safe clamped remote tunables for native mic/audio engine & feature flags)
///
/// Safety guarantees:
/// - SHA-256 verification via Apple CryptoKit before any file touches disk.
/// - JavaScriptCore pre-commit syntax parse check (`new Function(src)`) — zero broken JS can ever land on disk.
/// - Atomic staging so a partial/failed download never corrupts the active bundle.
/// - Semver `minNativeVersion` guard + `latestNativeVersion` IPA release notice + universal AltStore/SideStore/Feather/ESign source URL.
/// - Anti-brick auto-rollback if WebKit WebContent crashes twice within 25s of an OTA apply.
@MainActor
final class LanderOTAUpdater: ObservableObject {
    static let shared = LanderOTAUpdater()

    static let defaultManifestURLString = "https://raw.githubusercontent.com/5psvbbgft9-cell/discord-pc-lander-ota/main/manifest.json"
    static let defaultIPAReleaseURLString = "https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/download/latest/DiscordPC-Lander.ipa"
    static let defaultIPASourceURLString = "https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/download/latest/source.json"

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
            let identityJs: FileEntry?
            let uxJs: FileEntry?
            let cleanMultiJs: FileEntry?
            let stealthMeterJs: FileEntry?
            let runtimeConfig: FileEntry?
        }

        let schema: Int?
        let otaVersion: String
        let minNativeVersion: String?
        let latestNativeVersion: String?
        let ipaDownloadUrl: String?
        let ipaSourceUrl: String?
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
        case invalidJavaScriptSyntax(file: String, detail: String)
        case invalidRuntimeConfigJSON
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
            case .invalidJavaScriptSyntax(let file, let detail):
                return "Error de sintaxis JS en \(file) (\(detail)). Cancelado sin tocar nada."
            case .invalidRuntimeConfigJSON:
                return "runtime_config.json inválido. Cancelado sin tocar nada."
            case .invalidLocalScript:
                return "El archivo .js seleccionado está vacío o tiene error de sintaxis."
            }
        }
    }

    private enum DefaultsKey {
        static let activeVersion = "lander_ota_active_version"
        static let activeSource = "lander_ota_active_source"
        static let activeChangelog = "lander_ota_active_changelog"
        static let activeShaShort = "lander_ota_active_sha_short"
        static let appliedAtTimestamp = "lander_ota_applied_at_ts"
        static let crashCounter = "lander_ota_crash_counter"
        static let autoCheckEnabled = "lander_ota_auto_check_enabled"
        static let customManifestURL = "lander_ota_custom_manifest_url"
        static let lastCheckTimestamp = "lander_ota_last_check_ts"
    }

    private enum FileName {
        static let hook = "lander_hook.js"
        static let patchJS = "ota_patch.js"
        static let patchCSS = "ota_patch.css"
        static let identityJS = "identity_bootstrap.js"
        static let uxJS = "desktop_ux.js"
        static let cleanMultiJS = "clean_multi_bootstrap.js"
        static let stealthMeterJS = "stealth_meter.js"
        static let runtimeConfig = "runtime_config.json"
    }

    @Published private(set) var activeOTAVersion: String = ""
    @Published private(set) var activeSourceLabel: String = "Integrado (IPA)"
    @Published private(set) var activeChangelog: String = ""
    @Published private(set) var activeShaShort: String = ""
    @Published private(set) var hasOTAOverride: Bool = false
    @Published private(set) var hasPatchJS: Bool = false
    @Published private(set) var hasPatchCSS: Bool = false
    @Published private(set) var activeModuleBadges: [String] = []
    @Published private(set) var isChecking: Bool = false
    @Published private(set) var pendingReloadAfterSilentOTA: Bool = false
    @Published private(set) var pendingReloadVersion: String = ""
    @Published private(set) var nativeIPAUpdateAvailable: Bool = false
    @Published private(set) var latestNativeVersion: String = ""
    @Published private(set) var ipaDownloadURLString: String = LanderOTAUpdater.defaultIPAReleaseURLString
    @Published private(set) var ipaSourceURLString: String = LanderOTAUpdater.defaultIPASourceURLString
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

    // MARK: - Paths (nonisolated so script builders & audio engine can read safely)

    nonisolated private static var sharedOTADirURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("LanderOTA", isDirectory: true)
    }

    private var otaDirURL: URL { Self.sharedOTADirURL }
    private var otaHookURL: URL { otaDirURL.appendingPathComponent(FileName.hook) }
    private var otaPatchJSURL: URL { otaDirURL.appendingPathComponent(FileName.patchJS) }
    private var otaPatchCSSURL: URL { otaDirURL.appendingPathComponent(FileName.patchCSS) }
    private var otaIdentityJSURL: URL { otaDirURL.appendingPathComponent(FileName.identityJS) }
    private var otaUXJSURL: URL { otaDirURL.appendingPathComponent(FileName.uxJS) }
    private var otaCleanMultiJSURL: URL { otaDirURL.appendingPathComponent(FileName.cleanMultiJS) }
    private var otaStealthMeterJSURL: URL { otaDirURL.appendingPathComponent(FileName.stealthMeterJS) }
    private var otaRuntimeConfigURL: URL { otaDirURL.appendingPathComponent(FileName.runtimeConfig) }

    var currentNativeVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "12.34.0"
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

    // MARK: - Nonisolated Safe Core Script & Runtime Config Accessors

    nonisolated static func currentRuntimeConfig() -> OTARuntimeConfig? {
        OTARuntimeConfigStore.shared.currentConfig()
    }

    nonisolated static func currentRuntimeConfigJSON() -> String {
        OTARuntimeConfigStore.shared.currentRawJSON()
    }

    nonisolated static func loadActiveIdentityBootstrapJS() -> String? {
        loadValidatedDiskScript(named: FileName.identityJS, minBytes: 5_000)
    }

    nonisolated static func loadActiveDesktopUXJS() -> String? {
        loadValidatedDiskScript(named: FileName.uxJS, minBytes: 1_000)
    }

    nonisolated static func loadActiveCleanMultiBootstrapJS() -> String? {
        loadValidatedDiskScript(named: FileName.cleanMultiJS, minBytes: 500)
    }

    nonisolated static func loadActiveStealthMeterJS() -> String? {
        loadValidatedDiskScript(named: FileName.stealthMeterJS, minBytes: 500)
    }

    nonisolated private static func loadValidatedDiskScript(named fileName: String, minBytes: Int) -> String? {
        let url = sharedOTADirURL.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return autoreleasepool { () -> String? in
            guard let text = try? String(contentsOf: url, encoding: .utf8),
                  text.utf8.count >= minBytes else {
                return nil
            }
            return text
        }
    }

    // MARK: - Local State & Payload Loading

    private func fileSize(_ url: URL) -> Int {
        guard FileManager.default.fileExists(atPath: url.path) else { return 0 }
        return (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
    }

    private func reloadRuntimeConfigFromDisk() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: otaRuntimeConfigURL.path),
              let data = try? Data(contentsOf: otaRuntimeConfigURL),
              !data.isEmpty,
              let decoded = try? JSONDecoder().decode(OTARuntimeConfig.self, from: data),
              let rawText = String(data: data, encoding: .utf8) else {
            OTARuntimeConfigStore.shared.clear()
            return
        }
        OTARuntimeConfigStore.shared.update(config: decoded, rawJSON: rawText)
    }

    func refreshLocalState() {
        let hookExists = fileSize(otaHookURL) > 10_000
        let patchJSExists = fileSize(otaPatchJSURL) > 8
        let patchCSSExists = fileSize(otaPatchCSSURL) > 4
        let identityExists = fileSize(otaIdentityJSURL) >= 5_000
        let uxExists = fileSize(otaUXJSURL) >= 1_000
        let cleanMultiExists = fileSize(otaCleanMultiJSURL) >= 500
        let stealthMeterExists = fileSize(otaStealthMeterJSURL) >= 500
        let configExists = fileSize(otaRuntimeConfigURL) >= 2

        reloadRuntimeConfigFromDisk()

        var badges: [String] = []
        if identityExists { badges.append("Core") }
        if uxExists { badges.append("UX") }
        if cleanMultiExists { badges.append("DC2") }
        if stealthMeterExists { badges.append("Meter") }
        if hookExists { badges.append("Hook") }
        if patchJSExists { badges.append("JS") }
        if patchCSSExists { badges.append("CSS") }
        if configExists { badges.append("Config") }
        activeModuleBadges = badges

        hasOTAOverride = !badges.isEmpty
        hasPatchJS = patchJSExists
        hasPatchCSS = patchCSSExists

        let defaults = UserDefaults.standard
        if hasOTAOverride {
            activeOTAVersion = defaults.string(forKey: DefaultsKey.activeVersion) ?? currentNativeVersion
            activeSourceLabel = defaults.string(forKey: DefaultsKey.activeSource) ?? "OTA Pro (GitHub)"
            activeChangelog = defaults.string(forKey: DefaultsKey.activeChangelog) ?? ""
            activeShaShort = defaults.string(forKey: DefaultsKey.activeShaShort) ?? ""
        } else {
            activeOTAVersion = currentNativeVersion
            activeSourceLabel = "Integrado (IPA) + Lander Guard"
            activeChangelog = ""
            activeShaShort = ""
        }
    }

    /// Returns the active `lander_hook.js` contents exclusively while unlocked by Lander Guard (AES-256-GCM RAM payload).
    func activeHookJavaScript() -> String? {
        guard LanderGuardClient.shared.isUnlocked else {
            return nil
        }
        return autoreleasepool { () -> String? in
            let fm = FileManager.default
            if fm.fileExists(atPath: otaHookURL.path),
               let otaJS = try? String(contentsOf: otaHookURL, encoding: .utf8),
               otaJS.utf8.count > 10_000 {
                return otaJS
            }
            if let ramJS = LanderGuardClient.shared.decryptedHookJS,
               ramJS.utf8.count > 10_000 {
                return ramJS
            }
            return nil
        }
    }

    /// Returns optional OTA hot-patch `WKUserScript`s (JS + CSS + metadata) injected at `.atDocumentStart` on Discord Web.
    func otaPatchUserScripts() -> [WKUserScript] {
        var scripts: [WKUserScript] = []
        let fm = FileManager.default
        let verEscaped = jsonStringLiteral(activeOTAVersion)
        let srcEscaped = jsonStringLiteral(activeSourceLabel)
        let badgesJSON: String = {
            guard let data = try? JSONSerialization.data(withJSONObject: activeModuleBadges),
                  let str = String(data: data, encoding: .utf8) else {
                return "[]"
            }
            return str
        }()
        let runtimeCfgJSON = Self.currentRuntimeConfigJSON()

        let metaScript = """
        window.__landerOTAInfo = {
            schema: 2,
            nativeVersion: \(jsonStringLiteral(currentNativeVersion)),
            otaVersion: \(verEscaped),
            source: \(srcEscaped),
            overrideActive: \(hasOTAOverride ? "true" : "false"),
            modules: \(badgesJSON),
            runtimeConfig: \(runtimeCfgJSON)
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
                if (document.head || document.documentElement) applyOTACss();
                document.addEventListener("DOMContentLoaded", applyOTACss, { once: true });
            })();
            """
            scripts.append(WKUserScript(source: cssInjector, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        if fm.fileExists(atPath: otaPatchJSURL.path),
           let jsRaw = try? String(contentsOf: otaPatchJSURL, encoding: .utf8),
           !jsRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let wrappedJS = """
            (() => {
                "use strict";
                const h = (window.location && window.location.hostname || "").toLowerCase();
                if (!(h === "discord.com" || h.endsWith(".discord.com") || h === "discordapp.com" || h.endsWith(".discordapp.com"))) return;
                if (window.__landerOTAPatchExecuted) return;
                window.__landerOTAPatchExecuted = true;
                try {
            \(jsRaw)
                } catch (err) {
                    console.error("[LanderOTA] patch error:", err);
                }
            })();
            """
            scripts.append(WKUserScript(source: wrappedJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        return scripts
    }

    // MARK: - Remote OTA Check & Atomic Install

    /// Schedules a lightweight background check shortly after launch (max once every 20 minutes).
    func scheduleSilentAutoCheckOnLaunch() {
        guard autoCheckEnabled else { return }
        let lastTs = UserDefaults.standard.double(forKey: DefaultsKey.lastCheckTimestamp)
        if lastTs > 0 && (Date().timeIntervalSince1970 - lastTs) < 1_200 {
            return
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_500_000_000)
            guard let self, self.autoCheckEnabled, !self.isChecking else { return }
            _ = try? await self.checkAndApplyUpdate(forceRedownload: false, silent: true)
        }
    }

    @discardableResult
    func checkAndApplyUpdate(forceRedownload: Bool = false, silent: Bool = false) async throws -> String {
        if isChecking {
            return "Verificación OTA en curso..."
        }
        isChecking = true
        defer { isChecking = false }

        do {
            guard let manifestURL = makeCacheBustedURL(from: effectiveManifestURLString) else {
                throw OTAError.invalidManifestURL
            }

            var req = URLRequest(url: manifestURL)
            req.timeoutInterval = 20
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
            if let srcURL = manifest.ipaSourceUrl, !srcURL.isEmpty {
                ipaSourceURLString = srcURL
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
                    ? "OTA v\(alreadyInstalledVersion) al día · Hay nueva IPA nativa v\(latestNativeVersion)."
                    : "Ya tienes la última versión (v\(alreadyInstalledVersion))."
                if !silent {
                    lastStatusMessage = msg
                    lastStatusIsError = false
                }
                return msg
            }

            // Stage downloads in memory, verify SHA-256 AND validate JS/JSON syntax BEFORE touching disk!
            var stagedHook: Data? = nil
            var stagedPatchJS: Data? = nil
            var stagedPatchCSS: Data? = nil
            var stagedIdentityJS: Data? = nil
            var stagedUXJS: Data? = nil
            var stagedCleanMultiJS: Data? = nil
            var stagedStealthMeterJS: Data? = nil
            var stagedRuntimeConfig: Data? = nil
            var hashFeed = Data()

            func recordHash(_ data: Data) {
                hashFeed.append(data)
            }

            if let entry = manifest.files?.hook {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.hook, defaultMinBytes: 10_000)
                    try Self.validateJavaScriptSyntax(data, name: FileName.hook)
                    stagedHook = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.identityJs {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.identityJS, defaultMinBytes: 5_000)
                    try Self.validateJavaScriptSyntax(data, name: FileName.identityJS)
                    stagedIdentityJS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.uxJs {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.uxJS, defaultMinBytes: 1_000)
                    try Self.validateJavaScriptSyntax(data, name: FileName.uxJS)
                    stagedUXJS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.cleanMultiJs {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.cleanMultiJS, defaultMinBytes: 500)
                    try Self.validateJavaScriptSyntax(data, name: FileName.cleanMultiJS)
                    stagedCleanMultiJS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.stealthMeterJs {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.stealthMeterJS, defaultMinBytes: 500)
                    try Self.validateJavaScriptSyntax(data, name: FileName.stealthMeterJS)
                    stagedStealthMeterJS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.patchJs {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.patchJS, defaultMinBytes: 0)
                    if !data.isEmpty {
                        try Self.validateJavaScriptSyntax(data, name: FileName.patchJS)
                    }
                    stagedPatchJS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.patchCss {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.patchCSS, defaultMinBytes: 0)
                    stagedPatchCSS = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }
            if let entry = manifest.files?.runtimeConfig {
                do {
                    let data = try await fetchAndVerify(entry: entry, name: FileName.runtimeConfig, defaultMinBytes: 2)
                    guard (try? JSONDecoder().decode(OTARuntimeConfig.self, from: data)) != nil else {
                        throw OTAError.invalidRuntimeConfigJSON
                    }
                    stagedRuntimeConfig = data
                    recordHash(data)
                } catch {
                    if entry.optional != true { throw error }
                }
            }

            let primaryShaShort = hashFeed.isEmpty
                ? String(Self.sha256Hex(of: manifestData).prefix(8))
                : String(Self.sha256Hex(of: hashFeed).prefix(8))

            // Commit atomically to Application Support/LanderOTA/
            let fm = FileManager.default
            try fm.createDirectory(at: otaDirURL, withIntermediateDirectories: true)

            func commitOptionalFile(_ data: Data?, entryPresent: Bool, url: URL) throws {
                if let d = data {
                    if d.isEmpty {
                        try? fm.removeItem(at: url)
                    } else {
                        try d.write(to: url, options: .atomic)
                    }
                } else if !entryPresent {
                    try? fm.removeItem(at: url)
                }
            }

            if let hookData = stagedHook {
                try hookData.write(to: otaHookURL, options: .atomic)
            } else if manifest.files?.hook == nil {
                try? fm.removeItem(at: otaHookURL)
            }
            try commitOptionalFile(stagedIdentityJS, entryPresent: manifest.files?.identityJs != nil, url: otaIdentityJSURL)
            try commitOptionalFile(stagedUXJS, entryPresent: manifest.files?.uxJs != nil, url: otaUXJSURL)
            try commitOptionalFile(stagedCleanMultiJS, entryPresent: manifest.files?.cleanMultiJs != nil, url: otaCleanMultiJSURL)
            try commitOptionalFile(stagedStealthMeterJS, entryPresent: manifest.files?.stealthMeterJs != nil, url: otaStealthMeterJSURL)
            try commitOptionalFile(stagedPatchJS, entryPresent: manifest.files?.patchJs != nil, url: otaPatchJSURL)
            try commitOptionalFile(stagedPatchCSS, entryPresent: manifest.files?.patchCss != nil, url: otaPatchCSSURL)
            try commitOptionalFile(stagedRuntimeConfig, entryPresent: manifest.files?.runtimeConfig != nil, url: otaRuntimeConfigURL)

            let defaults = UserDefaults.standard
            defaults.set(manifest.otaVersion, forKey: DefaultsKey.activeVersion)
            defaults.set("OTA Pro (GitHub)", forKey: DefaultsKey.activeSource)
            defaults.set(manifest.changelog ?? "", forKey: DefaultsKey.activeChangelog)
            defaults.set(primaryShaShort, forKey: DefaultsKey.activeShaShort)
            defaults.set(Date().timeIntervalSince1970, forKey: DefaultsKey.appliedAtTimestamp)
            defaults.set(0, forKey: DefaultsKey.crashCounter)

            refreshLocalState()

            let modList = activeModuleBadges.isEmpty ? "Base" : activeModuleBadges.joined(separator: " + ")
            let summary = "OTA Pro v\(manifest.otaVersion) aplicada (\(modList) · SHA \(primaryShaShort))."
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
        try Self.validateJavaScriptSyntax(data, name: sourceURL.lastPathComponent)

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
        for url in [
            otaHookURL,
            otaPatchJSURL,
            otaPatchCSSURL,
            otaIdentityJSURL,
            otaUXJSURL,
            otaCleanMultiJSURL,
            otaStealthMeterJSURL,
            otaRuntimeConfigURL
        ] {
            try? fm.removeItem(at: url)
        }
        OTARuntimeConfigStore.shared.clear()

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

        lastStatusMessage = reason ?? "Restaurado al código integrado de fábrica (IPA v\(currentNativeVersion))."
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

    /// Parses JavaScript syntax inside an isolated JavaScriptCore context WITHOUT executing any code.
    /// Rejects malformed scripts before they can ever touch disk.
    nonisolated static func validateJavaScriptSyntax(_ data: Data, name: String) throws {
        guard let source = String(data: data, encoding: .utf8) else {
            throw OTAError.invalidJavaScriptSyntax(file: name, detail: "UTF-8 inválido")
        }
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return }

        guard let ctx = JSContext() else { return }
        var syntaxErr: String?
        ctx.exceptionHandler = { _, exception in
            syntaxErr = exception?.toString() ?? "SyntaxError"
        }
        ctx.setObject(source, forKeyedSubscript: "__landerOtaSrc" as NSString)
        _ = ctx.evaluateScript("new Function(__landerOtaSrc);")
        if let err = syntaxErr {
            throw OTAError.invalidJavaScriptSyntax(file: name, detail: err)
        }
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
