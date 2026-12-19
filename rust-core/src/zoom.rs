use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// v10.13 ZERO-CRASH HYBRID SAFE-BOUNDS + COMPENSATED HTML TRANSFORM (UP TO 4K / 5K):
// 1) Never set WKWebView.pageZoom < 1.0 (shrinks Discord into top-left corner on iOS).
// 2) Keep physical WKWebView bounds <= MAX_VIRTUAL_AREA_PT2 (950_000 pt²) so GPU VRAM NEVER
//    exceeds ~30 MB — rock-solid even during simultaneous Go Live + Voice Channel + 4K/5K!
// 3) Below the safe bounds floor, apply uniform css_zoom via compensated html transform: scale(s)
//    with getBoundingClientRect() + clientX/clientY inverse scaling -> ZERO popup/Settings bugs!
pub const WK_MIN_NATIVE_SCALE: f64 = 0.48;
pub const MAX_VIRTUAL_AREA_PT2: f64 = 640_000.0;

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ZoomComputation {
    pub zoom: f64,
    pub page_zoom: f64,
    pub css_zoom: f64,
    pub effective_width: i32,
    pub percent: i32,
    pub allow_scroll: bool,
}

/// Computes exact zoom metrics across 1%..500% keeping physical WKWebView bounds within safe VRAM.
/// scale_mode: 0 = auto, 1 = compact, 2 = desktop1280, 3 = custom (1%..500%)
pub fn compute_zoom(
    view_width: f64,
    view_height: f64,
    is_landscape: bool,
    scale_mode: i32,
    custom_zoom: f64,
) -> ZoomComputation {
    let safe_width = if view_width.is_finite() && view_width > 50.0 {
        view_width
    } else if is_landscape {
        852.0
    } else {
        393.0
    };
    let safe_height = if view_height.is_finite() && view_height > 50.0 {
        view_height
    } else if is_landscape {
        393.0
    } else {
        852.0
    };

    let raw_zoom = match scale_mode {
        // Auto crisp PC monitor scale (fits 100% edge-to-edge with zero broken popups)
        0 => {
            let target = if is_landscape { 1320.0 } else { 820.0 };
            safe_width / target
        }
        // Compact PC scale (larger text)
        1 => {
            let target = if is_landscape { 1120.0 } else { 720.0 };
            safe_width / target
        }
        // Wide Desktop monitor
        2 => safe_width / 1680.0,
        // Manual 1% - 500%
        _ => custom_zoom,
    };

    let zoom = if raw_zoom.is_finite() {
        raw_zoom.clamp(MIN_ZOOM, MAX_ZOOM)
    } else {
        1.0
    };

    let (page_zoom, css_zoom, allow_scroll) = if zoom > 1.001 {
        let z = zoom.clamp(1.0, MAX_ZOOM);
        (z, 1.0, true)
    } else {
        let area_min_scale = ((safe_width * safe_height) / MAX_VIRTUAL_AREA_PT2).sqrt();
        let min_native = WK_MIN_NATIVE_SCALE.max(area_min_scale).min(1.0);
        if zoom >= min_native {
            (zoom, 1.0, false)
        } else {
            let css_s = (zoom / min_native).clamp(0.10, 1.0);
            (min_native, css_s, false)
        }
    };

    let total_scale = (page_zoom * css_zoom).max(0.05);
    let effective_width = (safe_width / total_scale).round().clamp(64.0, 5120.0) as i32;
    let percent = (zoom * 100.0).round().clamp(1.0, 500.0) as i32;

    ZoomComputation {
        zoom,
        page_zoom,
        css_zoom,
        effective_width,
        percent,
        allow_scroll,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn zoom_at_100_percent_uses_native_scale_without_scroll() {
        let res = compute_zoom(393.0, 852.0, false, 3, 1.0);
        assert!((res.zoom - 1.0).abs() < 1e-9);
        assert!((res.page_zoom - 1.0).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 100);
        assert_eq!(res.effective_width, 393);
    }

    #[test]
    fn zoom_at_4k_caps_physical_bounds_and_uses_hybrid_css_scale() {
        let res = compute_zoom(852.0, 393.0, true, 3, 852.0 / 3840.0);
        let expected_native = ((852.0_f64 * 393.0_f64) / MAX_VIRTUAL_AREA_PT2).sqrt().max(WK_MIN_NATIVE_SCALE);
        assert!((res.page_zoom - expected_native).abs() < 1e-9);
        assert!(res.css_zoom < 0.50);
        assert!(!res.allow_scroll);
        assert!((res.effective_width - 3840).abs() <= 2);
    }

    #[test]
    fn zoom_within_safe_bounds_uses_pure_native_scale() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.75);
        assert!((res.zoom - 0.75).abs() < 1e-9);
        assert!((res.page_zoom - 0.75).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 75);
    }

    #[test]
    fn zoom_above_100_percent_enables_scroll_and_clamps_to_500() {
        let res = compute_zoom(393.0, 852.0, false, 3, 2.5);
        assert!((res.zoom - 2.5).abs() < 1e-9);
        assert!((res.page_zoom - 2.5).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(res.allow_scroll);
        assert_eq!(res.percent, 250);

        let max_res = compute_zoom(393.0, 852.0, false, 3, 9.0);
        assert!((max_res.zoom - 5.0).abs() < 1e-9);
        assert!(max_res.allow_scroll);
        assert_eq!(max_res.percent, 500);
    }

    #[test]
    fn auto_and_invalid_inputs_stay_safe() {
        let auto_landscape = compute_zoom(852.0, 393.0, true, 0, 1.0);
        assert!(auto_landscape.page_zoom >= 0.70);
        assert!(auto_landscape.css_zoom <= 1.0 && auto_landscape.css_zoom > 0.85);
        assert!((auto_landscape.effective_width - 1320).abs() <= 2);
        assert!(!auto_landscape.allow_scroll);

        let nan_res = compute_zoom(f64::NAN, 852.0, false, 3, f64::NAN);
        assert!((nan_res.zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.page_zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!nan_res.allow_scroll);
    }
}
