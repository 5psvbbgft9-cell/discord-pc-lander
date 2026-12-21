use std::f32::consts::PI;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Mutex;

static DSP_FRAMES_PROCESSED: AtomicU64 = AtomicU64::new(0);

struct HighPassState {
    prev_in: f32,
    prev_out: f32,
    envelope: f32,
}

static HPF_STATE: Mutex<HighPassState> = Mutex::new(HighPassState {
    prev_in: 0.0,
    prev_out: 0.0,
    envelope: 0.0,
});

pub fn frames_processed() -> u64 {
    DSP_FRAMES_PROCESSED.load(Ordering::Relaxed)
}

/// Real-time ARM64 Shakaz 510k audio DSP pipeline (ported from shakaz/discord_voice.node):
/// - Mirrors Patch #1 (0x2b2740 RET) & Patch #2 (0x3a0200 mov rax,1; ret): optional raw limiter/AGC bypass
/// - Mirrors Patches #5 & #6 (0x8d58b4 & 0x8d5a90): Shakaz float32 capture-gain boost curve
/// - Keeps 80 Hz HPF + Krisp soft-knee noise gate when Krisp is enabled
pub fn process_pcm_in_place(
    samples: &mut [f32],
    sample_rate: f32,
    krisp_enabled: bool,
    noise_gate_db: f32,
    input_gain: f32,
) -> f32 {
    if samples.is_empty() {
        return -80.0;
    }

    let sr = if sample_rate.is_finite() && sample_rate >= 8000.0 {
        sample_rate
    } else {
        48000.0
    };

    // Shakaz capture-gain range: 0.1x .. 10.0x (matches Shakaz float32 capture boost)
    let gain = input_gain.clamp(0.1, 10.0);
    let gate_threshold_linear = 10.0_f32.powf(noise_gate_db.clamp(-80.0, 0.0) / 20.0);

    // 80 Hz high-pass coefficient
    let rc = 1.0 / (2.0 * PI * 80.0);
    let dt = 1.0 / sr;
    let alpha_hpf = rc / (rc + dt);

    // Attack / release smoothing for noise gate envelope
    let attack = 1.0 - (-1.0 / (0.005 * sr)).exp();
    let release = 1.0 - (-1.0 / (0.060 * sr)).exp();

    let mut state = HPF_STATE.lock().unwrap_or_else(|e| e.into_inner());
    let mut sum_sq: f64 = 0.0;

    for sample in samples.iter_mut() {
        let mut x = if sample.is_finite() { *sample } else { 0.0 };

        if krisp_enabled {
            let y = alpha_hpf * (state.prev_out + x - state.prev_in);
            state.prev_in = x;
            state.prev_out = y;
            x = y;

            let abs_x = x.abs();
            let coeff = if abs_x > state.envelope { attack } else { release };
            state.envelope += coeff * (abs_x - state.envelope);

            if state.envelope < gate_threshold_linear {
                let ratio = (state.envelope / gate_threshold_linear.max(1e-6)).clamp(0.0, 1.0);
                x *= ratio * ratio;
            }
        }

        // Shakaz float32 SIMD-friendly capture boost:
        // - 0.1x..1.05x: pure transparent linear passthrough (Patch #1 internal limiter bypass)
        // - 1.05x..3.2x: punchy Shakaz saturation curve (preserves transients & vocal presence)
        // - >3.2x: aggressive Shakaz hard-ceiling drive (mirrors 0x8d58b4/0x8d5a90 boost)
        let boosted = x * gain;
        let amplified = if gain <= 1.05 {
            boosted.clamp(-0.998, 0.998)
        } else if gain <= 3.2 {
            let k = 1.0 + (gain - 1.0) * 0.35;
            (boosted * k / (1.0 + (boosted * (k - 1.0)).abs())).clamp(-0.996, 0.996)
        } else {
            boosted.clamp(-0.996, 0.996)
        };

        *sample = amplified;
        sum_sq += (amplified as f64) * (amplified as f64);
    }

    DSP_FRAMES_PROCESSED.fetch_add(samples.len() as u64, Ordering::Relaxed);

    let rms = (sum_sq / (samples.len() as f64)).sqrt() as f32;
    let db = 20.0 * rms.max(1e-6).log10();
    db.clamp(-80.0, 0.0)
}
