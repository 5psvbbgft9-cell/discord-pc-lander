import CFNetwork
import CryptoKit
import Darwin
import Foundation
import MachO
import Security
import UIKit
import zlib

@MainActor
final class LanderGuardClient: ObservableObject {
    static let shared = LanderGuardClient()

    // MARK: - Provisioned Firebase Firestore Coordinates (Zero-Trust Rules Enforced Server-Side)
    private static let projectId = "knowledgeable-paratext-w5zxv"
    private static let databaseId = "ai-studio-3f1181f0-4bfa-454c-a095-dc33dc446db6"
    private static let baseDocsURL =
        "https://firestore.googleapis.com/v1/projects/\(projectId)/databases/\(databaseId)/documents"
    private static let docNamePrefix =
        "projects/\(projectId)/databases/\(databaseId)/documents"

    // MARK: - Keychain Keys (ThisDeviceOnly — survives reinstall, non-migratable)
    private static let keychainService = "com.lander.discordpc.guard.v1"
    private static let kcHwidAccount = "device_hwid"
    private static let kcSavedKeyAccount = "license_key"
    private static let kcPinnedPubKeyAccount = "pinned_ed25519_pub"
    private static let kcLastEpochAccount = "monotonic_gate_epoch"

    // MARK: - Published UI State
    enum GateState: Equatable {
        case bootChecking
        case needsKey
        case verifying
        case lockedByOwner(message: String)
        case securityBlocked(reason: String)
        case unlocked
    }

    @Published private(set) var state: GateState = .bootChecking
    @Published private(set) var errorMessage: String? = nil
    @Published private(set) var activeLabel: String = ""
    @Published private(set) var activeExpiresAtMs: Int64 = 0
    @Published private(set) var activeHookVersion: String = ""
    @Published private(set) var activeKeyPreview: String = ""
    @Published private(set) var sessionGeneration: Int = 1

    /// Decrypted `lander_hook.js` kept EXCLUSIVELY in RAM (never written to disk, wiped on lock/revocation).
    private(set) var decryptedHookJS: String? = nil
    private var loadedPayloadSha256: String = ""

    var isUnlocked: Bool {
        state == .unlocked
    }

    let deviceHWID: String
    let deviceModelIdentifier: String

    private var heartbeatTimer: Timer?
    private var foregroundObserver: NSObjectProtocol?
    private var isValidationInFlight: Bool = false

    private lazy var secureSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        cfg.urlCache = nil
        cfg.httpCookieStorage = nil
        cfg.httpShouldSetCookies = false
        cfg.timeoutIntervalForRequest = 14
        cfg.timeoutIntervalForResource = 25
        // Explicitly bypass system HTTP/SOCKS proxy settings to defeat casual MITM proxies.
        cfg.connectionProxyDictionary = [:]
        return URLSession(configuration: cfg)
    }()

    private init() {
        self.deviceModelIdentifier = Self.readHardwareModel()
        if let existing = Self.readKeychainString(account: Self.kcHwidAccount), existing.count >= 16 {
            self.deviceHWID = existing
        } else {
            let fresh = "IOS-\(UUID().uuidString.uppercased())"
            Self.writeKeychainString(fresh, account: Self.kcHwidAccount)
            self.deviceHWID = fresh
        }

        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.revalidateIfUnlocked()
            }
        }
    }

    var shortHWID: String {
        String(deviceHWID.prefix(14))
    }

    var savedLicenseKey: String {
        Self.readKeychainString(account: Self.kcSavedKeyAccount) ?? ""
    }

    var formattedExpiration: String {
        if activeExpiresAtMs == 0 {
            return "Permanente"
        }
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let diff = activeExpiresAtMs - nowMs
        if diff <= 0 { return "Expirada" }
        let hours = diff / (60 * 60 * 1000)
        if hours < 24 { return "\(max(1, hours))h restantes" }
        let days = (diff + (24 * 60 * 60 * 1000) - 1) / (24 * 60 * 60 * 1000)
        return "\(days)d restantes"
    }

    // MARK: - Public Entry Points

    func bootVerify() async {
        if let tamperReason = runIntegrityChecks() {
            lockAndWipe(to: .securityBlocked(reason: tamperReason), error: tamperReason)
            return
        }

        let storedKey = Self.normalizeKey(savedLicenseKey)
        if storedKey.isEmpty {
            // Still check global Kill Switch so owner sees lock state immediately if app is locked
            if let gate = try? await fetchAndVerifyGate() {
                if gate.locked {
                    lockAndWipe(
                        to: .lockedByOwner(message: gate.lockMessage),
                        error: nil
                    )
                    return
                }
            }
            state = .needsKey
            return
        }

        state = .bootChecking
        await activate(rawKey: storedKey, isSilentRevalidation: false)
    }

    func activate(rawKey: String, isSilentRevalidation: Bool = false) async {
        guard !isValidationInFlight else { return }
        isValidationInFlight = true
        defer { isValidationInFlight = false }

        if let tamperReason = runIntegrityChecks() {
            lockAndWipe(to: .securityBlocked(reason: tamperReason), error: tamperReason)
            return
        }

        let normalized = Self.normalizeKey(rawKey)
        guard normalized.count >= 10 else {
            errorMessage = "Ingresa una Key válida (ejemplo: LANDER-XXXX-XXXX-XXXX)."
            if !isSilentRevalidation { state = .needsKey }
            return
        }

        if !isSilentRevalidation {
            state = .verifying
            errorMessage = nil
        }

        do {
            // 1. Fetch and Ed25519-verify Global Gate (Kill Switch + monotonic gateEpoch + pinned pubkey)
            let gate = try await fetchAndVerifyGate()

            if gate.locked {
                lockAndWipe(to: .lockedByOwner(message: gate.lockMessage), error: nil)
                return
            }

            let currentAppVer = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "11.0.0"
            if Self.compareVersion(currentAppVer, gate.minAppVersion) < 0 {
                let msg = "Esta versión (v\(currentAppVer)) quedó desactualizada. Instala la IPA v\(gate.minAppVersion) o superior."
                lockAndWipe(to: .lockedByOwner(message: msg), error: msg)
                return
            }

            // 2. Hash key locally (SHA-256) and fetch /licenses/{keyHash}
            let keyHash = Self.sha256Hex(normalized)
            guard let lic = try await fetchLicense(keyHash: keyHash) else {
                Self.deleteKeychainItem(account: Self.kcSavedKeyAccount)
                lockAndWipe(to: .needsKey, error: "Key no encontrada o eliminada por el propietario.")
                return
            }

            // 3. Verify Ed25519 signature over canonical license fields
            let canonicalLic =
                "LANDER_LIC_V1|\(lic.keyHash)|\(lic.status)|\(lic.expiresAtMs)|\(lic.hookKeyB64)|\(lic.sigNonce)"
            guard Self.verifyEd25519(
                message: canonicalLic,
                signatureB64: lic.signatureB64,
                publicKeyB64: gate.publicKeyB64
            ) else {
                lockAndWipe(
                    to: .needsKey,
                    error: "Firma criptográfica de licencia inválida. Acceso bloqueado."
                )
                return
            }

            // 4. Validate status & expiry
            if lic.status != "active" {
                Self.deleteKeychainItem(account: Self.kcSavedKeyAccount)
                lockAndWipe(to: .needsKey, error: "Tu Key fue revocada por el propietario.")
                return
            }

            let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
            if lic.expiresAtMs > 0 && nowMs > lic.expiresAtMs {
                Self.deleteKeychainItem(account: Self.kcSavedKeyAccount)
                lockAndWipe(to: .needsKey, error: "Tu Key expiró. Solicita una nueva al propietario.")
                return
            }

            // 5. Enforce single-iPhone HWID lock
            if lic.boundHwid.isEmpty {
                // Atomic server-enforced first claim via Firestore REST commit + REQUEST_TIME
                try await claimLicenseFirstDevice(keyHash: keyHash)
                // Re-fetch to confirm our HWID won the atomic bind
                guard let confirmed = try await fetchLicense(keyHash: keyHash),
                      confirmed.boundHwid == deviceHWID else {
                    lockAndWipe(
                        to: .needsKey,
                        error: "Esta Key acaba de ser vinculada a otro iPhone."
                    )
                    return
                }
            } else if lic.boundHwid != deviceHWID {
                Self.deleteKeychainItem(account: Self.kcSavedKeyAccount)
                lockAndWipe(
                    to: .needsKey,
                    error: "Esta Key ya está vinculada a otro iPhone. Pide un Reset HWID al propietario."
                )
                return
            } else {
                // Already bound to this iPhone: send silent heartbeat timestamp
                try? await sendLicenseHeartbeat(keyHash: keyHash)
            }

            // 6. Download, Ed25519-verify, AES-256-GCM decrypt, and gunzip Hook payload EXCLUSIVELY in RAM
            let hookChanged = try await loadEncryptedHookInRAM(
                hookKeyB64: lic.hookKeyB64,
                publicKeyB64: gate.publicKeyB64
            )

            // 7. Persist key in Keychain and unlock!
            Self.writeKeychainString(normalized, account: Self.kcSavedKeyAccount)
            activeLabel = lic.label
            activeExpiresAtMs = lic.expiresAtMs
            activeKeyPreview = lic.keyPreview
            errorMessage = nil

            let wasUnlocked = (state == .unlocked)
            state = .unlocked
            if wasUnlocked && hookChanged {
                sessionGeneration += 1
            }
            startHeartbeatLoop()
        } catch let guardErr as GuardError {
            if isSilentRevalidation && guardErr.isTransientNetwork {
                // Keep current session alive briefly on transient offline drop; next heartbeat retries
                return
            }
            if isSilentRevalidation {
                lockAndWipe(to: .needsKey, error: guardErr.localizedDescription)
            } else {
                state = .needsKey
                errorMessage = guardErr.localizedDescription
            }
        } catch {
            if !isSilentRevalidation {
                state = .needsKey
                errorMessage = "Error de red verificando licencia. Comprueba tu conexión a internet."
            }
        }
    }

    func revalidateIfUnlocked() async {
        guard state == .unlocked else { return }
        let stored = Self.normalizeKey(savedLicenseKey)
        guard !stored.isEmpty else {
            lockAndWipe(to: .needsKey, error: nil)
            return
        }
        await activate(rawKey: stored, isSilentRevalidation: true)
    }

    func signOutLicenseOnThisDevice() {
        Self.deleteKeychainItem(account: Self.kcSavedKeyAccount)
        lockAndWipe(to: .needsKey, error: nil)
    }

    private func lockAndWipe(to nextState: GateState, error: String?) {
        stopHeartbeatLoop()
        decryptedHookJS = nil
        loadedPayloadSha256 = ""
        activeHookVersion = ""
        errorMessage = error
        state = nextState
        sessionGeneration += 1
    }

    private func startHeartbeatLoop() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 90.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.revalidateIfUnlocked()
            }
        }
    }

    private func stopHeartbeatLoop() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
    }

    // MARK: - Anti-Tamper & Anti-MITM Runtime Checks

    private func runIntegrityChecks() -> String? {
        if Self.isDebuggerAttached() {
            return "Depurador detectado. Cierra herramientas de análisis para abrir la app."
        }
        if let injected = Self.detectInjectedLibraries() {
            return "Librería de inyección detectada (\(injected)). Ejecución bloqueada."
        }
        if Self.isSystemProxyEnabled() {
            return "Proxy HTTP/HTTPS activo detectado. Desactiva proxies o interceptores de tráfico para continuar."
        }
        return nil
    }

    private static func isDebuggerAttached() -> Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard result == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    private static func detectInjectedLibraries() -> String? {
        let suspicious = [
            "frida",
            "fridagadget",
            "cynject",
            "cycript",
            "substrate",
            "substitute",
            "ellekit",
            "sslkillswitch",
            "shadow",
        ]
        let count = _dyld_image_count()
        for i in 0..<count {
            guard let cName = _dyld_get_image_name(i) else { continue }
            let lower = String(cString: cName).lowercased()
            for token in suspicious where lower.contains(token) {
                return token
            }
        }
        return nil
    }

    private static func isSystemProxyEnabled() -> Bool {
        guard let proxyDict = CFNetworkCopySystemProxySettings()?.takeRetainedValue() as? [String: Any] else {
            return false
        }
        let httpOn = (proxyDict["HTTPEnable"] as? NSNumber)?.intValue == 1
        let httpsOn = (proxyDict["HTTPSEnable"] as? NSNumber)?.intValue == 1
        let socksOn = (proxyDict["SOCKSEnable"] as? NSNumber)?.intValue == 1
        let pacOn = (proxyDict["ProxyAutoConfigEnable"] as? NSNumber)?.intValue == 1
        return httpOn || httpsOn || socksOn || pacOn
    }

    // MARK: - Firestore REST API Operations

    private enum GuardError: LocalizedError {
        case network(String)
        case vaultNotInitialized
        case invalidSignature(String)
        case replayDetected
        case hookNotPublished
        case hookDecryptFailed(String)
        case hwidClaimRejected

        var isTransientNetwork: Bool {
            if case .network = self { return true }
            return false
        }

        var errorDescription: String? {
            switch self {
            case .network(let msg): return msg
            case .vaultNotInitialized:
                return "El propietario aún no ha inicializado la Bóveda en el Panel Admin."
            case .invalidSignature(let ctx):
                return "Fallo de verificación criptográfica Ed25519 (\(ctx))."
            case .replayDetected:
                return "Se detectó una respuesta antigua (anti-replay). Conexión bloqueada."
            case .hookNotPublished:
                return "El propietario aún no ha publicado el Hook cifrado en el Panel Admin."
            case .hookDecryptFailed(let detail):
                return "No se pudo descifrar el Hook en memoria (\(detail))."
            case .hwidClaimRejected:
                return "No se pudo vincular este iPhone a la Key. Verifica que la Key siga libre."
            }
        }
    }

    private struct GateRecord {
        let locked: Bool
        let lockMessage: String
        let gateEpoch: Int64
        let minAppVersion: String
        let publicKeyB64: String
        let signatureB64: String
    }

    private struct LicenseDoc {
        let keyHash: String
        let keyPreview: String
        let label: String
        let status: String
        let expiresAtMs: Int64
        let boundHwid: String
        let deviceModel: String
        let hookKeyB64: String
        let signatureB64: String
        let sigNonce: Int64
    }

    private struct PayloadDoc {
        let version: String
        let algorithm: String
        let ivB64: String
        let ciphertextB64: String
        let plainSha256: String
        let plainBytes: Int64
        let cipherBytes: Int64
        let signatureB64: String
    }

    private func fetchFirestoreDocument(relativePath: String) async throws -> [String: Any]? {
        guard let url = URL(string: "\(Self.baseDocsURL)/\(relativePath)") else {
            throw GuardError.network("URL de servidor inválida.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await secureSession.data(for: req)
        } catch {
            throw GuardError.network("Sin conexión con el servidor de licencias.")
        }

        guard let http = response as? HTTPURLResponse else {
            throw GuardError.network("Respuesta de red inválida.")
        }
        if http.statusCode == 404 {
            return nil
        }
        guard (200...299).contains(http.statusCode) else {
            throw GuardError.network("Servidor rechazó la consulta (HTTP \(http.statusCode)).")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let fields = json["fields"] as? [String: Any] else {
            return nil
        }
        return fields
    }

    private func fetchAndVerifyGate() async throws -> GateRecord {
        guard let fields = try await fetchFirestoreDocument(relativePath: "config/gate") else {
            throw GuardError.vaultNotInitialized
        }

        let locked = Self.fsBool(fields, "locked") ?? true
        let lockMessage = Self.fsString(fields, "lockMessage") ?? "App bloqueada por Lander."
        let gateEpoch = Self.fsInt(fields, "gateEpoch") ?? 0
        let minAppVersion = Self.fsString(fields, "minAppVersion") ?? "11.0.0"
        let publicKeyB64 = Self.fsString(fields, "publicKeyB64") ?? ""
        let signatureB64 = Self.fsString(fields, "signatureB64") ?? ""

        guard gateEpoch >= 1, !publicKeyB64.isEmpty, !signatureB64.isEmpty else {
            throw GuardError.invalidSignature("gate incompleto")
        }

        // Enforce TOFU Keychain Public Key Pinning
        if let pinnedPub = Self.readKeychainString(account: Self.kcPinnedPubKeyAccount),
           !pinnedPub.isEmpty {
            guard pinnedPub == publicKeyB64 else {
                throw GuardError.invalidSignature("clave pública no coincide con el pin local")
            }
        }

        let canonical =
            "LANDER_GATE_V1|\(locked ? "1" : "0")|\(gateEpoch)|\(minAppVersion)|\(publicKeyB64)|\(lockMessage)"
        guard Self.verifyEd25519(
            message: canonical,
            signatureB64: signatureB64,
            publicKeyB64: publicKeyB64
        ) else {
            throw GuardError.invalidSignature("gate")
        }

        // Pin verified public key in Keychain on first successful verification
        if Self.readKeychainString(account: Self.kcPinnedPubKeyAccount) == nil {
            Self.writeKeychainString(publicKeyB64, account: Self.kcPinnedPubKeyAccount)
        }

        // Enforce monotonic anti-replay gateEpoch
        if let prevEpochStr = Self.readKeychainString(account: Self.kcLastEpochAccount),
           let prevEpoch = Int64(prevEpochStr),
           gateEpoch < prevEpoch {
            throw GuardError.replayDetected
        }
        Self.writeKeychainString(String(gateEpoch), account: Self.kcLastEpochAccount)

        return GateRecord(
            locked: locked,
            lockMessage: lockMessage,
            gateEpoch: gateEpoch,
            minAppVersion: minAppVersion,
            publicKeyB64: publicKeyB64,
            signatureB64: signatureB64
        )
    }

    private func fetchLicense(keyHash: String) async throws -> LicenseDoc? {
        guard let fields = try await fetchFirestoreDocument(relativePath: "licenses/\(keyHash)") else {
            return nil
        }
        return LicenseDoc(
            keyHash: Self.fsString(fields, "keyHash") ?? "",
            keyPreview: Self.fsString(fields, "keyPreview") ?? "",
            label: Self.fsString(fields, "label") ?? "Usuario",
            status: Self.fsString(fields, "status") ?? "revoked",
            expiresAtMs: Self.fsInt(fields, "expiresAtMs") ?? 0,
            boundHwid: Self.fsString(fields, "boundHwid") ?? "",
            deviceModel: Self.fsString(fields, "deviceModel") ?? "",
            hookKeyB64: Self.fsString(fields, "hookKeyB64") ?? "",
            signatureB64: Self.fsString(fields, "signatureB64") ?? "",
            sigNonce: Self.fsInt(fields, "sigNonce") ?? 0
        )
    }

    private func claimLicenseFirstDevice(keyHash: String) async throws {
        guard let url = URL(string: "\(Self.baseDocsURL):commit") else {
            throw GuardError.network("URL commit inválida.")
        }
        let body: [String: Any] = [
            "writes": [
                [
                    "update": [
                        "name": "\(Self.docNamePrefix)/licenses/\(keyHash)",
                        "fields": [
                            "boundHwid": ["stringValue": deviceHWID],
                            "deviceModel": ["stringValue": deviceModelIdentifier],
                        ],
                    ],
                    "updateMask": [
                        "fieldPaths": ["boundHwid", "deviceModel"],
                    ],
                    "updateTransforms": [
                        ["fieldPath": "claimedAt", "setToServerValue": "REQUEST_TIME"],
                        ["fieldPath": "lastSeenAt", "setToServerValue": "REQUEST_TIME"],
                    ],
                    "currentDocument": ["exists": true],
                ],
            ],
        ]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (_, response) = try await secureSession.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw GuardError.hwidClaimRejected
        }
    }

    private func sendLicenseHeartbeat(keyHash: String) async throws {
        guard let url = URL(string: "\(Self.baseDocsURL):commit") else { return }
        let body: [String: Any] = [
            "writes": [
                [
                    "update": [
                        "name": "\(Self.docNamePrefix)/licenses/\(keyHash)",
                        "fields": [
                            "boundHwid": ["stringValue": deviceHWID],
                        ],
                    ],
                    "updateMask": [
                        "fieldPaths": ["boundHwid"],
                    ],
                    "updateTransforms": [
                        ["fieldPath": "lastSeenAt", "setToServerValue": "REQUEST_TIME"],
                    ],
                    "currentDocument": ["exists": true],
                ],
            ],
        ]
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        _ = try? await secureSession.data(for: req)
    }

    private func loadEncryptedHookInRAM(hookKeyB64: String, publicKeyB64: String) async throws -> Bool {
        guard let fields = try await fetchFirestoreDocument(relativePath: "payloads/hook_current") else {
            throw GuardError.hookNotPublished
        }

        let payload = PayloadDoc(
            version: Self.fsString(fields, "version") ?? "",
            algorithm: Self.fsString(fields, "algorithm") ?? "",
            ivB64: Self.fsString(fields, "ivB64") ?? "",
            ciphertextB64: Self.fsString(fields, "ciphertextB64") ?? "",
            plainSha256: Self.fsString(fields, "plainSha256") ?? "",
            plainBytes: Self.fsInt(fields, "plainBytes") ?? 0,
            cipherBytes: Self.fsInt(fields, "cipherBytes") ?? 0,
            signatureB64: Self.fsString(fields, "signatureB64") ?? ""
        )

        // Verify Ed25519 signature over payload metadata
        let canonical =
            "LANDER_HOOK_V1|\(payload.version)|\(payload.algorithm)|\(payload.ivB64)|\(payload.plainSha256)|\(payload.plainBytes)|\(payload.cipherBytes)"
        guard Self.verifyEd25519(
            message: canonical,
            signatureB64: payload.signatureB64,
            publicKeyB64: publicKeyB64
        ) else {
            throw GuardError.invalidSignature("hook payload")
        }

        // Skip re-decryption if identical verified payload is already in RAM
        if decryptedHookJS != nil && loadedPayloadSha256 == payload.plainSha256 {
            activeHookVersion = payload.version
            return false
        }

        guard payload.algorithm == "AES-256-GCM+GZIP",
              let keyData = Data(base64Encoded: hookKeyB64), keyData.count == 32,
              let ivData = Data(base64Encoded: payload.ivB64), ivData.count == 12,
              let combined = Data(base64Encoded: payload.ciphertextB64), combined.count > 16 else {
            throw GuardError.hookDecryptFailed("parámetros AES-GCM inválidos")
        }

        let cipherBody = combined.prefix(combined.count - 16)
        let authTag = combined.suffix(16)

        let decryptedGzip: Data
        do {
            let nonce = try AES.GCM.Nonce(data: ivData)
            let sealed = try AES.GCM.SealedBox(nonce: nonce, ciphertext: cipherBody, tag: authTag)
            decryptedGzip = try AES.GCM.open(sealed, using: SymmetricKey(data: keyData))
        } catch {
            throw GuardError.hookDecryptFailed("autenticación AES-256-GCM fallida")
        }

        guard let plainData = Self.gunzip(decryptedGzip) else {
            throw GuardError.hookDecryptFailed("descompresión GZIP fallida")
        }

        let actualSha = Self.sha256Hex(plainData)
        guard actualSha == payload.plainSha256 else {
            throw GuardError.hookDecryptFailed("SHA-256 no coincide")
        }

        guard let plainJS = String(data: plainData, encoding: .utf8), plainJS.utf8.count > 100 else {
            throw GuardError.hookDecryptFailed("UTF-8 inválido")
        }

        decryptedHookJS = plainJS
        loadedPayloadSha256 = payload.plainSha256
        activeHookVersion = payload.version
        return true
    }

    // MARK: - Cryptographic & Compression Primitives

    static func normalizeKey(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
            .replacingOccurrences(of: " ", with: "")
    }

    static func sha256Hex(_ text: String) -> String {
        sha256Hex(Data(text.utf8))
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func verifyEd25519(message: String, signatureB64: String, publicKeyB64: String) -> Bool {
        guard let pubData = Data(base64Encoded: publicKeyB64),
              let sigData = Data(base64Encoded: signatureB64),
              pubData.count == 32,
              sigData.count == 64,
              let pubKey = try? Curve25519.Signing.PublicKey(rawRepresentation: pubData) else {
            return false
        }
        return pubKey.isValidSignature(sigData, for: Data(message.utf8))
    }

    static func gunzip(_ data: Data) -> Data? {
        guard !data.isEmpty else { return nil }
        var stream = z_stream()
        var status = inflateInit2_(
            &stream,
            16 + MAX_WBITS,
            ZLIB_VERSION,
            Int32(MemoryLayout<z_stream>.size)
        )
        guard status == Z_OK else { return nil }
        defer { inflateEnd(&stream) }

        var output = Data(capacity: data.count * 4)
        let chunkSize = 65_536
        var chunk = [UInt8](repeating: 0, count: chunkSize)

        let decompressedOK: Bool = data.withUnsafeBytes { rawIn in
            guard let inBase = rawIn.bindMemory(to: Bytef.self).baseAddress else { return false }
            stream.next_in = UnsafeMutablePointer<Bytef>(mutating: inBase)
            stream.avail_in = uInt(data.count)

            repeat {
                let produced: Int = chunk.withUnsafeMutableBufferPointer { outBuf in
                    stream.next_out = outBuf.baseAddress
                    stream.avail_out = uInt(chunkSize)
                    status = inflate(&stream, Z_NO_FLUSH)
                    return chunkSize - Int(stream.avail_out)
                }
                if produced > 0 {
                    output.append(contentsOf: chunk[0..<produced])
                }
                if status != Z_OK && status != Z_STREAM_END {
                    return false
                }
            } while status != Z_STREAM_END

            return true
        }

        return decompressedOK ? output : nil
    }

    // MARK: - Firestore JSON Field Decoders

    private static func fsString(_ fields: [String: Any], _ key: String) -> String? {
        (fields[key] as? [String: Any])?["stringValue"] as? String
    }

    private static func fsBool(_ fields: [String: Any], _ key: String) -> Bool? {
        (fields[key] as? [String: Any])?["booleanValue"] as? Bool
    }

    private static func fsInt(_ fields: [String: Any], _ key: String) -> Int64? {
        guard let map = fields[key] as? [String: Any] else { return nil }
        if let s = map["integerValue"] as? String { return Int64(s) }
        if let n = map["integerValue"] as? NSNumber { return n.int64Value }
        return nil
    }

    private static func compareVersion(_ a: String, _ b: String) -> Int {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        let n = max(pa.count, pb.count)
        for i in 0..<n {
            let va = i < pa.count ? pa[i] : 0
            let vb = i < pb.count ? pb[i] : 0
            if va != vb { return va < vb ? -1 : 1 }
        }
        return 0
    }

    private static func readHardwareModel() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let raw = withUnsafePointer(to: &sysinfo.machine) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) {
                String(cString: $0)
            }
        }
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "iPhone" : String(cleaned.prefix(64))
    }

    // MARK: - Keychain Helpers

    private static func writeKeychainString(_ value: String, account: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    private static func readKeychainString(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static func deleteKeychainItem(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}
