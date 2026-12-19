use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// v10.11 ZERO-POPUP-BUG PURE UIKIT BOUNDS UP TO 4K (3840x2160):
// 1) Never set WKWebView.pageZoom < 1.0 (shrinks Discord into top-left corner on iOS).
// 2) Never apply CSS `transform: scale(...)` to #app-mount (breaks ResizeObserver voice stage).
// 3) Never apply CSS `html { zoom }` (breaks position:fixed profile popouts, dropdowns & Settings modal!).
// 4) Pure UIKit `webView.bounds = (bw, bh)` + `CGAffineTransform(scaleX, scaleY)` supports true
//    1080p, 2K (2560px), 3K (3200px) and 4K (3840px) preserving exact Ancho/Largo aspect ratio!
pub const WK_MIN_NATIVE_SCALE: f64 = 0.15;
pub const MAX_VIRTUAL_AREA_PT2: f64 = 7_000_000.0;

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

/// Computes exact zoom metrics across the full 1%..500% range with pure UIKit scaling (css_zoom = 1.0 always).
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
        let native_scale = zoom.clamp(min_native, 1.0);
        // Always 1.0: never inject CSS `html { zoom }` (breaks Discord fixed popups & Settings).
        (native_scale, 1.0, false)
    };

    let effective_width = (safe_width / page_zoom).round().clamp(64.0, 3840.0) as i32;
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
    fn zoom_within_4k_cap_uses_pure_native_scale_only() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.25);
        assert!((res.zoom - 0.25).abs() < 1e-9);
        assert!((res.page_zoom - 0.25).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 25);
        assert_eq!(res.effective_width, 3408);
    }

    #[test]
    fn zoom_below_vram_floor_clamps_without_css_zoom() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.10);
        let expected_native = ((852.0_f64 * 393.0_f64) / MAX_VIRTUAL_AREA_PT2).sqrt().max(WK_MIN_NATIVE_SCALE);
        assert!((res.zoom - 0.10).abs() < 1e-9);
        assert!((res.page_zoom - expected_native).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 10);

        let min_res = compute_zoom(852.0, 393.0, true, 3, 0.01);
        assert_eq!(min_res.percent, 1);
        assert!((min_res.page_zoom - expected_native).abs() < 1e-9);
        assert!((min_res.css_zoom - 1.0).abs() < 1e-9);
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
        assert!(auto_landscape.page_zoom >= 0.60);
        assert!((auto_landscape.css_zoom - 1.0).abs() < 1e-9);
        assert!(!auto_landscape.allow_scroll);

        let nan_res = compute_zoom(f64::NAN, 852.0, false, 3, f64::NAN);
        assert!((nan_res.zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.page_zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!nan_res.allow_scroll);
    }
}
