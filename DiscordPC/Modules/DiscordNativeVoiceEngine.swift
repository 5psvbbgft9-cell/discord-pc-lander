import AVFoundation
import Combine
import Foundation
import Network

/// Clean-slate Native Discord Voice Gateway v8 + Apple Network.framework UDP + AEAD + DAVE MLS E2EE engine (v12.2 Pro).
///
/// Replicates 100% of PC Shakaz `discord_voice.node` wire behavior natively on iOS ARM64:
/// - Unclipped IEEE-754 Float32 PCM (up to ±32.0 / +30.1 dBFS) -> `libopus 1.5.2` `opus_encode_float`
/// - 510 kbps CBR · 48 kHz Stereo · Fullband · `OPUS_APPLICATION_AUDIO` · `OPUS_SIGNAL_MUSIC` · DTX=0
/// - Transport encryption: `aead_xchacha20_poly1305_rtpsize` over Apple `NWConnection` UDP (IPv4 + IPv6 + Cellular NAT64)
/// - E2EE: `davey` DAVE MLS protocol v1 (opcodes 21..31, binary `seq_ack`, immediate `transition_id == 0`)
/// - Per-SSRC jitter buffer + simultaneous Float32 summing RX mixer in Rust
final class DiscordNativeVoiceEngine: NSObject, ObservableObject {
    static let shared = DiscordNativeVoiceEngine()

    // MARK: - Live Published Telemetry (observed by ControlCenterSheet SwiftUI)
    @Published private(set) var liveStateLabel: String = "En espera de VC"
    @Published private(set) var liveConnected: Bool = false
    @Published private(set) var liveLastError: String = ""
    @Published private(set) var liveStage: String = "idle"
    @Published private(set) var liveTxPeakDb: Double = -80.0
    @Published private(set) var liveTxPackets: UInt64 = 0
    @Published private(set) var liveRxPackets: UInt64 = 0
    @Published private(set) var liveDaveReady: Bool = false

    private let stateQueue = DispatchQueue(label: "com.lander.native.voice.state", qos: .userInteractive)
    private let txQueue = DispatchQueue(label: "com.lander.native.voice.tx", qos: .userInteractive)
    private let udpQueue = DispatchQueue(label: "com.lander.native.voice.udp", qos: .userInteractive)

    // Generation token prevents stale async callbacks from previous VC sessions interfering with a new session
    private var sessionToken: UInt64 = 0

    // WebSocket transport
    private var urlSession: URLSession?
    private var wsTask: URLSessionWebSocketTask?
    private var heartbeatTimer: DispatchSourceTimer?

    // Apple Network.framework UDP transport (native IPv4 + IPv6 + 4G/5G NAT64)
    private var udpConn: NWConnection?
    private var udpReady: Bool = false
    private var ipDiscoveryDone: Bool = false
    private var ipDiscoveryAttempts: Int = 0
    private var ipDiscoveryTimer: DispatchSourceTimer?

    // Voice session identity
    private var serverId: String = ""
    private var channelId: String = ""
    private var userId: String = ""
    private var sessionId: String = ""
    private var token: String = ""
    private var endpoint: String = ""
    private var activeGatewayVersion: Int = 9
    private var wsRetryAttempt: Int = 0
    private var ssrc: UInt32 = 0
    private var seqAck: Int = -1
    private var daveProtoVer: UInt16 = 0
    private var readySent: Bool = false
    private var currentStage: String = "idle"
    private var lastFailureReason: String = ""

    // TX speaking, 20ms RTP pacer & silence tail state (txQueue only)
    private struct TxQueuedFrame {
        let pcm: Data // exactly 1920 Float32s (7680 bytes = 20 ms stereo @ 48 kHz)
        let gain: Float
        let bitrateBps: Int32
    }
    private var txFrameQueue: [TxQueuedFrame] = []
    private var txPrimed: Bool = false
    private var txEmptyStreak: Int = 0
    private var txAuthSourceActiveAt: CFAbsoluteTime = 0
    private var txPacerTimer: DispatchSourceTimer?
    private var lastSpeakingState: Bool = false
    private var lastSpeakingSentAt: CFAbsoluteTime = 0
    private var lastTxSentAt: CFAbsoluteTime = 0
    private var quietFrameStreak: Int = 0
    private var autoVadFloorDb: Float = -48.0
    private var autoVadMinA: Float = 0.0
    private var autoVadMinB: Float = 0.0
    private var autoVadMinFrames: Int = 0
    private var autoVadWarmupFrames: Int = 0
    private var autoVadSpeechStreak: Int = 0
    private var txNoiseFloorDb: Float = -54.0
    private var txNoiseMinA: Float = 0.0
    private var txNoiseMinB: Float = 0.0
    private var txNoiseMinFrames: Int = 0
    private var txNsGain: Float = 1.0
    private var txEchoGain: Float = 1.0
    private var txDspScratch: [Float] = [Float](repeating: 0.0, count: 1920)

    // Lock-protected atomic flags shared across WKWebView IPC, UDP, and CoreAudio render thread
    private let stateLock = NSLock()
    private var _isTransportReady: Bool = false
    private var _isActive: Bool = false
    private var _selfMute: Bool = false
    private var _selfDeaf: Bool = false
    private var _dualDCRemoteMuted: Bool = false
    private var _remoteGain: Float = 1.0
    private var _vadAuto: Bool = true
    private var _vadThresholdDb: Float = -50.0
    private var _mp3Playing: Bool = false
    private var _noiseSuppression: Bool = true
    private var _echoCancellation: Bool = true
    private var _autoGainControl: Bool = true
    private var _discordWebSpeaking: Bool = false
    private var _discordWebSpeakingKnown: Bool = false
    private var _farEndRmsEnvelope: Float = 0.0
    private var _activeUDPConn: NWConnection? = nil
    private var _latestTxPeakDb: Float = -80.0

    // CoreAudio RX playback pulling directly from Rust per-SSRC summing mixer
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var engineConfigObserver: NSObjectProtocol?
    private var audioOutputRebuildWorkItem: DispatchWorkItem?

    // Event callback & poll queue into WKWebView JS proxy
    var onEvent: (([String: Any]) -> Void)?
    private let evtLock = NSLock()
    private var pendingEvents: [[String: Any]] = []
    private var lastTelemetryPushAt: CFAbsoluteTime = 0

    var isTransportReady: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isTransportReady
    }

    var isActive: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isActive
    }

    private func setFlags(active: Bool, ready: Bool, udp: NWConnection? = nil, updateUDP: Bool = false) {
        stateLock.lock()
        _isActive = active
        _isTransportReady = ready
        if updateUDP {
            _activeUDPConn = udp
        }
        stateLock.unlock()
    }

    private func currentUDPConn() -> NWConnection? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _activeUDPConn
    }

    private func readAudioState() -> (selfMute: Bool, selfDeaf: Bool, remoteGain: Float) {
        stateLock.lock()
        defer { stateLock.unlock() }
        return (_selfMute, _selfDeaf || _dualDCRemoteMuted, _remoteGain)
    }

    private func readVadState() -> (
        vadAuto: Bool,
        vadThresholdDb: Float,
        mp3Playing: Bool,
        noiseSuppression: Bool,
        echoCancellation: Bool,
        autoGainControl: Bool,
        discordWebSpeaking: Bool,
        discordWebSpeakingKnown: Bool,
        farEndRms: Float
    ) {
        stateLock.lock()
        defer { stateLock.unlock() }
        return (
            _vadAuto,
            _vadThresholdDb,
            _mp3Playing,
            _noiseSuppression,
            _echoCancellation,
            _autoGainControl,
            _discordWebSpeaking,
            _discordWebSpeakingKnown,
            _farEndRmsEnvelope
        )
    }

    private func updateFarEndRmsEnvelope(_ blockRms: Float) {
        stateLock.lock()
        if blockRms >= _farEndRmsEnvelope {
            _farEndRmsEnvelope = _farEndRmsEnvelope * 0.30 + blockRms * 0.70
        } else {
            // ~220 ms room echo tail decay so acoustic echo doesn't leak right after remote speech stops
            _farEndRmsEnvelope = _farEndRmsEnvelope * 0.92 + blockRms * 0.08
            if _farEndRmsEnvelope < 0.0005 {
                _farEndRmsEnvelope = 0.0
            }
        }
        stateLock.unlock()
    }

    func setDualDCRemoteMuted(_ muted: Bool) {
        stateLock.lock()
        _dualDCRemoteMuted = muted
        stateLock.unlock()
    }

    func setUserAudio(userId: UInt64, muted: Bool, volume: Float) {
        guard userId != 0 else { return }
        discord_rs_voice_set_user_audio(userId, muted, volume)
    }

    func setUsersAudioJSON(_ json: String) {
        guard !json.isEmpty else { return }
        json.withCString { cStr in
            discord_rs_voice_set_users_audio_json(cStr)
        }
    }

    var latestTxPeakDb: Float {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _latestTxPeakDb
    }

    private func setLatestTxPeakDb(_ db: Float) {
        stateLock.lock()
        _latestTxPeakDb = db
        stateLock.unlock()
    }

    func setAudioState(
        selfMute: Bool? = nil,
        selfDeaf: Bool? = nil,
        remoteGain: Float? = nil,
        vadAuto: Bool? = nil,
        vadThresholdDb: Float? = nil,
        mp3Playing: Bool? = nil,
        noiseSuppression: Bool? = nil,
        echoCancellation: Bool? = nil,
        autoGainControl: Bool? = nil,
        discordWebSpeaking: Bool? = nil,
        discordWebSpeakingKnown: Bool? = nil
    ) {
        var didMute = false
        var didStopWebSpeaking = false
        stateLock.lock()
        if let m = selfMute {
            didMute = m && !_selfMute
            _selfMute = m
        }
        if let d = selfDeaf {
            _selfDeaf = d
        }
        if let g = remoteGain, g.isFinite {
            _remoteGain = max(0.0, min(3.0, g))
        }
        if let va = vadAuto {
            _vadAuto = va
        }
        if let vt = vadThresholdDb, vt.isFinite {
            _vadThresholdDb = max(-100.0, min(0.0, vt))
        }
        if let mp = mp3Playing {
            _mp3Playing = mp
        }
        if let ns = noiseSuppression {
            _noiseSuppression = ns
        }
        if let ec = echoCancellation {
            _echoCancellation = ec
        }
        if let agc = autoGainControl {
            _autoGainControl = agc
        }
        if let known = discordWebSpeakingKnown {
            _discordWebSpeakingKnown = known
        }
        if let spk = discordWebSpeaking {
            if !spk && _discordWebSpeaking && _discordWebSpeakingKnown && !_mp3Playing {
                didStopWebSpeaking = true
            }
            _discordWebSpeaking = spk
        }
        let ready = _isTransportReady
        let conn = _activeUDPConn
        stateLock.unlock()

        if vadAuto != nil || vadThresholdDb != nil {
            let vaCopy = vadAuto
            let vtCopy = vadThresholdDb
            Task { @MainActor in
                DiscordVoiceModule.shared.updateNativeMicVoiceGate(
                    vadAuto: vaCopy,
                    vadThresholdDb: vtCopy
                )
            }
        }

        if noiseSuppression != nil || echoCancellation != nil || autoGainControl != nil {
            let nsCopy = noiseSuppression
            let ecCopy = echoCancellation
            let agcCopy = autoGainControl
            Task { @MainActor in
                DiscordVoiceModule.shared.updateNativeMicVoiceProcessing(
                    noiseSuppression: nsCopy,
                    echoCancellation: ecCopy,
                    autoGainControl: agcCopy
                )
            }
        }

        if (didMute || didStopWebSpeaking) && ready, let conn {
            txQueue.async { [weak self] in
                guard let self, self.isTransportReady else { return }
                self.emitSilenceTailAndStopSpeakingLocked(conn: conn)
            }
        }
    }

    func setRemoteGainPercent(_ percent: Double) {
        let clamped = Float(max(0.0, min(3.0, percent / 100.0)))
        setAudioState(remoteGain: clamped)
    }

    private func publishUI(stage: String, label: String, connected: Bool, error: String? = nil) {
        currentStage = stage
        if let error {
            lastFailureReason = error
        }
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.liveStage = stage
            self.liveStateLabel = label
            self.liveConnected = connected
            if let error {
                self.liveLastError = error
            } else if connected {
                self.liveLastError = ""
            }
        }
    }

    private func refreshTelemetryIfNeeded(force: Bool = false) {
        let now = CFAbsoluteTimeGetCurrent()
        if !force && (now - lastTelemetryPushAt) < 0.45 {
            return
        }
        lastTelemetryPushAt = now
        let raw = statsJSON()
        guard let data = raw.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return
        }
        let txP = (obj["txPackets"] as? NSNumber)?.uint64Value ?? 0
        let rxP = (obj["rxPackets"] as? NSNumber)?.uint64Value ?? 0
        let peak = (obj["txPeakDb"] as? NSNumber)?.doubleValue ?? -80.0
        let dave = (obj["daveReady"] as? Bool) ?? false
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.liveTxPackets = txP
            self.liveRxPackets = rxP
            self.liveTxPeakDb = peak
            self.liveDaveReady = dave
        }
    }

    private func emitEvent(_ dict: [String: Any]) {
        evtLock.lock()
        if pendingEvents.count >= 64 {
            pendingEvents.removeFirst()
        }
        pendingEvents.append(dict)
        evtLock.unlock()
        DispatchQueue.main.async { [weak self] in
            self?.onEvent?(dict)
        }
    }

    func drainPendingEvents() -> [[String: Any]] {
        evtLock.lock()
        defer { evtLock.unlock() }
        let out = pendingEvents
        pendingEvents.removeAll(keepingCapacity: true)
        return out
    }

    // MARK: - Lifecycle

    func start(
        endpoint: String,
        serverId: String,
        channelId: String,
        userId: String,
        sessionId: String,
        token: String,
        gatewayVersion: Int = 8
    ) {
        let cleanEndpoint = endpoint
            .replacingOccurrences(of: "wss://", with: "")
            .replacingOccurrences(of: "https://", with: "")
            .split(separator: "/")
            .first
            .map(String.init) ?? ""
        guard !cleanEndpoint.isEmpty,
              !serverId.isEmpty,
              !userId.isEmpty,
              !sessionId.isEmpty,
              !token.isEmpty else {
            publishUI(stage: "error", label: "Credenciales de voz inválidas", connected: false, error: "invalid_credentials")
            emitEvent(["type": "fallback", "reason": "invalid_credentials"])
            return
        }
        let gwVer = max(8, min(9, gatewayVersion))

        stateQueue.async { [weak self] in
            guard let self else { return }
            self.stopInternal(emitClosed: false)
            // v12.21: Drop stale fallback/stopped events from prior session so the new proxy never inherits them!
            self.evtLock.lock()
            self.pendingEvents.removeAll(keepingCapacity: true)
            self.evtLock.unlock()
            self.sessionToken &+= 1
            let myToken = self.sessionToken

            self.endpoint = cleanEndpoint
            self.activeGatewayVersion = gwVer
            self.wsRetryAttempt = 0
            self.serverId = serverId
            self.channelId = channelId.isEmpty ? serverId : channelId
            self.userId = userId
            self.sessionId = sessionId
            self.token = token
            self.ssrc = 0
            self.seqAck = -1
            self.daveProtoVer = 0
            self.readySent = false
            self.udpReady = false
            self.ipDiscoveryDone = false
            self.ipDiscoveryAttempts = 0
            self.lastFailureReason = ""
            self.stateLock.lock()
            self._discordWebSpeaking = false
            self._discordWebSpeakingKnown = false
            self.stateLock.unlock()
            self.txQueue.sync {
                self.lastSpeakingState = false
                self.lastSpeakingSentAt = 0
                self.lastTxSentAt = 0
                self.quietFrameStreak = 0
                self.autoVadFloorDb = -48.0
                self.autoVadMinA = 0.0
                self.autoVadMinB = 0.0
                self.autoVadMinFrames = 0
                self.autoVadWarmupFrames = 0
                self.autoVadSpeechStreak = 0
            }
            self.setFlags(active: true, ready: false, udp: nil, updateUDP: true)

            self.openVoiceWebSocket(gatewayVersion: gwVer, expectedToken: myToken)
        }
    }

    private func openVoiceWebSocket(gatewayVersion gwVer: Int, expectedToken myToken: UInt64) {
        if let oldTask = wsTask {
            wsTask = nil
            oldTask.cancel(with: .normalClosure, reason: nil)
        }
        urlSession?.invalidateAndCancel()
        urlSession = nil

        guard let url = URL(string: "wss://\(endpoint)/?v=\(gwVer)") else {
            triggerFallback("bad_ws_url")
            return
        }

        activeGatewayVersion = gwVer

        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.setValue("https://discord.com", forHTTPHeaderField: "Origin")
        req.setValue(
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/134.0.0.0 Safari/537.36",
            forHTTPHeaderField: "User-Agent"
        )

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.waitsForConnectivity = false
        let session = URLSession(configuration: config)
        urlSession = session

        let task = session.webSocketTask(with: req)
        task.maximumMessageSize = 4 * 1024 * 1024
        wsTask = task
        task.resume()

        let statusLabel = wsRetryAttempt > 0
            ? "Reintentando Voice v\(gwVer) (\(wsRetryAttempt)/2)..."
            : "Conectando Voice v\(gwVer)..."
        publishUI(stage: "ws_connect", label: statusLabel, connected: false)
        emitEvent(["type": "status", "state": "connecting", "endpoint": endpoint])
        receiveNextWSMessage(expectedToken: myToken)
    }

    func stop(reason: String = "", preserveError: Bool = false) {
        stateQueue.async { [weak self] in
            guard let self else { return }
            let cleanReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
            let keepErr = preserveError || !cleanReason.isEmpty
            self.stopInternal(emitClosed: !keepErr)
            if keepErr {
                let errText = !cleanReason.isEmpty ? cleanReason : (self.lastFailureReason.isEmpty ? "ws_closed" : self.lastFailureReason)
                self.publishUI(stage: "fallback", label: "Fallback WebKit (\(errText))", connected: false, error: errText)
            }
        }
    }

    func recordJSBridgeTrace(stage: String, detail: String, isError: Bool = false) {
        stateQueue.async { [weak self] in
            guard let self else { return }
            if self.isTransportReady && !isError {
                return
            }
            let st = stage.isEmpty ? "trace" : stage
            let msg = detail.isEmpty ? st : detail
            if isError {
                self.publishUI(stage: st, label: msg, connected: false, error: msg)
            } else if !self.isTransportReady {
                self.publishUI(stage: st, label: msg, connected: false)
            }
        }
    }

    private func triggerFallback(_ reason: String) {
        let diag = "\(currentStage):\(reason)"
        publishUI(stage: "fallback", label: "Fallback WebKit (\(diag))", connected: false, error: diag)
        stopInternal(emitClosed: false)
        emitEvent(["type": "fallback", "reason": diag])
    }

    private func stopInternal(emitClosed: Bool) {
        sessionToken &+= 1
        setFlags(active: false, ready: false, udp: nil, updateUDP: true)
        readySent = false
        udpReady = false
        ipDiscoveryDone = false
        wsRetryAttempt = 0

        heartbeatTimer?.cancel()
        heartbeatTimer = nil
        ipDiscoveryTimer?.cancel()
        ipDiscoveryTimer = nil

        if let task = wsTask {
            task.cancel(with: .normalClosure, reason: nil)
            wsTask = nil
        }
        urlSession?.invalidateAndCancel()
        urlSession = nil

        if let conn = udpConn {
            conn.stateUpdateHandler = nil
            conn.cancel()
            udpConn = nil
        }

        stopTxPacer()
        stopAudioOutput()
        discord_rs_voice_stop()

        if emitClosed {
            publishUI(stage: "idle", label: "En espera de VC", connected: false)
            emitEvent(["type": "status", "state": "stopped"])
        }
    }

    // MARK: - Voice Gateway v8 WebSocket

    private func sendWSJSON(_ obj: [String: Any]) {
        guard let task = wsTask,
              let data = try? JSONSerialization.data(withJSONObject: obj),
              let text = String(data: data, encoding: .utf8) else {
            return
        }
        task.send(.string(text)) { _ in }
    }

    private func sendWSBinary(_ data: Data) {
        guard let task = wsTask else { return }
        task.send(.data(data)) { _ in }
    }

    private func dispatchRustActionsJSON(_ jsonPtr: UnsafeMutablePointer<CChar>?) {
        guard let jsonPtr else { return }
        let text = String(cString: jsonPtr)
        discord_rs_free_string(jsonPtr)
        guard let data = text.data(using: .utf8),
              let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
            return
        }
        for act in arr {
            let kind = (act["type"] as? String) ?? ""
            if kind == "bin", let b64 = act["b64"] as? String, let raw = Data(base64Encoded: b64) {
                sendWSBinary(raw)
            } else if kind == "json", let txt = act["text"] as? String, let task = wsTask {
                task.send(.string(txt)) { _ in }
            }
        }
    }

    private func receiveNextWSMessage(expectedToken: UInt64) {
        guard let task = wsTask else { return }
        task.receive { [weak self] result in
            guard let self else { return }
            self.stateQueue.async {
                guard self.sessionToken == expectedToken, self.isActive, self.wsTask === task else { return }
                switch result {
                case .failure(let err):
                    let code = task.closeCode.rawValue
                    let httpStatus = (task.response as? HTTPURLResponse)?.statusCode ?? 0
                    let reasonTxt = task.closeReason.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                    let httpTag = httpStatus > 0 ? "http\(httpStatus)_" : ""
                    let detail = "ws_code_\(code)_\(httpTag)\(reasonTxt.isEmpty ? err.localizedDescription : reasonTxt)"
                    if !self.readySent {
                        // v12.21: 4006 (Session no longer valid) -> ask Discord Web to re-identify cleanly on SHAKAZ UDP
                        // instead of retrying the dead token and locking into WebKit fallback!
                        if code == 4006 {
                            self.publishUI(stage: "ws_reid", label: "Renovando sesión Voice...", connected: false)
                            self.stopInternal(emitClosed: false)
                            self.emitEvent(["type": "reconnect", "code": 4006, "reason": detail])
                            return
                        }
                        // Auto-retry transient cold-start or v9 rejection with v8 before falling back to WebKit
                        if self.wsRetryAttempt < 2, !self.endpoint.isEmpty {
                            self.wsRetryAttempt += 1
                            let nextVer = 8
                            let delaySec: Double = (self.wsRetryAttempt == 1) ? 0.22 : 0.48
                            self.publishUI(
                                stage: "ws_retry",
                                label: "Reintentando Voice v\(nextVer) (\(self.wsRetryAttempt)/2)...",
                                connected: false
                            )
                            self.stateQueue.asyncAfter(deadline: .now() + delaySec) { [weak self] in
                                guard let self, self.sessionToken == expectedToken, self.isActive, !self.readySent else { return }
                                self.openVoiceWebSocket(gatewayVersion: nextVer, expectedToken: expectedToken)
                            }
                            return
                        }
                        self.triggerFallback(detail)
                    } else {
                        // v12.21: Mid-call WS drop -> tell JS proxy to close with 4006 so Discord Web auto-reconnects
                        // straight back into SHAKAZ UDP instead of leaving a zombie proxy that falls back to WebKit!
                        let reconnectCode = (code >= 4000 && code <= 4099) ? code : 4006
                        self.publishUI(stage: "ws_reid", label: "Reconectando Voice (\(reconnectCode))...", connected: false)
                        self.stopInternal(emitClosed: false)
                        self.emitEvent(["type": "reconnect", "code": reconnectCode, "reason": detail])
                    }
                case .success(let msg):
                    switch msg {
                    case .string(let text):
                        self.handleWSText(text, expectedToken: expectedToken)
                    case .data(let data):
                        self.handleWSBinary(data)
                    @unknown default:
                        break
                    }
                    if self.sessionToken == expectedToken && self.isActive && self.wsTask === task {
                        self.receiveNextWSMessage(expectedToken: expectedToken)
                    }
                }
            }
        }
    }

    private func handleWSText(_ text: String, expectedToken: UInt64) {
        guard let data = text.data(using: .utf8),
              let msg = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let op = (msg["op"] as? NSNumber)?.intValue else {
            return
        }
        if let seq = (msg["seq"] as? NSNumber)?.intValue {
            seqAck = seq
        }
        let d = msg["d"] as? [String: Any] ?? [:]

        switch op {
        case 8: // Hello
            publishUI(stage: "ws_hello", label: "Identificando en Voice...", connected: false)
            let intervalMs = max(5000.0, (d["heartbeat_interval"] as? NSNumber)?.doubleValue ?? 13750.0)
            startHeartbeat(intervalSec: min(intervalMs / 1000.0, 15.0), expectedToken: expectedToken)
            var identifyData: [String: Any] = [
                "server_id": serverId,
                "user_id": userId,
                "session_id": sessionId,
                "token": token,
                "video": false,
                "max_dave_protocol_version": 1
            ]
            if !channelId.isEmpty {
                identifyData["channel_id"] = channelId
            }
            sendWSJSON([
                "op": 0,
                "d": identifyData
            ])

        case 3: // Server-requested immediate Heartbeat
            let nonce = Int(Date().timeIntervalSince1970 * 1000)
            var hb: [String: Any] = ["t": nonce]
            if seqAck >= 0 { hb["seq_ack"] = seqAck }
            sendWSJSON(["op": 3, "d": hb])

        case 2: // Ready
            guard let ssrcVal = (d["ssrc"] as? NSNumber)?.uint32Value,
                  let ip = d["ip"] as? String,
                  let portVal = (d["port"] as? NSNumber)?.intValue,
                  portVal > 0 && portVal < 65536 else {
                triggerFallback("bad_ready_payload")
                return
            }
            let modes = (d["modes"] as? [String]) ?? []
            guard modes.contains("aead_xchacha20_poly1305_rtpsize") else {
                triggerFallback("no_aead_xchacha20_mode")
                return
            }
            ssrc = ssrcVal
            let uid = UInt64(userId) ?? 0
            let cid = UInt64(channelId) ?? UInt64(serverId) ?? 0
            _ = discord_rs_voice_reset(uid, cid, ssrcVal, 1)
            publishUI(stage: "udp_connect", label: "Abriendo UDP NAT64/IPv4...", connected: false)
            emitEvent(["type": "ws_relay", "raw": text])
            openNWUDPAndDiscoverIP(host: ip, port: UInt16(portVal), ssrc: ssrcVal, expectedToken: expectedToken)

        case 4: // Session Description
            guard let keyArr = d["secret_key"] as? [NSNumber], keyArr.count == 32 else {
                triggerFallback("bad_secret_key")
                return
            }
            let keyBytes = keyArr.map { $0.uint8Value }
            let daveVer = UInt16(max(0, (d["dave_protocol_version"] as? NSNumber)?.intValue ?? 0))
            let mediaSessionId = (d["media_session_id"] as? String) ?? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            daveProtoVer = daveVer
            let uid = UInt64(userId) ?? 0
            let cid = UInt64(channelId) ?? UInt64(serverId) ?? 0

            let cfgOK = keyBytes.withUnsafeBufferPointer { buf -> Bool in
                guard let base = buf.baseAddress else { return false }
                return discord_rs_voice_configure_session(uid, cid, ssrc, daveVer, base, buf.count)
            }
            guard cfgOK else {
                triggerFallback("rust_init_failed")
                return
            }
            readySent = true
            setFlags(active: true, ready: true, udp: udpConn, updateUDP: true)
            startTxPacer()
            startAudioOutput()

            // Immediately punch NAT pinhole with 1 silence packet so SFU opens our SSRC path right away
            if let conn = udpConn {
                txQueue.async { [weak self] in
                    guard let self, self.isTransportReady else { return }
                    self.sendSingleSilencePacketLocked(conn: conn)
                }
            }

            let daveTxt = daveVer > 0 ? "DAVE E2EE" : "AEAD"
            publishUI(stage: "connected", label: "CONECTADO · >0 dBFS UDP (\(daveTxt))", connected: true)
            refreshTelemetryIfNeeded(force: true)
            emitEvent([
                "type": "status",
                "state": "connected",
                "ssrc": Int(ssrc),
                "daveProto": Int(daveVer),
                "mediaSessionId": mediaSessionId,
                "mode": "aead_xchacha20_poly1305_rtpsize"
            ])

        case 5: // Speaking
            if let ssrcVal = (d["ssrc"] as? NSNumber)?.uint32Value,
               let uid = Self.parseVoiceUserId(d["user_id"]) {
                discord_rs_voice_set_ssrc_user(ssrcVal, uid)
            }
            emitEvent(["type": "ws_relay", "raw": text])

        case 12: // Video/Audio streams: maps audio_ssrc -> user_id for users who were ALREADY in the VC
            // (Discord does not re-send op 5 for them). Without this per-user local mute / volume never matched.
            if let ssrcVal = (d["audio_ssrc"] as? NSNumber)?.uint32Value, ssrcVal != 0,
               let uid = Self.parseVoiceUserId(d["user_id"]) {
                discord_rs_voice_set_ssrc_user(ssrcVal, uid)
            }
            emitEvent(["type": "ws_relay", "raw": text])

        case 6: // Heartbeat Ack
            emitEvent(["type": "ws_relay", "raw": text])

        case 11: // Clients Connect
            if let ids = d["user_ids"] as? [String],
               let arrData = try? JSONSerialization.data(withJSONObject: ids),
               let arrStr = String(data: arrData, encoding: .utf8) {
                arrStr.withCString { cStr in
                    discord_rs_voice_clients_connect_json(cStr)
                }
            }
            emitEvent(["type": "ws_relay", "raw": text])

        case 13: // Client Disconnect
            if let uidStr = d["user_id"] as? String, let uid = UInt64(uidStr) {
                discord_rs_voice_client_disconnect(uid)
            }
            emitEvent(["type": "ws_relay", "raw": text])

        case 18, 20: // Client Flags / Client Platform
            emitEvent(["type": "ws_relay", "raw": text])

        case 21: // dave_protocol_prepare_transition
            let trId = UInt16(max(0, (d["transition_id"] as? NSNumber)?.intValue ?? 0))
            let pv = UInt16(max(0, (d["protocol_version"] as? NSNumber)?.intValue ?? 0))
            daveProtoVer = pv
            dispatchRustActionsJSON(discord_rs_voice_dave_prepare_transition(trId, pv))

        case 22: // dave_protocol_execute_transition
            let trId = UInt16(max(0, (d["transition_id"] as? NSNumber)?.intValue ?? 0))
            _ = discord_rs_voice_dave_execute_transition(trId)
            refreshTelemetryIfNeeded(force: true)

        case 24: // dave_protocol_prepare_epoch
            let ep = UInt64(max(0, (d["epoch"] as? NSNumber)?.int64Value ?? 0))
            let pv = UInt16(max(0, (d["protocol_version"] as? NSNumber)?.intValue ?? 0))
            daveProtoVer = pv
            dispatchRustActionsJSON(discord_rs_voice_dave_prepare_epoch(ep, pv))

        default:
            break
        }
    }

    private static func parseVoiceUserId(_ raw: Any?) -> UInt64? {
        if let str = raw as? String { return UInt64(str) }
        if let num = raw as? NSNumber { return num.uint64Value }
        return nil
    }

    private func handleWSBinary(_ data: Data) {
        guard data.count >= 3 else { return }
        // Voice Gateway v8: every binary frame starts with big-endian u16 sequence number
        let seq = (UInt16(data[0]) << 8) | UInt16(data[1])
        self.seqAck = Int(seq)
        data.withUnsafeBytes { raw in
            guard let ptr = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            let actions = discord_rs_voice_dave_handle_binary(ptr, data.count)
            dispatchRustActionsJSON(actions)
        }
        refreshTelemetryIfNeeded(force: false)
    }

    private func startHeartbeat(intervalSec: TimeInterval, expectedToken: UInt64) {
        heartbeatTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + intervalSec, repeating: intervalSec)
        timer.setEventHandler { [weak self] in
            guard let self, self.sessionToken == expectedToken, self.isActive else { return }
            let nonce = Int(Date().timeIntervalSince1970 * 1000)
            var payload: [String: Any] = ["t": nonce]
            if self.seqAck >= 0 {
                payload["seq_ack"] = self.seqAck
            }
            self.sendWSJSON(["op": 3, "d": payload])
            self.refreshTelemetryIfNeeded(force: true)

            // NAT pinhole keepalive every >20s while idle
            if self.isTransportReady, let conn = self.currentUDPConn() {
                self.txQueue.async { [weak self] in
                    guard let self, self.isTransportReady else { return }
                    if CFAbsoluteTimeGetCurrent() - self.lastTxSentAt > 20.0 {
                        self.sendSingleSilencePacketLocked(conn: conn)
                    }
                }
            }
        }
        timer.resume()
        heartbeatTimer = timer
    }

    // MARK: - Apple Network.framework UDP + 4x Retry Discord IP Discovery (IPv4 + IPv6 + Cellular NAT64)

    private func openNWUDPAndDiscoverIP(host: String, port: UInt16, ssrc: UInt32, expectedToken: UInt64) {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else {
            triggerFallback("invalid_udp_port")
            return
        }
        let params = NWParameters.udp
        params.serviceClass = .interactiveVoice
        let conn = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: params)
        self.udpConn = conn

        conn.stateUpdateHandler = { [weak self] newState in
            guard let self else { return }
            self.stateQueue.async {
                guard self.sessionToken == expectedToken, self.isActive else { return }
                switch newState {
                case .ready:
                    if !self.udpReady {
                        self.udpReady = true
                        self.publishUI(stage: "ip_discovery", label: "Descubriendo IP UDP...", connected: false)
                        self.startUDPReceiveLoop(conn: conn, expectedToken: expectedToken)
                        self.beginIPDiscoveryWithRetries(conn: conn, ssrc: ssrc, expectedToken: expectedToken)
                    }
                case .failed(let err):
                    if !self.readySent {
                        self.triggerFallback("nw_udp_failed_\(err.localizedDescription)")
                    }
                case .waiting(let err):
                    // Network path momentarily constrained; let retries/watchdog decide before failing
                    self.lastFailureReason = "nw_waiting:\(err.localizedDescription)"
                default:
                    break
                }
            }
        }
        conn.start(queue: udpQueue)
    }

    private func beginIPDiscoveryWithRetries(conn: NWConnection, ssrc: UInt32, expectedToken: UInt64) {
        ipDiscoveryAttempts = 0
        ipDiscoveryDone = false
        sendIPDiscoveryOnce(conn: conn, ssrc: ssrc)

        ipDiscoveryTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + 0.75, repeating: 0.75)
        timer.setEventHandler { [weak self] in
            guard let self, self.sessionToken == expectedToken, self.isActive else { return }
            if self.ipDiscoveryDone {
                self.ipDiscoveryTimer?.cancel()
                self.ipDiscoveryTimer = nil
                return
            }
            self.ipDiscoveryAttempts += 1
            if self.ipDiscoveryAttempts >= 5 {
                self.ipDiscoveryTimer?.cancel()
                self.ipDiscoveryTimer = nil
                self.triggerFallback("ip_discovery_timeout_5x")
                return
            }
            self.sendIPDiscoveryOnce(conn: conn, ssrc: ssrc)
        }
        timer.resume()
        ipDiscoveryTimer = timer
    }

    private func sendIPDiscoveryOnce(conn: NWConnection, ssrc: UInt32) {
        var req = Data(count: 74)
        req[0] = 0x00; req[1] = 0x01 // Request
        req[2] = 0x00; req[3] = 0x46 // Length = 70
        let ssrcBE = ssrc.bigEndian
        withUnsafeBytes(of: ssrcBE) { bytes in
            for i in 0..<4 { req[4 + i] = bytes[i] }
        }
        conn.send(content: req, completion: .contentProcessed { _ in })
    }

    private func startUDPReceiveLoop(conn: NWConnection, expectedToken: UInt64) {
        conn.receiveMessage { [weak self] content, _, _, error in
            guard let self else { return }
            if let data = content, !data.isEmpty {
                if !self.ipDiscoveryDone && data.count >= 74 && data[0] == 0x00 && data[1] == 0x02 {
                    self.handleIPDiscoveryResponse(data, expectedToken: expectedToken)
                } else if self.isTransportReady {
                    data.withUnsafeBytes { raw in
                        guard let ptr = raw.bindMemory(to: UInt8.self).baseAddress else { return }
                        _ = discord_rs_voice_ingest_rx_packet(ptr, data.count)
                    }
                }
            }
            if error == nil && self.isActive {
                self.startUDPReceiveLoop(conn: conn, expectedToken: expectedToken)
            }
        }
    }

    private func handleIPDiscoveryResponse(_ resp: Data, expectedToken: UInt64) {
        stateQueue.async { [weak self] in
            guard let self, self.sessionToken == expectedToken, self.isActive, !self.ipDiscoveryDone else { return }
            let ipSlice = resp.subdata(in: 8..<72)
            let extIP = String(decoding: ipSlice.prefix(while: { $0 != 0 }), as: UTF8.self)
            let extPort = (UInt16(resp[72]) << 8) | UInt16(resp[73])
            guard !extIP.isEmpty, extPort > 0 else {
                self.triggerFallback("ip_discovery_parse_failed")
                return
            }
            self.ipDiscoveryDone = true
            self.ipDiscoveryTimer?.cancel()
            self.ipDiscoveryTimer = nil
            self.publishUI(stage: "select_protocol", label: "Negociando AEAD + DAVE...", connected: false)
            self.sendWSJSON([
                "op": 1,
                "d": [
                    "protocol": "udp",
                    "data": [
                        "address": extIP,
                        "port": Int(extPort),
                        "mode": "aead_xchacha20_poly1305_rtpsize"
                    ],
                    "codecs": [
                        [
                            "name": "opus",
                            "type": "audio",
                            "priority": 1000,
                            "payload_type": 120,
                            "encode": true,
                            "decode": true
                        ]
                    ]
                ]
            ])
        }
    }

    // MARK: - Unclipped Float32 TX (50 Hz realtime from WKWebView AudioWorklet / Bus tap)

    private func sendSingleSilencePacketLocked(conn: NWConnection) {
        var outPkt = [UInt8](repeating: 0, count: 256)
        let pktLen: Int = outPkt.withUnsafeMutableBytes { outBuf in
            guard let oPtr = outBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return discord_rs_voice_encode_silence_packet(oPtr, outBuf.count)
        }
        if pktLen > 0 {
            conn.send(content: Data(outPkt[0..<pktLen]), completion: .contentProcessed { _ in })
            lastTxSentAt = CFAbsoluteTimeGetCurrent()
        }
    }

    private func emitSilenceTailAndStopSpeakingLocked(conn: NWConnection) {
        guard lastSpeakingState else { return }
        for _ in 0..<5 {
            sendSingleSilencePacketLocked(conn: conn)
        }
        lastSpeakingState = false
        lastSpeakingSentAt = CFAbsoluteTimeGetCurrent()
        quietFrameStreak = 0
        let curSSRC = Int(self.ssrc)
        stateQueue.async { [weak self] in
            self?.sendWSJSON([
                "op": 5,
                "d": [
                    "speaking": 0,
                    "delay": 0,
                    "ssrc": curSSRC
                ]
            ])
        }
    }

    private func startTxPacer() {
        txQueue.async { [weak self] in
            guard let self else { return }
            self.txPacerTimer?.cancel()
            self.txFrameQueue.removeAll(keepingCapacity: true)
            self.txPrimed = false
            self.txEmptyStreak = 0
            self.txAuthSourceActiveAt = 0
            self.setLatestTxPeakDb(-80.0)
            let timer = DispatchSource.makeTimerSource(flags: .strict, queue: self.txQueue)
            timer.schedule(deadline: .now() + .milliseconds(20), repeating: .milliseconds(20), leeway: .milliseconds(1))
            timer.setEventHandler { [weak self] in
                self?.drainOnePacedTxFrameLocked()
            }
            timer.resume()
            self.txPacerTimer = timer
        }
    }

    private func stopTxPacer() {
        txQueue.async { [weak self] in
            guard let self else { return }
            self.txPacerTimer?.cancel()
            self.txPacerTimer = nil
            self.txFrameQueue.removeAll(keepingCapacity: false)
            self.txPrimed = false
            self.txEmptyStreak = 0
            self.txAuthSourceActiveAt = 0
            self.setLatestTxPeakDb(-80.0)
        }
    }

    private func drainOnePacedTxFrameLocked() {
        guard isTransportReady, let conn = currentUDPConn() else {
            txFrameQueue.removeAll(keepingCapacity: true)
            txPrimed = false
            txEmptyStreak = 0
            return
        }
        let audioState = readAudioState()
        if audioState.selfMute {
            txFrameQueue.removeAll(keepingCapacity: true)
            txPrimed = false
            txEmptyStreak = 0
            setLatestTxPeakDb(-80.0)
            emitSilenceTailAndStopSpeakingLocked(conn: conn)
            return
        }
        if !txPrimed {
            // 60 ms (3-frame) jitter cushion absorbs 40ms AudioWorklet batches & WKWebView IPC jitter
            if txFrameQueue.count < 3 {
                return
            }
            txPrimed = true
            txEmptyStreak = 0
        }
        if txFrameQueue.isEmpty {
            // v12.9 ANTI-STUTTER HYSTERESIS: NEVER reset txPrimed on a single 1..7 tick clock-drift gap!
            // Previously resetting txPrimed=false on 1 empty tick caused a 40ms stall every ~40-80ms (25 Hz buzz).
            txEmptyStreak += 1
            if txEmptyStreak >= 8 {
                txPrimed = false
                setLatestTxPeakDb(-80.0)
                emitSilenceTailAndStopSpeakingLocked(conn: conn)
            }
            return
        }
        txEmptyStreak = 0
        let item = txFrameQueue.removeFirst()

        var outPkt = [UInt8](repeating: 0, count: 1600)
        var peakDb: Float = -80.0
        var rmsDb: Float = -80.0
        var txRmsLinear: Float = 0.0
        let floatCount = item.pcm.count / MemoryLayout<Float>.size
        guard floatCount > 0 else { return }

        let vad = readVadState()
        let baseG = item.gain.isFinite ? item.gain : 1.0

        item.pcm.withUnsafeBytes { rawBuf in
            guard let fPtr = rawBuf.bindMemory(to: Float.self).baseAddress else { return }
            var sumSq: Float = 0.0
            var idx = 0
            while idx < floatCount {
                let v = fPtr[idx] * baseG
                sumSq += v * v
                idx += 2
            }
            let countSampled = max(1, (floatCount + 1) / 2)
            let rms = sqrtf(sumSq / Float(countSampled))
            txRmsLinear = rms
            if rms > 0.00001 {
                rmsDb = max(-80.0, min(20.0, 20.0 * log10f(rms)))
            }
        }

        // v12.25 REAL TX VOICE PROCESSING (applied to ACTUAL UDP TX audio sent to remote listeners!):
        // 1) Far-End Acoustic Echo Suppressor (honors Discord's "Cancelación de eco" toggle 1:1)
        var echoThresholdBoostDb: Float = 0.0
        if vad.echoCancellation && !vad.mp3Playing && vad.farEndRms > 0.0025 {
            // Double-talk ratio: if local mic is quieter than far-end speaker * 1.45, suppress echo cleanly!
            let echoCeiling = vad.farEndRms * 1.45
            if txRmsLinear < echoCeiling {
                let ratio = max(0.0 as Float, min(1.0 as Float, txRmsLinear / max(0.0001 as Float, echoCeiling)))
                let targetEchoGain: Float = ratio < 0.55 ? 0.0 : (ratio - 0.55) * 0.45
                txEchoGain = txEchoGain * 0.45 + targetEchoGain * 0.55
                echoThresholdBoostDb = 14.0
            } else {
                // Strong near-end double-talk -> open smoothly
                txEchoGain = txEchoGain * 0.35 + 1.0 * 0.65
                echoThresholdBoostDb = 4.0
            }
        } else {
            txEchoGain = txEchoGain * 0.35 + 1.0 * 0.65
        }
        if txEchoGain < 0.005 { txEchoGain = 0.0 }

        // 2) Real-Time Adaptive Noise Suppressor (honors Discord's "Supresión de ruido / Krisp" toggle 1:1)
        if vad.noiseSuppression && !vad.mp3Playing {
            let sampleFloor = max(-76.0 as Float, rmsDb)
            if sampleFloor < txNoiseMinA { txNoiseMinA = sampleFloor }
            if sampleFloor < txNoiseMinB { txNoiseMinB = sampleFloor }
            txNoiseMinFrames += 1
            if txNoiseMinFrames >= 25 {
                txNoiseMinFrames = 0
                let minRef = min(txNoiseMinA, txNoiseMinB)
                if minRef < -14.0 {
                    let clampedMin = max(-74.0 as Float, min(-22.0 as Float, minRef))
                    txNoiseFloorDb = txNoiseFloorDb * 0.35 + clampedMin * 0.65
                }
                txNoiseMinA = txNoiseMinB
                txNoiseMinB = 0.0
            } else if !lastSpeakingState && sampleFloor < txNoiseFloorDb {
                txNoiseFloorDb = txNoiseFloorDb * 0.80 + sampleFloor * 0.20
            }

            let snrDb = rmsDb - txNoiseFloorDb
            let targetNsGain: Float
            if vad.discordWebSpeakingKnown && vad.discordWebSpeaking {
                // Keep active Discord-confirmed speech smooth (never chop quiet -12.5 dB Hook voice!)
                targetNsGain = snrDb >= 6.0 ? 1.0 : max(0.35 as Float, 0.35 + max(0.0 as Float, snrDb) * 0.11)
            } else if snrDb >= 9.0 {
                targetNsGain = 1.0
            } else if snrDb <= 3.0 {
                targetNsGain = 0.0
            } else {
                let norm = (snrDb - 3.0) / 6.0
                targetNsGain = norm * norm
            }
            let coeff: Float = targetNsGain > txNsGain ? 0.65 : 0.20
            txNsGain += coeff * (targetNsGain - txNsGain)
            if txNsGain < 0.005 { txNsGain = 0.0 }
        } else {
            txNsGain = 1.0
        }

        let dspGain = txNsGain * txEchoGain

        // 3) v12.27 1:1 DISCORD WEB OP:5 SPEAKING LOCK + SMOOTH FALLBACK VAD:
        // If Discord Web on DC #1 has reported its own op:5 speaking state (computed directly from
        // Discord's exact Input Sensitivity slider, 0 dB cutoff, Auto VAD, Krisp, PTT & Mute):
        //   - speaking == false -> 100% SILENT on remote multi (ZERO packets!)
        //   - speaking == true  -> 100% SMOOTH speech (ZERO chopping even at -12.5 dB Hook gain!)
        let vadLevelDb: Float = max(-100.0, rmsDb - 4.0)
        let isActiveSpeech: Bool
        let hangFrames: Int
        if vad.mp3Playing {
            let openDb: Float = -64.0
            let closeDb: Float = -66.0
            hangFrames = 30
            isActiveSpeech = lastSpeakingState ? (rmsDb > closeDb) : (rmsDb > openDb)
        } else if vad.discordWebSpeakingKnown {
            hangFrames = 2
            isActiveSpeech = vad.discordWebSpeaking && (txEchoGain >= 0.05)
        } else if !vad.vadAuto {
            let openDb = max(-100.0, min(0.0, vad.vadThresholdDb)) + echoThresholdBoostDb
            let closeDb = openDb - 5.0
            hangFrames = 14
            if vad.vadThresholdDb >= -0.5 {
                isActiveSpeech = false
            } else {
                isActiveSpeech = lastSpeakingState ? (vadLevelDb > closeDb) : (vadLevelDb > openDb)
            }
        } else {
            let clampedSampleDb = max(-76.0 as Float, vadLevelDb)
            if clampedSampleDb < autoVadMinA { autoVadMinA = clampedSampleDb }
            if clampedSampleDb < autoVadMinB { autoVadMinB = clampedSampleDb }
            if autoVadWarmupFrames < 10 {
                autoVadWarmupFrames += 1
                if clampedSampleDb < -18.0 {
                    let clampedSeed = max(-76.0 as Float, min(-24.0 as Float, clampedSampleDb))
                    autoVadFloorDb = (autoVadWarmupFrames == 1)
                        ? clampedSeed
                        : (autoVadFloorDb * 0.65 + clampedSeed * 0.35)
                }
            } else if !lastSpeakingState && clampedSampleDb < autoVadFloorDb {
                autoVadFloorDb = autoVadFloorDb * 0.80 + clampedSampleDb * 0.20
            }
            autoVadMinFrames += 1
            if autoVadMinFrames >= 30 {
                autoVadMinFrames = 0
                let minRef = min(autoVadMinA, autoVadMinB)
                if minRef < -10.0 {
                    let clampedMin = max(-76.0 as Float, min(-22.0 as Float, minRef))
                    autoVadFloorDb = autoVadFloorDb * 0.30 + clampedMin * 0.70
                }
                autoVadMinA = autoVadMinB
                autoVadMinB = 0.0
            }
            let marginDb: Float = vad.noiseSuppression ? 9.5 : 6.5
            let minFloorDb: Float = -58.0
            let openDb = max(minFloorDb, min(-14.0 as Float, autoVadFloorDb + marginDb)) + echoThresholdBoostDb
            let closeDb = openDb - 5.5
            hangFrames = 18
            if lastSpeakingState {
                isActiveSpeech = (vadLevelDb > closeDb) && (dspGain >= 0.02)
                if !isActiveSpeech { autoVadSpeechStreak = 0 }
            } else if vadLevelDb > (openDb + 3.0) && dspGain >= 0.05 {
                autoVadSpeechStreak = 2
                isActiveSpeech = true
            } else if vadLevelDb > openDb && dspGain >= 0.05 {
                autoVadSpeechStreak = min(10, autoVadSpeechStreak + 1)
                isActiveSpeech = (autoVadSpeechStreak >= 2)
            } else {
                autoVadSpeechStreak = 0
                isActiveSpeech = false
            }
        }

        // Fast-path silence: NEVER encode or send RTP packets when truly silent/gated (saves CPU + 100% silent on multi!)
        if !isActiveSpeech && !lastSpeakingState {
            setLatestTxPeakDb(-80.0)
            refreshTelemetryIfNeeded(force: false)
            return
        }

        if txDspScratch.count < floatCount {
            txDspScratch = [Float](repeating: 0.0, count: floatCount)
        }
        let sampleDspGain: Float = vad.mp3Playing ? 1.0 : dspGain
        let effGain = baseG * sampleDspGain
        item.pcm.withUnsafeBytes { rawBuf in
            guard let fPtr = rawBuf.bindMemory(to: Float.self).baseAddress else { return }
            for i in 0..<floatCount {
                txDspScratch[i] = fPtr[i] * sampleDspGain
            }
        }

        let pktLen: Int = txDspScratch.withUnsafeBufferPointer { srcBuf in
            guard let fPtr = srcBuf.baseAddress else { return 0 }
            return outPkt.withUnsafeMutableBytes { outBuf in
                guard let oPtr = outBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return discord_rs_voice_encode_tx_packet(
                    fPtr,
                    floatCount,
                    baseG,
                    item.bitrateBps,
                    oPtr,
                    outBuf.count,
                    &peakDb
                )
            }
        }
        setLatestTxPeakDb(effGain < 0.005 ? -80.0 : peakDb)
        guard pktLen > 0 else { return }

        if isActiveSpeech {
            quietFrameStreak = 0
            if !lastSpeakingState {
                lastSpeakingState = true
                lastSpeakingSentAt = CFAbsoluteTimeGetCurrent()
                let curSSRC = Int(self.ssrc)
                stateQueue.async { [weak self] in
                    self?.sendWSJSON([
                        "op": 5,
                        "d": [
                            "speaking": 1,
                            "delay": 0,
                            "ssrc": curSSRC
                        ]
                    ])
                }
            }
            conn.send(content: Data(outPkt[0..<pktLen]), completion: .contentProcessed { _ in })
            lastTxSentAt = CFAbsoluteTimeGetCurrent()
        } else if lastSpeakingState {
            quietFrameStreak += 1
            if quietFrameStreak <= hangFrames && dspGain >= 0.01 {
                conn.send(content: Data(outPkt[0..<pktLen]), completion: .contentProcessed { _ in })
                lastTxSentAt = CFAbsoluteTimeGetCurrent()
            } else {
                emitSilenceTailAndStopSpeakingLocked(conn: conn)
            }
        }
        refreshTelemetryIfNeeded(force: false)
    }

    func sendTxPCMBase64(
        _ pcmB64: String,
        txGain: Float,
        bitrateBps: Int32,
        source: String = "legacy",
        completion: ((Float) -> Void)? = nil
    ) {
        guard isTransportReady, let raw = Data(base64Encoded: pcmB64) else {
            completion?(-80.0)
            return
        }
        let frameBytes = 1920 * MemoryLayout<Float>.size // 7680 bytes = 20 ms stereo @ 48 kHz
        let frameCount = raw.count / frameBytes
        guard frameCount >= 1 else {
            completion?(-80.0)
            return
        }

        // Split 1..N batched 20ms frames into the paced FIFO queue (zero IPC blocking!)
        var slices: [TxQueuedFrame] = []
        slices.reserveCapacity(min(frameCount, 6))
        let maxSlices = min(frameCount, 6)
        for i in 0..<maxSlices {
            let start = i * frameBytes
            let end = start + frameBytes
            slices.append(TxQueuedFrame(pcm: raw.subdata(in: start..<end), gain: txGain, bitrateBps: bitrateBps))
        }
        let isAuthoritative = (source == "v129_tx")

        txQueue.async { [weak self] in
            guard let self, self.isTransportReady else { return }
            let now = CFAbsoluteTimeGetCurrent()
            if isAuthoritative {
                self.txAuthSourceActiveAt = now
            } else if (now - self.txAuthSourceActiveAt) < 2.5 {
                // v12.9 SINGLE-SOURCE GUARD: drop duplicate/out-of-order frames from legacy Lander Guard Hook
                // while our authoritative AudioWorklet TX tap (`v129_tx`) is live!
                return
            }
            let audioState = self.readAudioState()
            if audioState.selfMute {
                self.txFrameQueue.removeAll(keepingCapacity: true)
                self.txPrimed = false
                self.txEmptyStreak = 0
                if let conn = self.currentUDPConn() {
                    self.emitSilenceTailAndStopSpeakingLocked(conn: conn)
                }
                return
            }
            self.txFrameQueue.append(contentsOf: slices)
            // Keep max latency <= 280 ms (14 frames): trim oldest frames smoothly only on extreme burst
            if self.txFrameQueue.count > 14 {
                let dropN = self.txFrameQueue.count - 6
                self.txFrameQueue.removeFirst(dropN)
            }
        }

        // Reply immediately with latest Rust-measured peak so JS never stalls or drops frames on IPC!
        completion?(latestTxPeakDb)
    }

    // MARK: - CoreAudio RX Output (Unified Single-Engine Hosting + Standalone Auto-Rebuild)

    private var _isUnifiedHostActive: Bool = false

    var isUnifiedHostActive: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isUnifiedHostActive
    }

    /// Creates a real-time safe 48 kHz Float32 Stereo AVAudioSourceNode pulling directly from the
    /// Rust per-SSRC summing mixer. Used by BOTH the unified BT A2DP engine (in DiscordVoiceModule)
    /// and the standalone playback-only engine (when WebKit owns mic capture without headphones).
    func makeRXSourceNode() -> (AVAudioSourceNode, AVAudioFormat)? {
        guard let fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: false) else {
            return nil
        }
        let node = AVAudioSourceNode(format: fmt) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard abl.count >= 2,
                  let outL = abl[0].mData?.assumingMemoryBound(to: Float.self),
                  let outR = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            let frames = Int(frameCount)
            guard let self, self.isActive else {
                memset(outL, 0, frames * MemoryLayout<Float>.size)
                memset(outR, 0, frames * MemoryLayout<Float>.size)
                return noErr
            }
            let st = self.readAudioState()
            _ = discord_rs_voice_mix_rx_output(outL, outR, frames, st.remoteGain, st.selfDeaf)
            if !st.selfDeaf && frames > 0 {
                var sumSq: Float = 0.0
                var i = 0
                let stride = max(1, frames / 32)
                var count = 0
                while i < frames {
                    let s = 0.5 * (outL[i] + outR[i])
                    sumSq += s * s
                    count += 1
                    i += stride
                }
                let rxRms = count > 0 ? sqrtf(sumSq / Float(count)) : 0.0
                self.updateFarEndRmsEnvelope(rxRms)
            } else {
                self.updateFarEndRmsEnvelope(0.0)
            }
            return noErr
        }
        return (node, fmt)
    }

    /// Called by DiscordVoiceModule when starting/stopping the single unified AVAudioEngine (BT A2DP
    /// mic + RX playback + Apple VoiceProcessingIO) so two AVAudioEngine instances NEVER collide in CoreAudio.
    func setUnifiedAudioHostActive(_ active: Bool, resumeStandaloneIfActive: Bool = false) {
        stateLock.lock()
        _isUnifiedHostActive = active
        stateLock.unlock()

        if active {
            stopAudioOutput()
        } else if resumeStandaloneIfActive && isActive {
            scheduleStandaloneAudioOutputRebuild(delaySec: 0.14)
        }
    }

    /// Ensures standalone RX playback is running after AVAudioSession route/category changes.
    func ensureAudioOutputRunning() {
        guard isActive, !isUnifiedHostActive else { return }
        scheduleStandaloneAudioOutputRebuild(delaySec: 0.14)
    }

    private func scheduleStandaloneAudioOutputRebuild(delaySec: Double) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.audioOutputRebuildWorkItem?.cancel()
            let item = DispatchWorkItem { [weak self] in
                guard let self, self.isActive, !self.isUnifiedHostActive else { return }
                self.startAudioOutput()
            }
            self.audioOutputRebuildWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + delaySec, execute: item)
        }
    }

    private func startAudioOutput() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isActive else { return }
            self.audioOutputRebuildWorkItem?.cancel()
            self.audioOutputRebuildWorkItem = nil

            if self.isUnifiedHostActive {
                // Unified BT A2DP engine in DiscordVoiceModule already owns both RX playback and mic capture.
                self.stopAudioOutput()
                return
            }

            self.stopAudioOutput()

            // Ensure host AVAudioSession is mixable `.playAndRecord` without forcing 8/16 kHz Bluetooth HFP SCO!
            let session = AVAudioSession.sharedInstance()
            if session.category != .playAndRecord {
                var rxOpts: AVAudioSession.CategoryOptions = [.mixWithOthers, .defaultToSpeaker, .allowBluetoothA2DP]
                if DiscordPreferences.shared.audioInputRoute == .bluetoothHFP {
                    rxOpts.insert(.allowBluetooth)
                }
                try? session.setCategory(
                    .playAndRecord,
                    mode: .default,
                    options: rxOpts
                )
                try? session.setPreferredSampleRate(48_000.0)
                try? session.setActive(true, options: [])
            }

            guard let (node, fmt) = self.makeRXSourceNode() else {
                return
            }
            let engine = AVAudioEngine()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: fmt)
            self.engineConfigObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: engine,
                queue: .main
            ) { [weak self] _ in
                guard let self, self.isActive, !self.isUnifiedHostActive else { return }
                // Rebuild graph cleanly after iOS CoreAudio route/session reconfiguration
                // (calling eng.start() alone on a stale format silently produces no audio on iOS!).
                self.scheduleStandaloneAudioOutputRebuild(delaySec: 0.16)
            }
            engine.prepare()
            do {
                try engine.start()
                self.audioEngine = engine
                self.sourceNode = node
            } catch {
                self.lastFailureReason = "rx_engine:\(error.localizedDescription)"
                if self.isActive && !self.isUnifiedHostActive {
                    self.scheduleStandaloneAudioOutputRebuild(delaySec: 0.35)
                }
            }
        }
    }

    private func stopAudioOutput() {
        let teardown = { [weak self] in
            guard let self else { return }
            self.audioOutputRebuildWorkItem?.cancel()
            self.audioOutputRebuildWorkItem = nil
            if let obs = self.engineConfigObserver {
                NotificationCenter.default.removeObserver(obs)
                self.engineConfigObserver = nil
            }
            if let eng = self.audioEngine {
                eng.stop()
                self.audioEngine = nil
            }
            self.sourceNode = nil
        }
        if Thread.isMainThread {
            teardown()
        } else {
            DispatchQueue.main.async(execute: teardown)
        }
    }

    func statsJSON() -> String {
        guard let ptr = discord_rs_voice_stats_json() else { return "{}" }
        let s = String(cString: ptr)
        discord_rs_free_string(ptr)
        return s
    }
}
