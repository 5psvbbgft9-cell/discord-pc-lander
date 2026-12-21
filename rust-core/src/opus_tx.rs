use base64::engine::general_purpose::STANDARD as B64;
use base64::Engine;
use std::ffi::c_int;
use std::sync::atomic::{AtomicI32, AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

#[repr(C)]
struct OpusEncoder {
    _private: [u8; 0],
}

#[repr(C)]
struct OpusDecoder {
    _private: [u8; 0],
}

// ABI-frozen libopus 1.x constants (opus_defines.h)
const OPUS_OK: c_int = 0;
const OPUS_APPLICATION_AUDIO: c_int = 2049;
const OPUS_SET_BITRATE_REQUEST: c_int = 4002;
const OPUS_SET_MAX_BANDWIDTH_REQUEST: c_int = 4004;
const OPUS_SET_VBR_REQUEST: c_int = 4006;
const OPUS_SET_COMPLEXITY_REQUEST: c_int = 4010;
const OPUS_SET_INBAND_FEC_REQUEST: c_int = 4012;
const OPUS_SET_DTX_REQUEST: c_int = 4016;
const OPUS_SET_FORCE_CHANNELS_REQUEST: c_int = 4022;
const OPUS_SET_SIGNAL_REQUEST: c_int = 4024;
const OPUS_BANDWIDTH_FULLBAND: c_int = 1105;
const OPUS_SIGNAL_MUSIC: c_int = 3002;

const FRAME_SAMPLES: usize = 960; // 20 ms @ 48 kHz
const CHANNELS: usize = 2;
const INTERLEAVED_LEN: usize = FRAME_SAMPLES * CHANNELS;

extern "C" {
    fn opus_encoder_create(
        fs: i32,
        channels: c_int,
        application: c_int,
        error: *mut c_int,
    ) -> *mut OpusEncoder;
    fn opus_encoder_ctl(st: *mut OpusEncoder, request: c_int, ...) -> c_int;
    fn opus_encode_float(
        st: *mut OpusEncoder,
        pcm: *const f32,
        frame_size: c_int,
        data: *mut u8,
        max_data_bytes: i32,
    ) -> i32;
    fn opus_encoder_destroy(st: *mut OpusEncoder);

    fn opus_decoder_create(fs: i32, channels: c_int, error: *mut c_int) -> *mut OpusDecoder;
    fn opus_decode_float(
        st: *mut OpusDecoder,
        data: *const u8,
        len: i32,
        pcm: *mut f32,
        frame_size: c_int,
        decode_fec: c_int,
    ) -> c_int;
    fn opus_decoder_destroy(st: *mut OpusDecoder);
}

struct EncoderHolder {
    ptr: *mut OpusEncoder,
    dec_ptr: *mut OpusDecoder,
    bitrate: i32,
    scratch_pcm: Vec<f32>,
    scratch_out: Vec<u8>,
    scratch_dec: Vec<f32>,
    scratch_dec_bytes: Vec<u8>,
}

// OpusEncoder & OpusDecoder are strictly guarded behind a Mutex so Send is safe.
unsafe impl Send for EncoderHolder {}

impl Drop for EncoderHolder {
    fn drop(&mut self) {
        if !self.ptr.is_null() {
            unsafe { opus_encoder_destroy(self.ptr) };
            self.ptr = std::ptr::null_mut();
        }
        if !self.dec_ptr.is_null() {
            unsafe { opus_decoder_destroy(self.dec_ptr) };
            self.dec_ptr = std::ptr::null_mut();
        }
    }
}

static ENCODER: OnceLock<Mutex<Option<EncoderHolder>>> = OnceLock::new();
static FRAMES_ENCODED: AtomicU64 = AtomicU64::new(0);
static LAST_PEAK_DB_X10: AtomicI32 = AtomicI32::new(-800);
static LAST_DEC_PEAK_DB_X10: AtomicI32 = AtomicI32::new(-800);
static CURRENT_BITRATE: AtomicI32 = AtomicI32::new(510_000);

fn encoder_mutex() -> &'static Mutex<Option<EncoderHolder>> {
    ENCODER.get_or_init(|| Mutex::new(None))
}

fn configure_encoder(ptr: *mut OpusEncoder, bitrate_bps: i32) {
    let br = bitrate_bps.clamp(64_000, 510_000);
    unsafe {
        let _ = opus_encoder_ctl(ptr, OPUS_SET_BITRATE_REQUEST, br as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_VBR_REQUEST, 0 as c_int); // True CBR 510k like Shakaz PC
        let _ = opus_encoder_ctl(ptr, OPUS_SET_COMPLEXITY_REQUEST, 10 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_FORCE_CHANNELS_REQUEST, 2 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_MAX_BANDWIDTH_REQUEST, OPUS_BANDWIDTH_FULLBAND);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_SIGNAL_REQUEST, OPUS_SIGNAL_MUSIC);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_INBAND_FEC_REQUEST, 1 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_DTX_REQUEST, 0 as c_int);
    }
    CURRENT_BITRATE.store(br, Ordering::Relaxed);
}

fn ensure_encoder_locked<'a>(
    guard: &'a mut Option<EncoderHolder>,
    bitrate_bps: i32,
) -> Option<&'a mut EncoderHolder> {
    if guard.is_none() {
        let mut err: c_int = 0;
        let ptr = unsafe { opus_encoder_create(48_000, 2, OPUS_APPLICATION_AUDIO, &mut err) };
        if ptr.is_null() || err != OPUS_OK {
            return None;
        }
        let mut dec_err: c_int = 0;
        let dec_ptr = unsafe { opus_decoder_create(48_000, 2, &mut dec_err) };
        let safe_dec = if !dec_ptr.is_null() && dec_err == OPUS_OK {
            dec_ptr
        } else {
            std::ptr::null_mut()
        };
        let br = bitrate_bps.clamp(64_000, 510_000);
        configure_encoder(ptr, br);
        *guard = Some(EncoderHolder {
            ptr,
            dec_ptr: safe_dec,
            bitrate: br,
            scratch_pcm: vec![0.0_f32; INTERLEAVED_LEN],
            scratch_out: vec![0_u8; 4000],
            scratch_dec: vec![0.0_f32; INTERLEAVED_LEN],
            scratch_dec_bytes: vec![0_u8; INTERLEAVED_LEN * 4],
        });
    } else if let Some(ref mut h) = guard {
        let br = bitrate_bps.clamp(64_000, 510_000);
        if h.bitrate != br {
            configure_encoder(h.ptr, br);
            h.bitrate = br;
        }
    }
    guard.as_mut()
}

pub fn init_encoder(bitrate_bps: i32) -> i32 {
    let mut guard = match encoder_mutex().lock() {
        Ok(g) => g,
        Err(p) => p.into_inner(),
    };
    if ensure_encoder_locked(&mut guard, bitrate_bps).is_some() {
        1
    } else {
        0
    }
}

pub struct EncodedVerifiedFrame {
    pub pkt: Vec<u8>,
    pub in_peak_db: f32,
    pub dec_peak_db: f32,
    pub dec_pcm_bytes: Option<Vec<u8>>,
}

/// Encodes one 20ms stereo 48kHz unclipped Float32 PCM frame (1920 f32 samples = 7680 bytes)
/// using native floating-point `opus_encode_float` WITHOUT clamping at ±1.0, then immediately
/// runs the REAL encoded Opus bytes back through `opus_decode_float` to measure the 100% honest
/// decoded dBFS peak (and optionally return the exact decoded Float32 PCM for headphone loopback).
pub fn encode_and_verify_f32_interleaved(
    pcm_bytes: &[u8],
    tx_gain: f32,
    bitrate_bps: i32,
    want_loopback_pcm: bool,
) -> Option<EncodedVerifiedFrame> {
    if pcm_bytes.len() < INTERLEAVED_LEN * 4 {
        return None;
    }
    let gain = if tx_gain.is_finite() {
        tx_gain.clamp(0.0, 32.0)
    } else {
        1.0
    };
    let mut guard = match encoder_mutex().lock() {
        Ok(g) => g,
        Err(p) => p.into_inner(),
    };
    let holder = ensure_encoder_locked(&mut guard, bitrate_bps)?;

    let mut peak: f32 = 0.0;
    for i in 0..INTERLEAVED_LEN {
        let off = i * 4;
        let raw = f32::from_le_bytes([
            pcm_bytes[off],
            pcm_bytes[off + 1],
            pcm_bytes[off + 2],
            pcm_bytes[off + 3],
        ]);
        let clean = if raw.is_finite() { raw } else { 0.0 };
        // UNCLIPPED > ±1.0 float32 boost (safety cap only at ±32.0 = +30.1 dBFS to prevent NaN/wrap)
        let boosted = (clean * gain).clamp(-32.0, 32.0);
        let a = boosted.abs();
        if a > peak {
            peak = a;
        }
        holder.scratch_pcm[i] = boosted;
    }

    let n = unsafe {
        opus_encode_float(
            holder.ptr,
            holder.scratch_pcm.as_ptr(),
            FRAME_SAMPLES as c_int,
            holder.scratch_out.as_mut_ptr(),
            holder.scratch_out.len() as i32,
        )
    };
    if n <= 0 {
        return None;
    }

    let in_peak_db = if peak > 1e-6 {
        20.0 * peak.log10()
    } else {
        -80.0
    };

    // 100% REAL OPUS DECODE VERIFICATION: decode the exact RFC 6716 Opus packet we just encoded!
    let mut dec_peak_db: f32 = -80.0;
    let mut dec_pcm_bytes: Option<Vec<u8>> = None;
    if !holder.dec_ptr.is_null() {
        let dec_n = unsafe {
            opus_decode_float(
                holder.dec_ptr,
                holder.scratch_out.as_ptr(),
                n,
                holder.scratch_dec.as_mut_ptr(),
                FRAME_SAMPLES as c_int,
                0,
            )
        };
        if dec_n == FRAME_SAMPLES as c_int {
            let mut dec_peak: f32 = 0.0;
            for i in 0..INTERLEAVED_LEN {
                let s = holder.scratch_dec[i];
                let clean = if s.is_finite() { s } else { 0.0 };
                let a = clean.abs();
                if a > dec_peak {
                    dec_peak = a;
                }
                if want_loopback_pcm {
                    let b = clean.to_le_bytes();
                    let off = i * 4;
                    holder.scratch_dec_bytes[off] = b[0];
                    holder.scratch_dec_bytes[off + 1] = b[1];
                    holder.scratch_dec_bytes[off + 2] = b[2];
                    holder.scratch_dec_bytes[off + 3] = b[3];
                }
            }
            dec_peak_db = if dec_peak > 1e-6 {
                20.0 * dec_peak.log10()
            } else {
                -80.0
            };
            if want_loopback_pcm {
                dec_pcm_bytes = Some(holder.scratch_dec_bytes.clone());
            }
        }
    }

    FRAMES_ENCODED.fetch_add(1, Ordering::Relaxed);
    LAST_PEAK_DB_X10.store((in_peak_db * 10.0) as i32, Ordering::Relaxed);
    LAST_DEC_PEAK_DB_X10.store((dec_peak_db * 10.0) as i32, Ordering::Relaxed);

    Some(EncodedVerifiedFrame {
        pkt: holder.scratch_out[..n as usize].to_vec(),
        in_peak_db,
        dec_peak_db,
        dec_pcm_bytes,
    })
}

pub fn encode_f32_interleaved(
    pcm_bytes: &[u8],
    tx_gain: f32,
    bitrate_bps: i32,
) -> Option<(Vec<u8>, f32)> {
    let res = encode_and_verify_f32_interleaved(pcm_bytes, tx_gain, bitrate_bps, false)?;
    Some((res.pkt, res.in_peak_db))
}

pub fn encode_f32_b64(pcm_b64: &str, tx_gain: f32, bitrate_bps: i32) -> Option<(String, f32)> {
    let raw = B64.decode(pcm_b64.as_bytes()).ok()?;
    let (pkt, peak_db) = encode_f32_interleaved(&raw, tx_gain, bitrate_bps)?;
    Some((B64.encode(&pkt), peak_db))
}

pub fn encode_verify_f32_json(
    pcm_b64: &str,
    tx_gain: f32,
    bitrate_bps: i32,
    want_loopback_pcm: bool,
) -> Option<String> {
    let raw = B64.decode(pcm_b64.as_bytes()).ok()?;
    let res = encode_and_verify_f32_interleaved(&raw, tx_gain, bitrate_bps, want_loopback_pcm)?;
    let pkt_b64 = B64.encode(&res.pkt);
    if let Some(dec_bytes) = res.dec_pcm_bytes {
        let dec_b64 = B64.encode(&dec_bytes);
        Some(format!(
            "{{\"ok\":true,\"pkt\":\"{}\",\"peakDb\":{:.2},\"decPeakDb\":{:.2},\"decPcm\":\"{}\"}}",
            pkt_b64, res.in_peak_db, res.dec_peak_db, dec_b64
        ))
    } else {
        Some(format!(
            "{{\"ok\":true,\"pkt\":\"{}\",\"peakDb\":{:.2},\"decPeakDb\":{:.2}}}",
            pkt_b64, res.in_peak_db, res.dec_peak_db
        ))
    }
}

pub fn stats_json() -> String {
    let frames = FRAMES_ENCODED.load(Ordering::Relaxed);
    let peak_db = (LAST_PEAK_DB_X10.load(Ordering::Relaxed) as f32) / 10.0;
    let dec_peak_db = (LAST_DEC_PEAK_DB_X10.load(Ordering::Relaxed) as f32) / 10.0;
    let br = CURRENT_BITRATE.load(Ordering::Relaxed);
    format!(
        "{{\"framesEncoded\":{},\"peakDbfs\":{:.1},\"decPeakDbfs\":{:.1},\"bitrate\":{},\"float32Unclipped\":true}}",
        frames, peak_db, dec_peak_db, br
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    static TEST_LOCK: Mutex<()> = Mutex::new(());

    fn reset_global_opus_for_test() {
        if let Some(m) = ENCODER.get() {
            if let Ok(mut guard) = m.lock() {
                *guard = None;
            }
        }
        assert_eq!(init_encoder(510_000), 1);
    }

    fn make_sine_frame(frame_idx: usize, amp: f32) -> Vec<u8> {
        let mut raw_bytes = Vec::with_capacity(INTERLEAVED_LEN * 4);
        for i in 0..FRAME_SAMPLES {
            let t = ((frame_idx * FRAME_SAMPLES + i) as f32) / 48_000.0;
            let s = (2.0 * std::f32::consts::PI * 440.0 * t).sin() * amp;
            raw_bytes.extend_from_slice(&s.to_le_bytes()); // L
            raw_bytes.extend_from_slice(&s.to_le_bytes()); // R
        }
        raw_bytes
    }

    #[test]
    fn test_shakaz_unclipped_float32_above_zero_dbfs() {
        let _lock = TEST_LOCK.lock().unwrap();
        reset_global_opus_for_test();
        let mut max_decoded_peak_db: f32 = -80.0;
        let mut last_dec_pcm_peak: f32 = 0.0;
        for frame_idx in 0..5 {
            let raw_bytes = make_sine_frame(frame_idx, 0.95);
            let res = encode_and_verify_f32_interleaved(&raw_bytes, 10.0, 510_000, true)
                .expect("opus encode+decode ok");
            assert!(res.pkt.len() > 20, "valid opus packet");
            assert!(res.in_peak_db > 19.0, "input peak > +19 dBFS, got {}", res.in_peak_db);
            if res.dec_peak_db > max_decoded_peak_db {
                max_decoded_peak_db = res.dec_peak_db;
            }
            let dec_bytes = res.dec_pcm_bytes.expect("loopback Float32 PCM present");
            assert_eq!(dec_bytes.len(), INTERLEAVED_LEN * 4);
            let mut pk = 0.0_f32;
            for i in 0..INTERLEAVED_LEN {
                let off = i * 4;
                let v = f32::from_le_bytes([
                    dec_bytes[off],
                    dec_bytes[off + 1],
                    dec_bytes[off + 2],
                    dec_bytes[off + 3],
                ])
                .abs();
                if v > pk {
                    pk = v;
                }
            }
            if pk > last_dec_pcm_peak {
                last_dec_pcm_peak = pk;
            }
        }
        // PROVES MATHEMATICALLY: libopus float32 encoded & decoded > +17.5 dBFS UNCLIPPED above 0 dBFS!
        assert!(
            last_dec_pcm_peak > 7.5 && max_decoded_peak_db > 17.5,
            "Expected unclipped decoded float32 peak > 7.5 (+17.5 dBFS), got {} ({:.2} dBFS)",
            last_dec_pcm_peak,
            max_decoded_peak_db
        );
    }

    #[test]
    fn test_opus_verify_is_100_percent_honest_below_zero_dbfs() {
        let _lock = TEST_LOCK.lock().unwrap();
        reset_global_opus_for_test();
        let mut max_quiet_db: f32 = -80.0;
        for frame_idx in 10..15 {
            // Normal voice level (-12 dBFS, 0.25 amplitude) with 1.0x gain: MUST NEVER report > 0 dBFS!
            let raw_bytes = make_sine_frame(frame_idx, 0.25);
            let res = encode_and_verify_f32_interleaved(&raw_bytes, 1.0, 510_000, false)
                .expect("quiet opus verify ok");
            assert!(res.dec_pcm_bytes.is_none());
            if res.dec_peak_db > max_quiet_db {
                max_quiet_db = res.dec_peak_db;
            }
        }
        assert!(
            max_quiet_db < -6.0 && max_quiet_db > -18.0,
            "Quiet -12 dBFS input must honestly decode near -12 dBFS (never >0 dBFS), got {:.2}",
            max_quiet_db
        );
    }
}
