import AVFoundation
import Darwin
import Foundation

/// Native Discord Voice Gateway v8 + UDP + AEAD + DAVE MLS E2EE bypass engine (v12.1 Pro).
/// Completely bypasses iOS WKWebView's closed libwebrtc ±1.0 (0.0 dBFS) TX clamp so
/// unclipped Float32 libopus 1.5.2 packets (up to ±32.0 / +30.1 dBFS, 510 kbps CBR Stereo Fullband)
/// leave the device directly over UDP with full DAVE end-to-end encryption and true per-SSRC RX mixing.
final class DiscordNativeVoiceEngine: NSObject {
    static let shared = DiscordNativeVoiceEngine()

    private let stateQueue = DispatchQueue(label: "com.lander.native.voice.state", qos: .userInteractive)
    private let txQueue = DispatchQueue(label: "com.lander.native.voice.tx", qos: .userInteractive)

    private var urlSession: URLSession?
    private var wsTask: URLSessionWebSocketTask?
    private var heartbeatTimer: DispatchSourceTimer?
    private var udpFD: Int32 = -1
    private var udpReadRunning: Bool = false
    private var udpReadThread: Thread?

    private var serverId: String = ""
    private var channelId: String = ""
    private var userId: String = ""
    private var sessionId: String = ""
    private var token: String = ""
    private var endpoint: String = ""
    private var ssrc: UInt32 = 0
    private var seqAck: Int = -1
    private var daveProtoVer: UInt16 = 0
    private var readySent: Bool = false

    // TX speaking & silence tail state (accessed exclusively on txQueue)
    private var lastSpeakingState: Bool = false
    private var lastSpeakingSentAt: CFAbsoluteTime = 0
    private var lastTxSentAt: CFAbsoluteTime = 0
    private var quietFrameStreak: Int = 0

    // Thread-safe atomic flags read from WKWebView audio tap & CoreAudio render thread
    private let connectedLock = NSLock()
    private var _isTransportReady: Bool = false
    private var _isActive: Bool = false
    private var _selfMute: Bool = false
    private var _selfDeaf: Bool = false
    private var _remoteGain: Float = 1.0

    // AVAudioEngine RX playback (pulls mixed stereo directly from Rust per-SSRC jitter mixer)
    private var audioEngine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private var engineConfigObserver: NSObjectProtocol?

    // Event callback into WKWebView JS shim (always called on main thread)
    var onEvent: (([String: Any]) -> Void)?

    // Pending event queue (for reliable delivery via polling if push misses)
    private let evtLock = NSLock()
    private var pendingEvents: [[String: Any]] = []

    var isTransportReady: Bool {
        connectedLock.lock()
        defer { connectedLock.unlock() }
        return _isTransportReady
    }

    var isActive: Bool {
        connectedLock.lock()
        defer { connectedLock.unlock() }
        return _isActive
    }

    private func setFlags(active: Bool, ready: Bool) {
        connectedLock.lock()
        _isActive = active
        _isTransportReady = ready
        connectedLock.unlock()
    }

    private func readAudioState() -> (selfMute: Bool, selfDeaf: Bool, remoteGain: Float) {
        connectedLock.lock()
        defer { connectedLock.unlock() }
        return (_selfMute, _selfDeaf, _remoteGain)
    }

    func setAudioState(selfMute: Bool? = nil, selfDeaf: Bool? = nil, remoteGain: Float? = nil) {
        var didMute = false
        connectedLock.lock()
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
        let ready = _isTransportReady
        connectedLock.unlock()

        if didMute && ready {
            txQueue.async { [weak self] in
                guard let self, self.isTransportReady, self.udpFD >= 0 else { return }
                self.emitSilenceTailAndStopSpeakingLocked(fd: self.udpFD)
            }
        }
    }

    func setRemoteGainPercent(_ percent: Double) {
        let clamped = Float(max(0.0, min(3.0, percent / 100.0)))
        setAudioState(remoteGain: clamped)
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

    func start(
        endpoint: String,
        serverId: String,
        channelId: String,
        userId: String,
        sessionId: String,
        token: String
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
            emitEvent(["type": "fallback", "reason": "invalid_credentials"])
            return
        }

        stateQueue.async { [weak self] in
            guard let self else { return }
            self.stopInternal(emitClosed: false)

            self.endpoint = cleanEndpoint
            self.serverId = serverId
            self.channelId = channelId.isEmpty ? serverId : channelId
            self.userId = userId
            self.sessionId = sessionId
            self.token = token
            self.ssrc = 0
            self.seqAck = -1
            self.daveProtoVer = 0
            self.readySent = false
            self.txQueue.sync {
                self.lastSpeakingState = false
                self.lastSpeakingSentAt = 0
                self.lastTxSentAt = 0
                self.quietFrameStreak = 0
            }
            self.setFlags(active: true, ready: false)

            guard let url = URL(string: "wss://\(cleanEndpoint)/?v=8") else {
                self.triggerFallback("bad_ws_url")
                return
            }

            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 15
            config.waitsForConnectivity = false
            let session = URLSession(configuration: config)
            self.urlSession = session

            let task = session.webSocketTask(with: url)
            self.wsTask = task
            task.resume()
            self.emitEvent(["type": "status", "state": "connecting", "endpoint": cleanEndpoint])
            self.receiveNextWSMessage()
        }
    }

    func stop() {
        stateQueue.async { [weak self] in
            self?.stopInternal(emitClosed: true)
        }
    }

    private func triggerFallback(_ reason: String) {
        stopInternal(emitClosed: false)
        emitEvent(["type": "fallback", "reason": reason])
    }

    private func stopInternal(emitClosed: Bool) {
        setFlags(active: false, ready: false)
        readySent = false
        udpReadRunning = false

        heartbeatTimer?.cancel()
        heartbeatTimer = nil

        if let task = wsTask {
            task.cancel(with: .normalClosure, reason: nil)
            wsTask = nil
        }
        urlSession?.invalidateAndCancel()
        urlSession = nil

        if udpFD >= 0 {
            close(udpFD)
            udpFD = -1
        }
        udpReadThread = nil

        stopAudioOutput()
        discord_rs_voice_stop()

        if emitClosed {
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

    private func receiveNextWSMessage() {
        guard let task = wsTask else { return }
        task.receive { [weak self] result in
            guard let self else { return }
            self.stateQueue.async {
                switch result {
                case .failure(let err):
                    if self.isActive {
                        if !self.readySent {
                            self.triggerFallback("ws_err:\(err.localizedDescription)")
                        } else {
                            self.stopInternal(emitClosed: true)
                        }
                    }
                case .success(let msg):
                    switch msg {
                    case .string(let text):
                        self.handleWSText(text)
                    case .data(let data):
                        self.handleWSBinary(data)
                    @unknown default:
                        break
                    }
                    if self.isActive {
                        self.receiveNextWSMessage()
                    }
                }
            }
        }
    }

    private func handleWSText(_ text: String) {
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
            let intervalMs = max(5000.0, (d["heartbeat_interval"] as? NSNumber)?.doubleValue ?? 13750.0)
            startHeartbeat(intervalSec: intervalMs / 1000.0)
            // Identify with DAVE protocol v1
            sendWSJSON([
                "op": 0,
                "d": [
                    "server_id": serverId,
                    "user_id": userId,
                    "session_id": sessionId,
                    "token": token,
                    "max_dave_protocol_version": 1
                ]
            ])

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
            // Initialize Rust Voice + DAVE session NOW (on op:2 Ready) so early op:11/op:25 frames are preserved!
            _ = discord_rs_voice_reset(uid, cid, ssrcVal, 1)
            emitEvent(["type": "ws_relay", "raw": text])
            openUDPAndSelectProtocol(host: ip, port: UInt16(portVal), ssrc: ssrcVal)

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

            // Non-destructive configuration: sets AEAD key & DAVE version WITHOUT wiping early op:11/op:5/op:25 state
            let cfgOK = keyBytes.withUnsafeBufferPointer { buf -> Bool in
                guard let base = buf.baseAddress else { return false }
                return discord_rs_voice_configure_session(uid, cid, ssrc, daveVer, base, buf.count)
            }
            guard cfgOK else {
                triggerFallback("rust_init_failed")
                return
            }
            readySent = true
            setFlags(active: true, ready: true)
            startAudioOutput()
            startUDPReadLoop()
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
               let uidStr = d["user_id"] as? String,
               let uid = UInt64(uidStr) {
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

        case 24: // dave_protocol_prepare_epoch
            let ep = UInt64(max(0, (d["epoch"] as? NSNumber)?.int64Value ?? 0))
            let pv = UInt16(max(0, (d["protocol_version"] as? NSNumber)?.intValue ?? 0))
            daveProtoVer = pv
            dispatchRustActionsJSON(discord_rs_voice_dave_prepare_epoch(ep, pv))

        default:
            break
        }
    }

    private func handleWSBinary(_ data: Data) {
        guard data.count >= 3 else { return }
        // Voice Gateway v8: first 2 bytes of every binary server frame are the big-endian sequence number!
        let seq = (UInt16(data[0]) << 8) | UInt16(data[1])
        self.seqAck = Int(seq)
        data.withUnsafeBytes { raw in
            guard let ptr = raw.bindMemory(to: UInt8.self).baseAddress else { return }
            let actions = discord_rs_voice_dave_handle_binary(ptr, data.count)
            dispatchRustActionsJSON(actions)
        }
    }

    private func startHeartbeat(intervalSec: TimeInterval) {
        heartbeatTimer?.cancel()
        let timer = DispatchSource.makeTimerSource(queue: stateQueue)
        timer.schedule(deadline: .now() + intervalSec, repeating: intervalSec)
        timer.setEventHandler { [weak self] in
            guard let self, self.isActive else { return }
            let nonce = Int(Date().timeIntervalSince1970 * 1000)
            self.sendWSJSON([
                "op": 3,
                "d": [
                    "t": nonce,
                    "seq_ack": self.seqAck
                ]
            ])
            // NAT pinhole keepalive: if no UDP TX packet left in >20s while connected, send 1 silence frame.
            if self.isTransportReady, self.udpFD >= 0 {
                let fd = self.udpFD
                self.txQueue.async { [weak self] in
                    guard let self, self.isTransportReady, fd == self.udpFD else { return }
                    let now = CFAbsoluteTimeGetCurrent()
                    if now - self.lastTxSentAt > 20.0 {
                        self.sendSingleSilencePacketLocked(fd: fd)
                    }
                }
            }
        }
        timer.resume()
        heartbeatTimer = timer
    }

    // MARK: - POSIX UDP + Discord IP Discovery (74 bytes)

    private func openUDPAndSelectProtocol(host: String, port: UInt16, ssrc: UInt32) {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_DGRAM
        hints.ai_protocol = IPPROTO_UDP

        var res: UnsafeMutablePointer<addrinfo>?
        let gai = getaddrinfo(host, String(port), &hints, &res)
        guard gai == 0, let info = res else {
            triggerFallback("udp_dns_failed")
            return
        }
        defer { freeaddrinfo(res) }

        let fd = socket(info.pointee.ai_family, info.pointee.ai_socktype, info.pointee.ai_protocol)
        guard fd >= 0 else {
            triggerFallback("udp_socket_failed")
            return
        }
        var tv = timeval(tv_sec: 3, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        guard connect(fd, info.pointee.ai_addr, info.pointee.ai_addrlen) == 0 else {
            close(fd)
            triggerFallback("udp_connect_failed")
            return
        }

        // Send 74-byte IP discovery request
        var req = [UInt8](repeating: 0, count: 74)
        req[0] = 0x00; req[1] = 0x01 // Request
        req[2] = 0x00; req[3] = 0x46 // Length = 70
        let ssrcBE = ssrc.bigEndian
        withUnsafeBytes(of: ssrcBE) { bytes in
            for i in 0..<4 { req[4 + i] = bytes[i] }
        }
        let sent = req.withUnsafeBytes { send(fd, $0.baseAddress, 74, 0) }
        guard sent == 74 else {
            close(fd)
            triggerFallback("ip_discovery_send_failed")
            return
        }

        var resp = [UInt8](repeating: 0, count: 74)
        let n = resp.withUnsafeMutableBytes { recv(fd, $0.baseAddress, 74, 0) }
        guard n >= 74, resp[0] == 0x00, resp[1] == 0x02 else {
            close(fd)
            triggerFallback("ip_discovery_recv_failed")
            return
        }

        let ipBytes = Array(resp[8..<72])
        let extIP = ipBytes.prefix(while: { $0 != 0 })
            .withUnsafeBufferPointer { String(decoding: $0, as: UTF8.self) }
        let extPort = (UInt16(resp[72]) << 8) | UInt16(resp[73])
        guard !extIP.isEmpty, extPort > 0 else {
            close(fd)
            triggerFallback("ip_discovery_parse_failed")
            return
        }

        // Switch receive timeout to short poll interval for clean thread shutdown
        var shortTv = timeval(tv_sec: 0, tv_usec: 100_000)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &shortTv, socklen_t(MemoryLayout<timeval>.size))
        self.udpFD = fd

        sendWSJSON([
            "op": 1,
            "d": [
                "protocol": "udp",
                "data": [
                    "address": extIP,
                    "port": Int(extPort),
                    "mode": "aead_xchacha20_poly1305_rtpsize"
                ]
            ]
        ])
    }

    // MARK: - Unclipped Float32 TX (called directly from WKWebView 50 Hz AudioWorklet tap)

    private func sendSingleSilencePacketLocked(fd: Int32) {
        var outPkt = [UInt8](repeating: 0, count: 256)
        let pktLen: Int = outPkt.withUnsafeMutableBytes { outBuf in
            guard let oPtr = outBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return discord_rs_voice_encode_silence_packet(oPtr, outBuf.count)
        }
        if pktLen > 0 {
            _ = outPkt.withUnsafeBytes { send(fd, $0.baseAddress, pktLen, 0) }
            lastTxSentAt = CFAbsoluteTimeGetCurrent()
        }
    }

    private func emitSilenceTailAndStopSpeakingLocked(fd: Int32) {
        guard lastSpeakingState else { return }
        for _ in 0..<5 {
            sendSingleSilencePacketLocked(fd: fd)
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

    func sendTxPCMBase64(
        _ pcmB64: String,
        txGain: Float,
        bitrateBps: Int32,
        completion: ((Float) -> Void)? = nil
    ) {
        guard isTransportReady, udpFD >= 0, let raw = Data(base64Encoded: pcmB64) else {
            completion?(-80.0)
            return
        }
        let floatCount = raw.count / MemoryLayout<Float>.size
        guard floatCount >= 1920 else {
            completion?(-80.0)
            return
        }

        let audioState = readAudioState()
        if audioState.selfMute {
            txQueue.async { [weak self] in
                guard let self, self.isTransportReady, self.udpFD >= 0 else {
                    completion?(-80.0)
                    return
                }
                self.emitSilenceTailAndStopSpeakingLocked(fd: self.udpFD)
                completion?(-80.0)
            }
            return
        }

        let fd = udpFD
        txQueue.async { [weak self] in
            guard let self, self.isTransportReady, fd == self.udpFD else {
                completion?(-80.0)
                return
            }
            var outPkt = [UInt8](repeating: 0, count: 1600)
            var peakDb: Float = -80.0
            let pktLen: Int = raw.withUnsafeBytes { rawBuf in
                guard let fPtr = rawBuf.bindMemory(to: Float.self).baseAddress else { return 0 }
                return outPkt.withUnsafeMutableBytes { outBuf in
                    guard let oPtr = outBuf.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                    return discord_rs_voice_encode_tx_packet(
                        fPtr,
                        floatCount,
                        txGain,
                        bitrateBps,
                        oPtr,
                        outBuf.count,
                        &peakDb
                    )
                }
            }
            guard pktLen > 0 else {
                completion?(peakDb)
                return
            }

            let isActiveSpeech = peakDb > -56.0
            if isActiveSpeech {
                self.quietFrameStreak = 0
                if !self.lastSpeakingState {
                    self.lastSpeakingState = true
                    self.lastSpeakingSentAt = CFAbsoluteTimeGetCurrent()
                    let curSSRC = Int(self.ssrc)
                    self.stateQueue.async { [weak self] in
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
                _ = outPkt.withUnsafeBytes { send(fd, $0.baseAddress, pktLen, 0) }
                self.lastTxSentAt = CFAbsoluteTimeGetCurrent()
            } else if self.lastSpeakingState {
                self.quietFrameStreak += 1
                if self.quietFrameStreak <= 10 {
                    _ = outPkt.withUnsafeBytes { send(fd, $0.baseAddress, pktLen, 0) }
                    self.lastTxSentAt = CFAbsoluteTimeGetCurrent()
                } else {
                    self.emitSilenceTailAndStopSpeakingLocked(fd: fd)
                }
            }
            completion?(peakDb)
        }
    }

    // MARK: - UDP RX Thread + Rust Per-SSRC Summing Mixer + AVAudioEngine Output

    private func startUDPReadLoop() {
        guard udpFD >= 0, !udpReadRunning else { return }
        udpReadRunning = true
        let fd = udpFD
        let thread = Thread { [weak self] in
            guard let self else { return }
            var pktBuf = [UInt8](repeating: 0, count: 2048)
            while self.udpReadRunning && fd == self.udpFD {
                let n = pktBuf.withUnsafeMutableBytes { recv(fd, $0.baseAddress, 2048, 0) }
                if n <= 0 { continue }
                _ = pktBuf.withUnsafeBytes { pRaw in
                    guard let pPtr = pRaw.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                    return discord_rs_voice_ingest_rx_packet(pPtr, n)
                }
            }
        }
        thread.qualityOfService = .userInteractive
        thread.name = "com.lander.native.voice.rx"
        udpReadThread = thread
        thread.start()
    }

    private func startAudioOutput() {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isActive else { return }
            self.stopAudioOutput()
            guard let fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 48_000, channels: 2, interleaved: false) else {
                return
            }
            let engine = AVAudioEngine()
            let node = AVAudioSourceNode(format: fmt) { [weak self] _, _, frameCount, audioBufferList -> OSStatus in
                guard let self else { return noErr }
                let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
                guard abl.count >= 2,
                      let outL = abl[0].mData?.assumingMemoryBound(to: Float.self),
                      let outR = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
                    return noErr
                }
                let frames = Int(frameCount)
                let st = self.readAudioState()
                _ = discord_rs_voice_mix_rx_output(outL, outR, frames, st.remoteGain, st.selfDeaf)
                return noErr
            }
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: fmt)
            self.engineConfigObserver = NotificationCenter.default.addObserver(
                forName: .AVAudioEngineConfigurationChange,
                object: engine,
                queue: .main
            ) { [weak self] _ in
                guard let self, self.isActive, let eng = self.audioEngine else { return }
                if !eng.isRunning {
                    try? eng.start()
                }
            }
            do {
                try engine.start()
                self.audioEngine = engine
                self.sourceNode = node
            } catch {
                // Keep TX alive even if local RX node needs retry on route change
            }
        }
    }

    private func stopAudioOutput() {
        let obs = engineConfigObserver
        engineConfigObserver = nil
        let eng = audioEngine
        audioEngine = nil
        sourceNode = nil
        let teardown = {
            if let obs {
                NotificationCenter.default.removeObserver(obs)
            }
            eng?.stop()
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
