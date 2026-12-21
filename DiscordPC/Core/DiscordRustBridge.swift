import Foundation

struct RustZoomComputation: Decodable, Equatable {
    let zoom: Double
    let pageZoom: Double
    let cssZoom: Double
    let effectiveWidth: Int
    let percent: Int
    let allowScroll: Bool
}

struct RustGatewaySummary: Decodable, Equatable {
    let ok: Bool
    let op: Int
    let eventName: String?
    let seq: Int?
    let heartbeatInterval: UInt64?
    let sessionId: String?
    let userId: String?
    let username: String?
    let guildCount: Int
    let channelId: String?
    let messageId: String?
    let authorName: String?
    let content: String?
}

struct RustEquicordVerification: Decodable, Equatable {
    let valid: Bool
    let jsBytes: Int
    let cssBytes: Int
    let sha256Short: String
    let commitHint: String
}

struct RustArRPCStatus: Decodable, Equatable {
    let running: Bool
    let port: UInt16
    let totalConnections: UInt64
    let endpoint: String
}

struct RustEngineStats: Decodable, Equatable {
    let version: String
    let arch: String
    let cacheEntries: Int
    let cacheBytes: Int
    let dspFramesProcessed: UInt64
    let gatewayEventsParsed: UInt64
    let arrpcPort: UInt16
}

final class DiscordRustBridge: @unchecked Sendable {
    static let shared = DiscordRustBridge()

    private let decoder = JSONDecoder()

    private init() {}

    private func takeRustString(_ ptr: UnsafeMutablePointer<CChar>?) -> String? {
        guard let ptr else { return nil }
        defer { discord_rs_free_string(ptr) }
        return String(cString: ptr)
    }

    func version() -> String {
        takeRustString(discord_rs_version()) ?? "discord-core-rs 10.5.0"
    }

    @discardableResult
    func startArRPC() -> UInt16 {
        discord_rs_arrpc_start()
    }

    func arRPCStatus() -> RustArRPCStatus {
        guard let json = takeRustString(discord_rs_arrpc_status_json()),
              let data = json.data(using: .utf8),
              let parsed = try? decoder.decode(RustArRPCStatus.self, from: data) else {
            return RustArRPCStatus(running: false, port: 0, totalConnections: 0, endpoint: "stopped")
        }
        return parsed
    }

    func computeZoom(
        viewWidth: Double,
        viewHeight: Double,
        isLandscape: Bool,
        scaleMode: Int32,
        customZoom: Double
    ) -> RustZoomComputation {
        let fallbackZoom = min(max(customZoom, 0.01), 5.00)
        guard let json = takeRustString(
            discord_rs_compute_zoom_json(viewWidth, viewHeight, isLandscape, scaleMode, customZoom)
        ),
              let data = json.data(using: .utf8),
              let parsed = try? decoder.decode(RustZoomComputation.self, from: data) else {
            let pageZ = fallbackZoom > 1.001 ? fallbackZoom : 1.0
            let cssZ = fallbackZoom > 1.001 ? 1.0 : max(0.02, fallbackZoom)
            let safeW = max(viewWidth, 320.0)
            return RustZoomComputation(
                zoom: fallbackZoom,
                pageZoom: pageZ,
                cssZoom: cssZ,
                effectiveWidth: Int(round(safeW / fallbackZoom)),
                percent: Int(round(fallbackZoom * 100.0)),
                allowScroll: fallbackZoom > 1.02
            )
        }
        return parsed
    }

    func processAudioPCM(
        samples: UnsafeMutablePointer<Float>,
        count: Int,
        sampleRate: Float,
        krispEnabled: Bool,
        noiseGateDB: Float,
        inputGain: Float
    ) -> Float {
        guard count > 0 else { return -80.0 }
        return discord_rs_process_audio_pcm(
            samples,
            count,
            sampleRate,
            krispEnabled,
            noiseGateDB,
            inputGain
        )
    }

    func decompressZlib(_ data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        return data.withUnsafeBytes { rawBuf -> String? in
            guard let base = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return nil }
            return takeRustString(discord_rs_decompress_zlib(base, data.count))
        }
    }

    func parseGatewayEvent(_ rawJSON: String) -> RustGatewaySummary? {
        let resultJSON = rawJSON.withCString { cStr -> String? in
            takeRustString(discord_rs_parse_gateway_event(cStr))
        }
        guard let resultJSON, let data = resultJSON.data(using: .utf8) else { return nil }
        return try? decoder.decode(RustGatewaySummary.self, from: data)
    }

    func upgradeSuperProps(_ base64Input: String, channel: String) -> String {
        let upgraded = base64Input.withCString { inputPtr in
            channel.withCString { channelPtr in
                takeRustString(discord_rs_upgrade_super_props(inputPtr, channelPtr))
            }
        }
        return upgraded ?? base64Input
    }

    func verifyEquicordBundle(jsData: Data, cssData: Data) -> RustEquicordVerification? {
        let reportJSON: String? = jsData.withUnsafeBytes { jsRaw in
            cssData.withUnsafeBytes { cssRaw in
                let jsPtr = jsRaw.bindMemory(to: UInt8.self).baseAddress
                let cssPtr = cssRaw.bindMemory(to: UInt8.self).baseAddress
                return takeRustString(
                    discord_rs_verify_equicord_bundle(jsPtr, jsData.count, cssPtr, cssData.count)
                )
            }
        }
        guard let reportJSON, let data = reportJSON.data(using: .utf8) else { return nil }
        return try? decoder.decode(RustEquicordVerification.self, from: data)
    }

    @discardableResult
    func cachePut(key: String, value: String) -> Bool {
        key.withCString { kPtr in
            value.withCString { vPtr in
                discord_rs_cache_put(kPtr, vPtr)
            }
        }
    }

    func cacheGet(key: String) -> String? {
        key.withCString { kPtr in
            takeRustString(discord_rs_cache_get(kPtr))
        }
    }

    func cacheClear() {
        discord_rs_cache_clear()
    }

    func engineStats() -> RustEngineStats {
        guard let json = takeRustString(discord_rs_engine_stats_json()),
              let data = json.data(using: .utf8),
              let parsed = try? decoder.decode(RustEngineStats.self, from: data) else {
            return RustEngineStats(
                version: "10.5.0",
                arch: "aarch64",
                cacheEntries: 0,
                cacheBytes: 0,
                dspFramesProcessed: 0,
                gatewayEventsParsed: 0,
                arrpcPort: 0
            )
        }
        return parsed
    }

    // MARK: - Native ARM64 Shakaz libopus Float32 (>0 dBFS) Encoder

    private let opusQueue = DispatchQueue(label: "com.lander.shakaz.opus.tx", qos: .userInteractive)

    @discardableResult
    func initShakazOpus(bitrateBps: Int32 = 510_000) -> Bool {
        discord_rs_opus_init(bitrateBps) == 1
    }

    /// Encodes one 20ms stereo 48kHz unclipped Float32 PCM frame (base64) into an RFC 6716 Opus packet
    /// using native floating-point libopus (`opus_encode_float`) WITHOUT ±1.0 clamping, then runs the
    /// exact packet through `opus_decode_float` for 100% honest decoded dBFS + optional headphone loopback PCM.
    func encodeShakazOpusFrameAsync(
        pcmBase64: String,
        txGain: Float,
        bitrateBps: Int32 = 510_000,
        wantLoopbackPCM: Bool = false,
        completion: @escaping ([String: Any]) -> Void
    ) {
        opusQueue.async {
            let jsonStr: String? = pcmBase64.withCString { cStr in
                self.takeRustString(
                    discord_rs_opus_encode_verify_json(cStr, txGain, bitrateBps, wantLoopbackPCM)
                )
            }
            if let jsonStr,
               let data = jsonStr.data(using: .utf8),
               let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               (obj["ok"] as? Bool) == true {
                completion(obj)
            } else {
                completion(["ok": false])
            }
        }
    }

    func shakazOpusStatsJSON() -> String {
        takeRustString(discord_rs_opus_stats_json()) ?? "{}"
    }
}
