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

/// Real-time pure-Rust audio DSP pipeline:
/// 1) 80 Hz first-order high-pass filter (removes iPhone handling rumble & wind)
/// 2) Smooth envelope follower + Krisp soft-knee noise gate in dBFS
/// 3) Clean makeup gain with soft tanh limiter (prevents clipping)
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
        let mut x = *sample;
        if krisp_enabled {
            let y = alpha_hpf * (state.prev_out + x - state.prev_in);
            state.prev_in = x;
            state.prev_out = y;
            x = y;

            let abs_x = x.abs();
            let coeff = if abs_x > state.envelope { attack } else { release };
            state.envelope += coeff * (abs_x - state.envelope);

            // Soft-knee attenuation below gate threshold
            if state.envelope < gate_threshold_linear {
                let ratio = (state.envelope / gate_threshold_linear.max(1e-6)).clamp(0.0, 1.0);
                let atten = ratio * ratio;
                x *= atten;
            }
        }

        // Apply x10b gain with smooth saturation (or loud hard-clip overdrive above 4.0x)
        let boosted = x * gain;
        let amplified = if gain > 4.0 {
            boosted.clamp(-0.995, 0.995)
        } else {
            boosted.tanh()
        };
        *sample = amplified;
        sum_sq += (amplified as f64) * (amplified as f64);
    }

    DSP_FRAMES_PROCESSED.fetch_add(samples.len() as u64, Ordering::Relaxed);

    let rms = (sum_sq / (samples.len() as f64)).sqrt() as f32;
    let db = 20.0 * rms.max(1e-6).log10();
    db.clamp(-80.0, 0.0)
}
