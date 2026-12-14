/// Minimum dBFS floor returned by the DSP meter.
pub const MIN_DB: f32 = -80.0;
/// Maximum dBFS ceiling returned by the DSP meter.
pub const MAX_DB: f32 = 0.0;

/// Computes fast SIMD-friendly RMS level in dBFS (`-80.0..=0.0`) after applying linear `gain`,
/// and evaluates the noise gate (`db >= gate_db`).
pub fn process_audio_rms_db(samples: &[f32], gain: f32, gate_db: f32) -> (f32, bool) {
    if samples.is_empty() {
        return (MIN_DB, false);
    }

    let safe_gain = if gain.is_finite() && gain > 0.0 {
        gain as f64
    } else {
        0.0
    };

    if safe_gain == 0.0 {
        let gate_open = MIN_DB >= gate_db;
        return (MIN_DB, gate_open);
    }

    // 4-lane accumulator encourages LLVM auto-vectorization (NEON on aarch64-apple-ios / SSE-AVX on x86_64).
    let mut acc = [0.0f64; 4];
    let chunks = samples.chunks_exact(4);
    let remainder = chunks.remainder();

    for chunk in chunks {
        let s0 = if chunk[0].is_finite() {
            chunk[0] as f64
        } else {
            0.0
        };
        let s1 = if chunk[1].is_finite() {
            chunk[1] as f64
        } else {
            0.0
        };
        let s2 = if chunk[2].is_finite() {
            chunk[2] as f64
        } else {
            0.0
        };
        let s3 = if chunk[3].is_finite() {
            chunk[3] as f64
        } else {
            0.0
        };

        acc[0] += s0 * s0;
        acc[1] += s1 * s1;
        acc[2] += s2 * s2;
        acc[3] += s3 * s3;
    }

    let mut sum_sq = acc[0] + acc[1] + acc[2] + acc[3];
    for &sample in remainder {
        if sample.is_finite() {
            let s = sample as f64;
            sum_sq += s * s;
        }
    }

    let mean_sq = sum_sq / (samples.len() as f64);
    let rms = mean_sq.sqrt() * safe_gain;

    let db = if rms <= 1e-4 {
        MIN_DB
    } else {
        (20.0 * rms.log10() as f32).clamp(MIN_DB, MAX_DB)
    };

    let safe_gate = if gate_db.is_finite() { gate_db } else { -45.0 };
    let gate_open = db >= safe_gate;
    (db, gate_open)
}
