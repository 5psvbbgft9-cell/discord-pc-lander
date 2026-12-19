use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// v10.7 PURE NATIVE SINGLE-COORDINATE-SPACE SCALE ARCHITECTURE:
// 1) Never set WKWebView.pageZoom < 1.0 (which shrinks Discord into the top-left corner on iOS).
// 2) Never apply CSS `transform: scale(...)` to #app-mount (which splits Discord's ResizeObserver
//    voice-channel stage in half, creates a mid-screen gray void, and clips the top-right X button).
// Instead, use ONLY pure UIKit bounds + CGAffineTransform(scale) with a VRAM-safe floor (~20 MB max)
// for zoom <= 100% (css_zoom is ALWAYS 1.0), and native pageZoom (1.0..5.0) for zooming in.
pub const WK_MIN_NATIVE_SCALE: f64 = 0.45;
pub const MAX_VIRTUAL_AREA_PT2: f64 = 1_450_000.0;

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

/// Computes exact zoom metrics across the full 1%..500% range using a single native coordinate space.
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
        // Auto crisp PC monitor scale (fits 100% edge-to-edge without VRAM spikes or CSS transforms)
        0 => {
            let target = if is_landscape { 1360.0 } else { 820.0 };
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

    let requested_zoom = if raw_zoom.is_finite() {
        raw_zoom.clamp(MIN_ZOOM, MAX_ZOOM)
    } else {
        1.0
    };

    let (zoom, page_zoom, css_zoom, allow_scroll) = if requested_zoom > 1.001 {
        let z = requested_zoom.clamp(1.0, MAX_ZOOM);
        (z, z, 1.0, true)
    } else {
        let area_min_scale = ((safe_width * safe_height) / MAX_VIRTUAL_AREA_PT2).sqrt();
        let min_native = WK_MIN_NATIVE_SCALE.max(area_min_scale).min(1.0);
        let native_scale = requested_zoom.clamp(min_native, 1.0);
        (native_scale, native_scale, 1.0, false)
    };

    let effective_width = (safe_width / zoom).round().clamp(64.0, 40000.0) as i32;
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
    fn zoom_between_floor_and_100_uses_pure_native_scale_only() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.75);
        assert!((res.zoom - 0.75).abs() < 1e-9);
        assert!((res.page_zoom - 0.75).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 75);

        let floor_res = compute_zoom(852.0, 393.0, true, 3, 0.50);
        assert!((floor_res.page_zoom - 0.50).abs() < 1e-9);
        assert!((floor_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!floor_res.allow_scroll);
    }

    #[test]
    fn extreme_zoom_out_clamps_to_vram_safe_native_floor_with_no_css_transform() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.10);
        let expected_floor = ((852.0_f64 * 393.0_f64) / MAX_VIRTUAL_AREA_PT2).sqrt().max(WK_MIN_NATIVE_SCALE);
        assert!((res.zoom - expected_floor).abs() < 1e-9);
        assert!((res.page_zoom - expected_floor).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
    }

    #[test]
    fn zoom_above_100_percent_enables_scroll_and_page_zoom() {
        let res = compute_zoom(393.0, 852.0, false, 3, 2.5);
        assert!((res.zoom - 2.5).abs() < 1e-9);
        assert!((res.page_zoom - 2.5).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(res.allow_scroll);
        assert_eq!(res.percent, 250);

        let max_res = compute_zoom(393.0, 852.0, false, 3, 9.0);
        assert!((max_res.zoom - 5.0).abs() < 1e-9);
        assert!((max_res.page_zoom - 5.0).abs() < 1e-9);
        assert!((max_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(max_res.allow_scroll);
        assert_eq!(max_res.percent, 500);
    }

    #[test]
    fn auto_and_invalid_inputs_stay_safe_and_css_free() {
        let auto_landscape = compute_zoom(852.0, 393.0, true, 0, 1.0);
        assert!((auto_landscape.css_zoom - 1.0).abs() < 1e-9);
        assert!(auto_landscape.page_zoom > 0.60 && auto_landscape.page_zoom < 0.65);
        assert!(!auto_landscape.allow_scroll);

        let auto_portrait = compute_zoom(393.0, 852.0, false, 0, 1.0);
        assert!((auto_portrait.css_zoom - 1.0).abs() < 1e-9);
        assert!(auto_portrait.page_zoom >= WK_MIN_NATIVE_SCALE);
        assert!(!auto_portrait.allow_scroll);

        let nan_res = compute_zoom(f64::NAN, 852.0, false, 3, f64::NAN);
        assert!((nan_res.zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.page_zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!nan_res.allow_scroll);
    }
}
