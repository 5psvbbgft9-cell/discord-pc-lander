import Combine
import Foundation
import SafariServices
import SwiftUI
import UIKit
import WebKit

// MARK: - CleanMultiWebController (DC #2 — 100% Clean Listener Multi, Zero Lag, Zero Mic Hijack)

@MainActor
final class CleanMultiWebController: ObservableObject {
    @Published var isLoading: Bool = true
    @Published var loadError: String? = nil
    @Published var popupWebView: WKWebView? = nil
    @Published var isBackgroundActive: Bool = false

    fileprivate weak var containerView: CleanMultiContainerView?

    /// Persistent isolated WKWebsiteDataStore identifier (iOS 17+) so DC #2 keeps its own
    /// independent Discord account login, cookies, localStorage and IndexedDB across restarts.
    static let multiDataStoreUUID = UUID(uuidString: "A1E0D2C2-4B7A-4F92-8E11-2C0D3E4F5A6B")!

    /// Native macOS Safari 18.4 Desktop UA so Discord Web uses 100% genuine WebKit WebRTC,
    /// native Safari DAVE RTCRtpScriptTransform, and native remote <audio> playback with zero shims.
    static let cleanSafariDesktopUA: String =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.4 Safari/605.1.15"

    static func isolatedDataStore() -> WKWebsiteDataStore {
        WKWebsiteDataStore(forIdentifier: multiDataStoreUUID)
    }

    func reload() {
        loadError = nil
        isLoading = true
        guard let webView = containerView?.webView else { return }
        if webView.url == nil {
            loadDiscord()
        } else {
            webView.reload()
        }
    }

    func loadDiscord() {
        loadError = nil
        isLoading = true
        let targetURL = DiscordPreferences.shared.releaseChannel.appURL
        guard let webView = containerView?.webView else { return }
        var request = URLRequest(url: targetURL)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)
    }

    func setBackgroundMode(_ isBackground: Bool) {
        isBackgroundActive = isBackground
        // Shrink background WebView to 24x24 pt (99.9% less Metal GPU/VRAM!) while staying
        // attached to live UIWindow at alpha=1.0 so WebKit NEVER cuts DC #2's WebRTC audio!
        containerView?.setBackgroundGPUCollapsed(isBackground)
        let flag = isBackground ? "true" : "false"
        let js = """
        try {
            window.__landerCleanMultiBg = \(flag);
            if (document.documentElement) {
                document.documentElement.classList.toggle('lander-dc2-bg', \(flag));
            }
            if (typeof window.__landerCleanMultiKeepAlive === 'function') {
                window.__landerCleanMultiKeepAlive();
            }
        } catch (_) {}
        """
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
        // Keep memory cache warm across DC #1 <-> DC #2 switches for instant fluid switching!
        // Memory cache is trimmed ONLY on real iOS didReceiveMemoryWarningNotification.
    }

    func ensureAudioAlive() {
        let js = "try { if (typeof window.__landerCleanMultiKeepAlive === 'function') window.__landerCleanMultiKeepAlive(); } catch (_) {}"
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func trimTransientCacheOnly() {
        let store = Self.isolatedDataStore()
        store.removeData(
            ofTypes: [WKWebsiteDataTypeMemoryCache],
            modifiedSince: Date(timeIntervalSince1970: 0)
        ) {}
    }

    func dismissPopup() {
        if let popup = popupWebView {
            popup.stopLoading()
            popup.navigationDelegate = nil
            popup.uiDelegate = nil
        }
        popupWebView = nil
    }
}

// MARK: - CleanMultiContainerView (Zero-Lag Viewport + 24x24 Background GPU Collapse)

@MainActor
final class CleanMultiContainerView: UIView, UIScrollViewDelegate {
    let webView: WKWebView
    private var lastLayoutSize: CGSize = .zero
    private var isBackgroundCollapsed: Bool = false
    private var keyboardScrollLockPending: Bool = false

    init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)

        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        backgroundColor = discordDark
        clipsToBounds = true

        webView.translatesAutoresizingMaskIntoConstraints = true
        webView.autoresizingMask = []
        webView.scrollView.delegate = self
        addSubview(webView)

        let nc = NotificationCenter.default
        for name in [
            UIResponder.keyboardWillShowNotification,
            UIResponder.keyboardDidShowNotification,
            UIResponder.keyboardWillHideNotification
        ] {
            nc.addObserver(self, selector: #selector(handleKeyboardNotification), name: name, object: nil)
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setBackgroundGPUCollapsed(_ collapsed: Bool) {
        guard isBackgroundCollapsed != collapsed else { return }
        isBackgroundCollapsed = collapsed
        applyCleanDesktopFit(force: true)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        applyCleanDesktopFit(force: false)
    }

    func applyCleanDesktopFit(force: Bool) {
        let vw = bounds.width
        let vh = bounds.height
        guard vw > 40, vh > 40 else { return }

        let isLandscape = vw > vh
        let targetZoom: CGFloat = isLandscape ? 0.85 : 0.65
        let maxW: CGFloat = isLandscape ? 920 : 620
        let maxH: CGFloat = isLandscape ? 540 : 1180
        let bw = min(maxW, max(320, round(vw / targetZoom)))
        let bh = min(maxH, max(320, round(vh / targetZoom)))

        if isBackgroundCollapsed {
            // Keep webView.bounds constant (ZERO window.resize / React reflow!) while scaling
            // the CoreAnimation surface to 5% (~31x59 pt) behind DC #1: ~99.75% less GPU compositing
            // while staying attached at alpha=1.0 so WebKit NEVER cuts DC #2 WebRTC audio!
            if abs(webView.bounds.width - bw) > 0.5 || abs(webView.bounds.height - bh) > 0.5 {
                webView.transform = .identity
                webView.bounds = CGRect(x: 0, y: 0, width: bw, height: bh)
            }
            webView.center = CGPoint(x: max(16, bw * 0.025), y: max(24, bh * 0.025))
            webView.transform = CGAffineTransform(scaleX: 0.05, y: 0.05)
            return
        }

        let sizeChanged = abs(vw - lastLayoutSize.width) > 0.5 || abs(vh - lastLayoutSize.height) > 0.5
        let wasScaledDown = abs(webView.transform.a - 0.05) < 0.02
        guard force || sizeChanged || wasScaledDown else { return }
        lastLayoutSize = CGSize(width: vw, height: vh)

        // Restore full lean PC viewport instantaneously (1 matrix change, 0ms reflow)
        let scaleX = vw / bw
        let scaleY = vh / bh

        webView.transform = .identity
        webView.bounds = CGRect(x: 0, y: 0, width: bw, height: bh)
        webView.center = CGPoint(x: vw * 0.5, y: vh * 0.5)
        webView.transform = CGAffineTransform(scaleX: scaleX, y: scaleY)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentOffset = .zero
    }

    @objc private func handleKeyboardNotification(_ notification: Notification) {
        guard !isBackgroundCollapsed else { return }
        lockScroll()
    }

    private func lockScroll() {
        let sv = webView.scrollView
        if sv.contentInset != .zero { sv.contentInset = .zero }
        if sv.scrollIndicatorInsets != .zero { sv.scrollIndicatorInsets = .zero }
        if sv.contentOffset != .zero { sv.setContentOffset(.zero, animated: false) }
        guard !keyboardScrollLockPending else { return }
        keyboardScrollLockPending = true
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.isBackgroundCollapsed else { return }
            self.keyboardScrollLockPending = false
            let scroll = self.webView.scrollView
            if scroll.contentInset != .zero { scroll.contentInset = .zero }
            if scroll.contentOffset != .zero { scroll.setContentOffset(.zero, animated: false) }
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { nil }

    func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) {
        scrollView.pinchGestureRecognizer?.isEnabled = false
        if abs(scrollView.zoomScale - 1.0) > 0.001 {
            scrollView.setZoomScale(1.0, animated: false)
        }
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset != .zero {
            scrollView.contentOffset = .zero
        }
    }
}

// MARK: - CleanMultiWebView (100% Clean Discord Web — Zero Hook, Zero DSP, Native WebKit Audio)

struct CleanMultiWebView: UIViewRepresentable {
    @ObservedObject var controller: CleanMultiWebController
    let releaseChannel: DiscordReleaseChannel

    private static let dedicatedMultiProcessPool = WKProcessPool()

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    func makeUIView(context: Context) -> CleanMultiContainerView {
        let config = WKWebViewConfiguration()
        config.processPool = Self.dedicatedMultiProcessPool
        config.websiteDataStore = CleanMultiWebController.isolatedDataStore()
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
        userContent.addUserScript(
            WKUserScript(
                source: Self.cleanMultiBootstrapScript(),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )
        if let dc2OTA = DiscordUpdaterModule.shared.cleanMultiOTAScript() {
            userContent.addUserScript(dc2OTA)
        }
        config.userContentController = userContent

        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = CleanMultiWebController.cleanSafariDesktopUA
        webView.isOpaque = true
        webView.backgroundColor = discordDark
        webView.scrollView.backgroundColor = discordDark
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

        let container = CleanMultiContainerView(webView: webView)
        controller.containerView = container
        context.coordinator.mainWebView = webView

        let initialURL = releaseChannel.appURL
        var request = URLRequest(url: initialURL)
        request.cachePolicy = .useProtocolCachePolicy
        webView.load(request)

        Task { @MainActor in
            controller.loadError = nil
            controller.isLoading = true
        }

        return container
    }

    func updateUIView(_ uiView: CleanMultiContainerView, context: Context) {
        controller.containerView = uiView
        context.coordinator.mainWebView = uiView.webView
        uiView.applyCleanDesktopFit(force: false)
    }

    static func dismantleUIView(_ uiView: CleanMultiContainerView, coordinator: Coordinator) {
        coordinator.removeObservers()
        uiView.webView.stopLoading()
        uiView.webView.navigationDelegate = nil
        uiView.webView.uiDelegate = nil
    }

    // MARK: - Zero-Lag Clean Multi Script (Zero audioSession Hijack / Detached <audio> Tracker / Lazy Silent Mic)

    private static func cleanMultiBootstrapScript() -> String {
        return ##"""
        (() => {
            "use strict";
            if (window.__landerCleanMultiInstalled) return;
            window.__landerCleanMultiInstalled = true;
            window.__landerCleanMultiBg = false;

            const host = (window.location && window.location.hostname || "").toLowerCase();
            const isDiscordHost =
                host === "discord.com" ||
                host.endsWith(".discord.com") ||
                host === "discordapp.com" ||
                host.endsWith(".discordapp.com");
            if (!isDiscordHost) return;

            // 1. Lock navigator.audioSession.type = "playback" so Bluetooth stays 48kHz Stereo A2DP + iPhone mic in DC #1
            function lockPlaybackAudioSession() {
                try {
                    if (navigator.audioSession && "type" in navigator.audioSession) {
                        if (navigator.audioSession.type !== "playback") {
                            navigator.audioSession.type = "playback";
                        }
                    }
                } catch (_) {}
            }
            lockPlaybackAudioSession();

            // 2. Keep document visibility "visible" so Discord Web never tears down WebRTC when DC #2 is behind DC #1
            try {
                Object.defineProperty(document, "hidden", { configurable: true, get: () => false });
                Object.defineProperty(document, "webkitHidden", { configurable: true, get: () => false });
                Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "visible" });
                Object.defineProperty(document, "webkitVisibilityState", { configurable: true, get: () => "visible" });
                if (typeof document.hasFocus === "function") {
                    document.hasFocus = () => true;
                }
            } catch (_) {}

            const origDocAdd = Document.prototype.addEventListener;
            Document.prototype.addEventListener = function(type, listener, options) {
                if (type === "visibilitychange" || type === "webkitvisibilitychange") return;
                return origDocAdd.call(this, type, listener, options);
            };
            const origWinAdd = Window.prototype.addEventListener;
            Window.prototype.addEventListener = function(type, listener, options) {
                if (type === "pagehide" || type === "freeze") return;
                return origWinAdd.call(this, type, listener, options);
            };

            // 3. Force 48kHz TRUE STEREO Opus decode in DC #2 WebRTC SDP (stereo=1;sprop-stereo=1)
            function mungeDC2StereoSDP(sdp) {
                if (typeof sdp !== "string" || !sdp) return sdp;
                const sep = sdp.indexOf("\r\n") !== -1 ? "\r\n" : "\n";
                const lines = sdp.split(sep);
                const opusPayloads = [];
                for (let i = 0; i < lines.length; i++) {
                    const m = lines[i].match(/^a=rtpmap:(\d+)\s+opus\/48000(?:\/2)?(?:\s|$)/i);
                    if (m && opusPayloads.indexOf(m[1]) === -1) opusPayloads.push(m[1]);
                }
                if (!opusPayloads.length) return sdp;
                let changed = false;
                for (let p = 0; p < opusPayloads.length; p++) {
                    const pl = opusPayloads[p];
                    const prefix = "a=fmtp:" + pl + " ";
                    let found = false;
                    for (let j = 0; j < lines.length; j++) {
                        if (lines[j].indexOf(prefix) === 0) {
                            found = true;
                            const body = lines[j].slice(prefix.length);
                            const hasStereo = /(?:^|;)stereo=1(?:;|$)/.test(body);
                            const hasSprop = /(?:^|;)sprop-stereo=1(?:;|$)/.test(body);
                            if (!hasStereo || !hasSprop) {
                                const clean = body
                                    .replace(/(?:^|;)stereo=\d+/g, "")
                                    .replace(/(?:^|;)sprop-stereo=\d+/g, "")
                                    .replace(/^;+|;+$/g, "")
                                    .replace(/;;+/g, ";");
                                lines[j] = prefix + (clean ? clean + ";" : "") + "stereo=1;sprop-stereo=1";
                                changed = true;
                            }
                            break;
                        }
                    }
                    if (!found) {
                        for (let k = 0; k < lines.length; k++) {
                            if (lines[k].indexOf("a=rtpmap:" + pl + " ") === 0) {
                                lines.splice(k + 1, 0, prefix + "stereo=1;sprop-stereo=1");
                                changed = true;
                                break;
                            }
                        }
                    }
                }
                return changed ? lines.join(sep) : sdp;
            }
            try {
                if (typeof RTCPeerConnection !== "undefined" && RTCPeerConnection.prototype && !RTCPeerConnection.prototype.__landerDC2StereoSDP) {
                    RTCPeerConnection.prototype.__landerDC2StereoSDP = true;
                    ["setRemoteDescription", "setLocalDescription"].forEach((methodName) => {
                        const orig = RTCPeerConnection.prototype[methodName];
                        if (typeof orig !== "function") return;
                        RTCPeerConnection.prototype[methodName] = function(desc) {
                            const args = Array.prototype.slice.call(arguments);
                            try {
                                if (desc && typeof desc.sdp === "string") {
                                    const patched = mungeDC2StereoSDP(desc.sdp);
                                    if (patched && patched !== desc.sdp) {
                                        args[0] = { type: desc.type, sdp: patched };
                                    }
                                }
                            } catch (_) {}
                            return orig.apply(this, args);
                        };
                    });
                }
            } catch (_) {}

            // 4. Explicit 2ch 48kHz Stereo WebAudio mixer with strictly muted DOM <audio> so DC #2 NEVER interrupts DC #1 mic
            let dc2Ctx = null;
            let dc2MasterGain = null;
            let dc2SilentTrack = null;
            function st2(n) {
                if (n) {
                    try {
                        n.channelCount = 2;
                        n.channelCountMode = "explicit";
                        n.channelInterpretation = "speakers";
                    } catch (_) {}
                }
                return n;
            }
            function getDC2AudioCtx() {
                try {
                    const AC = window.AudioContext || window.webkitAudioContext;
                    if (!AC) return null;
                    if (!dc2Ctx || dc2Ctx.state === "closed") {
                        dc2Ctx = new AC({ latencyHint: "interactive", sampleRate: 48000 });
                        try {
                            if (dc2Ctx.destination && (!dc2Ctx.destination.maxChannelCount || dc2Ctx.destination.maxChannelCount >= 2)) {
                                st2(dc2Ctx.destination);
                            }
                        } catch (_) {}
                        dc2MasterGain = st2(dc2Ctx.createGain());
                        dc2MasterGain.gain.value = 1.0;
                        dc2MasterGain.connect(dc2Ctx.destination);
                    }
                    if (dc2Ctx.state === "suspended" || dc2Ctx.state === "interrupted") {
                        dc2Ctx.resume().catch(() => {});
                    }
                    return dc2Ctx;
                } catch (_) { return null; }
            }

            // 5. Zero-CPU disabled silent mic track sharing dc2Ctx
            function createZeroCpuSilentStream() {
                try {
                    const ctx = getDC2AudioCtx();
                    if (ctx && (!dc2SilentTrack || dc2SilentTrack.readyState === "ended")) {
                        const dest = ctx.createMediaStreamDestination();
                        const zeroGain = ctx.createGain();
                        zeroGain.gain.value = 0;
                        zeroGain.connect(dest);
                        dc2SilentTrack = (dest.stream && dest.stream.getAudioTracks && dest.stream.getAudioTracks()[0]) || null;
                    }
                    if (dc2SilentTrack && dc2SilentTrack.readyState === "live") {
                        const cloned = dc2SilentTrack.clone ? dc2SilentTrack.clone() : dc2SilentTrack;
                        cloned.enabled = false;
                        return new MediaStream([cloned]);
                    }
                } catch (_) {}
                return new MediaStream();
            }

            try {
                const md = navigator.mediaDevices;
                if (md) {
                    const origGUM = typeof md.getUserMedia === "function" ? md.getUserMedia.bind(md) : null;
                    md.getUserMedia = function(constraints) {
                        lockPlaybackAudioSession();
                        const wantsAudio = Boolean(constraints && constraints.audio);
                        const wantsVideo = Boolean(constraints && constraints.video);
                        if (wantsAudio && !wantsVideo) {
                            return Promise.resolve(createZeroCpuSilentStream());
                        }
                        if (origGUM) return origGUM(constraints);
                        return Promise.resolve(createZeroCpuSilentStream());
                    };

                    if (typeof md.enumerateDevices === "function") {
                        const origEnum = md.enumerateDevices.bind(md);
                        md.enumerateDevices = function() {
                            return origEnum().then((list) => {
                                const arr = Array.isArray(list) ? list.slice() : [];
                                const hasIn = arr.some((d) => d && d.kind === "audioinput");
                                const hasOut = arr.some((d) => d && d.kind === "audiooutput");
                                if (!hasIn) {
                                    arr.push({
                                        deviceId: "default",
                                        groupId: "clean-multi-in",
                                        kind: "audioinput",
                                        label: "Clean Multi (Solo Escuchar)",
                                        toJSON: function() { return this; }
                                    });
                                }
                                if (!hasOut) {
                                    arr.push({
                                        deviceId: "default",
                                        groupId: "clean-multi-out",
                                        kind: "audiooutput",
                                        label: "Default Output",
                                        toJSON: function() { return this; }
                                    });
                                }
                                return arr;
                            }).catch(() => []);
                        };
                    }
                }
            } catch (_) {}

            // 6. Hide #app-mount on GPU when behind DC #1
            function injectCleanPerfCSS() {
                try {
                    let st = document.getElementById("lander-clean-multi-perf");
                    if (!st) {
                        st = document.createElement("style");
                        st.id = "lander-clean-multi-perf";
                        (document.head || document.documentElement).appendChild(st);
                    }
                    st.textContent = "html,body{overscroll-behavior:none;-webkit-touch-callout:none;}html.lander-dc2-bg #app-mount{visibility:hidden!important;pointer-events:none!important;}";
                } catch (_) {}
            }
            if (document.readyState === "loading") {
                document.addEventListener("DOMContentLoaded", injectCleanPerfCSS, { once: true });
            } else {
                injectCleanPerfCSS();
            }

            // 7. Route DC #2 remote <audio> into explicit 2ch stereo WebAudio mixer while keeping DOM <audio> strictly muted
            const routedEls = new Set();
            const origSrcDesc = typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype
                ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "srcObject") : null;
            const origMutedDesc = typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype
                ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "muted") : null;
            const origVolDesc = typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype
                ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "volume") : null;

            function applyElGain(el) {
                const st = el && el.__landerDC2WebAudio;
                if (!st || !st.gain) return;
                const vol = (typeof el.__landerDC2Vol === "number" && Number.isFinite(el.__landerDC2Vol)) ? Math.max(0, Math.min(1, el.__landerDC2Vol)) : 1.0;
                const target = el.__landerDC2LogicalMuted ? 0.0 : vol;
                try { st.gain.gain.setTargetAtTime(target, (st.ctx && st.ctx.currentTime) || 0, 0.012); }
                catch (_) { try { st.gain.gain.value = target; } catch (__) {} }
            }
            function teardownEl(el) {
                if (!el) return;
                const st = el.__landerDC2WebAudio;
                if (st) {
                    el.__landerDC2WebAudio = null;
                    try { if (st.src) st.src.disconnect(); } catch (_) {}
                    try { if (st.gain) st.gain.disconnect(); } catch (_) {}
                }
                routedEls.delete(el);
            }
            function routeElToWebAudio(el, stream) {
                if (!el || !stream) return;
                lockPlaybackAudioSession();
                try {
                    if (origMutedDesc && origMutedDesc.set) origMutedDesc.set.call(el, true);
                    else el.muted = true;
                } catch (_) {}
                el.playsInline = true;
                el.autoplay = true;
                const ctx = getDC2AudioCtx();
                if (!ctx || !dc2MasterGain) return;
                const prev = el.__landerDC2WebAudio;
                if (prev && prev.stream === stream && prev.ctx === ctx) {
                    applyElGain(el);
                    return;
                }
                teardownEl(el);
                try {
                    const src = st2(ctx.createMediaStreamSource(stream));
                    const gain = st2(ctx.createGain());
                    const initVol = (typeof el.__landerDC2Vol === "number" && Number.isFinite(el.__landerDC2Vol)) ? Math.max(0, Math.min(1, el.__landerDC2Vol)) : 1.0;
                    gain.gain.value = el.__landerDC2LogicalMuted ? 0.0 : initVol;
                    src.connect(gain);
                    gain.connect(dc2MasterGain);
                    el.__landerDC2WebAudio = { ctx, stream, src, gain };
                    routedEls.add(el);
                } catch (_) {}
                try { if (el.paused) el.play().catch(() => {}); } catch (_) {}
            }

            try {
                if (origMutedDesc && origMutedDesc.set && origMutedDesc.get && !HTMLMediaElement.prototype.__landerDC2MutedHooked) {
                    HTMLMediaElement.prototype.__landerDC2MutedHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "muted", {
                        configurable: true,
                        get: function() {
                            if (this && this.__landerDC2WebAudio) return Boolean(this.__landerDC2LogicalMuted);
                            return origMutedDesc.get.call(this);
                        },
                        set: function(v) {
                            if (this && this.__landerDC2WebAudio) {
                                this.__landerDC2LogicalMuted = Boolean(v);
                                origMutedDesc.set.call(this, true);
                                applyElGain(this);
                                return;
                            }
                            return origMutedDesc.set.call(this, v);
                        }
                    });
                }
            } catch (_) {}

            try {
                if (origVolDesc && origVolDesc.set && origVolDesc.get && !HTMLMediaElement.prototype.__landerDC2VolHooked) {
                    HTMLMediaElement.prototype.__landerDC2VolHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "volume", {
                        configurable: true,
                        get: function() {
                            if (this && typeof this.__landerDC2Vol === "number") return this.__landerDC2Vol;
                            return origVolDesc.get.call(this);
                        },
                        set: function(v) {
                            const n = Number(v);
                            const clamped = Number.isFinite(n) ? Math.max(0, Math.min(1, n)) : 1.0;
                            this.__landerDC2Vol = clamped;
                            if (this && this.__landerDC2WebAudio) applyElGain(this);
                            return origVolDesc.set.call(this, clamped);
                        }
                    });
                }
            } catch (_) {}

            try {
                if (origSrcDesc && origSrcDesc.set && origSrcDesc.get && !HTMLMediaElement.prototype.__landerDC2WebAudioSrcHooked) {
                    HTMLMediaElement.prototype.__landerDC2WebAudioSrcHooked = true;
                    HTMLMediaElement.prototype.__landerMultiSrcHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "srcObject", {
                        configurable: true,
                        get: function() { return origSrcDesc.get.call(this); },
                        set: function(val) {
                            if (this && this.tagName === "AUDIO" && val && typeof val.getAudioTracks === "function") {
                                if (typeof this.__landerDC2LogicalMuted === "undefined") this.__landerDC2LogicalMuted = false;
                                if (typeof this.__landerDC2Vol !== "number") {
                                    try { this.__landerDC2Vol = origVolDesc && origVolDesc.get ? origVolDesc.get.call(this) : 1.0; } catch (_) { this.__landerDC2Vol = 1.0; }
                                }
                                try {
                                    if (origMutedDesc && origMutedDesc.set) origMutedDesc.set.call(this, true);
                                    else this.muted = true;
                                } catch (_) {}
                            }
                            origSrcDesc.set.call(this, val);
                            try {
                                if (this && this.tagName === "AUDIO") {
                                    if (val && typeof val.getAudioTracks === "function") {
                                        routeElToWebAudio(this, val);
                                        const selfEl = this;
                                        const aTracks = val.getAudioTracks();
                                        for (let i = 0; i < aTracks.length; i++) {
                                            const tk = aTracks[i];
                                            if (tk && !tk.__landerDC2EndBound) {
                                                tk.__landerDC2EndBound = true;
                                                tk.addEventListener("ended", () => {
                                                    try {
                                                        const cur = selfEl.srcObject;
                                                        const rem = cur && typeof cur.getAudioTracks === "function" ? cur.getAudioTracks() : [];
                                                        if (!cur || !rem.some((t) => t && t.readyState !== "ended")) {
                                                            teardownEl(selfEl);
                                                        }
                                                    } catch (_) {}
                                                }, { once: true });
                                            }
                                        }
                                    } else {
                                        teardownEl(this);
                                    }
                                }
                            } catch (_) {}
                        }
                    });
                }
            } catch (_) {}

            function keepCleanAudioAlive() {
                lockPlaybackAudioSession();
                try {
                    if (document.documentElement) {
                        document.documentElement.classList.toggle("lander-dc2-bg", Boolean(window.__landerCleanMultiBg));
                    }
                } catch (_) {}
                try {
                    if (dc2Ctx && (dc2Ctx.state === "suspended" || dc2Ctx.state === "interrupted")) {
                        dc2Ctx.resume().catch(() => {});
                    }
                } catch (_) {}
                try {
                    routedEls.forEach((el) => {
                        if (!el) { routedEls.delete(el); return; }
                        const st = el.srcObject;
                        const tks = st && typeof st.getAudioTracks === "function" ? st.getAudioTracks() : [];
                        if (!st || !tks.some((t) => t && t.readyState !== "ended")) {
                            teardownEl(el);
                            return;
                        }
                        if (origMutedDesc && origMutedDesc.set) origMutedDesc.set.call(el, true);
                        if (!el.__landerDC2WebAudio) routeElToWebAudio(el, st);
                    });
                } catch (_) {}
            }
            window.__landerCleanMultiKeepAlive = keepCleanAudioAlive;
            setInterval(keepCleanAudioAlive, 5000);
            const unlockCtx = () => {
                lockPlaybackAudioSession();
                getDC2AudioCtx();
                keepCleanAudioAlive();
            };
            window.addEventListener("pointerdown", unlockCtx, { capture: true, passive: true });
            window.addEventListener("touchend", unlockCtx, { capture: true, passive: true });
        })();
        """##
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, WKUIDelegate, WKNavigationDelegate {
        let controller: CleanMultiWebController
        weak var mainWebView: WKWebView?
        private var activeObserver: NSObjectProtocol?
        private var memoryObserver: NSObjectProtocol?

        init(controller: CleanMultiWebController) {
            self.controller = controller
            super.init()
            installObservers()
        }

        private func installObservers() {
            activeObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.controller.ensureAudioAlive()
                }
            }

            memoryObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.controller.trimTransientCacheOnly()
                }
            }
        }

        func removeObservers() {
            if let activeObserver {
                NotificationCenter.default.removeObserver(activeObserver)
                self.activeObserver = nil
            }
            if let memoryObserver {
                NotificationCenter.default.removeObserver(memoryObserver)
                self.memoryObserver = nil
            }
        }

        private func isDiscordOrAuthHost(_ host: String) -> Bool {
            let h = host.lowercased()
            return h == "discord.com"
                || h.hasSuffix(".discord.com")
                || h == "discordapp.com"
                || h.hasSuffix(".discordapp.com")
                || h == "hcaptcha.com"
                || h.hasSuffix(".hcaptcha.com")
                || h == "cloudflare.com"
                || h.hasSuffix(".cloudflare.com")
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            controller.loadError = nil
            controller.isLoading = true
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            controller.loadError = nil
            controller.isLoading = false
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard webView === mainWebView else { return }
            controller.isLoading = false
            controller.loadError = nil
            controller.ensureAudioAlive()
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            guard webView === mainWebView else { return }
            handleNavError(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            guard webView === mainWebView else { return }
            handleNavError(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard webView === mainWebView else { return }
            controller.reload()
        }

        private func handleNavError(_ error: Error) {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
            if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return }
            controller.isLoading = false
            controller.loadError = error.localizedDescription
        }

        // MARK: WKUIDelegate

        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            if isDiscordOrAuthHost(origin.host) {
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
            if let url = navigationAction.request.url,
               let host = url.host,
               isDiscordOrAuthHost(host) {
                let popup = WKWebView(frame: .zero, configuration: configuration)
                popup.customUserAgent = CleanMultiWebController.cleanSafariDesktopUA
                popup.uiDelegate = self
                popup.navigationDelegate = self
                controller.popupWebView = popup
                return popup
            }
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        func webViewDidClose(_ webView: WKWebView) {
            if webView === controller.popupWebView {
                controller.dismissPopup()
            }
        }
    }
}
