mod arrpc;
mod cache;
mod dsp;
mod gateway;
mod opus_tx;
mod zoom;

use serde::Serialize;
use std::ffi::{CStr, CString};
use std::os::raw::c_char;
use std::ptr;
use std::slice;

fn into_c_string(s: String) -> *mut c_char {
    let sanitized = s.replace('\0', "");
    match CString::new(sanitized) {
        Ok(c) => c.into_raw(),
        Err(_) => ptr::null_mut(),
    }
}

unsafe fn from_c_str<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() {
        return None;
    }
    CStr::from_ptr(ptr).to_str().ok()
}

#[no_mangle]
pub extern "C" fn discord_rs_version() -> *mut c_char {
    into_c_string("discord-core-rs 10.32.0 (Equibop iOS ARM64 · Shakaz 510k)".to_string())
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        let _ = CString::from_raw(ptr);
    }
}

#[no_mangle]
pub extern "C" fn discord_rs_compute_zoom_json(
    view_width: f64,
    view_height: f64,
    is_landscape: bool,
    scale_mode: i32,
    custom_zoom: f64,
) -> *mut c_char {
    let res = zoom::compute_zoom(view_width, view_height, is_landscape, scale_mode, custom_zoom);
    let json = serde_json::to_string(&res).unwrap_or_else(|_| "{}".to_string());
    into_c_string(json)
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_process_audio_pcm(
    samples: *mut f32,
    len: usize,
    sample_rate: f32,
    krisp_enabled: bool,
    noise_gate_db: f32,
    input_gain: f32,
) -> f32 {
    if samples.is_null() || len == 0 {
        return -80.0;
    }
    let slice = slice::from_raw_parts_mut(samples, len);
    dsp::process_pcm_in_place(slice, sample_rate, krisp_enabled, noise_gate_db, input_gain)
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_decompress_zlib(data: *const u8, len: usize) -> *mut c_char {
    if data.is_null() || len == 0 {
        return ptr::null_mut();
    }
    let bytes = slice::from_raw_parts(data, len);
    match gateway::decompress_zlib(bytes) {
        Ok(text) => into_c_string(text),
        Err(_) => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_parse_gateway_event(raw_json: *const c_char) -> *mut c_char {
    let input = match from_c_str(raw_json) {
        Some(s) => s,
        None => return into_c_string("{\"ok\":false}".to_string()),
    };
    let summary = gateway::parse_gateway_event(input);
    let json = serde_json::to_string(&summary).unwrap_or_else(|_| "{\"ok\":false}".to_string());
    into_c_string(json)
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_upgrade_super_props(
    b64_input: *const c_char,
    channel: *const c_char,
) -> *mut c_char {
    let input = from_c_str(b64_input).unwrap_or("");
    let ch = from_c_str(channel).unwrap_or("stable");
    into_c_string(gateway::upgrade_super_properties(input, ch))
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_verify_equicord_bundle(
    js_data: *const u8,
    js_len: usize,
    css_data: *const u8,
    css_len: usize,
) -> *mut c_char {
    let js_slice = if js_data.is_null() || js_len == 0 {
        &[]
    } else {
        slice::from_raw_parts(js_data, js_len)
    };
    let css_slice = if css_data.is_null() || css_len == 0 {
        &[]
    } else {
        slice::from_raw_parts(css_data, css_len)
    };
    let report = gateway::verify_equicord_bundle(js_slice, css_slice);
    let json = serde_json::to_string(&report).unwrap_or_else(|_| "{\"valid\":false}".to_string());
    into_c_string(json)
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_cache_put(
    key: *const c_char,
    value: *const c_char,
) -> bool {
    let (Some(k), Some(v)) = (from_c_str(key), from_c_str(value)) else {
        return false;
    };
    cache::put(k.to_string(), v.to_string())
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_cache_get(key: *const c_char) -> *mut c_char {
    let Some(k) = from_c_str(key) else {
        return ptr::null_mut();
    };
    match cache::get(k) {
        Some(v) => into_c_string(v),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "C" fn discord_rs_cache_clear() {
    cache::clear();
}

#[no_mangle]
pub extern "C" fn discord_rs_arrpc_start() -> u16 {
    arrpc::start_server()
}

#[no_mangle]
pub extern "C" fn discord_rs_arrpc_status_json() -> *mut c_char {
    let status = arrpc::status();
    let json = serde_json::to_string(&status).unwrap_or_else(|_| "{}".to_string());
    into_c_string(json)
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct EngineStats {
    version: &'static str,
    arch: &'static str,
    cache_entries: usize,
    cache_bytes: usize,
    dsp_frames_processed: u64,
    gateway_events_parsed: u64,
    arrpc_port: u16,
}

#[no_mangle]
pub extern "C" fn discord_rs_engine_stats_json() -> *mut c_char {
    let (entries, bytes) = cache::stats();
    let rpc = arrpc::status();
    let stats = EngineStats {
        version: "10.32.0",
        arch: std::env::consts::ARCH,
        cache_entries: entries,
        cache_bytes: bytes,
        dsp_frames_processed: dsp::frames_processed(),
        gateway_events_parsed: gateway::events_parsed(),
        arrpc_port: rpc.port,
    };
    let json = serde_json::to_string(&stats).unwrap_or_else(|_| "{}".to_string());
    into_c_string(json)
}


#[no_mangle]
pub extern "C" fn discord_rs_opus_init(bitrate_bps: i32) -> i32 {
    opus_tx::init_encoder(bitrate_bps)
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_opus_encode_f32_b64(
    pcm_f32_b64: *const c_char,
    tx_gain: f32,
    bitrate_bps: i32,
    out_peak_db: *mut f32,
) -> *mut c_char {
    let Some(b64) = from_c_str(pcm_f32_b64) else {
        return ptr::null_mut();
    };
    match opus_tx::encode_f32_b64(b64, tx_gain, bitrate_bps) {
        Some((pkt_b64, peak_db)) => {
            if !out_peak_db.is_null() {
                *out_peak_db = peak_db;
            }
            into_c_string(pkt_b64)
        }
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub unsafe extern "C" fn discord_rs_opus_encode_verify_json(
    pcm_f32_b64: *const c_char,
    tx_gain: f32,
    bitrate_bps: i32,
    want_loopback_pcm: bool,
) -> *mut c_char {
    let Some(b64) = from_c_str(pcm_f32_b64) else {
        return ptr::null_mut();
    };
    match opus_tx::encode_verify_f32_json(b64, tx_gain, bitrate_bps, want_loopback_pcm) {
        Some(json) => into_c_string(json),
        None => ptr::null_mut(),
    }
}

#[no_mangle]
pub extern "C" fn discord_rs_opus_stats_json() -> *mut c_char {
    into_c_string(opus_tx::stats_json())
}

#[cfg(test)]
mod tests {
    use super::*;
    use flate2::write::ZlibEncoder;
    use flate2::Compression;
    use std::io::Write;

    #[test]
    fn cache_evicts_and_clears_safely() {
        cache::clear();
        assert!(cache::put("k1".to_string(), "v1".to_string()));
        assert_eq!(cache::get("k1").as_deref(), Some("v1"));
        // Oversized entry (> 2 MB) is rejected to protect iOS Jetsam budget.
        let huge = "a".repeat(3 * 1024 * 1024);
        assert!(!cache::put("huge".to_string(), huge));
        cache::clear();
        assert_eq!(cache::stats(), (0, 0));
    }

    #[test]
    fn gateway_zlib_roundtrip_and_empty_rejection() {
        assert!(gateway::decompress_zlib(&[]).is_err());
        let mut enc = ZlibEncoder::new(Vec::new(), Compression::default());
        enc.write_all(br#"{"op":0,"t":"READY","d":{}}"#).unwrap();
        let compressed = enc.finish().unwrap();
        let decoded = gateway::decompress_zlib(&compressed).unwrap();
        assert!(decoded.contains("READY"));
    }

    #[test]
    fn zoom_computation_stays_within_bounds() {
        let res = zoom::compute_zoom(844.0, 390.0, true, 0, 1.0);
        assert!(res.zoom >= 0.01 && res.zoom <= 5.0);
    }

    #[test]
    fn dsp_exceeds_zero_dbfs_unclipped() {
        let mut buf = [0.5_f32; 480];
        let db = dsp::process_pcm_in_place(&mut buf, 48000.0, false, -45.0, 6.0);
        assert!(buf[0] > 2.9 && buf[0] < 3.1);
        assert!(db > 9.0);
    }
}
