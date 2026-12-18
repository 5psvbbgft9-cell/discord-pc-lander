use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// v10.6 EDGE-TO-EDGE + ANTI-JETSAM HYBRID SCALE ARCHITECTURE:
// Never set WKWebView.pageZoom < 1.0 (which shrinks Discord into the top-left corner on iOS).
// Instead, cap native bounds/CGAffineTransform scale at WK_MIN_NATIVE_SCALE = 0.55 (keeping
// WebView GPU backing store strictly <= ~18 MB VRAM) and delegate any further zoom-out (< 55%)
// to edge-to-edge #app-mount CSS transform scaling. For zoom > 100%, use native pageZoom (1.0..5.0).
pub const WK_MIN_NATIVE_SCALE: f64 = 0.55;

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

/// Computes exact zoom metrics across the full 1%..500% range.
/// scale_mode: 0 = auto, 1 = compact, 2 = desktop1280, 3 = custom (1%..500%)
pub fn compute_zoom(
    view_width: f64,
    _view_height: f64,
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

    let raw_zoom = match scale_mode {
        // Auto high-res PC monitor scale
        0 => {
            let target = if is_landscape { 1600.0 } else { 1040.0 };
            safe_width / target
        }
        // Compact PC scale (larger text)
        1 => {
            let target = if is_landscape { 1280.0 } else { 820.0 };
            safe_width / target
        }
        // Fixed 1920px Full HD monitor
        2 => safe_width / 1920.0,
        // Manual 1% - 500%
        _ => custom_zoom,
    };

    let zoom = if raw_zoom.is_finite() {
        raw_zoom.clamp(MIN_ZOOM, MAX_ZOOM)
    } else {
        1.0
    };

    let (page_zoom, css_zoom, allow_scroll) = if zoom > 1.001 {
        (zoom.clamp(1.0, MAX_ZOOM), 1.0, true)
    } else {
        let native_scale = zoom.clamp(WK_MIN_NATIVE_SCALE, 1.0);
        let remaining_css = if zoom < WK_MIN_NATIVE_SCALE {
            (zoom / WK_MIN_NATIVE_SCALE).clamp(0.02, 1.0)
        } else {
            1.0
        };
        (native_scale, remaining_css, false)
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
    fn zoom_between_55_and_100_uses_native_scale_only() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.75);
        assert!((res.zoom - 0.75).abs() < 1e-9);
        assert!((res.page_zoom - 0.75).abs() < 1e-9);
        assert!((res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!res.allow_scroll);
        assert_eq!(res.percent, 75);

        let floor_res = compute_zoom(852.0, 393.0, true, 3, 0.55);
        assert!((floor_res.page_zoom - WK_MIN_NATIVE_SCALE).abs() < 1e-9);
        assert!((floor_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!floor_res.allow_scroll);
    }

    #[test]
    fn zoom_below_55_percent_caps_native_scale_and_splits_css_zoom() {
        let res = compute_zoom(852.0, 393.0, true, 3, 0.275);
        assert!((res.zoom - 0.275).abs() < 1e-9);
        assert!((res.page_zoom - WK_MIN_NATIVE_SCALE).abs() < 1e-9);
        assert!((res.css_zoom - 0.5).abs() < 1e-9);
        assert!(!res.allow_scroll);

        // Extreme minimum 1% clamps css_zoom to 0.02
        let min_res = compute_zoom(393.0, 852.0, false, 3, 0.01);
        assert!((min_res.zoom - 0.01).abs() < 1e-9);
        assert!((min_res.page_zoom - WK_MIN_NATIVE_SCALE).abs() < 1e-9);
        assert!((min_res.css_zoom - 0.02).abs() < 1e-9);
        assert!(!min_res.allow_scroll);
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
    fn auto_and_invalid_inputs_stay_safe() {
        let auto_landscape = compute_zoom(852.0, 393.0, true, 0, 1.0);
        assert!((auto_landscape.page_zoom - WK_MIN_NATIVE_SCALE).abs() < 1e-9);
        assert!(auto_landscape.css_zoom < 1.0 && auto_landscape.css_zoom > 0.9);
        assert!(!auto_landscape.allow_scroll);

        let nan_res = compute_zoom(f64::NAN, 852.0, false, 3, f64::NAN);
        assert!((nan_res.zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.page_zoom - 1.0).abs() < 1e-9);
        assert!((nan_res.css_zoom - 1.0).abs() < 1e-9);
        assert!(!nan_res.allow_scroll);
    }
}
