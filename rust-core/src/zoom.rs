use serde::Serialize;

pub const MIN_ZOOM: f64 = 0.01; // 1%
pub const MAX_ZOOM: f64 = 5.00; // 500%
// Use native WKWebView.pageZoom (0.25..5.0) on a 1:1 screen-sized WebView frame to cut Retina GPU
// VRAM by ~5x-6x (stopping iOS Jetsam reloads) while delegating ultra-wide zooms (<25%) to CSS zoom.
const WK_MIN_PAGE_ZOOM: f64 = 0.25;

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

    // Keep native UIKit virtual canvas scale >= 0.45 so iOS Retina backing-store textures stay compact
    // and never trigger Jetsam OOM kills; below 45% combine native 0.45 scale with lightweight CSS zoom.
    let (page_zoom, css_zoom) = if zoom < WK_MIN_PAGE_ZOOM {
        (WK_MIN_PAGE_ZOOM, (zoom / WK_MIN_PAGE_ZOOM).clamp(0.02, 1.0))
    } else {
        (zoom, 1.0)
    };

    let effective_width = (safe_width / zoom).round().clamp(64.0, 40000.0) as i32;
    let percent = (zoom * 100.0).round().clamp(1.0, 500.0) as i32;
    let allow_scroll = zoom > 1.02;

    ZoomComputation {
        zoom,
        page_zoom,
        css_zoom,
        effective_width,
        percent,
        allow_scroll,
    }
}
