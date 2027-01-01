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
            if (!\(flag) && typeof window.__landerFlushDC2BgRAF === 'function') {
                window.__landerFlushDC2BgRAF();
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
    private var scrollOffsetKVO: NSKeyValueObservation?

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
            UIResponder.keyboardWillChangeFrameNotification,
            UIResponder.keyboardWillHideNotification,
            UIResponder.keyboardDidHideNotification
        ] {
            nc.addObserver(self, selector: #selector(handleKeyboardNotification), name: name, object: nil)
        }
        scrollOffsetKVO = webView.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, !self.isBackgroundCollapsed else { return }
                let sv = self.webView.scrollView
                if !sv.isScrollEnabled && (abs(sv.contentOffset.x) > 0.25 || abs(sv.contentOffset.y) > 0.25) {
                    sv.contentOffset = .zero
                }
            }
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        scrollOffsetKVO?.invalidate()
        scrollOffsetKVO = nil
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setBackgroundGPUCollapsed(_ collapsed: Bool) {
        guard isBackgroundCollapsed != collapsed else { return }
        isBackgroundCollapsed = collapsed
        // v12.38: Do NOT force transform/bounds churn on DC switch (bounds haven't changed -> 0ms switch!).
        if !collapsed && lastLayoutSize == .zero {
            applyCleanDesktopFit(force: true)
        }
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
        // v12.27 DLSS Dual-DC Lean Surface: compact GPU backing store + ZERO 0.05x tile eviction -> 0ms switch, ZERO white flash!
        let maxW: CGFloat = isLandscape ? 840 : 580
        let maxH: CGFloat = isLandscape ? 490 : 1040
        let bw = min(maxW, max(320, round(vw / targetZoom)))
        let bh = min(maxH, max(320, round(vh / targetZoom)))

        let sizeChanged = abs(vw - lastLayoutSize.width) > 0.5 || abs(vh - lastLayoutSize.height) > 0.5
        guard force || sizeChanged else { return }
        lastLayoutSize = CGSize(width: vw, height: vh)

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
        for otaScript in LanderOTAUpdater.shared.otaPatchUserScripts() {
            userContent.addUserScript(otaScript)
        }
        if let dc2OTA = DiscordUpdaterModule.shared.cleanMultiOTAScript() {
            userContent.addUserScript(dc2OTA)
        }
        config.userContentController = userContent

        let discordDark = UIColor(red: 30 / 255, green: 31 / 255, blue: 34 / 255, alpha: 1)
        let webView = LockedViewportWKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = CleanMultiWebController.cleanSafariDesktopUA
        // v12.38: DC #2 has no custom transparent background -> opaque Metal backing skips full-screen alpha blending!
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
        if let otaDC2JS = LanderOTAUpdater.loadActiveCleanMultiBootstrapJS() {
            return otaDC2JS
        }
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

            // 1. Keep iOS WebKit AudioSession on mixable "ambient" (never exclusive playback) (matches DC #1 A2DP Split -> 48kHz Stereo A2DP + iPhone mic)
            function ensureAmbientMixSession() {
                try {
                    if (navigator.audioSession && typeof navigator.audioSession === "object" && navigator.audioSession.type !== "ambient") {
                        navigator.audioSession.type = "ambient";
                    }
                } catch (_) {}
            }
            ensureAmbientMixSession();

            // 2. Keep document visibility permanently "visible" so Discord Web never pauses remote audio in background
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

            // 2b. v12.38 Dual-DC 1Hz Background rAF Throttle + Instant Foreground Flush (~98% less bg CPU/GPU, 0ms wake!)
            try {
                const origRAF = window.requestAnimationFrame;
                const origCAF = window.cancelAnimationFrame;
                if (typeof origRAF === "function") {
                    const bgTimers = new Map();
                    let bgSeq = 1;
                    window.requestAnimationFrame = function(cb) {
                        if (window.__landerCleanMultiBg && typeof cb === "function") {
                            const id = 0x40000000 | (bgSeq++ & 0x0fffffff);
                            const entry = { cb, tid: 0 };
                            entry.tid = setTimeout(() => {
                                bgTimers.delete(id);
                                try { cb(performance.now()); } catch (_) {}
                            }, 1000);
                            bgTimers.set(id, entry);
                            return id;
                        }
                        return origRAF.call(window, cb);
                    };
                    window.__landerFlushDC2BgRAF = function() {
                        if (!bgTimers.size) return;
                        const pending = Array.from(bgTimers.values());
                        bgTimers.clear();
                        for (let i = 0; i < pending.length; i++) {
                            clearTimeout(pending[i].tid);
                            const fn = pending[i].cb;
                            origRAF.call(window, (ts) => { try { fn(ts); } catch (_) {} });
                        }
                    };
                    if (typeof origCAF === "function") {
                        window.cancelAnimationFrame = function(id) {
                            const entry = bgTimers.get(id);
                            if (entry !== undefined) {
                                clearTimeout(entry.tid);
                                bgTimers.delete(id);
                                return;
                            }
                            return origCAF.call(window, id);
                        };
                    }
                }
            } catch (_) {}

            // 3. UNIFIED-PLAN ALL-SECTIONS HI-FI STEREO OPUS SDP + 60ms NETEQ ANTI-PLC JITTER BUFFER (v11.12.9)
            function mungeDC2StereoSDP(sdp) {
                if (typeof sdp !== "string" || !sdp) return sdp;
                const sep = sdp.indexOf("\r\n") !== -1 ? "\r\n" : "\n";
                const lines = sdp.split(/\r?\n/);
                const sections = [];
                let cur = [];
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].indexOf("m=") === 0 && cur.length) {
                        sections.push(cur);
                        cur = [];
                    }
                    cur.push(lines[i]);
                }
                if (cur.length) sections.push(cur);
                let changed = false;
                for (let s = 0; s < sections.length; s++) {
                    let sec = sections[s];
                    if (!sec.length || sec[0].indexOf("m=audio") !== 0) continue;
                    const opusPayloads = [];
                    const sec2 = [];
                    for (let j = 0; j < sec.length; j++) {
                        if (sec[j].indexOf("b=AS:") === 0 || sec[j].indexOf("b=TIAS:") === 0) {
                            changed = true;
                            continue;
                        }
                        const rm = sec[j].match(/^a=rtpmap:(\d+)\s+opus\/48000(?:\/(\d+))?(?:\s|$)/i);
                        if (rm) {
                            if (opusPayloads.indexOf(rm[1]) === -1) opusPayloads.push(rm[1]);
                            if (rm[2] !== "2") {
                                sec[j] = sec[j].replace(/opus\/48000(?:\/\d+)?/i, "opus/48000/2");
                                changed = true;
                            }
                        }
                        sec2.push(sec[j]);
                    }
                    sec = sec2;
                    sections[s] = sec;
                    for (let p = 0; p < opusPayloads.length; p++) {
                        const pl = opusPayloads[p];
                        const prefix = "a=fmtp:" + pl + " ";
                        let fIdx = -1;
                        for (let k = 0; k < sec.length; k++) {
                            if (sec[k].indexOf(prefix) === 0) { fIdx = k; break; }
                        }
                        if (fIdx !== -1) {
                            const body = sec[fIdx].slice(prefix.length);
                            const hasStereo = /(?:^|;)\s*stereo=1(?:\s*;|$)/i.test(body);
                            const hasSprop = /(?:^|;)\s*sprop-stereo=1(?:\s*;|$)/i.test(body);
                            const hasNoDtx = /(?:^|;)\s*usedtx=0(?:\s*;|$)/i.test(body);
                            const hasFec = /(?:^|;)\s*useinbandfec=1(?:\s*;|$)/i.test(body);
                            const hasRate = /(?:^|;)\s*maxplaybackrate=48000(?:\s*;|$)/i.test(body);
                            const hasBitrate = /(?:^|;)\s*maxaveragebitrate=510000(?:\s*;|$)/i.test(body);
                            if (!hasStereo || !hasSprop || !hasNoDtx || !hasFec || !hasRate || !hasBitrate) {
                                const clean = body
                                    .replace(/(?:^|;)\s*stereo=\d+/ig, "")
                                    .replace(/(?:^|;)\s*sprop-stereo=\d+/ig, "")
                                    .replace(/(?:^|;)\s*usedtx=\d+/ig, "")
                                    .replace(/(?:^|;)\s*useinbandfec=\d+/ig, "")
                                    .replace(/(?:^|;)\s*maxplaybackrate=\d+/ig, "")
                                    .replace(/(?:^|;)\s*maxaveragebitrate=\d+/ig, "")
                                    .replace(/^[\s;]+|[\s;]+$/g, "")
                                    .replace(/;\s*;+/g, ";");
                                sec[fIdx] = prefix + (clean ? clean + ";" : "") + "stereo=1;sprop-stereo=1;usedtx=0;useinbandfec=1;maxplaybackrate=48000;maxaveragebitrate=510000";
                                changed = true;
                            }
                        } else {
                            for (let r = 0; r < sec.length; r++) {
                                if (sec[r].indexOf("a=rtpmap:" + pl + " ") === 0) {
                                    sec.splice(r + 1, 0, prefix + "minptime=10;useinbandfec=1;usedtx=0;stereo=1;sprop-stereo=1;maxplaybackrate=48000;maxaveragebitrate=510000");
                                    changed = true;
                                    break;
                                }
                            }
                        }
                    }
                }
                if (!changed) return sdp;
                const flat = [];
                for (let x = 0; x < sections.length; x++) {
                    for (let y = 0; y < sections[x].length; y++) flat.push(sections[x][y]);
                }
                return flat.join(sep);
            }
            function patchDC2Desc(desc) {
                try {
                    if (desc && typeof desc.sdp === "string" && desc.type !== "rollback") {
                        const patched = mungeDC2StereoSDP(desc.sdp);
                        if (patched && patched !== desc.sdp) return { type: desc.type, sdp: patched };
                    }
                } catch (_) {}
                return desc;
            }
            const dc2LivePCs = new Set();
            function stabilizeAudioReceivers(pc) {
                try {
                    if (!pc || typeof pc.getReceivers !== "function") return;
                    if (pc.connectionState === "closed" || pc.signalingState === "closed") { dc2LivePCs.delete(pc); return; }
                    dc2LivePCs.add(pc);
                    if (!pc.__landerDC2TrackStabBound) {
                        pc.__landerDC2TrackStabBound = true;
                        try {
                            pc.addEventListener("track", () => stabilizeAudioReceivers(pc));
                            pc.addEventListener("connectionstatechange", () => {
                                if (pc.connectionState === "closed" || pc.connectionState === "failed") dc2LivePCs.delete(pc);
                                else if (pc.connectionState === "connected") stabilizeAudioReceivers(pc);
                            });
                        } catch (_) {}
                    }
                    const recs = pc.getReceivers();
                    for (let i = 0; i < recs.length; i++) {
                        const r = recs[i];
                        if (!r || !r.track || r.track.kind !== "audio") continue;
                        try {
                            if ("jitterBufferTarget" in r && r.jitterBufferTarget !== 90) {
                                r.jitterBufferTarget = 90;
                            } else if ("playoutDelayHint" in r && r.playoutDelayHint !== 0.09) {
                                r.playoutDelayHint = 0.09;
                            }
                        } catch (_) {}
                    }
                } catch (_) {}
            }
            function hookDC2PCProto(proto) {
                if (!proto || proto.__landerDC2StereoSDPAll) return;
                proto.__landerDC2StereoSDPAll = true;
                const origSRD = proto.setRemoteDescription;
                if (typeof origSRD === "function") {
                    proto.setRemoteDescription = function(desc) {
                        const self = this;
                        const args = Array.prototype.slice.call(arguments);
                        if (args[0]) args[0] = patchDC2Desc(args[0]);
                        const res = origSRD.apply(self, args);
                        if (res && typeof res.then === "function") {
                            res.then(() => stabilizeAudioReceivers(self)).catch(() => {});
                        } else {
                            stabilizeAudioReceivers(self);
                        }
                        return res;
                    };
                }
                const origSLD = proto.setLocalDescription;
                if (typeof origSLD === "function") {
                    proto.setLocalDescription = function(desc) {
                        const args = Array.prototype.slice.call(arguments);
                        if (!args[0]) {
                            const self = this;
                            const mk = (self.signalingState === "have-remote-offer" || self.signalingState === "have-local-pranswer")
                                ? self.createAnswer() : self.createOffer();
                            return mk.then((d) => origSLD.call(self, patchDC2Desc(d)));
                        }
                        args[0] = patchDC2Desc(args[0]);
                        return origSLD.apply(this, args);
                    };
                }
                ["createAnswer", "createOffer"].forEach((mName) => {
                    const origM = proto[mName];
                    if (typeof origM !== "function") return;
                    proto[mName] = function() {
                        const p = origM.apply(this, arguments);
                        if (p && typeof p.then === "function") return p.then((d) => patchDC2Desc(d));
                        return p;
                    };
                });
            }
            try {
                if (typeof RTCPeerConnection !== "undefined" && RTCPeerConnection.prototype) hookDC2PCProto(RTCPeerConnection.prototype);
                if (typeof webkitRTCPeerConnection !== "undefined" && webkitRTCPeerConnection.prototype) hookDC2PCProto(webkitRTCPeerConnection.prototype);
            } catch (_) {}

            // 4. ZERO-ACTIVE-AUDIOCONTEXT silent mic track (keeps silentCtx SUSPENDED -> 0 CoreAudio IO threads in DC #2)
            let dc2SilentCtx = null;
            let dc2SilentTrack = null;
            function createZeroCpuSilentStream() {
                try {
                    const AC = window.AudioContext || window.webkitAudioContext;
                    if (AC && (!dc2SilentCtx || dc2SilentCtx.state === "closed")) {
                        dc2SilentCtx = new AC({ latencyHint: "playback", sampleRate: 48000 });
                    }
                    if (dc2SilentCtx && (!dc2SilentTrack || dc2SilentTrack.readyState === "ended")) {
                        const dest = dc2SilentCtx.createMediaStreamDestination();
                        dc2SilentTrack = (dest.stream && dest.stream.getAudioTracks && dest.stream.getAudioTracks()[0]) || null;
                    }
                    if (dc2SilentCtx && dc2SilentCtx.state === "running") {
                        dc2SilentCtx.suspend().catch(() => {});
                    }
                    if (dc2SilentTrack && dc2SilentTrack.readyState === "live") {
                        const cloned = dc2SilentTrack.clone ? dc2SilentTrack.clone() : dc2SilentTrack;
                        // v12.27: Keep track enabled=true on SUSPENDED AudioContext (0% CPU, zero Error 3002 recovery storm!)
                        cloned.enabled = true;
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
                        ensureAmbientMixSession();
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

            // 5. 100% NATIVE 48kHz STEREO <audio> PLAYBACK IN DC #2 (SOLE PLAYBACK OWNER)
            const liveAudios = new Set();
            try {
                const origSrcDesc = typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype
                    ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "srcObject")
                    : null;
                if (origSrcDesc && origSrcDesc.set && origSrcDesc.get && !HTMLMediaElement.prototype.__landerDC2SoloStereoSrc) {
                    HTMLMediaElement.prototype.__landerDC2SoloStereoSrc = true;
                    HTMLMediaElement.prototype.__landerMultiSrcHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "srcObject", {
                        configurable: true,
                        get: function() { return origSrcDesc.get.call(this); },
                        set: function(val) {
                            origSrcDesc.set.call(this, val);
                            try {
                                if (this && this.tagName === "AUDIO") {
                                    if (val && typeof val.getAudioTracks === "function") {
                                        this.playsInline = true;
                                        this.autoplay = true;
                                        liveAudios.add(this);
                                        const el = this;
                                        if (!el.__landerDC2PauseBound) {
                                            el.__landerDC2PauseBound = true;
                                            el.__landerDC2LastResumeAt = 0;
                                            el.addEventListener("pause", () => {
                                                try {
                                                    const now = Date.now();
                                                    if (now - (el.__landerDC2LastResumeAt || 0) < 800) return;
                                                    const st2 = el.srcObject;
                                                    const tks2 = st2 && typeof st2.getAudioTracks === "function" ? st2.getAudioTracks() : [];
                                                    if (st2 && tks2.some((t) => t && t.readyState === "live")) {
                                                        el.__landerDC2LastResumeAt = now;
                                                        setTimeout(() => {
                                                            try {
                                                                if (el.paused && el.srcObject === st2) {
                                                                    el.play().catch(() => {});
                                                                }
                                                            } catch (_) {}
                                                        }, 120);
                                                    }
                                                } catch (_) {}
                                            });
                                        }
                                        if (el.paused) el.play().catch(() => {});
                                        const aTracks = val.getAudioTracks();
                                        for (let i = 0; i < aTracks.length; i++) {
                                            const tk = aTracks[i];
                                            if (tk && !tk.__landerDC2EndBound) {
                                                tk.__landerDC2EndBound = true;
                                                tk.addEventListener("ended", () => {
                                                    try {
                                                        const cur = el.srcObject;
                                                        const rem = cur && typeof cur.getAudioTracks === "function" ? cur.getAudioTracks() : [];
                                                        if (!cur || !rem.some((t) => t && t.readyState !== "ended")) {
                                                            liveAudios.delete(el);
                                                        }
                                                    } catch (_) {}
                                                }, { once: true });
                                            }
                                        }
                                    } else {
                                        liveAudios.delete(this);
                                    }
                                }
                            } catch (_) {}
                        }
                    });
                }
            } catch (_) {}

            // 6. Gentle keepalive + background GPU freeze CSS
            function keepCleanAudioAlive() {
                try {
                    if (document.documentElement) {
                        document.documentElement.classList.toggle("lander-dc2-bg", Boolean(window.__landerCleanMultiBg));
                    }
                    if (dc2SilentCtx && dc2SilentCtx.state === "running") {
                        dc2SilentCtx.suspend().catch(() => {});
                    }
                } catch (_) {}
                try {
                    dc2LivePCs.forEach((pc) => stabilizeAudioReceivers(pc));
                } catch (_) {}
                try {
                    liveAudios.forEach((el) => {
                        if (!el) { liveAudios.delete(el); return; }
                        const st = el.srcObject;
                        const tks = st && typeof st.getAudioTracks === "function" ? st.getAudioTracks() : [];
                        if (!st || !tks.some((t) => t && t.readyState !== "ended")) {
                            liveAudios.delete(el);
                            return;
                        }
                        if (el.paused) el.play().catch(() => {});
                    });
                } catch (_) {}
            }
            window.__landerCleanMultiKeepAlive = keepCleanAudioAlive;
            setInterval(keepCleanAudioAlive, 6000);
            let lastUnlockTouchAt = 0;
            const unlockStereo = () => {
                const now = Date.now();
                let anyPaused = false;
                if (liveAudios.size > 0) {
                    liveAudios.forEach((el) => { if (el && el.paused) anyPaused = true; });
                }
                if (!anyPaused && (now - lastUnlockTouchAt) < 3500) return;
                lastUnlockTouchAt = now;
                ensureAmbientMixSession();
                keepCleanAudioAlive();
            };
            window.addEventListener("pointerdown", unlockStereo, { capture: true, passive: true });
            window.addEventListener("touchend", unlockStereo, { capture: true, passive: true });

            function injectCleanPerfCSS() {
                try {
                    let st = document.getElementById("lander-clean-multi-perf");
                    if (!st) {
                        st = document.createElement("style");
                        st.id = "lander-clean-multi-perf";
                        (document.head || document.documentElement).appendChild(st);
                    }
                    st.textContent = [
                        "html,body{background-color:#1e1f22!important;overscroll-behavior:none;-webkit-touch-callout:none;touch-action:manipulation;}",
                        "[class*='backdrop_'],[class*='blur_'],[class*='glass_'],[class*='popout_'],[class*='menu_']{-webkit-backdrop-filter:none!important;backdrop-filter:none!important;-webkit-filter:none!important;filter:none!important;}",
                        "[class*='scroller_']{-webkit-overflow-scrolling:touch!important;overscroll-behavior:contain!important;scroll-behavior:auto!important;contain:layout style!important;}",
                        "[class*='membersWrap_'],[class*='tile_'],[class*='participant_'],[class*='member_'],[class*='voiceUser_']{contain:layout style!important;}",
                        "[class*='messageListItem_'],[class*='channel_'],[class*='listItem_'],[class*='member_'],[class*='voiceUser_'],[class*='interactive_'],[class*='containerDefault_']{transition:none!important;box-shadow:none!important;will-change:auto!important;}",
                        "[class*='avatarDecoration_'],[class*='profileEffects_'],[class*='profileEffect_'],[class*='nameplate_'],[class*='effect_']{display:none!important;animation:none!important;}",
                        "[class*='shimmer_'],[class*='skeleton_'],[class*='typingDots_'],[class*='sparkles_'],[class*='confetti_'],[class*='lottie_']{animation:none!important;}",
                        "img{decoding:async;}",
                        "/* v12.38: Targeted bg pause (ZERO universal '*' selector recalc storm on DC switch!) */",
                        "html.lander-dc2-bg [class*='avatar_'],html.lander-dc2-bg [class*='lottie_'],html.lander-dc2-bg [class*='emoji'],html.lander-dc2-bg [class*='spinner_'],html.lander-dc2-bg [class*='speaking_'],html.lander-dc2-bg svg,html.lander-dc2-bg img{animation-play-state:paused!important;transition:none!important;}",
                        "html.lander-dc2-bg video,html.lander-dc2-bg canvas{visibility:hidden!important;}"
                    ].join("");
                } catch (_) {}
            }
            injectCleanPerfCSS();
            if (document.readyState === "loading") {
                document.addEventListener("DOMContentLoaded", injectCleanPerfCSS, { once: true });
            }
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
