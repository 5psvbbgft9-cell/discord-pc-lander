use base64::engine::general_purpose::STANDARD as B64;
use base64::Engine;
use std::ffi::c_int;
use std::sync::atomic::{AtomicI32, AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};

#[repr(C)]
struct OpusEncoder {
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
}

struct EncoderHolder {
    ptr: *mut OpusEncoder,
    bitrate: i32,
    scratch_pcm: Vec<f32>,
    scratch_out: Vec<u8>,
}

// OpusEncoder is strictly guarded behind a Mutex so Send is safe.
unsafe impl Send for EncoderHolder {}

impl Drop for EncoderHolder {
    fn drop(&mut self) {
        if !self.ptr.is_null() {
            unsafe { opus_encoder_destroy(self.ptr) };
            self.ptr = std::ptr::null_mut();
        }
    }
}

static ENCODER: OnceLock<Mutex<Option<EncoderHolder>>> = OnceLock::new();
static FRAMES_ENCODED: AtomicU64 = AtomicU64::new(0);
static LAST_PEAK_DB_X10: AtomicI32 = AtomicI32::new(-800);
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
        let br = bitrate_bps.clamp(64_000, 510_000);
        configure_encoder(ptr, br);
        *guard = Some(EncoderHolder {
            ptr,
            bitrate: br,
            scratch_pcm: vec![0.0_f32; INTERLEAVED_LEN],
            scratch_out: vec![0_u8; 4000],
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

/// Encodes one 20ms stereo 48kHz unclipped Float32 PCM frame (1920 f32 samples = 7680 bytes)
/// using native floating-point `opus_encode_float` WITHOUT clamping at ±1.0 (matches PC Shakaz
/// discord_voice.node sending +6 dB .. +27.6 dB unclipped float32 straight into Opus CELT!).
pub fn encode_f32_interleaved(
    pcm_bytes: &[u8],
    tx_gain: f32,
    bitrate_bps: i32,
) -> Option<(Vec<u8>, f32)> {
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

    let peak_db = if peak > 1e-6 {
        20.0 * peak.log10()
    } else {
        -80.0
    };
    FRAMES_ENCODED.fetch_add(1, Ordering::Relaxed);
    LAST_PEAK_DB_X10.store((peak_db * 10.0) as i32, Ordering::Relaxed);

    Some((holder.scratch_out[..n as usize].to_vec(), peak_db))
}

pub fn encode_f32_b64(pcm_b64: &str, tx_gain: f32, bitrate_bps: i32) -> Option<(String, f32)> {
    let raw = B64.decode(pcm_b64.as_bytes()).ok()?;
    let (pkt, peak_db) = encode_f32_interleaved(&raw, tx_gain, bitrate_bps)?;
    Some((B64.encode(&pkt), peak_db))
}

pub fn stats_json() -> String {
    let frames = FRAMES_ENCODED.load(Ordering::Relaxed);
    let peak_db = (LAST_PEAK_DB_X10.load(Ordering::Relaxed) as f32) / 10.0;
    let br = CURRENT_BITRATE.load(Ordering::Relaxed);
    format!(
        "{{\"framesEncoded\":{},\"peakDbfs\":{:.1},\"bitrate\":{},\"float32Unclipped\":true}}",
        frames, peak_db, br
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[repr(C)]
    struct OpusDecoder {
        _private: [u8; 0],
    }
    extern "C" {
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

    #[test]
    fn test_shakaz_unclipped_float32_above_zero_dbfs() {
        assert_eq!(init_encoder(510_000), 1);
        let mut dec_err: c_int = 0;
        let dec = unsafe { opus_decoder_create(48_000, 2, &mut dec_err) };
        assert!(!dec.is_null() && dec_err == OPUS_OK);

        // Warm up 5 frames of 440Hz stereo sine boosted by 10.0x (+20.0 dBFS unclipped float32!)
        let mut max_decoded_peak: f32 = 0.0;
        for frame_idx in 0..5 {
            let mut raw_bytes = Vec::with_capacity(INTERLEAVED_LEN * 4);
            for i in 0..FRAME_SAMPLES {
                let t = ((frame_idx * FRAME_SAMPLES + i) as f32) / 48_000.0;
                let s = (2.0 * std::f32::consts::PI * 440.0 * t).sin() * 0.95;
                raw_bytes.extend_from_slice(&s.to_le_bytes()); // L
                raw_bytes.extend_from_slice(&s.to_le_bytes()); // R
            }
            let (pkt, peak_db) =
                encode_f32_interleaved(&raw_bytes, 10.0, 510_000).expect("opus encode ok");
            assert!(pkt.len() > 20, "valid opus packet");
            assert!(peak_db > 19.0, "input peak > +19 dBFS, got {}", peak_db);

            let mut decoded = vec![0.0_f32; INTERLEAVED_LEN];
            let dec_n = unsafe {
                opus_decode_float(
                    dec,
                    pkt.as_ptr(),
                    pkt.len() as i32,
                    decoded.as_mut_ptr(),
                    FRAME_SAMPLES as c_int,
                    0,
                )
            };
            assert_eq!(dec_n, FRAME_SAMPLES as c_int);
            let f_peak = decoded.iter().map(|v| v.abs()).fold(0.0_f32, f32::max);
            if f_peak > max_decoded_peak {
                max_decoded_peak = f_peak;
            }
        }
        unsafe { opus_decoder_destroy(dec) };
        // PROVES MATHEMATICALLY: libopus float32 encoded & decoded > +17.5 dBFS UNCLIPPED above 0 dBFS!
        assert!(
            max_decoded_peak > 7.5,
            "Expected unclipped decoded float32 peak > 7.5 (+17.5 dBFS), got {}",
            max_decoded_peak
        );
    }
}
