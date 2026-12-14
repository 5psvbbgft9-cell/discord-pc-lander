use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// For zoom <= 1.0, page_zoom represents the UIKit CGAffineTransform scale (>= 0.40 to keep
// Retina backing-store VRAM compact and prevent iOS Jetsam reloads) while delegating ultra-wide
// zooms (<40%) to CSS zoom. For zoom > 1.0, native WKWebView.pageZoom scales up to 500% with scroll.
const WK_MIN_NATIVE_SCALE: f64 = 0.40;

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
        (zoom, 1.0, true)
    } else if zoom < WK_MIN_NATIVE_SCALE {
        (
            WK_MIN_NATIVE_SCALE,
            (zoom / WK_MIN_NATIVE_SCALE).clamp(0.025, 1.0),
            false,
        )
    } else {
        (zoom, 1.0, false)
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
