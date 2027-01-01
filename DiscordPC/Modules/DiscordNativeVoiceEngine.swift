import Accelerate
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
    private let telemetryVisLock = NSLock()
    private var telemetryUIObservers: Int = 0

    func setTelemetryUIVisible(_ visible: Bool) {
        telemetryVisLock.lock()
        if visible {
            telemetryUIObservers += 1
        } else {
            telemetryUIObservers = max(0, telemetryUIObservers - 1)
        }
        let nowVisible = telemetryUIObservers > 0
        telemetryVisLock.unlock()
        if nowVisible {
            refreshTelemetryIfNeeded(force: true)
        }
    }

    private func hasTelemetryUIObserver() -> Bool {
        telemetryVisLock.lock()
        defer { telemetryVisLock.unlock() }
        return telemetryUIObservers > 0
    }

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
        let alreadyProcessedBySwiftMic: Bool
    }
    private var txFrameQueue: [TxQueuedFrame] = []
    private var txPrimed: Bool = false
    private var txEmptyStreak: Int = 0
    private var txAuthSourceActiveAt: CFAbsoluteTime = 0
    private var txDirectSwiftActiveAt: CFAbsoluteTime = 0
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
    private var txAgcGain: Float = 1.0
    private var txSpectralNS = TxSpectralNoiseSuppressor()
    private var txSpectralWasActive: Bool = false
    private var txSpectralLastKrisp: Bool = false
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
    private var _noiseCancellation: Bool = false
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
        noiseCancellation: Bool,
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
            _noiseCancellation,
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
        noiseCancellation: Bool? = nil,
        echoCancellation: Bool? = nil,
        autoGainControl: Bool? = nil,
        discordWebSpeaking: Bool? = nil,
        discordWebSpeakingKnown: Bool? = nil
    ) {
        var didMute = false
        var didStopWebSpeaking = false
        var didForceZeroCutoff = false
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
        if !_vadAuto && _vadThresholdDb >= -0.5 {
            didForceZeroCutoff = true
        }
        if let mp = mp3Playing {
            _mp3Playing = mp
        }
        if let ns = noiseSuppression {
            _noiseSuppression = ns
        }
        if let nc = noiseCancellation {
            _noiseCancellation = nc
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
            if _vadAuto && !spk && _discordWebSpeaking && _discordWebSpeakingKnown {
                didStopWebSpeaking = true
            }
            _discordWebSpeaking = spk
        }
        let ready = _isTransportReady
        let conn = _activeUDPConn
        let effNS = _noiseSuppression || _noiseCancellation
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

        if noiseSuppression != nil || noiseCancellation != nil || echoCancellation != nil || autoGainControl != nil {
            let nsCopy: Bool? = (noiseSuppression != nil || noiseCancellation != nil) ? effNS : nil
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

        if (didMute || didStopWebSpeaking || didForceZeroCutoff) && ready, let conn {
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
        // v12.38: Zero JSON parsing & zero SwiftUI @Published redraws when Control Center isn't open!
        if !force && !hasTelemetryUIObserver() {
            return
        }
        let now = CFAbsoluteTimeGetCurrent()
        if !force && (now - lastTelemetryPushAt) < 0.55 {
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
        emitEvent(["type": "selfSpeaking", "speaking": false])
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
            self.txNsGain = 1.0
            self.txEchoGain = 1.0
            self.txAgcGain = 1.0
            self.txSpectralNS.reset()
            self.txSpectralWasActive = false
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
            self.txNsGain = 1.0
            self.txEchoGain = 1.0
            self.txAgcGain = 1.0
            self.txSpectralNS.reset()
            self.txSpectralWasActive = false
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

        // v12.31 FLAT FULLBAND 48 kHz PASSTHROUGH (ZERO MUFFLING, ZERO SOFTWARE DUCKING!):
        // Never run homemade spectral shelf/band cuts (<375 Hz / >4.2 kHz) or software far-end ducking
        // that sink/muffle the user's voice on speaker or headphones! Hardware VoiceProcessingIO / WebKit
        // handles mic cleanliness upstream; Shakaz UDP encodes clean flat Float32 48 kHz directly.
        txEchoGain = 1.0
        txNsGain = 1.0
        if txSpectralWasActive {
            txSpectralNS.reset()
            txSpectralWasActive = false
        }

        if txDspScratch.count < floatCount {
            txDspScratch = [Float](repeating: 0.0, count: floatCount)
        }

        // Fast-path HARD 0 dB manual sensitivity cutoff: ALWAYS 100% silent (0 packets, 0 hang) for Mic (MP3 bypasses)!
        if !vad.vadAuto && !vad.mp3Playing && vad.vadThresholdDb >= -0.5 {
            if lastSpeakingState {
                emitSilenceTailAndStopSpeakingLocked(conn: conn)
            }
            setLatestTxPeakDb(-80.0)
            refreshTelemetryIfNeeded(force: false)
            return
        }

        let postRmsDb: Float = rmsDb
        let postRmsLinear: Float = txRmsLinear

        // Clean unified Sensitivity Gate / Auto VAD (for when Shakaz UDP is explicitly toggled ON):
        // - Manual Sensitivity (!vad.vadAuto): exact dB threshold with 3.5 dB hysteresis & 180 ms hang
        // - Auto Sensitivity (vad.vadAuto): follows Discord Web's speaking state 1:1 when known,
        //   or sliding-window Auto VAD fallback when DC 1 is backgrounded.
        let vadLevelDb: Float = max(-100.0, postRmsDb - 4.0)
        let isActiveSpeech: Bool
        let hangFrames: Int
        if !vad.vadAuto {
            if vad.vadThresholdDb <= -99.5 {
                hangFrames = 9
                isActiveSpeech = postRmsDb > -74.0
            } else {
                let openDb = max(-100.0, min(0.0, vad.vadThresholdDb))
                let closeDb = openDb - 3.5
                hangFrames = 9
                isActiveSpeech = lastSpeakingState ? (vadLevelDb > closeDb) : (vadLevelDb > openDb)
            }
        } else if !item.alreadyProcessedBySwiftMic && vad.discordWebSpeakingKnown {
            hangFrames = 2
            isActiveSpeech = vad.discordWebSpeaking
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
            let openDb = max(-58.0 as Float, min(-14.0 as Float, autoVadFloorDb + 7.5))
            let closeDb = openDb - 5.0
            hangFrames = 16
            if lastSpeakingState {
                isActiveSpeech = vadLevelDb > closeDb
                if !isActiveSpeech { autoVadSpeechStreak = 0 }
            } else if vadLevelDb > (openDb + 3.0) {
                autoVadSpeechStreak = 2
                isActiveSpeech = true
            } else if vadLevelDb > openDb {
                autoVadSpeechStreak = min(10, autoVadSpeechStreak + 1)
                isActiveSpeech = (autoVadSpeechStreak >= 2)
            } else {
                autoVadSpeechStreak = 0
                isActiveSpeech = false
            }
        }

        if !isActiveSpeech && !lastSpeakingState {
            setLatestTxPeakDb(-80.0)
            refreshTelemetryIfNeeded(force: false)
            return
        }

        // Gentle optional AGC ONLY when autoGainControl is ON, Shakaz boost is unity, AND not already leveled by Swift CoreAudio!
        if !item.alreadyProcessedBySwiftMic && vad.autoGainControl && baseG <= 1.05 && isActiveSpeech && postRmsLinear > 0.008 && postRmsLinear < 0.85 {
            let desired = max(0.80 as Float, min(1.50 as Float, 0.158 / max(0.015 as Float, postRmsLinear)))
            let agcCoeff: Float = desired < txAgcGain ? 0.16 : 0.04
            txAgcGain += agcCoeff * (desired - txAgcGain)
        } else {
            txAgcGain = 1.0
        }

        let effGain = baseG * txAgcGain
        let pktLen: Int = item.pcm.withUnsafeBytes { rawBuf in
            guard let fPtr = rawBuf.bindMemory(to: Float.self).baseAddress else { return 0 }
            return outPkt.withUnsafeMutableBytes { outBuf in
                guard let oPtr = outBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return discord_rs_voice_encode_tx_packet(
                    fPtr,
                    floatCount,
                    effGain,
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
                emitEvent(["type": "selfSpeaking", "speaking": true])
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
            if quietFrameStreak <= hangFrames && effGain >= 0.01 {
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
            slices.append(TxQueuedFrame(
                pcm: raw.subdata(in: start..<end),
                gain: txGain,
                bitrateBps: bitrateBps,
                alreadyProcessedBySwiftMic: false
            ))
        }
        let isAuthoritative = (source == "v129_tx")

        txQueue.async { [weak self] in
            guard let self, self.isTransportReady else { return }
            let now = CFAbsoluteTimeGetCurrent()
            if !isAuthoritative && (now - self.txDirectSwiftActiveAt) < 0.6 {
                return
            }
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

    /// v12.37 TIKTOK-GRADE DIRECT SWIFT COREAUDIO -> LIBOPUS FAST-PATH:
    /// Feeds 20 ms 48 kHz Float32 mono mic frames directly from DiscordVoiceModule (AVAudioEngine + Apple AUSoundIsolation/vDSP)
    /// into DiscordNativeVoiceEngine's UDP/DAVE E2EE pacer with ZERO WKWebView IPC, ZERO Base64, and ZERO background throttling!
    func enqueueNativeDirectMicPCM(monoSamples: [Float], sampleRate: Double, dspApplied: Bool) {
        guard isTransportReady, !monoSamples.isEmpty else { return }
        let outFrames = 960 // exact 20.0 ms @ 48 kHz stereo = 1920 interleaved Float32
        var stereo = [Float](repeating: 0.0, count: outFrames * 2)
        let inCount = monoSamples.count
        if inCount == outFrames && abs(sampleRate - 48_000.0) < 120.0 {
            for i in 0..<outFrames {
                let s = monoSamples[i]
                stereo[i &<< 1] = s
                stereo[(i &<< 1) &+ 1] = s
            }
        } else {
            let ratio = Double(max(1, inCount - 1)) / Double(max(1, outFrames - 1))
            for i in 0..<outFrames {
                let pos = Double(i) * ratio
                let idx = min(inCount - 1, max(0, Int(pos)))
                let nextIdx = min(inCount - 1, idx + 1)
                let frac = Float(pos - Double(idx))
                let s = monoSamples[idx] + (monoSamples[nextIdx] - monoSamples[idx]) * frac
                stereo[i &<< 1] = s
                stereo[(i &<< 1) &+ 1] = s
            }
        }
        let pcmData = stereo.withUnsafeBufferPointer { buf -> Data in
            guard let base = buf.baseAddress else { return Data() }
            return Data(bytes: base, count: buf.count * MemoryLayout<Float>.size)
        }
        let frame = TxQueuedFrame(
            pcm: pcmData,
            gain: 1.0,
            bitrateBps: 128_000,
            alreadyProcessedBySwiftMic: dspApplied
        )
        txQueue.async { [weak self] in
            guard let self, self.isTransportReady else { return }
            let now = CFAbsoluteTimeGetCurrent()
            // If Hook/MP3 (v129_tx) is actively driving TX within last 250 ms, defer smoothly to Hook bus.
            if (now - self.txAuthSourceActiveAt) < 0.25 {
                return
            }
            self.txDirectSwiftActiveAt = now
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
            self.txFrameQueue.append(frame)
            if self.txFrameQueue.count > 14 {
                let dropN = self.txFrameQueue.count - 6
                self.txFrameQueue.removeFirst(dropN)
            }
        }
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
            let hadStandaloneEngine = (self.audioEngine != nil)
            if let eng = self.audioEngine {
                eng.stop()
                self.audioEngine = nil
            }
            self.sourceNode = nil
            if hadStandaloneEngine && !self.isActive && !self.isUnifiedHostActive {
                Task { @MainActor [weak self] in
                    guard let self, !self.isActive, !self.isUnifiedHostActive else { return }
                    guard !DiscordVoiceModule.shared.isBluetoothConnected else { return }
                    // v12.31: Hand AVAudioSession cleanly back to iOS WebKit hardware VoiceProcessingIO (.voiceChat)
                    // when switching from Shakaz UDP back to Safari Real WebRTC on speaker/wired headphones!
                    let session = AVAudioSession.sharedInstance()
                    if session.mode == .default {
                        var restoreOpts: AVAudioSession.CategoryOptions = [.allowBluetoothA2DP]
                        if DiscordPreferences.shared.speakerRoutePreferred && DiscordPreferences.shared.audioOutputRoute != .receiver {
                            restoreOpts.insert(.defaultToSpeaker)
                        }
                        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: restoreOpts)
                    }
                }
            }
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

/// Real-time zero-allocation 512-point Overlap-Add vDSP Spectral Noise Suppressor & Krisp Voice Isolator.
/// Runs exclusively on `DiscordNativeVoiceEngine.txQueue` (<0.18 ms per 20 ms stereo frame on Apple Silicon NEON).
private final class TxSpectralNoiseSuppressor {
    private let fftSize = 512
    private let halfN = 256
    private let hopSize = 256
    private let log2n: vDSP_Length = 9
    private let fftSetup: FFTSetup?
    private let invScale: Float = 1.0 / Float(2 * 512)

    private var win: [Float]
    private var inRingL: [Float]
    private var inRingR: [Float]
    private var outRingL: [Float]
    private var outRingR: [Float]
    private var ringPos: Int = 0
    private var hopCount: Int = 0

    // Pre-allocated FFT scratch buffers (zero heap allocation in realtime audio path)
    private var timeBuf: [Float]
    private var splitReal: [Float]
    private var splitImag: [Float]
    private var binGain: [Float]

    // 20 ERB-like perceptual bands covering 0..24 kHz (93.75 Hz/bin @ 48 kHz)
    private let bandEdges: [Int] = [0, 2, 4, 6, 8, 11, 14, 18, 23, 29, 36, 45, 56, 70, 87, 108, 134, 166, 206, 257]
    private let numBands = 19
    private var noisePsd: [Float]
    private var smoothPsd: [Float]
    private var minA: [Float]
    private var minB: [Float]
    private var prevSnr: [Float]
    private var prevGain: [Float]
    private var bandGain: [Float]
    private var bandGainSmooth: [Float]
    private var curBandEnergy: [Float]
    private var frameCounter: Int = 0
    private var minAge: Int = 0
    private var speechProb: Float = 0.0
    private var speechHang: Int = 0

    init() {
        self.fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))
        var w = [Float](repeating: 0.0, count: 512)
        for n in 0..<512 {
            // Square-root Hann window: analysis * synthesis = Hann -> exact 1.0 COLA at 50% overlap!
            let h = 0.5 * (1.0 - cosf(2.0 * Float.pi * (Float(n) + 0.5) / 512.0))
            w[n] = sqrtf(max(0.0, h))
        }
        self.win = w
        self.inRingL = [Float](repeating: 0.0, count: 512)
        self.inRingR = [Float](repeating: 0.0, count: 512)
        self.outRingL = [Float](repeating: 0.0, count: 512)
        self.outRingR = [Float](repeating: 0.0, count: 512)
        self.timeBuf = [Float](repeating: 0.0, count: 512)
        self.splitReal = [Float](repeating: 0.0, count: 256)
        self.splitImag = [Float](repeating: 0.0, count: 256)
        self.binGain = [Float](repeating: 1.0, count: 257)
        self.noisePsd = [Float](repeating: 1e-8, count: 19)
        self.smoothPsd = [Float](repeating: 0.0, count: 19)
        self.minA = [Float](repeating: 1e9, count: 19)
        self.minB = [Float](repeating: 1e9, count: 19)
        self.prevSnr = [Float](repeating: 1.0, count: 19)
        self.prevGain = [Float](repeating: 1.0, count: 19)
        self.bandGain = [Float](repeating: 1.0, count: 19)
        self.bandGainSmooth = [Float](repeating: 1.0, count: 19)
        self.curBandEnergy = [Float](repeating: 0.0, count: 19)
    }

    deinit {
        if let setup = fftSetup {
            vDSP_destroy_fftsetup(setup)
        }
    }

    func reset() {
        for i in 0..<fftSize {
            inRingL[i] = 0.0
            inRingR[i] = 0.0
            outRingL[i] = 0.0
            outRingR[i] = 0.0
        }
        ringPos = 0
        hopCount = 0
        frameCounter = 0
        minAge = 0
        speechProb = 0.0
        speechHang = 0
        for b in 0..<numBands {
            noisePsd[b] = 1e-8
            smoothPsd[b] = 0.0
            minA[b] = 1e9
            minB[b] = 1e9
            prevSnr[b] = 1.0
            prevGain[b] = 1.0
            bandGain[b] = 1.0
            bandGainSmooth[b] = 1.0
        }
    }

    /// Feeds gated-silent background audio into the noise PSD estimator without producing output.
    func observeNoiseOnly(interleaved: UnsafePointer<Float>, floatCount: Int, krispMode: Bool) {
        let frames = floatCount / 2
        guard frames > 0, fftSetup != nil else { return }
        let mask = fftSize - 1
        for i in 0..<frames {
            let l = interleaved[i &<< 1]
            let r = interleaved[(i &<< 1) &+ 1]
            let sL: Float = l.isFinite ? l : 0.0
            let sR: Float = r.isFinite ? r : 0.0
            let p = ringPos
            inRingL[p] = sL
            inRingR[p] = sR
            outRingL[p] = 0.0
            outRingR[p] = 0.0
            ringPos = (p &+ 1) & mask
            hopCount &+= 1
            if hopCount >= hopSize {
                hopCount = 0
                analyzeAndSynthesize(isStereo: false, krispMode: krispMode, learnOnly: true)
            }
        }
    }

    func processInterleaved(
        input: UnsafePointer<Float>,
        output: inout [Float],
        floatCount: Int,
        postGain: Float,
        krispMode: Bool
    ) {
        let frames = floatCount / 2
        guard frames > 0, fftSetup != nil else {
            for i in 0..<floatCount {
                output[i] = input[i] * postGain
            }
            return
        }

        // Fast stereo detection (check 16 pairs): mono mic skips second FFT/IFFT (-45% CPU!)
        var isStereo = false
        let strideStep = max(1, frames / 16)
        var checkIdx = 0
        while checkIdx < frames {
            let dl = input[checkIdx &<< 1] - input[(checkIdx &<< 1) &+ 1]
            if dl > 1e-4 || dl < -1e-4 {
                isStereo = true
                break
            }
            checkIdx += strideStep
        }

        let mask = fftSize - 1
        for i in 0..<frames {
            let idx = i &<< 1
            let rawL = input[idx]
            let rawR = input[idx &+ 1]
            let sL: Float = rawL.isFinite ? rawL : 0.0
            let sR: Float = rawR.isFinite ? rawR : 0.0
            let p = ringPos
            inRingL[p] = sL
            inRingR[p] = sR
            let yL = outRingL[p]
            let yR = isStereo ? outRingR[p] : yL
            outRingL[p] = 0.0
            outRingR[p] = 0.0
            output[idx] = yL * postGain
            output[idx &+ 1] = yR * postGain

            ringPos = (p &+ 1) & mask
            hopCount &+= 1
            if hopCount >= hopSize {
                hopCount = 0
                analyzeAndSynthesize(isStereo: isStereo, krispMode: krispMode, learnOnly: false)
            }
        }
    }

    private func analyzeAndSynthesize(isStereo: Bool, krispMode: Bool, learnOnly: Bool) {
        guard let setup = fftSetup else { return }
        let N = fftSize
        let mask = N - 1
        let start = ringPos

        // Build windowed analysis frame (mid = (L+R)/2) + stereo width estimator (music has wide side energy; mic voice is mono!)
        var sqSum: Float = 0.0
        var sideSqSum: Float = 0.0
        for n in 0..<N {
            let idx = (start &+ n) & mask
            let l = inRingL[idx]
            let r = isStereo ? inRingR[idx] : l
            let mid = 0.5 * (l + r)
            let side = 0.5 * (l - r)
            sqSum += mid * mid
            sideSqSum += side * side
            timeBuf[n] = mid * win[n]
        }
        let frameRms = sqrtf(sqSum / Float(N))
        let sideRms = sqrtf(sideSqSum / Float(N))
        let stereoWidth: Float = isStereo ? (sideRms / max(1e-5 as Float, frameRms + sideRms)) : 0.0

        // Forward real FFT via Apple Accelerate vDSP
        forwardRealFFT()

        // Compute per-band power spectral density
        let normDiv: Float = 1.0 / Float(N * N * 4) // compensate vDSP 2x forward scale
        var subBassPow: Float = 0.0
        var voiceCorePow: Float = 0.0
        var voiceNoisePow: Float = 0.0
        var highBandPow: Float = 0.0
        var voicePeakBands: Int = 0
        for b in 0..<numBands { curBandEnergy[b] = 0.0 }

        for b in 0..<numBands {
            let k0 = bandEdges[b]
            let k1 = bandEdges[b + 1]
            var sum: Float = 0.0
            for k in k0..<k1 {
                let magSq: Float
                if k == 0 {
                    let r = splitReal[0]
                    magSq = r * r
                } else if k == halfN {
                    let im = splitImag[0]
                    magSq = im * im
                } else {
                    let r = splitReal[k]
                    let im = splitImag[k]
                    magSq = r * r + im * im
                }
                sum += magSq
            }
            let avgPow = (sum / Float(max(1, k1 - k0))) * normDiv
            curBandEnergy[b] = avgPow
            if frameCounter == 0 {
                smoothPsd[b] = avgPow
            } else {
                smoothPsd[b] = smoothPsd[b] * 0.72 + avgPow * 0.28
            }
            if b == 0 {
                subBassPow += smoothPsd[b]
            } else if b >= 2 && b <= 10 {
                // ~280 Hz .. 4200 Hz: primary human speech formant range
                voiceCorePow += smoothPsd[b]
                voiceNoisePow += noisePsd[b] + 1e-11
            } else if b >= 12 {
                highBandPow += smoothPsd[b]
            }
        }

        // Harmonic/formant peak sharpness detector (speech has narrow formant peaks; music/fan fills bands broadly)
        var sharpPeaks = 0
        for b in 2...10 {
            let nb = min(smoothPsd[b - 1], smoothPsd[b + 1])
            if smoothPsd[b] > nb * 4.5 + 1e-9 {
                sharpPeaks += 1
            }
            if smoothPsd[b] > (noisePsd[b] + 1e-11) * (krispMode ? 3.8 : 2.5) {
                voicePeakBands += 1
            }
        }

        frameCounter += 1

        // v12.29 Unconditional Minimum-Statistics noise PSD floor tracker (NO frameRms < 0.06 blind spot!):
        // Even if loud music or a fan is ALREADY playing when Krisp/Standard is toggled ON, noisePsd adapts within ~150ms!
        if learnOnly || frameCounter <= 12 {
            for b in 0..<numBands {
                let e = smoothPsd[b]
                let seed = e * (krispMode ? 1.35 : 1.18)
                noisePsd[b] = (frameCounter == 1) ? seed : (noisePsd[b] * 0.65 + seed * 0.35)
                if e < minA[b] { minA[b] = e }
                if e < minB[b] { minB[b] = e }
            }
        } else {
            minAge += 1
            let minWindow = krispMode ? 32 : 55
            if minAge >= minWindow {
                minAge = 0
                for b in 0..<numBands {
                    let mRef = min(minA[b], minB[b])
                    if mRef < 1e8 {
                        let targetN = mRef * (krispMode ? 2.10 : 1.65)
                        noisePsd[b] = noisePsd[b] * 0.30 + targetN * 0.70
                    }
                    minA[b] = minB[b]
                    minB[b] = 1e9
                }
            }
            for b in 0..<numBands {
                let e = smoothPsd[b]
                if e < minA[b] { minA[b] = e }
                if e < minB[b] { minB[b] = e }
            }
        }

        if learnOnly { return }

        // Speech vs Music/Noise likelihood estimator
        let voiceSnr = voiceCorePow / max(1e-11 as Float, voiceNoisePow)
        let bassToVoiceRatio = subBassPow / max(1e-11 as Float, voiceCorePow)
        let highToVoiceRatio = highBandPow / max(1e-11 as Float, voiceCorePow)
        let isWideMusic = isStereo && (stereoWidth > 0.10)
        let isFullBandMusic = (bassToVoiceRatio > 0.55 || highToVoiceRatio > 0.32) && sharpPeaks < 4
        let musicPenalty: Float
        if krispMode {
            if isWideMusic && isFullBandMusic {
                musicPenalty = 0.10
            } else if isWideMusic || isFullBandMusic {
                musicPenalty = 0.22
            } else {
                musicPenalty = 1.0
            }
        } else {
            musicPenalty = (isWideMusic && isFullBandMusic) ? 0.55 : 1.0
        }

        let snrThresh: Float = krispMode ? 3.8 : 2.3
        var rawProb: Float = 0.0
        if frameRms > (krispMode ? 0.0012 : 0.0005) {
            rawProb = ((voiceSnr * musicPenalty) - snrThresh) / (snrThresh * 1.15)
            if !isWideMusic && voicePeakBands >= 3 && (voiceSnr * musicPenalty) > snrThresh * 0.85 {
                rawProb = max(rawProb, 0.82)
            }
            if !isWideMusic && sharpPeaks >= 2 && voiceSnr > 2.2 && bassToVoiceRatio < 0.85 {
                rawProb = max(rawProb, 0.88)
            }
            rawProb = max(0.0, min(1.0, rawProb))
        }

        if rawProb > 0.28 {
            speechProb += (rawProb - speechProb) * 0.82
            speechHang = krispMode ? 18 : 30
        } else if speechHang > 0 {
            speechHang -= 1
            speechProb = max(0.24, speechProb * 0.92)
        } else {
            speechProb += (rawProb - speechProb) * 0.38
        }

        let silFloor: Float = krispMode ? 0.012 : 0.042 // -38 dB Krisp / -27.5 dB Standard
        let silGain: Float
        if speechProb < 0.28 {
            let u = speechProb / 0.28
            silGain = silFloor + (1.0 - silFloor) * (u * u)
        } else {
            silGain = 1.0
        }

        let overSub: Float = krispMode ? 4.0 : 2.25
        let activeFloor: Float = krispMode ? 0.045 : 0.16

        for b in 0..<numBands {
            let eb = curBandEnergy[b]
            let se = smoothPsd[b]
            var nb = noisePsd[b] + 1e-11
            if frameCounter > 12 {
                if se < nb {
                    noisePsd[b] = nb * 0.74 + se * 0.26
                    nb = noisePsd[b] + 1e-11
                } else if speechProb < 0.24 && (se / nb) < (krispMode ? 4.2 : 2.8) {
                    noisePsd[b] = nb * 0.84 + se * 0.16
                    nb = noisePsd[b] + 1e-11
                }
            }
            let postSnr = min(120.0 as Float, eb / nb)
            let prio = max(1e-5 as Float, 0.86 * (prevGain[b] * prevGain[b] * prevSnr[b]) + 0.14 * max(0.0 as Float, postSnr - 1.0))
            prevSnr[b] = postSnr

            let bandBeta: Float
            if b <= 1 {
                bandBeta = krispMode ? (overSub * 2.5) : (overSub * 1.45)
            } else if b <= 10 {
                bandBeta = overSub * (musicPenalty < 0.5 ? 1.45 : 0.82)
            } else {
                bandBeta = krispMode ? (overSub * 2.2) : (overSub * 1.35)
            }
            let xiEff = prio / bandBeta
            var gTgt = sqrtf(xiEff / (xiEff + 1.0))

            // Krisp vocal-band isolation vs Standard broadband NS shaping:
            if krispMode {
                if b == 0 {
                    gTgt *= 0.025 // -32 dB sub-bass / kick-drum killer
                } else if b == 1 {
                    gTgt *= (speechProb > 0.38 && musicPenalty > 0.7 ? 0.30 : 0.05)
                } else if b >= 13 {
                    gTgt *= (speechProb > 0.38 && musicPenalty > 0.7 ? 0.26 : 0.06)
                } else if b >= 11 {
                    gTgt *= (speechProb > 0.38 && musicPenalty > 0.7 ? 0.55 : 0.14)
                }
                if isWideMusic || isFullBandMusic {
                    gTgt *= (b >= 2 && b <= 9) ? 0.32 : 0.10
                }
            } else {
                if b == 0 {
                    gTgt *= 0.18 // -15 dB low rumble cut in Standard mode
                } else if b >= 14 {
                    gTgt *= 0.45 // -7 dB broadband hiss cut in Standard mode
                }
            }

            if speechProb > 0.34 && b >= 2 && b <= 10 && postSnr > 2.0 && musicPenalty > 0.8 {
                let prot = min(1.0 as Float, (postSnr - 1.4) / 2.2)
                if prot > gTgt { gTgt = prot }
            }
            if gTgt < activeFloor && b >= 2 && b <= 10 && musicPenalty > 0.5 {
                gTgt = activeFloor
            }
            gTgt = min(1.0, gTgt * silGain)

            let sm: Float = gTgt > prevGain[b] ? 0.78 : 0.36
            let gSm = prevGain[b] + (gTgt - prevGain[b]) * sm
            prevGain[b] = gSm
            bandGain[b] = gSm
        }

        // Smooth across adjacent bands to eliminate musical-noise artifacts
        bandGainSmooth[0] = bandGain[0] * 0.82 + bandGain[1] * 0.18
        for b in 1..<(numBands - 1) {
            bandGainSmooth[b] = bandGain[b - 1] * 0.20 + bandGain[b] * 0.60 + bandGain[b + 1] * 0.20
        }
        bandGainSmooth[numBands - 1] = bandGain[numBands - 2] * 0.20 + bandGain[numBands - 1] * 0.80

        for b in 0..<numBands {
            let g = bandGainSmooth[b]
            let k0 = bandEdges[b]
            let k1 = bandEdges[b + 1]
            for k in k0..<k1 {
                binGain[k] = g
            }
        }

        if !isStereo {
            // Apply gain directly to the already-computed mono/L spectrum and IFFT -> outRingL
            applyBinGainAndInverseFFT(setup: setup, targetRing: &outRingL, start: start)
        } else if krispMode && isWideMusic {
            // Krisp voice isolation collapses stereo music side-energy so only center vocal energy survives!
            applyBinGainAndInverseFFT(setup: setup, targetRing: &outRingL, start: start)
            for n in 0..<N {
                let idx = (start &+ n) & mask
                outRingR[idx] = outRingL[idx]
            }
        } else {
            // True stereo: apply exact same smooth phase-preserving gain to L and R independently
            for n in 0..<N {
                timeBuf[n] = inRingL[(start &+ n) & mask] * win[n]
            }
            forwardRealFFT()
            applyBinGainAndInverseFFT(setup: setup, targetRing: &outRingL, start: start)

            for n in 0..<N {
                timeBuf[n] = inRingR[(start &+ n) & mask] * win[n]
            }
            forwardRealFFT()
            applyBinGainAndInverseFFT(setup: setup, targetRing: &outRingR, start: start)
        }
    }

    private func forwardRealFFT() {
        guard let setup = fftSetup else { return }
        splitReal.withUnsafeMutableBufferPointer { rBuf in
            splitImag.withUnsafeMutableBufferPointer { iBuf in
                guard let rp = rBuf.baseAddress, let ip = iBuf.baseAddress else { return }
                var split = DSPSplitComplex(realp: rp, imagp: ip)
                timeBuf.withUnsafeBufferPointer { tBuf in
                    guard let tp = tBuf.baseAddress else { return }
                    tp.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                        vDSP_ctoz(cPtr, 2, &split, 1, vDSP_Length(halfN))
                    }
                }
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(kFFTDirection_Forward))
            }
        }
    }

    private func applyBinGainAndInverseFFT(setup: FFTSetup, targetRing: inout [Float], start: Int) {
        let N = fftSize
        let mask = N - 1
        splitReal[0] *= binGain[0]
        splitImag[0] *= binGain[halfN]
        for k in 1..<halfN {
            let g = binGain[k]
            splitReal[k] *= g
            splitImag[k] *= g
        }
        splitReal.withUnsafeMutableBufferPointer { rBuf in
            splitImag.withUnsafeMutableBufferPointer { iBuf in
                guard let rp = rBuf.baseAddress, let ip = iBuf.baseAddress else { return }
                var split = DSPSplitComplex(realp: rp, imagp: ip)
                vDSP_fft_zrip(setup, &split, 1, log2n, FFTDirection(kFFTDirection_Inverse))
                timeBuf.withUnsafeMutableBufferPointer { tBuf in
                    guard let tp = tBuf.baseAddress else { return }
                    tp.withMemoryRebound(to: DSPComplex.self, capacity: halfN) { cPtr in
                        vDSP_ztoc(&split, 1, cPtr, 2, vDSP_Length(halfN))
                    }
                }
            }
        }
        let sc = invScale
        for n in 0..<N {
            targetRing[(start &+ n) & mask] += timeBuf[n] * sc * win[n]
        }
    }
}

