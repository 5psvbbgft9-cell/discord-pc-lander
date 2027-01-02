import Combine
import Foundation
import ObjectiveC
import SafariServices
import SwiftUI
import UIKit
import WebKit

// MARK: - OS-Level Shake Fallback (Unblockable Controls Opener)

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        super.motionEnded(motion, with: event)
        if motion == .motionShake {
            NotificationCenter.default.post(name: .discordDeviceDidShake, object: nil)
        }
    }
}

// MARK: - DesktopWebController

@MainActor
final class DesktopWebController: ObservableObject {
    @Published var isLoading: Bool = true
    @Published var loadError: String? = nil
    @Published var currentZoom: Double = 0.65
    @Published var currentZoomHeight: Double = 0.65
    @Published var effectiveDesktopWidth: Int = 1320
    @Published var effectiveDesktopHeight: Int = 610
    var activeURLString: String = DiscordPreferences.shared.releaseChannel.appURL.absoluteString
    @Published var popupWebView: WKWebView? = nil
    @Published var isScreenSharing: Bool = false
    @Published var isScreenCaptured: Bool = UIScreen.main.isCaptured
    @Published var isKeyboardVisible: Bool = false
    private(set) var isDualDCBackground: Bool = false

    var isStreamStealthActive: Bool {
        DiscordPreferences.shared.streamProofMode && (
            isScreenSharing ||
            isScreenCaptured ||
            DiscordClipsModule.shared.isRecording
        )
    }

    fileprivate weak var containerView: DesktopContainerView?
    fileprivate var pendingDeepLinkURL: URL?
    private var zoomCommitDebounceTask: Task<Void, Never>?

    func dismissKeyboard() {
        isKeyboardVisible = false
        containerView?.webView.evaluateJavaScript(
            "try{if(document.activeElement&&document.activeElement.blur)document.activeElement.blur();}catch(_){}",
            completionHandler: nil
        )
        containerView?.endEditing(true)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    func reload() {
        loadError = nil
        isLoading = true
        guard let webView = containerView?.webView else { return }
        if webView.url == nil {
            loadCurrentChannel()
        } else {
            webView.reload()
        }
    }

    func loadCurrentChannel() {
        loadError = nil
        isLoading = true
        let targetURL = DiscordPreferences.shared.releaseChannel.appURL
        activeURLString = targetURL.absoluteString
        guard let webView = containerView?.webView else { return }
        var request = URLRequest(url: targetURL)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
    }

    func clearCacheAndReload() {
        let dataTypes: Set<String> = [
            WKWebsiteDataTypeDiskCache,
            WKWebsiteDataTypeMemoryCache,
            WKWebsiteDataTypeFetchCache
        ]
        WKWebsiteDataStore.default().removeData(ofTypes: dataTypes, modifiedSince: .distantPast) { [weak self] in
            Task { @MainActor in
                self?.reload()
            }
        }
    }

    func applyZoom() {
        zoomCommitDebounceTask?.cancel()
        zoomCommitDebounceTask = nil
        containerView?.clearZoomPreview()
        let prefs = DiscordPreferences.shared
        containerView?.syncZoomProperties(
            scaleMode: prefs.scaleMode,
            customZoom: prefs.customZoom,
            customZoomHeight: prefs.customZoomHeight
        )
        containerView?.applyLayoutAndZoom(force: true)
    }

    /// 60 FPS zero-reflow GPU preview while dragging width/height zoom sliders (1%–500%).
    func previewZoomLive(_ targetZoom: Double) {
        let clamped = min(max(targetZoom, 0.01), 5.00)
        let prefs = DiscordPreferences.shared
        let nextH = prefs.lockZoomAspect ? clamped : currentZoomHeight
        previewZoomLive(widthZoom: clamped, heightZoom: nextH)
    }

    func previewZoomLive(widthZoom: Double, heightZoom: Double) {
        let clampedW = min(max(widthZoom, 0.01), 5.00)
        let clampedH = min(max(heightZoom, 0.01), 5.00)
        zoomCommitDebounceTask?.cancel()
        zoomCommitDebounceTask = nil
        currentZoom = clampedW
        currentZoomHeight = clampedH
        if let container = containerView, container.bounds.width > 50, container.bounds.height > 50 {
            effectiveDesktopWidth = max(64, Int(round(Double(container.bounds.width) / clampedW)))
            effectiveDesktopHeight = max(64, Int(round(Double(container.bounds.height) / clampedH)))
            container.previewZoomTransform(targetWidthZoom: clampedW, targetHeightZoom: clampedH)
        }
    }

    /// Commits a single crisp zoom + safe-area pass after slider release.
    func commitZoom(_ targetZoom: Double) {
        let clamped = min(max(targetZoom, 0.01), 5.00)
        let prefs = DiscordPreferences.shared
        let nextH = prefs.lockZoomAspect ? clamped : currentZoomHeight
        commitZoom(widthZoom: clamped, heightZoom: nextH)
    }

    func commitZoom(widthZoom: Double, heightZoom: Double) {
        let clampedW = min(max(widthZoom, 0.01), 5.00)
        let clampedH = min(max(heightZoom, 0.01), 5.00)
        zoomCommitDebounceTask?.cancel()
        zoomCommitDebounceTask = nil
        let prefs = DiscordPreferences.shared
        if prefs.scaleMode != .custom {
            prefs.scaleMode = .custom
        }
        prefs.customZoom = clampedW
        prefs.customZoomHeight = clampedH
        containerView?.commitZoomNow(targetWidthZoom: clampedW, targetHeightZoom: clampedH)
    }

    /// Smooth instant GPU step + 160ms debounced crisp commit for rapid -5%/+5% taps.
    func adjustZoomSmooth(delta: Double) {
        let nextW = min(max(currentZoom + delta, 0.01), 5.00)
        let prefs = DiscordPreferences.shared
        let nextH = prefs.lockZoomAspect ? nextW : currentZoomHeight
        previewZoomLive(widthZoom: nextW, heightZoom: nextH)
        zoomCommitDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            self?.commitZoom(widthZoom: nextW, heightZoom: nextH)
        }
    }

    func adjustZoomHeightSmooth(delta: Double) {
        let nextH = min(max(currentZoomHeight + delta, 0.01), 5.00)
        let prefs = DiscordPreferences.shared
        let nextW = prefs.lockZoomAspect ? nextH : currentZoom
        previewZoomLive(widthZoom: nextW, heightZoom: nextH)
        zoomCommitDebounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return }
            self?.commitZoom(widthZoom: nextW, heightZoom: nextH)
        }
    }

    /// Sets uniform zoom so the virtual PC monitor width equals `targetPixels` (e.g., 1280, 1920, 2560, 3200, 3840, 5120).
    func setTargetVirtualResolution(widthPixels: Double) {
        let safeTarget = max(320.0, min(widthPixels, 5120.0))
        let screenW: Double
        if let container = containerView, container.bounds.width > 50 {
            screenW = Double(container.effectiveStageWidth())
        } else {
            let bounds = UIScreen.main.bounds
            screenW = Double(max(bounds.width, 320))
        }
        let targetZoom = min(max(screenW / safeTarget, 0.01), 5.00)
        commitZoom(widthZoom: targetZoom, heightZoom: targetZoom)
    }

    /// 1-tap Ultrawide Curved Monitor (21:9) preset — wide panoramic PC viewport with zero CSS zoom bugs.
    func applyCurvedMonitorPreset() {
        let prefs = DiscordPreferences.shared
        prefs.lockZoomAspect = false
        let isLandscape: Bool
        if let container = containerView, container.bounds.width > 50, container.bounds.height > 50 {
            isLandscape = container.bounds.width > container.bounds.height
        } else {
            let b = UIScreen.main.bounds
            isLandscape = b.width > b.height
        }
        if isLandscape {
            // ~2130 × 525 pt ultrawide curved-monitor panoramic desktop (crisp & full edge-to-edge)
            commitZoom(widthZoom: 0.40, heightZoom: 0.75)
        } else {
            // Wide panoramic desktop even in portrait (~1228 × 852 pt)
            commitZoom(widthZoom: 0.32, heightZoom: 1.00)
        }
    }

    func sendShortcut(key: String, ctrl: Bool = false, shift: Bool = false, alt: Bool = false) {
        let js = DesktopIdentityScripts.dispatchShortcutJS(
            key: key,
            ctrl: ctrl,
            shift: shift,
            alt: alt
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushRPCUpdate() {
        let js = DiscordRPCModule.shared.buildPresenceUpdateJS(preferences: DiscordPreferences.shared)
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushVoiceX10Update() {
        let js = DesktopIdentityScripts.updateVoiceX10JS(
            configJSON: DiscordPreferences.shared.voiceX10ConfigJSON()
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushKrispUpdate() {
        let prefs = DiscordPreferences.shared
        let en = prefs.krispEnabled ? "true" : "false"
        let gate = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), prefs.krispNoiseGateDB)
        let js = "if(window.__landerUpdateKrisp){window.__landerUpdateKrisp({enabled:\(en),noiseGateDB:\(gate)});}"
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushHookStreamModeUpdate() {
        let js = DesktopIdentityScripts.setHookStreamHiddenJS(hidden: true)
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
        containerView?.applyKeyboardStealthState()
    }

    func pushHookVisibilityUpdate() {
        let js = DesktopIdentityScripts.setHookUserVisibleJS(visible: false)
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushDesktopTitlebarUpdate() {
        let visible = DiscordPreferences.shared.showDesktopTitlebar ? "true" : "false"
        let js = "if(window.__landerSetShowWinControls){window.__landerSetShowWinControls(\(visible));}"
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushDiscordThemeUpdate() {
        let prefs = DiscordPreferences.shared
        let enabled = prefs.bgDisplayMode != .off
        if let webView = containerView?.webView {
            let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
            // v12.38: Opaque Metal backing when custom bg is OFF -> skips full-screen alpha blend of occluded layers!
            webView.isOpaque = !enabled
            webView.backgroundColor = enabled ? .clear : discordDark
            webView.scrollView.backgroundColor = enabled ? .clear : discordDark
            containerView?.refreshPillarboxAppearance()
        }
        let js = DesktopIdentityScripts.updateDiscordThemeJS(
            enabled: enabled,
            isBannerMode: prefs.bgDisplayMode == .banner,
            bannerHeight: prefs.bgBannerHeight,
            panelOpacity: prefs.bgPanelOpacity,
            cardOpacity: prefs.bgCardOpacity,
            baseHex: prefs.bgBaseHex,
            accentHex: prefs.bgAccentHex,
            borderHex: prefs.bgBorderHex,
            glassBorderOpacity: prefs.bgBorderOpacity
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func forwardStealthHookMessage(_ jsonPayload: String, completion: (@MainActor () -> Void)? = nil) {
        guard let webView = containerView?.webView else {
            completion?()
            return
        }
        let finish: (Result<Any, Error>) -> Void = { _ in
            guard let completion else { return }
            Task { @MainActor in
                completion()
            }
        }
        let isReset: Bool = autoreleasepool {
            guard let data = jsonPayload.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return false
            }
            return (obj["action"] as? String) == "resetParams"
        }
        if isReset {
            webView.callAsyncJavaScript(
                """
                try { localStorage.removeItem('yex_params_v1'); } catch (_) {}
                if (window.__landerHookBridge && window.__landerHookBridge.applyFromStealthUI) {
                    window.__landerHookBridge.applyFromStealthUI(payload);
                }
                """,
                arguments: ["payload": jsonPayload],
                in: nil,
                in: .page,
                completionHandler: finish
            )
            return
        }
        webView.callAsyncJavaScript(
            "if(window.__landerHookBridge&&window.__landerHookBridge.applyFromStealthUI){window.__landerHookBridge.applyFromStealthUI(payload);}",
            arguments: ["payload": jsonPayload],
            in: nil,
            in: .page,
            completionHandler: finish
        )
    }

    func pushAudioRouteUpdate(switchLiveMic: Bool = true) {
        let prefs = DiscordPreferences.shared
        let js = DesktopIdentityScripts.updateAudioRouteJS(
            inputRoute: prefs.audioInputRoute.rawValue,
            outputRoute: prefs.audioOutputRoute.rawValue,
            bluetoothConnected: DiscordVoiceModule.shared.isBluetoothConnected,
            switchLiveMic: switchLiveMic
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushInputVolumePercent(_ percent: Double) {
        let clamped = min(max(percent, 0.0), 200.0)
        let scalar = clamped / 100.0
        let js = String(
            format: "if(typeof window.__landerSetDiscordInputVol==='function'){window.__landerSetDiscordInputVol(%.4f);}",
            locale: Locale(identifier: "en_US_POSIX"),
            scalar
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func pushRemoteVoiceBoostUpdate() {
        let pct = DiscordPreferences.shared.remoteVoiceBoostPercent
        DiscordNativeVoiceEngine.shared.setRemoteGainPercent(pct)
        let js = DesktopIdentityScripts.updateRemoteVoiceBoostJS(
            percent: pct
        )
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func evaluateHookJS(_ script: String, completion: (@MainActor (Any?) -> Void)? = nil) {
        guard let webView = containerView?.webView else {
            completion?(nil)
            return
        }
        webView.evaluateJavaScript(script) { result, _ in
            guard let completion else { return }
            Task { @MainActor in
                completion(result)
            }
        }
    }

    func blurFocusedWebInput() {
        let js = "try{ if(document.activeElement && document.activeElement.blur) document.activeElement.blur(); }catch(_){}"
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Dual-DC: keeps DC #1 mic, DSP and WebRTC 100% alive while user views DC #2,
    /// pausing only non-essential visual/radar polling to save CPU/RAM on iPhone.
    func setDualDCBackgroundMode(_ isBackground: Bool) {
        isDualDCBackground = isBackground
        let flag = isBackground ? "true" : "false"
        let js = """
        try {
            window.__landerDualDCBg = \(flag);
            if (document.documentElement) {
                document.documentElement.classList.toggle('lander-dc1-bg', \(flag));
            }
            if (!\(flag) && typeof window.__landerFlushDC1BgRAF === 'function') {
                window.__landerFlushDC1BgRAF();
            }
            if (window.__landerDualDC && typeof window.__landerDualDC.setBackgroundMode === 'function') {
                window.__landerDualDC.setBackgroundMode(\(flag));
            }
            if (window.__landerSharedAudioCtx && window.__landerSharedAudioCtx.state === 'suspended') {
                window.__landerSharedAudioCtx.resume().catch(function(){});
            }
        } catch (_) {}
        """
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Dual-DC: mutes/unmutes ONLY DC #1's local remote <audio> playback so the user can listen
    /// cleanly through DC #2 (Clean Multi) with zero double-voice echo while DC #1 mic & hook stay live.
    func setDualDCRemoteMuted(_ muted: Bool) {
        DiscordNativeVoiceEngine.shared.setDualDCRemoteMuted(muted)
        let flag = muted ? "true" : "false"
        let js = """
        try {
            window.__landerDualDCRemoteMuted = \(flag);
            if (typeof window.__landerSetDualDCRemoteMuted === 'function') {
                window.__landerSetDualDCRemoteMuted(\(flag));
            } else if (window.__landerDualDC && typeof window.__landerDualDC.setRemotePlaybackMuted === 'function') {
                window.__landerDualDC.setRemotePlaybackMuted(\(flag));
            }
        } catch (_) {}
        """
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func dismissPopup() {
        if let popup = popupWebView {
            popup.stopLoading()
            popup.navigationDelegate = nil
            popup.uiDelegate = nil
        }
        popupWebView = nil
    }

    func openDeepLink(_ url: URL) {
        guard let resolvedURL = resolveDiscordDeepLink(url) else { return }
        guard let webView = containerView?.webView else {
            pendingDeepLinkURL = resolvedURL
            return
        }
        pendingDeepLinkURL = nil
        loadError = nil
        isLoading = true
        activeURLString = resolvedURL.absoluteString
        var request = URLRequest(url: resolvedURL)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
    }

    fileprivate func consumePendingDeepLinkIfNeeded() {
        guard let pending = pendingDeepLinkURL, let webView = containerView?.webView else { return }
        pendingDeepLinkURL = nil
        loadError = nil
        isLoading = true
        activeURLString = pending.absoluteString
        var request = URLRequest(url: pending)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
    }

    private func resolveDiscordDeepLink(_ url: URL) -> URL? {
        let channelBase = DiscordPreferences.shared.releaseChannel.appURL
        guard let baseHost = channelBase.host else { return channelBase }

        let scheme = (url.scheme ?? "").lowercased()
        if scheme == "discord" {
            // Examples:
            // discord://-/channels/123/456
            // discord://discord.com/channels/123/456
            // discord://channels/123/456
            // discord://invite/abcdef
            // discord://app
            var components = URLComponents()
            components.scheme = "https"
            components.host = baseHost

            let hostPart = (url.host ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let rawPath = url.path

            if hostPart.isEmpty
                || hostPart == "-"
                || hostPart.lowercased().hasSuffix("discord.com")
                || hostPart.lowercased().hasSuffix("discordapp.com") {
                components.path = rawPath.isEmpty ? "/app" : (rawPath.hasPrefix("/") ? rawPath : "/" + rawPath)
            } else {
                let normalizedPath = rawPath.hasPrefix("/") ? rawPath : (rawPath.isEmpty ? "" : "/" + rawPath)
                components.path = "/" + hostPart + normalizedPath
            }
            components.query = url.query
            components.fragment = url.fragment
            return components.url ?? channelBase
        }

        if scheme == "http" || scheme == "https", let host = url.host?.lowercased() {
            if host == "discord.gg" || host.hasSuffix(".discord.gg") {
                let code = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                guard !code.isEmpty else { return channelBase }
                var components = URLComponents()
                components.scheme = "https"
                components.host = baseHost
                components.path = "/invite/\(code)"
                return components.url ?? channelBase
            }

            if host == "discord.com"
                || host.hasSuffix(".discord.com")
                || host == "discordapp.com"
                || host.hasSuffix(".discordapp.com") {
                var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                components?.scheme = "https"
                components?.host = baseHost
                return components?.url ?? url
            }
        }

        return nil
    }
}

// MARK: - Weak WKScriptMessageHandler Wrapper

@MainActor
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: WKScriptMessageHandler?

    init(delegate: WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

@MainActor
private final class WeakScriptMessageReplyHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var delegate: WKScriptMessageHandlerWithReply?

    init(delegate: WKScriptMessageHandlerWithReply) {
        self.delegate = delegate
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard let delegate else {
            replyHandler(["ok": false, "eof": true], nil)
            return
        }
        delegate.userContentController(userContentController, didReceive: message, replyHandler: replyHandler)
    }
}

// MARK: - DesktopContainerView

private final class LanderNoAccessoryHelper: NSObject {
    @objc var inputAccessoryView: UIView? { nil }
}

/// WKWebView subclass that blocks iOS keyboard safeAreaInsets/contentInset injection,
/// removes WebKit's default < > ✓ inputAccessoryView bar, strips WebKit's internal keyboard
/// scroll/zoom observers, and locks zoomScale == 1.0 so opening or closing the keyboard NEVER
/// changes resolution, shifts, zooms, or clips the Discord PC viewport.
final class LockedViewportWKWebView: WKWebView {
    override var safeAreaInsets: UIEdgeInsets {
        .zero
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            stripInputAccessoryViewIfNeeded()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        stripInputAccessoryViewIfNeeded()
        if scrollView.contentInsetAdjustmentBehavior != .never {
            scrollView.contentInsetAdjustmentBehavior = .never
        }
        if scrollView.automaticallyAdjustsScrollIndicatorInsets {
            scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        }
        if scrollView.minimumZoomScale != 1.0 { scrollView.minimumZoomScale = 1.0 }
        if scrollView.maximumZoomScale != 1.0 { scrollView.maximumZoomScale = 1.0 }
        if abs(scrollView.zoomScale - 1.0) > 0.001 {
            scrollView.setZoomScale(1.0, animated: false)
        }
        if abs(pageZoom - 1.0) > 0.001 {
            pageZoom = 1.0
        }
        if !scrollView.isScrollEnabled {
            if scrollView.contentInset != .zero { scrollView.contentInset = .zero }
            if scrollView.scrollIndicatorInsets != .zero { scrollView.scrollIndicatorInsets = .zero }
            if scrollView.verticalScrollIndicatorInsets != .zero { scrollView.verticalScrollIndicatorInsets = .zero }
            if scrollView.horizontalScrollIndicatorInsets != .zero { scrollView.horizontalScrollIndicatorInsets = .zero }
            if scrollView.contentOffset != .zero {
                scrollView.setContentOffset(.zero, animated: false)
            }
            if let cv = scrollView.subviews.first(where: { NSStringFromClass(type(of: $0)).hasPrefix("WKContent") }),
               (abs(cv.frame.origin.x) > 0.5 || abs(cv.frame.origin.y) > 0.5) {
                var f = cv.frame
                f.origin = .zero
                cv.frame = f
            }
        }
    }

    private func stripInputAccessoryViewIfNeeded() {
        guard let contentView = scrollView.subviews.first(where: {
            NSStringFromClass(type(of: $0)).hasPrefix("WKContent")
        }) else {
            return
        }
        let currentName = NSStringFromClass(type(of: contentView))
        let suffix = "_LanderNoInputBar"
        if currentName.hasSuffix(suffix) {
            return
        }
        let subclassName = currentName + suffix
        let targetClass: AnyClass
        if let existing = NSClassFromString(subclassName) {
            targetClass = existing
        } else {
            guard let allocated = objc_allocateClassPair(type(of: contentView), subclassName, 0) else {
                return
            }
            let getter = #selector(getter: LanderNoAccessoryHelper.inputAccessoryView)
            if let method = class_getInstanceMethod(LanderNoAccessoryHelper.self, getter) {
                let imp = method_getImplementation(method)
                let types = method_getTypeEncoding(method)
                class_addMethod(allocated, #selector(getter: UIResponder.inputAccessoryView), imp, types)
            }
            objc_registerClassPair(allocated)
            targetClass = allocated
        }
        object_setClass(contentView, targetClass)
    }

}

final class DesktopContainerView: UIView, UIScrollViewDelegate {
    let webView: WKWebView

    var scaleMode: ScaleMode = .auto {
        didSet {
            if oldValue != scaleMode && !isPreviewingZoom {
                applyLayoutAndZoom(force: true)
            }
        }
    }

    var customZoom: Double = 0.65 {
        didSet {
            if abs(oldValue - customZoom) > 0.001 && scaleMode == .custom && !isPreviewingZoom {
                applyLayoutAndZoom(force: true)
            }
        }
    }

    var customZoomHeight: Double = 0.65 {
        didSet {
            if abs(oldValue - customZoomHeight) > 0.001 && scaleMode == .custom && !isPreviewingZoom {
                applyLayoutAndZoom(force: true)
            }
        }
    }

    weak var controller: DesktopWebController?

    var onZoomUpdated: ((Double, Double, Int, Int) -> Void)?
    var onOpenControls: (() -> Void)?
    var onSendShortcut: ((String, Bool, Bool, Bool) -> Void)?
    var onReload: (() -> Void)?
    var onAdjustZoom: ((Double) -> Void)?
    var onResetZoom: (() -> Void)?

    private var lastAppliedSize: CGSize = .zero
    // v12.13: keyboard height-pin (a transient safe-area/keyboard height dip must NEVER relayout or fire window.resize)
    private var keyboardPinActive: Bool = false
    private var keyboardPinReleaseWork: DispatchWorkItem?
    private var lastAppliedSafeArea: UIEdgeInsets = .zero
    private var lastAppliedRespectSafeArea: Bool = true
    private var lastAppliedPCAspect16x9: Bool = false
    private var lastAppliedZoom: Double = -1
    private var lastAppliedZoomHeight: Double = -1
    private var lastAppliedNativeScaleX: CGFloat = 1.0
    private var lastAppliedNativeScaleY: CGFloat = 1.0
    private var lastAppliedBW: Double = -1
    private var lastAppliedBH: Double = -1
    private var isPreviewingZoom: Bool = false
    private var keyboardScrollLockPending: Bool = false
    private var keyboardBurstWorkItems: [DispatchWorkItem] = []
    private var keyboardLockDisplayLink: CADisplayLink?
    private var keyboardLockUntil: CFTimeInterval = 0
    private var scrollOffsetKVO: NSKeyValueObservation?
    private var scrollInsetKVO: NSKeyValueObservation?
    private var isClampingScrollKVO: Bool = false
    private weak var cachedWKContentView: UIView?
    private let pillarboxBarA = UIView()
    private let pillarboxBarB = UIView()
    private let keyboardDismissButton = UIButton(type: .system)
    private var lastPillarboxed: Bool = false
    private var lastAppliedLandscape: Bool? = nil
    private(set) var lowMemorySafeMode: Bool = false
    private static var keyboardWindowsHidden: Bool = false

    func engageLowMemorySafeMode() {
        guard !lowMemorySafeMode else { return }
        lowMemorySafeMode = true
        applyLayoutAndZoom(force: true)
    }

    init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)

        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        backgroundColor = discordDark
        // v12.17: Never clip the bottom 21pt if SwiftUI transiently dips frame.height by home-indicator
        // inset when iOS keyboard presents — webView & pillarbox bars stay locked to full window.bounds!
        clipsToBounds = false

        // Use explicit virtual-monitor bounds + center + CGAffineTransform instead of AutoLayout
        // so WKWebView renders genuine high-resolution PC viewports (1280px, 1920px, 2560px, 4K)
        // and NEVER shrinks or crops when the iOS keyboard opens.
        webView.translatesAutoresizingMaskIntoConstraints = true
        webView.autoresizingMask = []
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        webView.scrollView.bounces = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 1.0
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.scrollView.delegate = self
        addSubview(webView)

        for bar in [pillarboxBarA, pillarboxBarB] {
            bar.backgroundColor = .black
            bar.isUserInteractionEnabled = false
            bar.isHidden = true
            addSubview(bar)
        }
        configureNativeKeyboardDismissButton()
        installKeyboardAntiCropObservers()
        installScrollOffsetLockKVO()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        scrollOffsetKVO?.invalidate()
        scrollOffsetKVO = nil
        scrollInsetKVO?.invalidate()
        scrollInsetKVO = nil
        keyboardLockDisplayLink?.invalidate()
        keyboardLockDisplayLink = nil
        for item in keyboardBurstWorkItems { item.cancel() }
        keyboardBurstWorkItems.removeAll()
        Task { @MainActor in
            DesktopContainerView.restoreKeyboardWindowsIfInactive()
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func installKeyboardAntiCropObservers() {
        let nc = NotificationCenter.default
        let names: [Notification.Name] = [
            UIResponder.keyboardWillShowNotification,
            UIResponder.keyboardDidShowNotification,
            UIResponder.keyboardWillChangeFrameNotification,
            UIResponder.keyboardDidChangeFrameNotification,
            UIResponder.keyboardWillHideNotification,
            UIResponder.keyboardDidHideNotification,
            UIScreen.capturedDidChangeNotification,
            .discordStreamModeDidChange
        ]
        for name in names {
            nc.addObserver(
                self,
                selector: #selector(handleKeyboardNotification),
                name: name,
                object: nil
            )
        }
    }

    private func isKeyboardStealthActive() -> Bool {
        guard DiscordPreferences.shared.hideKeyboardWhileRecording else { return false }
        return UIScreen.main.isCaptured
            || DiscordClipsModule.shared.isRecording
            || (controller?.isScreenSharing ?? false)
    }

    @MainActor
    private static func setSystemKeyboardWindowsHidden(_ hidden: Bool) {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for win in windowScene.windows {
                let className = NSStringFromClass(type(of: win))
                if className.contains("UIRemoteKeyboardWindow") || className.contains("UITextEffectsWindow") {
                    let targetAlpha: CGFloat = hidden ? 0.0 : 1.0
                    if abs(win.alpha - targetAlpha) > 0.001 {
                        win.alpha = targetAlpha
                    }
                }
            }
        }
        keyboardWindowsHidden = hidden
    }

    @MainActor
    static func restoreKeyboardWindowsIfInactive() {
        guard keyboardWindowsHidden else { return }
        let stealthStillActive = DiscordPreferences.shared.hideKeyboardWhileRecording && (
            UIScreen.main.isCaptured || DiscordClipsModule.shared.isRecording
        )
        if !stealthStillActive {
            setSystemKeyboardWindowsHidden(false)
        }
    }

    func applyKeyboardStealthState() {
        // NEVER force-close or hide the keyboard from the user!
        // During Discord Go Live, WKWebView.takeSnapshot() captures ONLY the WebView GPU surface,
        // so UIRemoteKeyboardWindow is ALREADY 100% invisible to stream viewers while remaining
        // fully open and usable for typing on your iPhone screen.
        if Self.keyboardWindowsHidden {
            Self.setSystemKeyboardWindowsHidden(false)
        }
    }

    private func configureNativeKeyboardDismissButton() {
        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = UIColor.black.withAlphaComponent(0.78)
        config.baseForegroundColor = .white
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 11, bottom: 6, trailing: 11)
        config.image = UIImage(
            systemName: "keyboard.chevron.compact.down",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)
        )
        config.imagePadding = 5
        var titleAttr = AttributedString("Cerrar")
        titleAttr.font = .systemFont(ofSize: 11, weight: .bold)
        config.attributedTitle = titleAttr
        keyboardDismissButton.configuration = config
        keyboardDismissButton.layer.borderColor = UIColor.white.withAlphaComponent(0.24).cgColor
        keyboardDismissButton.layer.borderWidth = 1.0
        keyboardDismissButton.layer.cornerRadius = 15.0
        keyboardDismissButton.clipsToBounds = true
        keyboardDismissButton.isHidden = true
        keyboardDismissButton.addTarget(self, action: #selector(handleNativeDismissKeyboardTap), for: .touchUpInside)
        addSubview(keyboardDismissButton)
    }

    @objc private func handleNativeDismissKeyboardTap() {
        DiscordUtilsModule.shared.triggerLightHaptic()
        keyboardDismissButton.isHidden = true
        controller?.dismissKeyboard()
    }

    private func layoutNativeKeyboardDismissButton(viewWidth: CGFloat, isLandscape: Bool) {
        let btnW: CGFloat = 86.0
        let btnH: CGFloat = 30.0
        let topPad: CGFloat = isLandscape ? 10.0 : 12.0
        let rightSafe: CGFloat = isLandscape ? max(14.0, (window?.safeAreaInsets.right ?? 0) + 8.0) : 14.0
        keyboardDismissButton.frame = CGRect(
            x: max(12.0, viewWidth - rightSafe - btnW),
            y: topPad,
            width: btnW,
            height: btnH
        )
        bringSubviewToFront(keyboardDismissButton)
    }

    @objc private func handleKeyboardNotification(_ notification: Notification) {
        let kbName = notification.name
        if kbName == UIResponder.keyboardWillShowNotification
            || kbName == UIResponder.keyboardWillChangeFrameNotification
            || kbName == UIResponder.keyboardDidShowNotification {
            keyboardPinReleaseWork?.cancel()
            keyboardPinActive = true
            // v12.17: Toggle native UIKit button directly (ZERO SwiftUI body redraw on keyboard open!)
            if kbName == UIResponder.keyboardWillShowNotification || kbName == UIResponder.keyboardDidShowNotification {
                let isLand = currentIsLandscape()
                let sz = stableContainerSize(isLandscape: isLand)
                layoutNativeKeyboardDismissButton(viewWidth: sz.width, isLandscape: isLand)
                if keyboardDismissButton.isHidden {
                    keyboardDismissButton.isHidden = false
                }
                bringSubviewToFront(keyboardDismissButton)
            }
            startKeyboardFrameLockBurst(duration: 0.65)
            applyZeroScrollInsetsAndOffsetNow()
            lockScrollForKeyboard()
        } else if kbName == UIResponder.keyboardWillHideNotification
                    || kbName == UIResponder.keyboardDidHideNotification {
            keyboardPinReleaseWork?.cancel()
            keyboardPinActive = true
            if !keyboardDismissButton.isHidden {
                keyboardDismissButton.isHidden = true
            }
            startKeyboardFrameLockBurst(duration: 0.60)
            applyZeroScrollInsetsAndOffsetNow()
            if kbName == UIResponder.keyboardDidHideNotification {
                lockScrollForKeyboard()
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.keyboardPinActive = false
                    self.applyZeroScrollInsetsAndOffsetNow()
                    let isLand = self.currentIsLandscape()
                    let stable = self.stableContainerSize(isLandscape: isLand)
                    if abs(stable.width - self.lastAppliedSize.width) > 1.5
                        || abs(stable.height - self.lastAppliedSize.height) > 1.5 {
                        self.applyLayoutAndZoom(force: false)
                    }
                }
                keyboardPinReleaseWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.20, execute: work)
            }
        } else if kbName == UIScreen.capturedDidChangeNotification
                    || kbName == .discordStreamModeDidChange {
            applyKeyboardStealthState()
        }
    }

    private func startKeyboardFrameLockBurst(duration: CFTimeInterval) {
        let now = CACurrentMediaTime()
        keyboardLockUntil = max(keyboardLockUntil, now + duration)
        if keyboardLockDisplayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(handleKeyboardLockDisplayTick))
            link.add(to: .main, forMode: .common)
            keyboardLockDisplayLink = link
        }
    }

    @objc private func handleKeyboardLockDisplayTick() {
        applyZeroScrollInsetsAndOffsetNow()
        if !keyboardPinActive && CACurrentMediaTime() >= keyboardLockUntil {
            keyboardLockDisplayLink?.invalidate()
            keyboardLockDisplayLink = nil
        }
    }

    private func installScrollOffsetLockKVO() {
        let sv = webView.scrollView
        scrollOffsetKVO = sv.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isClampingScrollKVO else { return }
                let s = self.webView.scrollView
                let shouldLock = !s.isScrollEnabled || self.keyboardPinActive || self.lastAppliedZoom <= 1.001
                guard shouldLock else { return }
                if abs(s.contentOffset.x) > 0.25 || abs(s.contentOffset.y) > 0.25 {
                    self.isClampingScrollKVO = true
                    CATransaction.begin()
                    CATransaction.setDisableActions(true)
                    s.contentOffset = .zero
                    if s.bounds.origin != .zero { s.bounds.origin = .zero }
                    CATransaction.commit()
                    self.isClampingScrollKVO = false
                }
            }
        }
        scrollInsetKVO = sv.observe(\.contentInset, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isClampingScrollKVO else { return }
                let s = self.webView.scrollView
                if s.contentInset != .zero {
                    self.isClampingScrollKVO = true
                    CATransaction.begin()
                    CATransaction.setDisableActions(true)
                    s.contentInset = .zero
                    s.scrollIndicatorInsets = .zero
                    s.verticalScrollIndicatorInsets = .zero
                    s.horizontalScrollIndicatorInsets = .zero
                    if !s.isScrollEnabled || self.keyboardPinActive || self.lastAppliedZoom <= 1.001 {
                        s.contentOffset = .zero
                    }
                    CATransaction.commit()
                    self.isClampingScrollKVO = false
                }
            }
        }
    }

    private func applyZeroScrollInsetsAndOffsetNow() {
        isClampingScrollKVO = true
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer {
            CATransaction.commit()
            isClampingScrollKVO = false
        }
        let sv = webView.scrollView
        if sv.contentInset != .zero { sv.contentInset = .zero }
        if sv.scrollIndicatorInsets != .zero { sv.scrollIndicatorInsets = .zero }
        if sv.verticalScrollIndicatorInsets != .zero { sv.verticalScrollIndicatorInsets = .zero }
        if sv.horizontalScrollIndicatorInsets != .zero { sv.horizontalScrollIndicatorInsets = .zero }
        if abs(webView.pageZoom - 1.0) > 0.001 {
            webView.pageZoom = 1.0
        }
        if abs(sv.zoomScale - 1.0) > 0.001 {
            sv.setZoomScale(1.0, animated: false)
        }
        let shouldLockOffset = !sv.isScrollEnabled || keyboardPinActive || lastAppliedZoom <= 1.001
        if shouldLockOffset {
            if sv.contentOffset != .zero {
                sv.setContentOffset(.zero, animated: false)
                sv.contentOffset = .zero
            }
            if sv.bounds.origin != .zero {
                var b = sv.bounds
                b.origin = .zero
                sv.bounds = b
            }
            let cv: UIView?
            if let existing = cachedWKContentView, existing.superview === sv {
                cv = existing
            } else {
                let found = sv.subviews.first(where: { NSStringFromClass(type(of: $0)).hasPrefix("WKContent") })
                cachedWKContentView = found
                cv = found
            }
            if let cv, (abs(cv.frame.origin.x) > 0.25 || abs(cv.frame.origin.y) > 0.25) {
                var f = cv.frame
                f.origin = .zero
                cv.frame = f
            }
            if lastAppliedSize.width > 50 && lastAppliedSize.height > 50 {
                let targetCenter = CGPoint(x: lastAppliedSize.width * 0.5, y: lastAppliedSize.height * 0.5)
                if abs(webView.center.x - targetCenter.x) > 0.5 || abs(webView.center.y - targetCenter.y) > 0.5 {
                    webView.center = targetCenter
                }
            }
        }
    }

    func lockScrollForKeyboard() {
        applyZeroScrollInsetsAndOffsetNow()
        guard !webView.scrollView.isScrollEnabled || lastAppliedZoom <= 1.001 else { return }
        for item in keyboardBurstWorkItems { item.cancel() }
        keyboardBurstWorkItems.removeAll(keepingCapacity: true)
        for delay in [0.06, 0.22, 0.45] {
            let item = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.applyZeroScrollInsetsAndOffsetNow()
                self.webView.evaluateJavaScript(
                    "if(window.__landerLockViewportScroll)window.__landerLockViewportScroll();",
                    completionHandler: nil
                )
            }
            keyboardBurstWorkItems.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        // Strictly disable iOS pinch/double-tap/input-focus UIScrollView zooming forever.
        nil
    }

    func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) {
        scrollView.pinchGestureRecognizer?.isEnabled = false
        if abs(scrollView.zoomScale - 1.0) > 0.001 {
            scrollView.setZoomScale(1.0, animated: false)
        }
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        if abs(scrollView.zoomScale - 1.0) > 0.001 {
            scrollView.setZoomScale(1.0, animated: false)
        }
    }

    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        applyZeroScrollInsetsAndOffsetNow()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        applyZeroScrollInsetsAndOffsetNow()
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if !scrollView.isScrollEnabled || lastAppliedZoom <= 1.001 {
            if scrollView.contentInset != .zero {
                scrollView.contentInset = .zero
            }
            if scrollView.contentOffset != .zero {
                scrollView.setContentOffset(.zero, animated: false)
            }
        }
    }

    override var canBecomeFirstResponder: Bool {
        true
    }

    override var keyCommands: [UIKeyCommand]? {
        let quickSwitcherCmd = UIKeyCommand(
            title: "Buscador rápido",
            action: #selector(handleQuickSwitcherCommand),
            input: "k",
            modifierFlags: .command
        )
        quickSwitcherCmd.wantsPriorityOverSystemBehavior = true

        let quickSwitcherCtrl = UIKeyCommand(
            title: "Buscador rápido (Ctrl+K)",
            action: #selector(handleQuickSwitcherCommand),
            input: "k",
            modifierFlags: .control
        )
        quickSwitcherCtrl.wantsPriorityOverSystemBehavior = true

        let muteCmd = UIKeyCommand(
            title: "Silenciar micrófono",
            action: #selector(handleMuteCommand),
            input: "m",
            modifierFlags: [.command, .shift]
        )
        muteCmd.wantsPriorityOverSystemBehavior = true

        let deafenCmd = UIKeyCommand(
            title: "Ensordecer audio",
            action: #selector(handleDeafenCommand),
            input: "d",
            modifierFlags: [.command, .shift]
        )
        deafenCmd.wantsPriorityOverSystemBehavior = true

        let reloadCmd = UIKeyCommand(
            title: "Recargar Discord",
            action: #selector(handleReloadCommand),
            input: "r",
            modifierFlags: .command
        )
        reloadCmd.wantsPriorityOverSystemBehavior = true

        let zoomInEq = UIKeyCommand(
            title: "Acercar zoom",
            action: #selector(handleZoomInCommand),
            input: "=",
            modifierFlags: .command
        )
        zoomInEq.wantsPriorityOverSystemBehavior = true

        let zoomInPlus = UIKeyCommand(
            title: "Acercar zoom (+)",
            action: #selector(handleZoomInCommand),
            input: "+",
            modifierFlags: [.command, .shift]
        )
        zoomInPlus.wantsPriorityOverSystemBehavior = true

        let zoomOutCmd = UIKeyCommand(
            title: "Alejar zoom",
            action: #selector(handleZoomOutCommand),
            input: "-",
            modifierFlags: .command
        )
        zoomOutCmd.wantsPriorityOverSystemBehavior = true

        let zoomResetCmd = UIKeyCommand(
            title: "Restablecer zoom automático",
            action: #selector(handleZoomResetCommand),
            input: "0",
            modifierFlags: .command
        )
        zoomResetCmd.wantsPriorityOverSystemBehavior = true

        let controlsCmd = UIKeyCommand(
            title: "Centro de control",
            action: #selector(handleOpenControlsCommand),
            input: ",",
            modifierFlags: .command
        )
        controlsCmd.wantsPriorityOverSystemBehavior = true

        return [
            quickSwitcherCmd,
            quickSwitcherCtrl,
            muteCmd,
            deafenCmd,
            reloadCmd,
            zoomInEq,
            zoomInPlus,
            zoomOutCmd,
            zoomResetCmd,
            controlsCmd
        ]
    }

    @objc private func handleQuickSwitcherCommand() {
        onSendShortcut?("k", true, false, false)
    }

    @objc private func handleMuteCommand() {
        onSendShortcut?("m", true, true, false)
    }

    @objc private func handleDeafenCommand() {
        onSendShortcut?("d", true, true, false)
    }

    @objc private func handleReloadCommand() {
        onReload?()
    }

    @objc private func handleZoomInCommand() {
        onAdjustZoom?(0.05)
    }

    @objc private func handleZoomOutCommand() {
        onAdjustZoom?(-0.05)
    }

    @objc private func handleZoomResetCommand() {
        onResetZoom?()
    }

    @objc private func handleOpenControlsCommand() {
        onOpenControls?()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyLayoutAndZoom(force: false)
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        if keyboardPinActive {
            applyZeroScrollInsetsAndOffsetNow()
            return
        }
        applyLayoutAndZoom(force: false)
    }

    private func currentIsLandscape() -> Bool {
        if let orientation = window?.windowScene?.interfaceOrientation, orientation != .unknown {
            return orientation.isLandscape
        }
        if let windowBounds = window?.bounds, windowBounds.width > 50, windowBounds.height > 50 {
            return windowBounds.width > windowBounds.height
        }
        return bounds.width > bounds.height
    }

    func previewZoomTransform(targetWidthZoom: Double, targetHeightZoom: Double) {
        guard bounds.width > 50, bounds.height > 50 else { return }
        isPreviewingZoom = true
        let baseW = max(lastAppliedZoom > 0 ? lastAppliedZoom : 1.0, 0.01)
        let baseH = max(lastAppliedZoomHeight > 0 ? lastAppliedZoomHeight : baseW, 0.01)
        let ratioX = CGFloat(min(max(targetWidthZoom / baseW, 0.25), 4.0))
        let ratioY = CGFloat(min(max(targetHeightZoom / baseH, 0.25), 4.0))
        webView.transform = CGAffineTransform(
            scaleX: lastAppliedNativeScaleX * ratioX,
            y: lastAppliedNativeScaleY * ratioY
        )
    }

    func clearZoomPreview() {
        isPreviewingZoom = false
    }

    func commitZoomNow(targetWidthZoom: Double, targetHeightZoom: Double) {
        isPreviewingZoom = true
        scaleMode = .custom
        customZoom = targetWidthZoom
        customZoomHeight = targetHeightZoom
        isPreviewingZoom = false
        applyLayoutAndZoom(force: true)
    }

    func syncZoomProperties(scaleMode nextMode: ScaleMode, customZoom nextW: Double, customZoomHeight nextH: Double) {
        let changed = (scaleMode != nextMode)
            || abs(customZoom - nextW) > 0.001
            || abs(customZoomHeight - nextH) > 0.001
        guard changed else { return }
        let wasPreviewing = isPreviewingZoom
        isPreviewingZoom = true
        scaleMode = nextMode
        customZoom = nextW
        customZoomHeight = nextH
        isPreviewingZoom = wasPreviewing
        if !isPreviewingZoom {
            applyLayoutAndZoom(force: false)
        }
    }

    private func stageGeometry(viewWidth: CGFloat, viewHeight: CGFloat, isLandscape: Bool) -> (width: CGFloat, height: CGFloat, pillarboxed: Bool) {
        guard DiscordPreferences.shared.pcAspectFit16x9, isLandscape, viewWidth > viewHeight, viewHeight > 50 else {
            return (viewWidth, viewHeight, false)
        }
        let targetAspect: CGFloat = 16.0 / 9.0
        let screenAspect = viewWidth / viewHeight
        if screenAspect > targetAspect + 0.015 {
            // Ultrawide iPhone landscape (~19.5:9) -> exact 16:9 PC monitor centered with pure black left/right bars!
            let stH = viewHeight
            let stW = max(180.0, floor(viewHeight * targetAspect))
            return (stW, stH, true)
        } else if screenAspect < targetAspect - 0.015 {
            // Narrower landscape (e.g. 4:3 iPad) -> exact 16:9 PC monitor centered with pure black top/bottom bars!
            let stW = viewWidth
            let stH = max(180.0, floor(viewWidth / targetAspect))
            return (stW, stH, true)
        }
        return (viewWidth, viewHeight, false)
    }

    func effectiveStageWidth() -> CGFloat {
        let vw = bounds.width
        let vh = bounds.height
        guard vw > 50, vh > 50 else { return max(vw, 320) }
        return stageGeometry(viewWidth: vw, viewHeight: vh, isLandscape: currentIsLandscape()).width
    }

    private func effectiveSafeAreaInsets(pillarboxed: Bool = false) -> UIEdgeInsets {
        if pillarboxed {
            // Pure black 16:9 pillarbox bars already clear Dynamic Island / notch / rounded corners completely.
            return .zero
        }
        // ContentView already respects the top safe area above DesktopWebView;
        // forcing top = 0 here prevents double top-padding or vertical titlebar drift.
        let containerSafe = safeAreaInsets
        let respectHorizontal = DiscordPreferences.shared.respectHorizontalSafeArea
        guard respectHorizontal else {
            return UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)
        }
        let windowSafe = window?.safeAreaInsets ?? .zero
        return UIEdgeInsets(
            top: 0,
            left: max(containerSafe.left, windowSafe.left),
            bottom: 0,
            right: max(containerSafe.right, windowSafe.right)
        )
    }

    func refreshPillarboxAppearance() {
        let bgEnabled = DiscordPreferences.shared.bgDisplayMode != .off
        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        let targetBg: UIColor = bgEnabled ? .clear : (lastPillarboxed ? .black : discordDark)
        if backgroundColor != targetBg {
            backgroundColor = targetBg
        }
    }

    private func layoutPillarboxBars(viewWidth: CGFloat, viewHeight: CGFloat, stageWidth: CGFloat, stageHeight: CGFloat, pillarboxed: Bool) {
        lastPillarboxed = pillarboxed
        refreshPillarboxAppearance()
        guard pillarboxed else {
            if !pillarboxBarA.isHidden { pillarboxBarA.isHidden = true }
            if !pillarboxBarB.isHidden { pillarboxBarB.isHidden = true }
            return
        }
        let sideMargin = max(0, (viewWidth - stageWidth) * 0.5)
        let vertMargin = max(0, (viewHeight - stageHeight) * 0.5)
        if sideMargin >= 0.5 {
            pillarboxBarA.frame = CGRect(x: 0, y: 0, width: ceil(sideMargin), height: viewHeight)
            pillarboxBarB.frame = CGRect(x: floor(viewWidth - sideMargin), y: 0, width: ceil(sideMargin) + 1, height: viewHeight)
            pillarboxBarA.isHidden = false
            pillarboxBarB.isHidden = false
        } else if vertMargin >= 0.5 {
            pillarboxBarA.frame = CGRect(x: 0, y: 0, width: viewWidth, height: ceil(vertMargin))
            pillarboxBarB.frame = CGRect(x: 0, y: floor(viewHeight - vertMargin), width: viewWidth, height: ceil(vertMargin) + 1)
            pillarboxBarA.isHidden = false
            pillarboxBarB.isHidden = false
        } else {
            pillarboxBarA.isHidden = true
            pillarboxBarB.isHidden = true
        }
        bringSubviewToFront(pillarboxBarA)
        bringSubviewToFront(pillarboxBarB)
    }

    /// v12.17: Returns the rock-solid full-screen canvas dimensions for the active orientation using
    /// `window.bounds` (minus ONLY the static top status bar in portrait). Completely immune to SwiftUI's
    /// 21pt home-indicator / keyboard height dips that previously fired 1 frame BEFORE keyboardWillShow!
    private func stableContainerSize(isLandscape: Bool) -> CGSize {
        var w = bounds.width
        var h = bounds.height
        if let win = window, win.bounds.width > 50, win.bounds.height > 50 {
            let winIsLand = win.bounds.width > win.bounds.height
            if winIsLand == isLandscape {
                w = max(w, win.bounds.width)
                let topSafe: CGFloat = isLandscape ? 0.0 : max(0.0, win.safeAreaInsets.top)
                let fullH = max(50.0, win.bounds.height - topSafe)
                h = max(h, fullH)
            }
        }
        return CGSize(width: w, height: h)
    }

    func applyLayoutAndZoom(force: Bool) {
        if !force && isPreviewingZoom { return }
        if force { isPreviewingZoom = false }
        let isLandscape = currentIsLandscape()
        let stableSize = stableContainerSize(isLandscape: isLandscape)
        let viewWidth = stableSize.width
        let viewHeight = stableSize.height
        guard viewWidth > 50, viewHeight > 50 else { return }

        if lastAppliedLandscape != isLandscape {
            lastAppliedLandscape = isLandscape
            DiscordVoiceModule.shared.refreshMicOrientationIfNeeded()
        }

        // Freeze viewport completely during keyboard transitions whenever width matches active orientation.
        if keyboardPinActive, !force, lastAppliedSize.height > 50,
           abs(viewWidth - lastAppliedSize.width) <= 1.5 {
            applyZeroScrollInsetsAndOffsetNow()
            return
        }

        let stage = stageGeometry(viewWidth: viewWidth, viewHeight: viewHeight, isLandscape: isLandscape)
        let stageWidth = stage.width
        let stageHeight = stage.height
        let pcAspectPref = DiscordPreferences.shared.pcAspectFit16x9

        layoutPillarboxBars(
            viewWidth: viewWidth,
            viewHeight: viewHeight,
            stageWidth: stageWidth,
            stageHeight: stageHeight,
            pillarboxed: stage.pillarboxed
        )
        layoutNativeKeyboardDismissButton(viewWidth: viewWidth, isLandscape: isLandscape)

        let result = DiscordRustBridge.shared.computeZoom(
            viewWidth: Double(stageWidth),
            viewHeight: Double(stageHeight),
            isLandscape: isLandscape,
            scaleMode: scaleMode.rustModeCode,
            customZoom: customZoom
        )

        let targetWZoom: Double
        let targetHZoom: Double
        if scaleMode == .custom {
            targetWZoom = min(max(customZoom, 0.01), 5.00)
            targetHZoom = min(max(customZoomHeight, 0.01), 5.00)
        } else {
            targetWZoom = min(max(result.zoom, 0.01), 5.00)
            targetHZoom = targetWZoom
        }

        let effectiveSafe = effectiveSafeAreaInsets(pillarboxed: stage.pillarboxed)
        let respectSafe = DiscordPreferences.shared.respectHorizontalSafeArea
        let widthChanged = abs(viewWidth - lastAppliedSize.width) > 1.5
        let heightChanged = abs(viewHeight - lastAppliedSize.height) > 1.5
        let safeChanged = effectiveSafe != lastAppliedSafeArea || respectSafe != lastAppliedRespectSafeArea
        let pcAspectChanged = pcAspectPref != lastAppliedPCAspect16x9
        let zoomChanged = abs(targetWZoom - lastAppliedZoom) > 0.002 || abs(targetHZoom - lastAppliedZoomHeight) > 0.002

        guard force || widthChanged || heightChanged || safeChanged || pcAspectChanged || zoomChanged else { return }

        lastAppliedSize = stableSize
        lastAppliedSafeArea = effectiveSafe
        lastAppliedRespectSafeArea = respectSafe
        lastAppliedPCAspect16x9 = pcAspectPref
        lastAppliedZoom = targetWZoom
        lastAppliedZoomHeight = targetHZoom

        // v10.19 DEVICE-RAM-AWARE VRAM BUDGET + ZERO-REALLOCATION RESOLUTION SWITCHING:
        // 1) Read real iPhone physical RAM (ProcessInfo.processInfo.physicalMemory) so 4 GB iPhones
        //    stay ~90-140 MB BELOW the iOS Jetsam WebContent cliff even in 30-50 person VCs!
        // 2) In hybrid mode (1080p / 2K / 3K / 4K / 5K), lock physical WKWebView bounds to ONE stable
        //    aspect-matched low-VRAM surface so switching resolutions (e.g. 1080p -> 2K) NEVER reallocates
        //    CoreAnimation backing stores (zero double-allocation VRAM spike!).
        let minDimPt = 180.0
        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        let memFactor = lowMemorySafeMode ? 0.82 : 1.0

        let maxVirtualWidth: Double
        let maxVirtualHeight: Double
        let maxVirtualArea: Double
        let pureMaxWidth: Double
        let pureMaxHeight: Double
        let pureMaxArea: Double
        let maxPhysWidth: Double
        let maxPhysHeight: Double
        let maxPhysArea: Double

        let screenLongPt = max(Double(stageWidth), Double(stageHeight))
        let screenShortPt = min(Double(stageWidth), Double(stageHeight))
        let screenAreaPt2 = screenLongPt * screenShortPt

        // v12.3 RAM-AWARE PURE-NATIVE + HYBRID GPU SURFACE:
        // 1) Normal PC desktop zooms (~1280-1520px wide) now fit 100% PURE NATIVE (cssScale = 1.0,
        //    ZERO html transform:scale) so Discord Settings, Profile Popouts, 100vw/100vh, and
        //    Floating-UI render with native WebKit precision and ZERO cropping or weird zoom!
        // 2) Extreme 1080p/2K/3K/4K zooms stay in Hybrid Mode on a constant lean physical surface
        //    (maxPhysWidth/Height/Area) so switching resolutions NEVER spikes VRAM or triggers Jetsam.
        // v12.25 DLSS-STYLE DYNAMIC RENDER SURFACE BUDGET (+2x FPS on @3x & @2x iPhones!):
        // Previously @3x iPhones allocated up to 2048x1200 @3x = 6144x3600 (22.1M pixels/layer!) causing severe scroll/UI lag.
        // Now @3x uses hardware-upscaled Hybrid Surface (1080-1180pt @3x = 3240-3540px wide, still > native Retina display!),
        // slashing GPU pixel fill-rate & VRAM bandwidth by ~60% while keeping text razor-sharp at 60/120 FPS!
        let screenScale = Double(window?.screen.scale ?? UIScreen.main.scale)
        let is2xDisplay = screenScale <= 2.1

        if ramGB <= 4.5 {
            maxVirtualWidth = 2560.0
            maxVirtualHeight = 2000.0
            maxVirtualArea = 3_400_000.0 * memFactor
            if is2xDisplay {
                pureMaxWidth = 1420.0
                pureMaxHeight = 820.0
                pureMaxArea = 1_140_000.0 * memFactor
                maxPhysWidth = 1080.0
                maxPhysHeight = 620.0
                maxPhysArea = 600_000.0 * memFactor
            } else {
                pureMaxWidth = max(1180.0, screenLongPt)
                pureMaxHeight = max(680.0, screenShortPt)
                pureMaxArea = max(780_000.0, screenAreaPt2 + 2000.0) * memFactor
                maxPhysWidth = max(920.0, screenLongPt)
                maxPhysHeight = max(540.0, screenShortPt)
                maxPhysArea = max(440_000.0, screenAreaPt2 + 2000.0) * memFactor
            }
        } else if ramGB <= 6.5 {
            maxVirtualWidth = 3440.0
            maxVirtualHeight = 2200.0
            maxVirtualArea = 5_400_000.0 * memFactor
            if is2xDisplay {
                pureMaxWidth = 1480.0
                pureMaxHeight = 850.0
                pureMaxArea = 1_220_000.0 * memFactor
                maxPhysWidth = 1120.0
                maxPhysHeight = 640.0
                maxPhysArea = 640_000.0 * memFactor
            } else {
                pureMaxWidth = max(1240.0, screenLongPt)
                pureMaxHeight = max(720.0, screenShortPt)
                pureMaxArea = max(860_000.0, screenAreaPt2 + 2000.0) * memFactor
                maxPhysWidth = max(1020.0, screenLongPt)
                maxPhysHeight = max(600.0, screenShortPt)
                maxPhysArea = max(520_000.0, screenAreaPt2 + 2000.0) * memFactor
            }
        } else {
            maxVirtualWidth = 4096.0
            maxVirtualHeight = 2560.0
            maxVirtualArea = 8_500_000.0 * memFactor
            if is2xDisplay {
                pureMaxWidth = 1540.0
                pureMaxHeight = 880.0
                pureMaxArea = 1_320_000.0 * memFactor
                maxPhysWidth = 1180.0
                maxPhysHeight = 680.0
                maxPhysArea = 700_000.0 * memFactor
            } else {
                pureMaxWidth = max(1300.0, screenLongPt)
                pureMaxHeight = max(750.0, screenShortPt)
                pureMaxArea = max(960_000.0, screenAreaPt2 + 2000.0) * memFactor
                maxPhysWidth = max(1100.0, screenLongPt)
                maxPhysHeight = max(640.0, screenShortPt)
                maxPhysArea = max(600_000.0, screenAreaPt2 + 2000.0) * memFactor
            }
        }

        var virtualW = max(Double(stageWidth) / targetWZoom, minDimPt)
        var virtualH = max(Double(stageHeight) / targetHZoom, minDimPt)
        let isUniformZoom = abs(targetWZoom - targetHZoom) < 0.002

        if isUniformZoom {
            var cap = 1.0
            if virtualW > maxVirtualWidth { cap = min(cap, maxVirtualWidth / virtualW) }
            if virtualH > maxVirtualHeight { cap = min(cap, maxVirtualHeight / virtualH) }
            if (virtualW * cap) * (virtualH * cap) > maxVirtualArea {
                cap = min(cap, sqrt(maxVirtualArea / (virtualW * virtualH)))
            }
            if cap < 0.9999 {
                virtualW = max(minDimPt, virtualW * cap)
                virtualH = max(minDimPt, virtualH * cap)
            }
        } else {
            virtualW = min(virtualW, maxVirtualWidth)
            virtualH = min(virtualH, maxVirtualHeight)
            if virtualW * virtualH > maxVirtualArea {
                let cap = sqrt(maxVirtualArea / (virtualW * virtualH))
                virtualW = max(minDimPt, virtualW * cap)
                virtualH = max(minDimPt, virtualH * cap)
            }
        }

        let effectivePureMaxW = isLandscape ? pureMaxWidth : pureMaxHeight
        let effectivePureMaxH = isLandscape ? pureMaxHeight : pureMaxWidth
        let effectiveMaxPhysW = isLandscape ? maxPhysWidth : maxPhysHeight
        let effectiveMaxPhysH = isLandscape ? maxPhysHeight : maxPhysWidth
        let fitsPureNative = (virtualW <= effectivePureMaxW)
            && (virtualH <= effectivePureMaxH)
            && ((virtualW * virtualH) <= pureMaxArea)

        let bw: Double
        let bh: Double
        let cssScaleX: Double
        let cssScaleY: Double
        if fitsPureNative {
            cssScaleX = 1.0
            cssScaleY = 1.0
            bw = max(minDimPt, round(virtualW))
            bh = max(minDimPt, round(virtualH))
        } else {
            // v10.35 EXACT SUB-PIXEL CONSTANT PHYSICAL SURFACE (ZERO TOP/BOTTOM CLIPPING):
            // Keep WKWebView backing bounds fixed to the stage aspect surface (zero VRAM realloc spike)
            // while passing exact cssScaleX = bw/virtualW and cssScaleY = bh/virtualH so virtualW*cssScaleX*scaleX == stageWidth
            // and virtualH*cssScaleY*scaleY == stageHeight with ZERO top-bar clipping or axis drift!
            let fixedFactor: Double = (ramGB <= 4.5) ? 0.80 : ((ramGB <= 6.5) ? 0.94 : 1.0)
            let effectivePhysArea = max(180_000.0, maxPhysArea * fixedFactor)
            let stageAspect = max(0.25, min(4.0, Double(stageWidth) / max(Double(stageHeight), 1.0)))
            var physW = sqrt(effectivePhysArea * stageAspect)
            var physH = physW / stageAspect
            if physW > effectiveMaxPhysW {
                physW = effectiveMaxPhysW
                physH = physW / stageAspect
            }
            if physH > effectiveMaxPhysH {
                physH = effectiveMaxPhysH
                physW = physH * stageAspect
            }
            bw = max(minDimPt, round(physW))
            bh = max(minDimPt, round(physH))
            let kx = bw / max(virtualW, 1.0)
            let ky = bh / max(virtualH, 1.0)
            cssScaleX = (kx < 0.995) ? max(0.08, kx) : 1.0
            cssScaleY = (ky < 0.995) ? max(0.08, ky) : 1.0
        }

        let scaleX = CGFloat(Double(stageWidth) / bw)
        let scaleY = CGFloat(Double(stageHeight) / bh)
        let allowScroll = (targetWZoom > 1.005 || targetHZoom > 1.005)

        if abs(webView.pageZoom - 1.0) > 0.001 {
            webView.pageZoom = 1.0
        }

        let nativeBoundsChanged = abs(bw - lastAppliedBW) > 1.0
            || abs(bh - lastAppliedBH) > 1.0
            || abs(scaleX - lastAppliedNativeScaleX) > 0.002
            || abs(scaleY - lastAppliedNativeScaleY) > 0.002
            || widthChanged
            || heightChanged
            || pcAspectChanged
            || lastAppliedBW < 0

        if nativeBoundsChanged {
            webView.transform = .identity
            webView.bounds = CGRect(x: 0, y: 0, width: CGFloat(bw), height: CGFloat(bh))
            webView.center = CGPoint(x: viewWidth * 0.5, y: viewHeight * 0.5)
            if abs(scaleX - 1.0) < 0.004 && abs(scaleY - 1.0) < 0.004 {
                webView.transform = .identity
            } else {
                webView.transform = CGAffineTransform(scaleX: scaleX, y: scaleY)
            }
            lastAppliedBW = bw
            lastAppliedBH = bh
            lastAppliedNativeScaleX = scaleX
            lastAppliedNativeScaleY = scaleY
        }

        webView.scrollView.isScrollEnabled = allowScroll
        if !allowScroll && webView.scrollView.contentOffset != .zero {
            webView.scrollView.contentOffset = .zero
        }

        if force || zoomChanged || widthChanged || heightChanged || pcAspectChanged {
            if zoomChanged && virtualW >= 2500.0 {
                webView.evaluateJavaScript("try{if(window.__landerHookBridge&&window.__landerHookBridge.relieveMemory)window.__landerHookBridge.relieveMemory();}catch(_){}", completionHandler: nil)
            }
            let zoomCSS = DesktopIdentityScripts.applyZoomCSSJS(
                cssZoom: cssScaleX,
                cssZoomY: cssScaleY,
                virtualWidth: virtualW,
                virtualHeight: virtualH,
                allowScroll: allowScroll
            )
            webView.evaluateJavaScript(zoomCSS, completionHandler: nil)
        }

        if force || safeChanged || zoomChanged || widthChanged || heightChanged || pcAspectChanged {
            let safeDivX = max(scaleX * CGFloat(cssScaleX), 0.10)
            let safeDivY = max(scaleY * CGFloat(cssScaleY), 0.10)
            let topInset = effectiveSafe.top / safeDivY
            let bottomInset = effectiveSafe.bottom / safeDivY
            let leftInset = effectiveSafe.left / safeDivX
            let rightInset = effectiveSafe.right / safeDivX

            let safeAreaJS = DesktopIdentityScripts.updateSafeAreaJS(
                top: topInset,
                bottom: bottomInset,
                left: leftInset,
                right: rightInset
            )
            webView.evaluateJavaScript(safeAreaJS, completionHandler: nil)
        }

        let effectiveWidth = max(64, Int(round(virtualW)))
        let effectiveHeight = max(64, Int(round(virtualH)))
        onZoomUpdated?(targetWZoom, targetHZoom, effectiveWidth, effectiveHeight)
    }
}

// MARK: - DesktopWebView

struct DesktopWebView: UIViewRepresentable {
    static let sharedProcessPool = WKProcessPool()

    let controller: DesktopWebController
    let scaleMode: ScaleMode
    let customZoom: Double
    let customZoomHeight: Double
    let releaseChannel: DiscordReleaseChannel
    let equicordEnabled: Bool
    let hookEnabled: Bool
    let fullDesktopNativeShim: Bool
    let onOpenControls: () -> Void
    let onToggleZoomPill: () -> Void
    let onRequireWebViewReload: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            controller: controller,
            onOpenControls: onOpenControls,
            onToggleZoomPill: onToggleZoomPill,
            onRequireWebViewReload: onRequireWebViewReload
        )
    }

    func makeUIView(context: Context) -> DesktopContainerView {
        let config = WKWebViewConfiguration()
        config.processPool = Self.sharedProcessPool
        config.websiteDataStore = .default()
        config.suppressesIncrementalRendering = false
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.ignoresViewportScaleLimits = false
        config.preferences.isFraudulentWebsiteWarningEnabled = false

        let webpagePrefs = WKWebpagePreferences()
        webpagePrefs.preferredContentMode = .desktop
        webpagePrefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = webpagePrefs

        let userContent = WKUserContentController()
        let weakHandler = WeakScriptMessageHandler(delegate: context.coordinator)
        let weakReplyHandler = WeakScriptMessageReplyHandler(delegate: context.coordinator)
        userContent.add(weakHandler, name: DesktopIdentityScripts.nativeBridgeHandlerName)
        userContent.add(weakHandler, name: DesktopIdentityScripts.audioStateHandlerName)
        userContent.add(weakHandler, name: DesktopIdentityScripts.nativeFetchHandlerName)
        userContent.addScriptMessageHandler(
            weakReplyHandler,
            contentWorld: .page,
            name: DesktopIdentityScripts.nativeAudioPullHandlerName
        )
        userContent.addScriptMessageHandler(
            weakReplyHandler,
            contentWorld: .page,
            name: DesktopIdentityScripts.opusTxHandlerName
        )

        // 1. Desktop Identity & Modular Voice x10b Bootstrap (at documentStart)
        let moduleVersionsJSON = DiscordModuleRegistry.shared.versionsJSON()
        let persistedSettingsJSON = DesktopSettingsStore.shared.allSettingsJSON()
        let initialRPCJSON = DiscordRPCModule.shared.initialRPCJSON(preferences: DiscordPreferences.shared)
        let voiceX10ConfigJSON = DiscordPreferences.shared.voiceX10ConfigJSON()

        let identitySource = DesktopIdentityScripts.identityBootstrapScript(
            releaseChannel: releaseChannel.releaseChannelName,
            enableFullDiscordNative: fullDesktopNativeShim,
            moduleVersionsJSON: moduleVersionsJSON,
            persistedSettingsJSON: persistedSettingsJSON,
            initialRPCJSON: initialRPCJSON,
            voiceX10ConfigJSON: voiceX10ConfigJSON
        )
        userContent.addUserScript(
            WKUserScript(
                source: identitySource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        // 2. Desktop PC Touch/Hover/Safe-Area UX Layer
        let uxSource = DesktopIdentityScripts.desktopUXScript()
        userContent.addUserScript(
            WKUserScript(
                source: uxSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        // 3. Official Equicord Scripts (when enabled)
        if equicordEnabled {
            for script in DiscordUpdaterModule.shared.injectionUserScripts() {
                userContent.addUserScript(script)
            }
        }

        // 4. Audio Route Config + Adapted Safari WebKit Audio DSP Hook (Stream Mode stealth & zero-flash)
        let hookPrefs = DiscordPreferences.shared
        userContent.addUserScript(
            WKUserScript(
                source: DesktopIdentityScripts.updateAudioRouteJS(
                    inputRoute: hookPrefs.audioInputRoute.rawValue,
                    outputRoute: hookPrefs.audioOutputRoute.rawValue,
                    bluetoothConnected: DiscordVoiceModule.shared.isBluetoothConnected,
                    switchLiveMic: false
                ),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        userContent.addUserScript(
            WKUserScript(
                source: DesktopIdentityScripts.updateRemoteVoiceBoostJS(
                    percent: hookPrefs.remoteVoiceBoostPercent
                ),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        // Non-stealth HTML Hook completely removed: main Discord WebView ALWAYS runs engineOnly=true
        // with zero Hook DOM/CSS, while the ONLY visual Hook is the hardware-invisible StealthHookWebView.
        let initialHtmlHookVisible = false
        let initialStreamHidden = true
        userContent.addUserScript(
            WKUserScript(
                source: DesktopIdentityScripts.setHookUserVisibleJS(visible: initialHtmlHookVisible),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        userContent.addUserScript(
            WKUserScript(
                source: DesktopIdentityScripts.setHookStreamHiddenJS(hidden: initialStreamHidden),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        for otaScript in LanderOTAUpdater.shared.otaPatchUserScripts() {
            userContent.addUserScript(otaScript)
        }
        if hookEnabled {
            if let hookScript = DiscordUpdaterModule.shared.hookUserScript(
                streamHiddenInitially: initialStreamHidden,
                userVisibleInitially: initialHtmlHookVisible,
                engineOnly: true
            ) {
                userContent.addUserScript(hookScript)
            }
            userContent.addUserScript(
                WKUserScript(
                    source: DesktopIdentityScripts.setHookUserVisibleJS(visible: initialHtmlHookVisible),
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
            userContent.addUserScript(
                WKUserScript(
                    source: DesktopIdentityScripts.setHookStreamHiddenJS(hidden: initialStreamHidden),
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }

        // 5. v11.3.1 Pro DC #1 Zero-Lag Dual-DC Helper (ZERO content-visibility thrashing, ZERO querySelectorAll polling)
        userContent.addUserScript(
            WKUserScript(
                source: #"""
                (() => {
                    if (window.__landerDC1SwiftPerfInstalled) return;
                    window.__landerDC1SwiftPerfInstalled = true;
                    function applyDualBgCSS() {
                        try {
                            if (document.getElementById('lander-dc1-bg-css')) return;
                            const st = document.createElement('style');
                            st.id = 'lander-dc1-bg-css';
                            st.textContent = "html.lander-dc1-bg video,html.lander-dc1-bg canvas{visibility:hidden!important;}";
                            (document.head || document.documentElement).appendChild(st);
                        } catch (_) {}
                    }
                    if (document.readyState === 'loading') {
                        document.addEventListener('DOMContentLoaded', applyDualBgCSS, { once: true });
                    } else {
                        applyDualBgCSS();
                    }
                })();
                """#,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        config.userContentController = userContent
        // WKUserScripts are now copied into WebKit; free host-side copies immediately (~10 MB RAM saved).
        DiscordUpdaterModule.shared.releaseTransientMemory()

        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        let webView = LockedViewportWKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = fullDesktopNativeShim
            ? DesktopIdentityScripts.desktopUserAgent
            : DesktopIdentityScripts.oauthUserAgent
        let bgEnabled = DiscordPreferences.shared.bgDisplayMode != .off
        webView.isOpaque = !bgEnabled
        webView.backgroundColor = bgEnabled ? .clear : discordDark
        webView.scrollView.backgroundColor = bgEnabled ? .clear : discordDark
        webView.scrollView.decelerationRate = .normal
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 1.0
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.uiDelegate = context.coordinator
        webView.navigationDelegate = context.coordinator

        let container = DesktopContainerView(webView: webView)
        container.controller = controller
        container.scaleMode = scaleMode
        container.customZoom = customZoom
        container.customZoomHeight = customZoomHeight
        context.coordinator.containerView = container

        // Reliable stealth gestures to open the Configuration UI directly:
        // 1) 1-finger TRIPLE tap (primary — works effortlessly one-handed anywhere on screen)
        // 2) 3-finger SINGLE tap fallback
        let oneFingerTripleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleOpenControlsGesture)
        )
        oneFingerTripleTap.numberOfTouchesRequired = 1
        oneFingerTripleTap.numberOfTapsRequired = 3
        oneFingerTripleTap.cancelsTouchesInView = false
        oneFingerTripleTap.delaysTouchesBegan = false
        oneFingerTripleTap.delegate = context.coordinator
        container.addGestureRecognizer(oneFingerTripleTap)

        let threeFingerTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleOpenControlsGesture)
        )
        threeFingerTap.numberOfTouchesRequired = 3
        threeFingerTap.numberOfTapsRequired = 1
        threeFingerTap.cancelsTouchesInView = false
        threeFingerTap.delaysTouchesBegan = false
        threeFingerTap.delegate = context.coordinator
        container.addGestureRecognizer(threeFingerTap)

        let capturedController = controller
        let capturedOpenControls = onOpenControls
        container.onZoomUpdated = { zoomW, zoomH, effectiveWidth, effectiveHeight in
            Task { @MainActor in
                if abs(capturedController.currentZoom - zoomW) > 0.001 {
                    capturedController.currentZoom = zoomW
                }
                if abs(capturedController.currentZoomHeight - zoomH) > 0.001 {
                    capturedController.currentZoomHeight = zoomH
                }
                if capturedController.effectiveDesktopWidth != effectiveWidth {
                    capturedController.effectiveDesktopWidth = effectiveWidth
                }
                if capturedController.effectiveDesktopHeight != effectiveHeight {
                    capturedController.effectiveDesktopHeight = effectiveHeight
                }
            }
        }
        container.onOpenControls = {
            Task { @MainActor in
                DiscordUtilsModule.shared.triggerLightHaptic()
                capturedOpenControls()
            }
        }
        container.onSendShortcut = { key, ctrl, shift, alt in
            Task { @MainActor in
                capturedController.sendShortcut(key: key, ctrl: ctrl, shift: shift, alt: alt)
            }
        }
        container.onReload = {
            Task { @MainActor in
                capturedController.reload()
            }
        }
        container.onAdjustZoom = { delta in
            Task { @MainActor in
                capturedController.adjustZoomSmooth(delta: delta)
            }
        }
        container.onResetZoom = {
            Task { @MainActor in
                DiscordPreferences.shared.scaleMode = .auto
                capturedController.applyZoom()
            }
        }

        controller.containerView = container
        context.coordinator.mainWebView = webView
        let coord = context.coordinator
        DiscordVoiceModule.shared.onNativeMicPCMChunk = { [weak coord] b64, sr in
            Task { @MainActor [weak coord] in
                coord?.enqueueNativeMicPCM(base64: b64, sampleRate: sr)
            }
        }
        DiscordVoiceModule.shared.onNativeDirectMicPCM = { samples, sr, dspApplied in
            DiscordNativeVoiceEngine.shared.enqueueNativeDirectMicPCM(
                monoSamples: samples,
                sampleRate: sr,
                dspApplied: dspApplied
            )
        }
        DiscordVoiceModule.shared.onNativeMicFailed = { [weak webView] in
            webView?.evaluateJavaScript(
                "if(window.__landerNativeMicFallback)window.__landerNativeMicFallback();",
                completionHandler: nil
            )
        }
        DiscordVoiceModule.shared.onBluetoothStateChanged = { [weak capturedController] _ in
            capturedController?.pushAudioRouteUpdate(switchLiveMic: false)
        }
        context.coordinator.anchorView = container
        DiscordClipsModule.shared.attachWebView(webView)
        container.applyKeyboardStealthState()

        if let pendingURL = controller.pendingDeepLinkURL {
            controller.pendingDeepLinkURL = nil
            var request = URLRequest(url: pendingURL)
            request.cachePolicy = .useProtocolCachePolicy
            webView.load(request)
            Task { @MainActor in
                capturedController.loadError = nil
                capturedController.isLoading = true
                capturedController.activeURLString = pendingURL.absoluteString
            }
        } else {
            let initialURL = releaseChannel.appURL
            var request = URLRequest(url: initialURL)
            request.cachePolicy = .useProtocolCachePolicy
            webView.load(request)
            Task { @MainActor in
                capturedController.loadError = nil
                capturedController.isLoading = true
                capturedController.activeURLString = initialURL.absoluteString
            }
        }

        return container
    }

    func updateUIView(_ uiView: DesktopContainerView, context: Context) {
        uiView.controller = controller
        uiView.syncZoomProperties(
            scaleMode: scaleMode,
            customZoom: customZoom,
            customZoomHeight: customZoomHeight
        )
        controller.containerView = uiView
        context.coordinator.mainWebView = uiView.webView
        context.coordinator.anchorView = uiView
    }

    static func dismantleUIView(_ uiView: DesktopContainerView, coordinator: Coordinator) {
        coordinator.cancelRevealFallback()
        coordinator.resetNativeMicIPC()
        coordinator.removeLifecycleObservers()
        coordinator.stopScreenShareCapture(sessionId: nil)
        DesktopContainerView.restoreKeyboardWindowsIfInactive()
        DiscordClipsModule.shared.attachWebView(nil)
        let contentController = uiView.webView.configuration.userContentController
        contentController.removeScriptMessageHandler(forName: DesktopIdentityScripts.nativeBridgeHandlerName)
        contentController.removeScriptMessageHandler(forName: DesktopIdentityScripts.audioStateHandlerName)
        contentController.removeScriptMessageHandler(forName: DesktopIdentityScripts.nativeFetchHandlerName)
        contentController.removeScriptMessageHandler(forName: DesktopIdentityScripts.nativeAudioPullHandlerName, contentWorld: .page)
        contentController.removeScriptMessageHandler(forName: DesktopIdentityScripts.opusTxHandlerName, contentWorld: .page)
        uiView.webView.stopLoading()
        uiView.webView.navigationDelegate = nil
        uiView.webView.uiDelegate = nil
        DiscordNativeAudioStreamer.shared.stopAll()
        DiscordNativeVoiceEngine.shared.stop()
        DiscordVoiceModule.shared.onNativeMicPCMChunk = nil
        DiscordVoiceModule.shared.onNativeDirectMicPCM = nil
        DiscordVoiceModule.shared.onNativeMicFailed = nil
        DiscordVoiceModule.shared.onBluetoothStateChanged = nil
        DiscordVoiceModule.shared.stopNativeMicCapture()
        if DiscordVoiceModule.shared.isCallActive {
            DiscordVoiceModule.shared.endCallAudio()
        }
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject,
        WKUIDelegate,
        WKNavigationDelegate,
        WKScriptMessageHandler,
        WKScriptMessageHandlerWithReply,
        WKDownloadDelegate,
        UIGestureRecognizerDelegate
    {
        let controller: DesktopWebController
        let onOpenControls: () -> Void
        let onToggleZoomPill: () -> Void
        let onRequireWebViewReload: () -> Void

        weak var mainWebView: WKWebView?
        weak var anchorView: UIView?
        weak var containerView: DesktopContainerView?

        private var activeDownloads: [ObjectIdentifier: WKDownload] = [:]
        private var downloadDestinations: [ObjectIdentifier: URL] = [:]
        private var didRequestNotifications = false
        private var recentProcessCrashDates: [Date] = []
        private var revealFallbackTask: Task<Void, Never>?
        private var lastStableURL: URL? = nil
        private var pendingBackgroundRecoveryURL: URL? = nil
        private var foregroundObserver: NSObjectProtocol? = nil
        private var screenCaptureObserver: NSObjectProtocol? = nil
        private var memoryWarningObserver: NSObjectProtocol? = nil
        private var periodicMemoryTrimTask: Task<Void, Never>? = nil

        // Full-Screen Keyboard-Free Go Live Screen Share Capture State
        private var activeScreenShareSessionId: String? = nil
        private var screenShareTargetWidth: Int = 540
        private var screenShareFrameIntervalNs: UInt64 = 200_000_000
        private var screenShareTask: Task<Void, Never>? = nil
        private var screenShareAwaitingAck: Bool = false
        private var screenShareLastPushAt: CFAbsoluteTime = 0
        private var isRemoteVideoActive: Bool = false
        private var memoryPressureThrottled: Bool = false
        private var screenSharePauseUntil: CFAbsoluteTime = 0
        private var lastVcChatMemPurgeAt: CFAbsoluteTime = 0

        // v12.37 Zero-Drop 20 ms FIFO Native Mic IPC Batcher (320 ms cushion + anti-background-hang guard!)
        private var nativeMicIPCInFlight: Bool = false
        private var nativeMicIPCStartedAt: CFAbsoluteTime = 0
        private var nativeMicIPCSeq: UInt64 = 0
        private var pendingNativeMicQueue: [(b64: String, sr: Double)] = []
        private var nativeMicCoalesceWork: DispatchWorkItem? = nil
        private var crashRecoveryTask: Task<Void, Never>? = nil

        func resetNativeMicIPC() {
            nativeMicIPCSeq &+= 1
            nativeMicIPCInFlight = false
            nativeMicIPCStartedAt = 0
            nativeMicCoalesceWork?.cancel()
            nativeMicCoalesceWork = nil
            pendingNativeMicQueue.removeAll(keepingCapacity: true)
            crashRecoveryTask?.cancel()
            crashRecoveryTask = nil
        }

        func enqueueNativeMicPCM(base64: String, sampleRate: Double) {
            guard mainWebView != nil, !base64.isEmpty else { return }
            let now = CFAbsoluteTimeGetCurrent()
            if nativeMicIPCInFlight && nativeMicIPCStartedAt > 0 && (now - nativeMicIPCStartedAt) > 0.45 {
                // Recover cleanly if iOS background throttling stalled an old callAsyncJavaScript completion
                nativeMicIPCInFlight = false
                nativeMicIPCStartedAt = 0
            }
            // Keep a continuous FIFO queue (up to 16 chunks = 320 ms @ 20 ms/chunk)
            if pendingNativeMicQueue.count >= 16 {
                pendingNativeMicQueue.removeFirst(pendingNativeMicQueue.count - 15)
            }
            pendingNativeMicQueue.append((base64, sampleRate))
            if nativeMicIPCInFlight {
                return
            }
            // v12.38: Coalesce 2x 20 ms chunks into 1x 40 ms XPC call (cuts WebKit main-thread XPC wakes in HALF: 50/s -> 25/s!)
            if pendingNativeMicQueue.count >= 2 {
                nativeMicCoalesceWork?.cancel()
                nativeMicCoalesceWork = nil
                let batch = pendingNativeMicQueue
                pendingNativeMicQueue.removeAll(keepingCapacity: true)
                dispatchNativeMicBatch(batch)
            } else if nativeMicCoalesceWork == nil {
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    self.nativeMicCoalesceWork = nil
                    guard !self.nativeMicIPCInFlight, !self.pendingNativeMicQueue.isEmpty else { return }
                    let batch = self.pendingNativeMicQueue
                    self.pendingNativeMicQueue.removeAll(keepingCapacity: true)
                    self.dispatchNativeMicBatch(batch)
                }
                nativeMicCoalesceWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.026, execute: work)
            }
        }

        private func dispatchNativeMicBatch(_ batch: [(b64: String, sr: Double)]) {
            guard let wv = mainWebView, !batch.isEmpty else {
                nativeMicIPCInFlight = false
                nativeMicIPCStartedAt = 0
                pendingNativeMicQueue.removeAll(keepingCapacity: true)
                return
            }
            nativeMicIPCSeq &+= 1
            let seq = nativeMicIPCSeq
            nativeMicIPCInFlight = true
            nativeMicIPCStartedAt = CFAbsoluteTimeGetCurrent()
            let payload: [[String: Any]] = batch.map { item in
                ["b": item.b64, "s": max(8000, Int(round(item.sr)))]
            }
            // v12.37: Pass batch via arguments (callAsyncJavaScript) -> 1 single XPC call, seq-guarded against stale background completions!
            wv.callAsyncJavaScript(
                "if(window.__landerPushNativeMicBatch)window.__landerPushNativeMicBatch(items);else if(window.__landerPushNativeMicPCM&&items.length)window.__landerPushNativeMicPCM(items[items.length-1].b,items[items.length-1].s);",
                arguments: ["items": payload],
                in: nil,
                in: .page
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.nativeMicIPCSeq == seq else { return }
                    if !self.pendingNativeMicQueue.isEmpty {
                        let nextBatch = self.pendingNativeMicQueue
                        self.pendingNativeMicQueue.removeAll(keepingCapacity: true)
                        self.dispatchNativeMicBatch(nextBatch)
                    } else {
                        self.nativeMicIPCInFlight = false
                        self.nativeMicIPCStartedAt = 0
                    }
                }
            }
        }

        init(
            controller: DesktopWebController,
            onOpenControls: @escaping () -> Void,
            onToggleZoomPill: @escaping () -> Void,
            onRequireWebViewReload: @escaping () -> Void
        ) {
            self.controller = controller
            self.onOpenControls = onOpenControls
            self.onToggleZoomPill = onToggleZoomPill
            self.onRequireWebViewReload = onRequireWebViewReload
            super.init()
            installLifecycleObservers()
        }

        private func installLifecycleObservers() {
            foregroundObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.controller.isScreenCaptured = UIScreen.main.isCaptured
                    self.controller.pushHookStreamModeUpdate()
                    self.resumeAfterBackgroundTerminationIfNeeded()
                }
            }

            screenCaptureObserver = NotificationCenter.default.addObserver(
                forName: UIScreen.capturedDidChangeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.controller.isScreenCaptured = UIScreen.main.isCaptured
                    self.controller.pushHookStreamModeUpdate()
                }
            }

            memoryWarningObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.activeScreenShareSessionId != nil {
                        self.memoryPressureThrottled = true
                        self.screenSharePauseUntil = CFAbsoluteTimeGetCurrent() + 2.5
                    }
                    self.containerView?.engageLowMemorySafeMode()
                    self.trimTransientMemory(includeWebMemory: true, purgeWebKitMemoryCache: true, lowMem: true)
                }
            }

            periodicMemoryTrimTask?.cancel()
            periodicMemoryTrimTask = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 60_000_000_000)
                    guard !Task.isCancelled, let self else { break }
                    if UIApplication.shared.applicationState == .active {
                        // Trim host URLCache only; do NOT wipe WKWebsiteDataTypeMemoryCache on a timer
                        // (wiping it forces Discord to constantly re-download & re-decode visible avatars/icons).
                        URLCache.shared.removeAllCachedResponses()
                        _ = self.mainWebView
                    }
                }
            }
        }

        private func trimTransientMemory(includeWebMemory: Bool, purgeWebKitMemoryCache: Bool = false, lowMem: Bool = false) {
            URLCache.shared.removeAllCachedResponses()
            DiscordUpdaterModule.shared.releaseTransientMemory()
            DiscordVoiceModule.shared.clearSFXCache()
            DiscordRustBridge.shared.cacheClear()
            if purgeWebKitMemoryCache {
                WKWebsiteDataStore.default().removeData(
                    ofTypes: [WKWebsiteDataTypeMemoryCache],
                    modifiedSince: Date(timeIntervalSince1970: 0)
                ) {}
            }
            if includeWebMemory {
                // DesktopIdentityScripts.relieveMemoryJS() invokes window.__landerTrimWebMemory()
                mainWebView?.evaluateJavaScript(
                    DesktopIdentityScripts.relieveMemoryJS(lowMem: lowMem),
                    completionHandler: nil
                )
            }
        }

        func removeLifecycleObservers() {
            periodicMemoryTrimTask?.cancel()
            periodicMemoryTrimTask = nil
            if let obs = foregroundObserver {
                NotificationCenter.default.removeObserver(obs)
                foregroundObserver = nil
            }
            if let obs = screenCaptureObserver {
                NotificationCenter.default.removeObserver(obs)
                screenCaptureObserver = nil
            }
            if let obs = memoryWarningObserver {
                NotificationCenter.default.removeObserver(obs)
                memoryWarningObserver = nil
            }
        }

        private func resumeAfterBackgroundTerminationIfNeeded() {
            guard let recoveryURL = pendingBackgroundRecoveryURL, let webView = mainWebView else {
                return
            }
            pendingBackgroundRecoveryURL = nil
            controller.loadError = nil
            controller.isLoading = true
            var request = URLRequest(url: recoveryURL)
            request.cachePolicy = .useProtocolCachePolicy
            webView.load(request)
        }

        func cancelRevealFallback() {
            revealFallbackTask?.cancel()
            revealFallbackTask = nil
        }

        private func scheduleRevealFallback() {
            cancelRevealFallback()
            revealFallbackTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 600_000_000)
                guard !Task.isCancelled, let self else { return }
                self.revealFallbackTask = nil
                if self.controller.isLoading {
                    self.controller.isLoading = false
                    self.controller.applyZoom()
                }
            }
        }

        // MARK: Full-Screen Keyboard-Free Go Live Screen Share Engine

        func startScreenShareCapture(sessionId: String, width: Int, fps: Int) {
            stopScreenShareCapture(sessionId: nil)
            // Shed caches proactively before H.264 encoder + snapshot pipeline starts
            trimTransientMemory(includeWebMemory: true)

            activeScreenShareSessionId = sessionId
            // v10.13 ZERO-CRASH CRISP GO LIVE PIPELINE:
            // Paired with createImageBitmap + bmp.close() (zero WebKit MemoryCache leak):
            // 720p -> 960px / 1080p & Source -> 1152px @ 8-10 FPS, JPEG 0.68 (crisp text + tiny RAM),
            // gracefully dropping to 720px @ 5 FPS (JPEG 0.54) on dual-stream or memory pressure,
            // and pausing 2s on didReceiveMemoryWarning so iOS Jetsam NEVER kills WebContent!
            screenShareTargetWidth = max(720, min(1920, width))
            let clampedFps = max(8, min(30, fps))
            screenShareFrameIntervalNs = UInt64(1_000_000_000 / clampedFps)
            screenShareAwaitingAck = false
            screenShareLastPushAt = 0
            memoryPressureThrottled = false
            screenSharePauseUntil = 0
            controller.isScreenSharing = true
            controller.pushHookStreamModeUpdate()
            UIApplication.shared.isIdleTimerDisabled = true

            screenShareTask = Task { @MainActor [weak self] in
                // Allow stealth CSS to hide any in-page overlays before frame 0 is captured
                try? await Task.sleep(nanoseconds: 35_000_000)
                while !Task.isCancelled {
                    guard let self,
                          let currentId = self.activeScreenShareSessionId,
                          currentId == sessionId,
                          let webView = self.mainWebView else {
                        break
                    }

                    // If iOS fired a memory warning, pause snapshots for 2s so Jetsam reclaims RAM cleanly
                    let nowTs = CFAbsoluteTimeGetCurrent()
                    if nowTs < self.screenSharePauseUntil {
                        try? await Task.sleep(nanoseconds: 200_000_000)
                        continue
                    }

                    // Adaptive backpressure: wait for JS bitmap decode + draw ack (with 650ms watchdog)
                    if self.screenShareAwaitingAck && (nowTs - self.screenShareLastPushAt) < 0.65 {
                        try? await Task.sleep(nanoseconds: 28_000_000)
                        continue
                    }

                    let dualStreamThrottle = self.isRemoteVideoActive || self.memoryPressureThrottled
                    let frameWidthPx = self.memoryPressureThrottled
                        ? min(self.screenShareTargetWidth, 768)
                        : (dualStreamThrottle ? min(self.screenShareTargetWidth, 960) : self.screenShareTargetWidth)
                    let displayScale = max(1.0, Double(webView.window?.screen.scale ?? UIScreen.main.scale))
                    // WKSnapshotConfiguration.snapshotWidth is in points (multiplied by Retina scale -> px).
                    // Dividing by displayScale gives exact 1:1 native pixels with 9x less RAM!
                    let snapshotWidthPt = max(320, Int(round(Double(frameWidthPx) / displayScale)))
                    let jpegQuality: CGFloat = self.memoryPressureThrottled ? 0.62 : (dualStreamThrottle ? 0.72 : (self.screenShareTargetWidth >= 1400 ? 0.82 : 0.80))
                    let targetIntervalNs: UInt64 = self.memoryPressureThrottled ? 125_000_000 : (dualStreamThrottle ? 100_000_000 : self.screenShareFrameIntervalNs)

                    let tickStart = CFAbsoluteTimeGetCurrent()
                    let config = WKSnapshotConfiguration()
                    config.afterScreenUpdates = false
                    config.snapshotWidth = NSNumber(value: snapshotWidthPt)

                    // WKWebView.takeSnapshot captures ONLY the virtual PC monitor from GPU compositor:
                    // iOS keyboard & SecureStealthOverlay (Hook / HUD / Control Center) are 100% excluded!
                    let snapshotImage: UIImage? = await withCheckedContinuation { continuation in
                        webView.takeSnapshot(with: config) { image, _ in
                            continuation.resume(returning: image)
                        }
                    }

                    if Task.isCancelled || self.activeScreenShareSessionId != sessionId {
                        break
                    }

                    if let image = snapshotImage {
                        let base64JPEG: String? = await withCheckedContinuation { continuation in
                            DispatchQueue.global(qos: .userInitiated).async {
                                autoreleasepool {
                                    if let data = image.jpegData(compressionQuality: jpegQuality), !data.isEmpty {
                                        continuation.resume(returning: data.base64EncodedString())
                                    } else {
                                        continuation.resume(returning: nil)
                                    }
                                }
                            }
                        }

                        if Task.isCancelled || self.activeScreenShareSessionId != sessionId {
                            break
                        }

                        if let b64 = base64JPEG {
                            self.screenShareAwaitingAck = true
                            self.screenShareLastPushAt = CFAbsoluteTimeGetCurrent()
                            autoreleasepool {
                                let dataURL = "data:image/jpeg;base64,\(b64)"
                                webView.callAsyncJavaScript(
                                    "if(window.__landerPushScreenFrame)window.__landerPushScreenFrame(sid,url);",
                                    arguments: ["sid": sessionId, "url": dataURL],
                                    in: nil,
                                    in: .page,
                                    completionHandler: nil
                                )
                            }
                        }
                    }

                    let elapsedNs = UInt64(max(0.0, (CFAbsoluteTimeGetCurrent() - tickStart) * 1_000_000_000))
                    let minBreatherNs: UInt64 = 25_000_000
                    let sleepNs = elapsedNs < targetIntervalNs ? max(minBreatherNs, targetIntervalNs - elapsedNs) : minBreatherNs
                    try? await Task.sleep(nanoseconds: sleepNs)
                }
            }
        }

        func handleScreenShareAck(sessionId: String) {
            if activeScreenShareSessionId == sessionId {
                screenShareAwaitingAck = false
            }
        }

        func stopScreenShareCapture(sessionId: String?) {
            if let sessionId, activeScreenShareSessionId != sessionId {
                return
            }
            screenShareTask?.cancel()
            screenShareTask = nil
            activeScreenShareSessionId = nil
            screenShareAwaitingAck = false
            memoryPressureThrottled = false
            screenSharePauseUntil = 0
            if controller.isScreenSharing {
                controller.isScreenSharing = false
            }
            controller.pushHookStreamModeUpdate()
            UIApplication.shared.isIdleTimerDisabled =
                DiscordPreferences.shared.keepScreenAwake || DiscordClipsModule.shared.isRecording
        }

        // MARK: Gesture Handling

        @objc func handleOpenControlsGesture() {
            DiscordUtilsModule.shared.triggerContextMenuHaptic()
            onOpenControls()
        }

        @objc func handleZoomPillToggleGesture() {
            DiscordUtilsModule.shared.triggerContextMenuHaptic()
            onToggleZoomPill()
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }

        // MARK: WKScriptMessageHandler

        private nonisolated static func isStrictDiscordHost(_ rawHost: String) -> Bool {
            let host = rawHost.lowercased()
            return host == "discord.com"
                || host == "discordapp.com"
                || host.hasSuffix(".discord.com")
                || host.hasSuffix(".discordapp.com")
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.frameInfo.isMainFrame,
                  Self.isStrictDiscordHost(message.frameInfo.securityOrigin.host) else {
                return
            }
            switch message.name {
            case DesktopIdentityScripts.nativeBridgeHandlerName:
                handleDiscordNativeMessage(message.body, webView: message.webView)

            case DesktopIdentityScripts.audioStateHandlerName:
                handleAudioStateMessage(message.body)

            case DesktopIdentityScripts.nativeFetchHandlerName:
                handleNativeFetchMessage(message.body, webView: message.webView)

            default:
                break
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage,
            replyHandler: @escaping (Any?, String?) -> Void
        ) {
            guard message.frameInfo.isMainFrame,
                  Self.isStrictDiscordHost(message.frameInfo.securityOrigin.host),
                  let body = message.body as? [String: Any] else {
                replyHandler(["ok": false, "eof": true], nil)
                return
            }
            if message.name == DesktopIdentityScripts.opusTxHandlerName {
                let op = (body["op"] as? String) ?? "encode"
                let br = Int32((body["bitrate"] as? NSNumber)?.intValue ?? 510_000)
                switch op {
                case "init":
                    let ok = DiscordRustBridge.shared.initShakazOpus(bitrateBps: br)
                    replyHandler(["ok": ok, "bitrate": Int(br)], nil)
                case "stats", "nativeStats":
                    let js = DiscordRustBridge.shared.shakazOpusStatsJSON()
                    let njs = DiscordNativeVoiceEngine.shared.statsJSON()
                    replyHandler([
                        "ok": true,
                        "stats": js,
                        "nativeStats": njs,
                        "nativeReady": DiscordNativeVoiceEngine.shared.isTransportReady
                    ], nil)
                case "nativeStart":
                    let ep = (body["endpoint"] as? String) ?? ""
                    let sid = (body["serverId"] as? String) ?? ""
                    let cid = (body["channelId"] as? String) ?? sid
                    let uid = (body["userId"] as? String) ?? ""
                    let sess = (body["sessionId"] as? String) ?? ""
                    let tok = (body["token"] as? String) ?? ""
                    let gwVer = (body["gatewayVersion"] as? NSNumber)?.intValue ?? 8
                    DiscordNativeVoiceEngine.shared.setRemoteGainPercent(
                        DiscordPreferences.shared.remoteVoiceBoostPercent
                    )
                    DiscordNativeVoiceEngine.shared.start(
                        endpoint: ep,
                        serverId: sid,
                        channelId: cid,
                        userId: uid,
                        sessionId: sess,
                        token: tok,
                        gatewayVersion: gwVer
                    )
                    replyHandler(["ok": true], nil)
                case "nativeStop":
                    let reason = (body["reason"] as? String) ?? ""
                    let code = (body["code"] as? NSNumber)?.intValue ?? 1000
                    let preserveErr = (code >= 4000) || !reason.isEmpty
                    DiscordNativeVoiceEngine.shared.stop(reason: reason, preserveError: preserveErr)
                    replyHandler(["ok": true], nil)
                case "nativeTrace":
                    let stage = (body["stage"] as? String) ?? "trace"
                    let detail = (body["detail"] as? String) ?? ""
                    let isErr = (body["isError"] as? NSNumber)?.boolValue ?? false
                    DiscordNativeVoiceEngine.shared.recordJSBridgeTrace(stage: stage, detail: detail, isError: isErr)
                    replyHandler(["ok": true], nil)
                case "nativeState":
                    let sMute = body["selfMute"] as? Bool
                    let sDeaf = body["selfDeaf"] as? Bool
                    let rGain = (body["remoteGain"] as? NSNumber)?.floatValue
                    let vAuto = body["vadAuto"] as? Bool
                    let vThresh = (body["vadThresholdDb"] as? NSNumber)?.floatValue
                    let mp3On = body["mp3Playing"] as? Bool
                    let nsOn = body["noiseSuppression"] as? Bool
                    let ncOn = body["noiseCancellation"] as? Bool
                    let ecOn = body["echoCancellation"] as? Bool
                    let agcOn = body["autoGainControl"] as? Bool
                    let webSpk = body["discordWebSpeaking"] as? Bool
                    let webSpkKnown = body["discordWebSpeakingKnown"] as? Bool
                    DiscordNativeVoiceEngine.shared.setAudioState(
                        selfMute: sMute,
                        selfDeaf: sDeaf,
                        remoteGain: rGain,
                        vadAuto: vAuto,
                        vadThresholdDb: vThresh,
                        mp3Playing: mp3On,
                        noiseSuppression: nsOn,
                        noiseCancellation: ncOn,
                        echoCancellation: ecOn,
                        autoGainControl: agcOn,
                        discordWebSpeaking: webSpk,
                        discordWebSpeakingKnown: webSpkKnown
                    )
                    replyHandler(["ok": true], nil)
                case "nativeUserAudio":
                    if let bulkJson = body["json"] as? String, !bulkJson.isEmpty {
                        DiscordNativeVoiceEngine.shared.setUsersAudioJSON(bulkJson)
                    } else if let uidStr = body["userId"] as? String, let uid = UInt64(uidStr) {
                        let muted = (body["muted"] as? NSNumber)?.boolValue ?? false
                        let vol = (body["volume"] as? NSNumber)?.floatValue ?? 1.0
                        DiscordNativeVoiceEngine.shared.setUserAudio(userId: uid, muted: muted, volume: vol)
                    } else if let uidNum = body["userId"] as? NSNumber {
                        let uid = uidNum.uint64Value
                        let muted = (body["muted"] as? NSNumber)?.boolValue ?? false
                        let vol = (body["volume"] as? NSNumber)?.floatValue ?? 1.0
                        DiscordNativeVoiceEngine.shared.setUserAudio(userId: uid, muted: muted, volume: vol)
                    }
                    replyHandler(["ok": true], nil)
                case "nativePoll":
                    replyHandler([
                        "ok": true,
                        "events": DiscordNativeVoiceEngine.shared.drainPendingEvents(),
                        "ready": DiscordNativeVoiceEngine.shared.isTransportReady,
                        "active": DiscordNativeVoiceEngine.shared.isActive,
                        "stats": DiscordNativeVoiceEngine.shared.statsJSON()
                    ], nil)
                default:
                    guard let pcmB64 = body["pcm"] as? String, !pcmB64.isEmpty else {
                        replyHandler(["ok": false], nil)
                        return
                    }
                    let gain = (body["gain"] as? NSNumber)?.floatValue ?? 1.0
                    let wantLoopback = (body["loopback"] as? NSNumber)?.boolValue ?? false
                    let txSource = (body["src"] as? String) ?? "legacy"
                    let nativeReady = DiscordNativeVoiceEngine.shared.isTransportReady
                    if nativeReady && !wantLoopback {
                        // Fast non-blocking batched Float32 UDP enqueue -> 20.00ms Swift RTP pacer!
                        DiscordNativeVoiceEngine.shared.sendTxPCMBase64(
                            pcmB64,
                            txGain: gain,
                            bitrateBps: br,
                            source: txSource
                        ) { peakDb in
                            replyHandler([
                                "ok": true,
                                "nativeTx": true,
                                "peakDb": Double(peakDb),
                                "decPeakDb": Double(peakDb)
                            ], nil)
                        }
                        return
                    }
                    if nativeReady {
                        DiscordNativeVoiceEngine.shared.sendTxPCMBase64(
                            pcmB64,
                            txGain: gain,
                            bitrateBps: br,
                            source: txSource
                        )
                    }
                    DiscordRustBridge.shared.encodeShakazOpusFrameAsync(
                        pcmBase64: pcmB64,
                        txGain: gain,
                        bitrateBps: br,
                        wantLoopbackPCM: wantLoopback
                    ) { payload in
                        var out = payload
                        out["nativeTx"] = nativeReady
                        DispatchQueue.main.async {
                            replyHandler(out, nil)
                        }
                    }
                }
                return
            }
            guard message.name == DesktopIdentityScripts.nativeAudioPullHandlerName else {
                replyHandler(["ok": false, "eof": true], nil)
                return
            }
            let op = (body["op"] as? String) ?? "pull"
            let slot = (body["slot"] as? NSNumber)?.intValue ?? 1
            switch op {
            case "reset":
                DiscordNativeAudioStreamer.shared.resetSession(slot: slot)
                replyHandler(["ok": true], nil)

            case "seek":
                let sec = (body["seconds"] as? NSNumber)?.doubleValue ?? 0.0
                DiscordNativeAudioStreamer.shared.seekSession(slot: slot, toSeconds: sec) { payload in
                    DispatchQueue.main.async {
                        replyHandler(payload, nil)
                    }
                }

            case "stop":
                if body["slot"] != nil {
                    DiscordNativeAudioStreamer.shared.stopStreaming(slot: slot)
                } else {
                    DiscordNativeAudioStreamer.shared.stopAll()
                }
                replyHandler(["ok": true], nil)

            case "rawFile":
                DiscordNativeAudioStreamer.shared.readRawFileForWebFallback(slot: slot) { payload in
                    DispatchQueue.main.async {
                        replyHandler(payload, nil)
                    }
                }

            default:
                let loop = (body["loop"] as? NSNumber)?.boolValue ?? true
                DiscordNativeAudioStreamer.shared.pullNextPCMChunk(slot: slot, loop: loop) { payload in
                    DispatchQueue.main.async {
                        replyHandler(payload, nil)
                    }
                }
            }
        }

        private func handleDiscordNativeMessage(_ rawBody: Any, webView: WKWebView?) {
            guard let body = rawBody as? [String: Any],
                  let type = body["type"] as? String else {
                return
            }

            switch type {
            case "appReady":
                guard webView === mainWebView else { return }
                cancelRevealFallback()
                if controller.isLoading {
                    controller.isLoading = false
                }
                controller.applyZoom()
                controller.pushHookVisibilityUpdate()
                controller.pushHookStreamModeUpdate()
                if DiscordPreferences.shared.rpcEnabled {
                    controller.pushRPCUpdate()
                }

            case "settingSet":
                if let key = body["key"] as? String, !key.isEmpty {
                    let rawValue = body["value"]
                    let resolvedValue: Any? = (rawValue is NSNull) ? nil : rawValue
                    DesktopSettingsStore.shared.set(key: key, value: resolvedValue)
                }

            case "spellcheckLearn":
                if let word = body["word"] as? String, !word.isEmpty {
                    DiscordSpellcheckModule.shared.learnWord(word)
                }

            case "voiceSFX":
                guard DiscordPreferences.shared.soundEffectsEnabled else { break }
                if let rawEffect = body["effect"] as? String,
                   let effect = Self.resolveSoundEffect(rawEffect) {
                    DiscordVoiceModule.shared.playSoundEffect(effect)
                }

            case "clipToggle":
                DiscordClipsModule.shared.toggleRecording()
            case "openControls":
                onOpenControls()
            case "toggleZoomPill":
                onToggleZoomPill()
            case "toggleHook":
                DiscordPreferences.shared.hookVisible.toggle()

            case "haptic":
                let style = (body["style"] as? String) ?? "light"
                if style == "contextMenu" {
                    DiscordUtilsModule.shared.triggerContextMenuHaptic()
                } else {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                }

            case "badge":
                let count = (body["count"] as? NSNumber)?.intValue ?? 0
                DiscordUtilsModule.shared.updateBadgeCount(max(0, count))

            case "notification":
                let title = (body["title"] as? String) ?? "Discord"
                let msgBody = (body["body"] as? String) ?? ""
                let tag = body["tag"] as? String
                DiscordUtilsModule.shared.postDesktopNotification(
                    title: title,
                    body: msgBody,
                    tag: tag
                )

            case "clipboardCopy":
                if let text = body["text"] as? String {
                    DiscordMediaModule.shared.copyText(text)
                }

            case "clipboardCopyImage":
                if let base64Raw = body["base64"] as? String {
                    DiscordMediaModule.shared.copyImage(base64: base64Raw)
                }

            case "saveFile":
                let rawName = (body["filename"] as? String) ?? "discord-file"
                if let base64Raw = body["base64"] as? String {
                    DiscordMediaModule.shared.saveBase64File(
                        filename: rawName,
                        base64: base64Raw,
                        from: anchorView
                    )
                }

            case "setZoomFactor":
                // v10.16: Ignore Discord's internal setZoomFactor(1.0) calls!
                // Discord triggers setZoomFactor(1.0) on UI/Settings interactions, which previously overwrote
                // prefs.customZoom = 1.0 and snapped 1080p/2K/4K resolutions back to ~720p out of nowhere.
                break

            case "powerSaveBlocker":
                let enabled = (body["enabled"] as? NSNumber)?.boolValue ?? false
                UIApplication.shared.isIdleTimerDisabled = enabled || DiscordPreferences.shared.keepScreenAwake

            case "screenShareStart":
                if let sessionId = body["sessionId"] as? String, !sessionId.isEmpty {
                    let width = (body["width"] as? NSNumber)?.intValue ?? 1280
                    let fps = (body["fps"] as? NSNumber)?.intValue ?? 15
                    startScreenShareCapture(sessionId: sessionId, width: width, fps: fps)
                }

            case "screenShareUpdate":
                if let sessionId = body["sessionId"] as? String, sessionId == activeScreenShareSessionId {
                    if let width = (body["width"] as? NSNumber)?.intValue {
                        screenShareTargetWidth = max(720, min(1920, width))
                    }
                    if let fps = (body["fps"] as? NSNumber)?.intValue {
                        let clampedFps = max(8, min(30, fps))
                        screenShareFrameIntervalNs = UInt64(1_000_000_000 / clampedFps)
                    }
                }

            case "screenShareAck":
                if let sessionId = body["sessionId"] as? String {
                    handleScreenShareAck(sessionId: sessionId)
                }

            case "screenShareStop":
                let sessionId = body["sessionId"] as? String
                stopScreenShareCapture(sessionId: sessionId)

            case "remoteVideoState":
                let active = (body["active"] as? NSNumber)?.boolValue ?? false
                isRemoteVideoActive = active
                if active && activeScreenShareSessionId != nil {
                    trimTransientMemory(includeWebMemory: true)
                }

            case "nativeAudioStart":
                let slot = (body["slot"] as? NSNumber)?.intValue ?? 1
                DiscordNativeAudioStreamer.shared.resetSession(slot: slot)

            case "nativeAudioStop":
                if let slot = (body["slot"] as? NSNumber)?.intValue {
                    DiscordNativeAudioStreamer.shared.stopStreaming(slot: slot)
                } else {
                    DiscordNativeAudioStreamer.shared.stopAll()
                }

            case "relaunch":
                stopScreenShareCapture(sessionId: nil)
                DiscordNativeAudioStreamer.shared.stopAll()
                controller.reload()

            default:
                break
            }
        }

        private func handleAudioStateMessage(_ rawBody: Any) {
            guard let body = rawBody as? [String: Any],
                  let event = body["event"] as? String else {
                return
            }

            let prefs = DiscordPreferences.shared
            switch event {
            case "startNativeMic":
                resetNativeMicIPC()
                DiscordVoiceModule.shared.startNativeMicCapture()

            case "stopNativeMic":
                resetNativeMicIPC()
                DiscordVoiceModule.shared.stopNativeMicCapture()

            case "syncNativeMicDsp":
                let nsOn = body["ns"] as? Bool
                let ecOn = body["ec"] as? Bool
                let agcOn = body["agc"] as? Bool
                let vadAuto = body["vadAuto"] as? Bool
                let vadThresh = (body["vadThreshDb"] as? NSNumber)?.floatValue
                let hookBusy = body["hookBusy"] as? Bool
                DiscordVoiceModule.shared.updateNativeMicVoiceGate(
                    vadAuto: vadAuto,
                    vadThresholdDb: vadThresh
                )
                DiscordVoiceModule.shared.updateNativeMicVoiceProcessing(
                    noiseSuppression: nsOn,
                    echoCancellation: ecOn,
                    autoGainControl: agcOn,
                    hookBusy: hookBusy
                )

            case "callStarting":
                DiscordVoiceModule.shared.prepareAndBeginCallAudio(
                    mode: prefs.callAudioMode,
                    speakerPreferred: prefs.speakerRoutePreferred
                )

            case "callStarted":
                // v10.21: NEVER evaluate JS memory trims right in the middle of WebRTC ICE handshake!
                // v10.31: Free host-side URLCache & updater caches silently for extra Jetsam headroom during VC.
                URLCache.shared.removeAllCachedResponses()
                DiscordUpdaterModule.shared.releaseTransientMemory()
                DiscordVoiceModule.shared.beginCallAudio(
                    mode: prefs.callAudioMode,
                    speakerPreferred: prefs.speakerRoutePreferred
                )

            case "chatNavInVC":
                // v10.31 ANTI-JETSAM VC CHAT SWITCH:
                // When opening a chat channel while in VC, trim host URLCache immediately and on <=6.5 GB iPhones
                // purge WebKit decoded bitmap MemoryCache (rate-limited) so opening GIF/media chats NEVER hits Jetsam!
                // v12.13: NEVER purge WKWebsiteDataTypeMemoryCache on a channel switch (it wiped decoded
                // avatars/icons/emojis mid-render = the channel-switch lag). Only real memory warnings purge it.
                URLCache.shared.removeAllCachedResponses()

            case "callEnded":
                resetNativeMicIPC()
                DiscordVoiceModule.shared.endCallAudio()
                trimTransientMemory(includeWebMemory: false)

            case "deviceRoute":
                let inputHint = body["inputHint"] as? String
                let outputHint = body["outputHint"] as? String
                DiscordVoiceModule.shared.handleDiscordDeviceSelection(
                    inputHint: inputHint,
                    outputHint: outputHint
                )

            default:
                break
            }
        }

        private func handleNativeFetchMessage(_ rawBody: Any, webView: WKWebView?) {
            guard let body = rawBody as? [String: Any],
                  let id = body["id"] as? String,
                  let urlString = body["url"] as? String else {
                return
            }

            let method = (body["method"] as? String) ?? "GET"
            let headers = (body["headers"] as? [String: String]) ?? [:]
            let bodyBase64 = body["bodyBase64"] as? String
            let targetWebView = webView ?? mainWebView

            DiscordMediaModule.shared.performFetch(
                urlString: urlString,
                method: method,
                headers: headers,
                bodyBase64: bodyBase64
            ) { [weak targetWebView] response in
                Task { @MainActor [weak targetWebView] in
                    guard let targetWebView,
                          let encodedData = try? JSONEncoder().encode(response),
                          let rawResponseJSON = String(data: encodedData, encoding: .utf8) else {
                        return
                    }
                    // v10.15: Pass JSON via callAsyncJavaScript arguments so JSC never compiles large payloads into CodeCache!
                    targetWebView.callAsyncJavaScript(
                        "if(typeof window.__landerResolveNativeFetch==='function'){window.__landerResolveNativeFetch(id,rawJson);}",
                        arguments: ["id": id, "rawJson": rawResponseJSON],
                        in: nil,
                        in: .page,
                        completionHandler: nil
                    )
                }
            }
        }

        private static func resolveSoundEffect(_ raw: String) -> DiscordSoundEffect? {
            if let exact = DiscordSoundEffect(rawValue: raw) {
                return exact
            }
            switch raw.lowercased() {
            case "mute", "self_mute":
                return .mute
            case "unmute", "self_unmute":
                return .unmute
            case "deafen", "self_deafen":
                return .deafen
            case "undeafen", "self_undeafen":
                return .undeafen
            case "calljoin", "call_join", "user_join", "join":
                return .callJoin
            case "callleave", "call_leave", "user_leave", "leave", "disconnect":
                return .callLeave
            default:
                return nil
            }
        }

        // MARK: Host Allowlist & Navigation Helpers

        private func hostMatches(_ host: String, domain: String) -> Bool {
            host == domain || host.hasSuffix("." + domain)
        }

        private func isStrictDiscordOrigin(_ host: String) -> Bool {
            let lower = host.lowercased()
            return hostMatches(lower, domain: "discord.com")
                || hostMatches(lower, domain: "discordapp.com")
        }

        private func isAllowedInAppHost(_ host: String) -> Bool {
            let lower = host.lowercased()
            let allowedDomains = [
                "discord.com",
                "discordapp.com",
                "discord.gg",
                "hcaptcha.com",
                "cloudflare.com",
                "challenges.cloudflare.com",
                "stripe.com",
                "stripe.network",
                "accounts.google.com",
                "apis.google.com",
                "appleid.apple.com",
                "idmsa.apple.com"
            ]
            return allowedDomains.contains { hostMatches(lower, domain: $0) }
        }

        private func isOAuthPopupHost(_ host: String) -> Bool {
            let lower = host.lowercased()
            return hostMatches(lower, domain: "google.com")
                || hostMatches(lower, domain: "apple.com")
        }

        private func isDiscordAttachmentHost(_ host: String) -> Bool {
            let lower = host.lowercased()
            return lower == "cdn.discordapp.com"
                || lower == "media.discordapp.net"
                || (lower.hasPrefix("images-ext-") && lower.hasSuffix(".discordapp.net"))
        }

        // MARK: WKNavigationDelegate

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if navigationAction.shouldPerformDownload {
                decisionHandler(.download)
                return
            }

            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            let scheme = (url.scheme ?? "").lowercased()

            // Deep links into Discord
            if scheme == "discord" {
                controller.openDeepLink(url)
                decisionHandler(.cancel)
                return
            }

            // Internal web schemes
            if scheme == "about" || scheme == "blob" || scheme == "data" || scheme == "javascript" {
                decisionHandler(.allow)
                return
            }

            // Non-HTTP(S) external app schemes (mailto:, tel:, itms-apps:, etc.)
            if scheme != "http" && scheme != "https" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            let host = (url.host ?? "").lowercased()
            let isMainWebView = (webView === mainWebView)

            // Allow embedded iframes (hCaptcha, YouTube, Spotify, Cloudflare, Stripe)
            if let targetFrame = navigationAction.targetFrame, !targetFrame.isMainFrame {
                decisionHandler(.allow)
                return
            }

            // Attachment links on Discord CDN clicked explicitly by the user -> download sheet
            if isMainWebView && isDiscordAttachmentHost(host) && navigationAction.navigationType == .linkActivated {
                decisionHandler(.download)
                return
            }

            // Target "_blank" popups: allow in-app allowlisted hosts to reach createWebViewWith
            if navigationAction.targetFrame == nil {
                if isAllowedInAppHost(host) || (!isMainWebView && isOAuthPopupHost(host)) {
                    decisionHandler(.allow)
                } else {
                    openExternally(url)
                    decisionHandler(.cancel)
                }
                return
            }

            // Main-frame navigation on popupWebView: keep auth/captcha/Stripe flows inside popup
            if !isMainWebView {
                let isOAuth = isOAuthPopupHost(host)
                if isAllowedInAppHost(host) || isOAuth {
                    let desiredUA = isOAuth
                        ? DesktopIdentityScripts.oauthUserAgent
                        : DesktopIdentityScripts.desktopUserAgent
                    if webView.customUserAgent != desiredUA {
                        webView.customUserAgent = desiredUA
                    }
                    decisionHandler(.allow)
                } else {
                    openExternally(url)
                    decisionHandler(.cancel)
                }
                return
            }

            // Main-frame navigation on main Discord webView
            if isAllowedInAppHost(host) {
                decisionHandler(.allow)
            } else {
                openExternally(url)
                decisionHandler(.cancel)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
        ) {
            if let httpResponse = navigationResponse.response as? HTTPURLResponse {
                for (key, value) in httpResponse.allHeaderFields {
                    if let headerKey = key as? String,
                       headerKey.caseInsensitiveCompare("Content-Disposition") == .orderedSame,
                       let headerValue = value as? String,
                       headerValue.lowercased().contains("attachment") {
                        decisionHandler(.download)
                        return
                    }
                }
            }

            if !navigationResponse.canShowMIMEType {
                decisionHandler(.download)
                return
            }

            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            navigationAction: WKNavigationAction,
            didBecome download: WKDownload
        ) {
            trackDownload(download)
        }

        func webView(
            _ webView: WKWebView,
            navigationResponse: WKNavigationResponse,
            didBecome download: WKDownload
        ) {
            trackDownload(download)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            cancelRevealFallback()
            if let urlStr = webView.url?.absoluteString, !urlStr.isEmpty {
                controller.activeURLString = urlStr
            }
            controller.loadError = nil
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            if let urlStr = webView.url?.absoluteString, !urlStr.isEmpty {
                controller.activeURLString = urlStr
            }
            controller.loadError = nil
            controller.applyZoom()
            let commitBatchJS = DesktopIdentityScripts.setHookUserVisibleJS(visible: false) + "\n" + DesktopIdentityScripts.setHookStreamHiddenJS(hidden: true)
            webView.evaluateJavaScript(commitBatchJS, completionHandler: nil)
            if controller.isLoading {
                scheduleRevealFallback()
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            cancelRevealFallback()
            if let currentURL = webView.url {
                lastStableURL = currentURL
                controller.activeURLString = currentURL.absoluteString
            }
            controller.loadError = nil
            controller.isLoading = false
            // v12.39 FAST LAUNCH: Avoid duplicate force-zoom relayout AND batch all 10+ didFinish JS bridges into 1 single XPC call!
            containerView?.applyLayoutAndZoom(force: false)
            let prefs = DiscordPreferences.shared
            DiscordNativeVoiceEngine.shared.setRemoteGainPercent(prefs.remoteVoiceBoostPercent)
            let bgEnabled = prefs.bgDisplayMode != .off
            let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
            webView.isOpaque = !bgEnabled
            webView.backgroundColor = bgEnabled ? .clear : discordDark
            webView.scrollView.backgroundColor = bgEnabled ? .clear : discordDark
            containerView?.refreshPillarboxAppearance()
            containerView?.applyKeyboardStealthState()

            let nativeInputsJSON = DiscordVoiceModule.shared.availableInputDevicesJSON()
            let krispEn = prefs.krispEnabled ? "true" : "false"
            let krispGate = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), prefs.krispNoiseGateDB)
            let winCtrlVis = prefs.showDesktopTitlebar ? "true" : "false"
            var batchParts: [String] = [
                DesktopIdentityScripts.updateAudioRouteJS(
                    inputRoute: prefs.audioInputRoute.rawValue,
                    outputRoute: prefs.audioOutputRoute.rawValue,
                    bluetoothConnected: DiscordVoiceModule.shared.isBluetoothConnected,
                    switchLiveMic: false
                ),
                "try{window.__landerNativeInputs=" + nativeInputsJSON + ";if(window.__landerRefreshNativeInputs)window.__landerRefreshNativeInputs();}catch(_){}",
                DesktopIdentityScripts.updateVoiceX10JS(configJSON: prefs.voiceX10ConfigJSON()),
                "if(window.__landerUpdateKrisp){window.__landerUpdateKrisp({enabled:\(krispEn),noiseGateDB:\(krispGate)});}",
                DesktopIdentityScripts.updateRemoteVoiceBoostJS(percent: prefs.remoteVoiceBoostPercent),
                DesktopIdentityScripts.setHookUserVisibleJS(visible: false),
                "if(window.__landerSetShowWinControls){window.__landerSetShowWinControls(\(winCtrlVis));}",
                DesktopIdentityScripts.setHookStreamHiddenJS(hidden: true),
                DesktopIdentityScripts.updateDiscordThemeJS(
                    enabled: bgEnabled,
                    isBannerMode: prefs.bgDisplayMode == .banner,
                    bannerHeight: prefs.bgBannerHeight,
                    panelOpacity: prefs.bgPanelOpacity,
                    cardOpacity: prefs.bgCardOpacity,
                    baseHex: prefs.bgBaseHex,
                    accentHex: prefs.bgAccentHex,
                    borderHex: prefs.bgBorderHex,
                    glassBorderOpacity: prefs.bgBorderOpacity
                )
            ]
            if prefs.rpcEnabled {
                batchParts.append(DiscordRPCModule.shared.buildPresenceUpdateJS(preferences: prefs))
            }
            webView.evaluateJavaScript(batchParts.joined(separator: "\n"), completionHandler: nil)

            if !didRequestNotifications {
                didRequestNotifications = true
                DiscordUtilsModule.shared.requestNotificationAuthorizationIfNeeded()
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            guard webView === mainWebView else { return }
            handleNavigationError(error)
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            guard webView === mainWebView else { return }
            handleNavigationError(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard webView === mainWebView else {
                if webView === controller.popupWebView {
                    controller.dismissPopup()
                }
                return
            }

            LanderOTAUpdater.shared.recordWebProcessCrash()
            cancelRevealFallback()
            crashRecoveryTask?.cancel()
            crashRecoveryTask = nil
            stopScreenShareCapture(sessionId: nil)
            DiscordNativeAudioStreamer.shared.stopAll()
            resetNativeMicIPC()
            if DiscordVoiceModule.shared.nativeMicActive {
                DiscordVoiceModule.shared.stopNativeMicCapture(keepCallActive: false)
            }

            // Shed transient caches immediately before recovery so Jetsam stays happy.
            trimTransientMemory(includeWebMemory: false, purgeWebKitMemoryCache: true)

            let targetURL = webView.url ?? lastStableURL ?? DiscordPreferences.shared.releaseChannel.appURL

            // If iOS suspended/purged WebContent while app was in the background, do NOT crash-loop in background;
            // wait cleanly and restore the exact channel once the user returns to the foreground.
            if UIApplication.shared.applicationState != .active {
                pendingBackgroundRecoveryURL = targetURL
                return
            }

            let now = Date()
            recentProcessCrashDates = recentProcessCrashDates.filter { now.timeIntervalSince($0) < 120 }
            recentProcessCrashDates.append(now)

            // v10.19 CRASH-LOOP SELF-PROTECTION:
            // If iOS Jetsam terminates WebContent >= 2 times in 2 minutes, automatically engage
            // Low-VRAM Safe Mode (-18% GPU surface budget) and step down extreme ultra-high custom zoom
            // so the user NEVER gets trapped in an OOM restart loop!
            let attempt = recentProcessCrashDates.count
            if attempt >= 2 {
                containerView?.engageLowMemorySafeMode()
                let prefs = DiscordPreferences.shared
                // Only revert extreme >3200px zooms after 3 crashes; never silently break 1080p/2K!
                if attempt >= 3 && prefs.scaleMode == .custom && prefs.customZoom < 0.27 {
                    prefs.scaleMode = .auto
                }
            }
            let delayNs: UInt64 = attempt <= 1 ? 250_000_000 : (attempt == 2 ? 1_000_000_000 : 2_200_000_000)

            controller.loadError = nil
            controller.isLoading = true
            crashRecoveryTask = Task { @MainActor [weak self, weak webView] in
                try? await Task.sleep(nanoseconds: delayNs)
                guard !Task.isCancelled, let self, let wv = webView, wv === self.mainWebView else { return }
                self.scheduleRevealFallback()
                var request = URLRequest(url: targetURL)
                request.cachePolicy = .useProtocolCachePolicy
                wv.load(request)
            }
        }

        private func handleNavigationError(_ error: Error) {
            let nsError = error as NSError
            // Ignore benign cancellations and download/external-link policy interruptions
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                return
            }
            if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 {
                return
            }

            cancelRevealFallback()
            controller.isLoading = false
            controller.loadError = error.localizedDescription
        }

        // MARK: WKDownloadDelegate

        private func trackDownload(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            activeDownloads[key] = download
            download.delegate = self
        }

        func download(
            _ download: WKDownload,
            decideDestinationUsing response: URLResponse,
            suggestedFilename: String,
            completionHandler: @escaping (URL?) -> Void
        ) {
            let key = ObjectIdentifier(download)
            let destURL = makeUniqueDownloadURL(suggestedFilename: suggestedFilename)
            if let destURL {
                downloadDestinations[key] = destURL
            }
            completionHandler(destURL)
        }

        func downloadDidFinish(_ download: WKDownload) {
            let key = ObjectIdentifier(download)
            let destURL = downloadDestinations.removeValue(forKey: key)
            activeDownloads.removeValue(forKey: key)

            guard let destURL else { return }
            DiscordUtilsModule.shared.triggerLightHaptic()
            presentDownloadOptions(for: destURL)
        }

        func download(
            _ download: WKDownload,
            didFailWithError error: Error,
            resumeData: Data?
        ) {
            let key = ObjectIdentifier(download)
            downloadDestinations.removeValue(forKey: key)
            activeDownloads.removeValue(forKey: key)
        }

        private func presentDownloadOptions(for fileURL: URL) {
            let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "bmp", "tiff"]
            let ext = fileURL.pathExtension.lowercased()

            if imageExtensions.contains(ext),
               let imageData = try? Data(contentsOf: fileURL),
               UIImage(data: imageData) != nil,
               let presenter = Self.topViewController() {
                let sheet = UIAlertController(
                    title: fileURL.lastPathComponent,
                    message: "¿Qué deseas hacer con esta imagen?",
                    preferredStyle: .actionSheet
                )
                sheet.overrideUserInterfaceStyle = .dark

                sheet.addAction(UIAlertAction(title: "Guardar en Fotos", style: .default) { _ in
                    DiscordMediaModule.shared.saveImageToPhotos(data: imageData) { success, message in
                        Task { @MainActor in
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            if !success, let alertPresenter = Self.topViewController() {
                                let alert = UIAlertController(
                                    title: "No se pudo guardar en Fotos",
                                    message: message,
                                    preferredStyle: .alert
                                )
                                alert.overrideUserInterfaceStyle = .dark
                                alert.addAction(UIAlertAction(title: "Aceptar", style: .default))
                                alertPresenter.present(alert, animated: true)
                            }
                        }
                    }
                })

                sheet.addAction(UIAlertAction(title: "Compartir / Guardar archivo", style: .default) { [weak self] _ in
                    DiscordMediaModule.shared.presentShareSheet(for: fileURL, from: self?.anchorView)
                })

                sheet.addAction(UIAlertAction(title: "Cancelar", style: .cancel))

                if let popover = sheet.popoverPresentationController {
                    let source = anchorView ?? presenter.view
                    popover.sourceView = source
                    if let source {
                        popover.sourceRect = CGRect(
                            x: source.bounds.midX,
                            y: source.bounds.midY,
                            width: 1,
                            height: 1
                        )
                    }
                    popover.permittedArrowDirections = []
                }

                presenter.present(sheet, animated: true)
                return
            }

            DiscordMediaModule.shared.presentShareSheet(for: fileURL, from: anchorView)
        }

        // MARK: WKUIDelegate

        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            if isStrictDiscordOrigin(origin.host) {
                // v10.5 HANDS-OFF SAFARI-IDENTICAL MIC PERMISSION:
                // On non-Bluetooth default Auto mode, DO NOT touch AVAudioSession before/during
                // getUserMedia! Let Apple WebKit GPUProcess manage VoiceIO 100% natively like Safari
                // so the hardware microphone works on the very first try (zero Error 3002 / silence!).
                let prefs = DiscordPreferences.shared
                let needsCustomSession = DiscordVoiceModule.shared.isBluetoothConnected
                    || prefs.audioOutputRoute != .auto
                    || prefs.audioInputRoute == .bluetoothHFP
                if needsCustomSession && (type == .microphone || type == .cameraAndMicrophone) {
                    DiscordVoiceModule.shared.prepareAndBeginCallAudioForWebKit(
                        mode: prefs.callAudioMode,
                        speakerPreferred: prefs.speakerRoutePreferred
                    )
                }
                decisionHandler(.grant)
            } else {
                decisionHandler(.prompt)
            }
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            let url = navigationAction.request.url
            let scheme = (url?.scheme ?? "").lowercased()
            let host = (url?.host ?? "").lowercased()

            let isMainWebView = (webView === mainWebView)
            let isOAuth = isOAuthPopupHost(host)
            let shouldOpenPopup: Bool
            if url == nil || scheme == "about" || host.isEmpty {
                shouldOpenPopup = true
            } else if scheme == "http" || scheme == "https" {
                shouldOpenPopup = isAllowedInAppHost(host) || (!isMainWebView && isOAuth)
            } else {
                shouldOpenPopup = false
            }

            guard shouldOpenPopup else {
                if let url {
                    openExternally(url)
                }
                return nil
            }

            let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
            let popup = WKWebView(frame: .zero, configuration: configuration)
            popup.customUserAgent = isOAuth
                ? DesktopIdentityScripts.oauthUserAgent
                : DesktopIdentityScripts.desktopUserAgent
            popup.isOpaque = false
            popup.backgroundColor = discordDark
            popup.scrollView.backgroundColor = discordDark
            popup.allowsLinkPreview = false
            popup.uiDelegate = self
            popup.navigationDelegate = self

            controller.popupWebView = popup
            return popup
        }

        func webViewDidClose(_ webView: WKWebView) {
            if webView === controller.popupWebView {
                controller.dismissPopup()
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            guard let presenter = Self.topViewController() else {
                completionHandler()
                return
            }

            let alert = UIAlertController(
                title: frame.request.url?.host ?? "Discord PC",
                message: message,
                preferredStyle: .alert
            )
            alert.overrideUserInterfaceStyle = .dark
            alert.addAction(UIAlertAction(title: "Aceptar", style: .default) { _ in
                completionHandler()
            })
            presenter.present(alert, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            guard let presenter = Self.topViewController() else {
                completionHandler(false)
                return
            }

            let alert = UIAlertController(
                title: frame.request.url?.host ?? "Discord PC",
                message: message,
                preferredStyle: .alert
            )
            alert.overrideUserInterfaceStyle = .dark
            alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in
                completionHandler(false)
            })
            alert.addAction(UIAlertAction(title: "Aceptar", style: .default) { _ in
                completionHandler(true)
            })
            presenter.present(alert, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (String?) -> Void
        ) {
            guard let presenter = Self.topViewController() else {
                completionHandler(nil)
                return
            }

            let alert = UIAlertController(
                title: frame.request.url?.host ?? "Discord PC",
                message: prompt,
                preferredStyle: .alert
            )
            alert.overrideUserInterfaceStyle = .dark
            alert.addTextField { textField in
                textField.text = defaultText
            }
            alert.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in
                completionHandler(nil)
            })
            alert.addAction(UIAlertAction(title: "Aceptar", style: .default) { _ in
                completionHandler(alert.textFields?.first?.text)
            })
            presenter.present(alert, animated: true)
        }

        // MARK: External Links & Utility Helpers

        private func openExternally(_ url: URL) {
            let scheme = (url.scheme ?? "").lowercased()
            guard (scheme == "http" || scheme == "https"),
                  let presenter = Self.topViewController() else {
                UIApplication.shared.open(url)
                return
            }

            let safari = SFSafariViewController(url: url)
            safari.preferredBarTintColor = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
            safari.preferredControlTintColor = UIColor(red: 88 / 255, green: 101 / 255, blue: 242 / 255, alpha: 1)
            safari.dismissButtonStyle = .close
            safari.overrideUserInterfaceStyle = .dark
            presenter.present(safari, animated: true)
        }

        private func sanitizeFilename(_ raw: String) -> String {
            let base = (raw as NSString).lastPathComponent
            let cleaned = base.replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: ":", with: "_")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned.isEmpty ? "discord-download" : cleaned
        }

        private func makeUniqueDownloadURL(suggestedFilename: String) -> URL? {
            let folder = FileManager.default.temporaryDirectory
                .appendingPathComponent("DiscordDownloads", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                return folder.appendingPathComponent(sanitizeFilename(suggestedFilename))
            } catch {
                return nil
            }
        }

        private static func topViewController() -> UIViewController? {
            let activeScene = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .first { $0.activationState == .foregroundActive }
                ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first

            let root = activeScene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
                ?? activeScene?.windows.first?.rootViewController

            var current = root
            while let presented = current?.presentedViewController {
                current = presented
            }
            return current
        }

        private static func jsonEncodedString(_ raw: String) -> String {
            guard let data = try? JSONSerialization.data(withJSONObject: [raw], options: []),
                  let arr = String(data: data, encoding: .utf8),
                  arr.count >= 2 else {
                return "\"\""
            }
            return String(arr.dropFirst().dropLast())
        }

        private static func escapeForJavaScriptLiteral(_ json: String) -> String {
            json
                .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
                .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
        }
    }
}

// MARK: - PopupWebViewSheet

struct PopupWebViewSheet: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> UIView {
        let container = UIView(frame: .zero)
        container.backgroundColor = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        attachWebView(to: container)
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if webView.superview !== uiView {
            attachWebView(to: uiView)
        }
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: ()) {
        for subview in uiView.subviews where subview is WKWebView {
            subview.removeFromSuperview()
        }
    }

    private func attachWebView(to container: UIView) {
        webView.removeFromSuperview()
        webView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
    }
}
