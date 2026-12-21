#ifndef DISCORD_CORE_RS_H
#define DISCORD_CORE_RS_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Returns the Rust core version string (caller must free via discord_rs_free_string).
char *discord_rs_version(void);

/// Frees a C string allocated by Rust.
void discord_rs_free_string(char *ptr);

/// Computes adaptive zoom parameters (1% to 500%) and returns JSON:
/// { "zoom": f64, "pageZoom": f64, "cssZoom": f64, "effectiveWidth": i32, "percent": i32, "allowScroll": bool }
char *discord_rs_compute_zoom_json(
    double view_width,
    double view_height,
    bool is_landscape,
    int32_t scale_mode,
    double custom_zoom
);

/// Processes mono f32 PCM audio in-place with 80Hz high-pass, Krisp soft-knee noise gate,
/// and input gain. Returns output RMS level in dBFS (-80.0 .. 0.0).
float discord_rs_process_audio_pcm(
    float *samples,
    size_t len,
    float sample_rate,
    bool krisp_enabled,
    float noise_gate_db,
    float input_gain
);

/// Decompresses a zlib-compressed Discord Gateway frame. Returns UTF-8 JSON string (caller frees).
char *discord_rs_decompress_zlib(const uint8_t *data, size_t len);

/// Parses a Discord Gateway JSON payload and returns normalized summary JSON (caller frees).
char *discord_rs_parse_gateway_event(const char *raw_json);

/// Upgrades a base64 X-Super-Properties header to Windows Discord Desktop Client identity.
char *discord_rs_upgrade_super_props(const char *b64_input, const char *channel);

/// Verifies an Equicord browser.js payload (size + signature + SHA-256) and returns JSON report.
char *discord_rs_verify_equicord_bundle(const uint8_t *js_data, size_t js_len, const uint8_t *css_data, size_t css_len);

/// Stores a key/value entry in the thread-safe Rust in-memory LRU cache.
bool discord_rs_cache_put(const char *key, const char *value);

/// Retrieves a key from the thread-safe Rust cache (NULL if missing; caller frees if non-NULL).
char *discord_rs_cache_get(const char *key);

/// Clears the Rust cache.
void discord_rs_cache_clear(void);

/// Starts the native Rust arRPC local WebSocket bridge (127.0.0.1:6463-6472). Returns bound port or 0.
uint16_t discord_rs_arrpc_start(void);

/// Returns arRPC server status JSON (caller frees via discord_rs_free_string).
char *discord_rs_arrpc_status_json(void);

/// Returns Rust engine telemetry JSON (cache entries, bytes, DSP frames processed, gateway events parsed, arRPC port).
char *discord_rs_engine_stats_json(void);

/// Initializes native floating-point libopus 48kHz stereo CBR encoder (unclipped >0 dBFS Float32 TX).
int32_t discord_rs_opus_init(int32_t bitrate_bps);

/// Encodes one 20ms stereo 48kHz unclipped Float32 PCM frame (base64) with Shakaz tx_gain (up to 32x / +30 dBFS)
/// using opus_encode_float(). Returns base64 Opus packet (caller frees via discord_rs_free_string).
char *discord_rs_opus_encode_f32_b64(
    const char *pcm_f32_b64,
    float tx_gain,
    int32_t bitrate_bps,
    float *out_peak_db);

/// Encodes one 20ms stereo 48kHz unclipped Float32 PCM frame AND immediately decodes the exact
/// encoded Opus packet with opus_decode_float() to return 100% honest decoded dBFS + optional Float32 loopback PCM JSON.
char *discord_rs_opus_encode_verify_json(
    const char *pcm_f32_b64,
    float tx_gain,
    int32_t bitrate_bps,
    bool want_loopback_pcm);

/// Returns native Shakaz libopus TX telemetry JSON (caller frees via discord_rs_free_string).
char *discord_rs_opus_stats_json(void);

#ifdef __cplusplus
}
#endif

#endif /* DISCORD_CORE_RS_H */
