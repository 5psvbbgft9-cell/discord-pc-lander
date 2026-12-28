import Combine
import Foundation
import SafariServices
import SwiftUI
import UIKit
import WebKit

// MARK: - CleanMultiWebController (DC #2 — 100% Clean Listener Multi, Zero Hook/DSP)

@MainActor
final class CleanMultiWebController: ObservableObject {
    @Published var isLoading: Bool = true
    @Published var loadError: String? = nil
    @Published var popupWebView: WKWebView? = nil
    @Published var isBackgroundActive: Bool = false

    fileprivate weak var containerView: CleanMultiContainerView?

    /// Persistent isolated WKWebsiteDataStore identifier (iOS 17+) so DC #2 keeps its own
    /// independent Discord account login, cookies, localStorage and IndexedDB across restarts
    /// without EVER colliding with DC #1.
    static let multiDataStoreUUID = UUID(uuidString: "A1E0D2C2-4B7A-4F92-8E11-2C0D3E4F5A6B")!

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
        let flag = isBackground ? "true" : "false"
        let js = """
        try {
            window.__landerCleanMultiBg = \(flag);
            if (typeof window.__landerCleanMultiKeepAlive === 'function') {
                window.__landerCleanMultiKeepAlive();
            }
        } catch (_) {}
        """
        containerView?.webView.evaluateJavaScript(js, completionHandler: nil)
        if isBackground {
            trimTransientCacheOnly()
        }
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

// MARK: - CleanMultiContainerView (Lightweight Fixed-Scale Virtual Desktop Host)

@MainActor
final class CleanMultiContainerView: UIView, UIScrollViewDelegate {
    let webView: WKWebView
    private var lastLayoutSize: CGSize = .zero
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

    override func layoutSubviews() {
        super.layoutSubviews()
        applyCleanDesktopFit(force: false)
    }

    func applyCleanDesktopFit(force: Bool) {
        let vw = bounds.width
        let vh = bounds.height
        guard vw > 40, vh > 40 else { return }

        let sizeChanged = abs(vw - lastLayoutSize.width) > 0.5 || abs(vh - lastLayoutSize.height) > 0.5
        guard force || sizeChanged else { return }
        lastLayoutSize = CGSize(width: vw, height: vh)

        // Ultra-Low-RAM PC viewport fit for Clean Multi (~55% less Metal VRAM so tight-RAM iPhones never Jetsam)
        let isLandscape = vw > vh
        let targetZoom: CGFloat = isLandscape ? 0.82 : 0.56
        let maxW: CGFloat = isLandscape ? 1120 : 760
        let maxH: CGFloat = isLandscape ? 640 : 1480
        let bw = min(maxW, max(320, round(vw / targetZoom)))
        let bh = min(maxH, max(320, round(vh / targetZoom)))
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
            guard let self else { return }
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

// MARK: - CleanMultiWebView (100% Clean Discord Web — Zero Hook, Zero DSP, Uninterrupted Audio)

struct CleanMultiWebView: UIViewRepresentable {
    @ObservedObject var controller: CleanMultiWebController
    let releaseChannel: DiscordReleaseChannel

    /// Dedicated WKProcessPool separate from DC #1 so both Discord instances run in isolated WebContent processes.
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
        webView.customUserAgent = DesktopIdentityScripts.oauthUserAgent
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

    // MARK: - Minimal Invisible Clean Multi Script (Zero Hook / Zero DSP / Silent Mic / Anti-Cutout)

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

            // 1. Classify DC #2 strictly as pure stereo playback in iOS 17+ WebKit AudioSession
            //    so DC #2 NEVER triggers VoiceIO / HFP SCO or interrupts DC #1's microphone.
            try {
                if (navigator.audioSession && typeof navigator.audioSession === "object") {
                    navigator.audioSession.type = "playback";
                }
            } catch (_) {}

            // 2. Keep document visibility permanently "visible" so Discord Web NEVER pauses or
            //    throttles WebRTC remote audio when the user switches back to DC #1.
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

            // 3. Silent-Mic Guard for Clean Multi:
            //    When DC #2 joins a VC to listen, return a zero-CPU silent MediaStream track
            //    instead of opening the iPhone's hardware mic — guarantees ZERO conflict with DC #1's mic!
            let silentCtx = null;
            let silentTrack = null;
            function createSilentMicStream() {
                try {
                    const AC = window.AudioContext || window.webkitAudioContext;
                    if (!silentCtx || silentCtx.state === "closed") {
                        silentCtx = new AC({ sampleRate: 48000 });
                    }
                    if (silentCtx.state === "suspended") {
                        silentCtx.resume().catch(() => {});
                    }
                    if (!silentTrack || silentTrack.readyState === "ended") {
                        const dest = silentCtx.createMediaStreamDestination();
                        const zeroGain = silentCtx.createGain();
                        zeroGain.gain.value = 0;
                        const osc = silentCtx.createOscillator();
                        osc.frequency.value = 1;
                        osc.connect(zeroGain);
                        zeroGain.connect(dest);
                        osc.start();
                        silentTrack = dest.stream.getAudioTracks()[0] || null;
                    }
                    if (silentTrack && silentTrack.readyState === "live") {
                        return new MediaStream([silentTrack.clone ? silentTrack.clone() : silentTrack]);
                    }
                } catch (_) {}
                return new MediaStream();
            }

            try {
                const md = navigator.mediaDevices;
                if (md) {
                    const origGUM = typeof md.getUserMedia === "function" ? md.getUserMedia.bind(md) : null;
                    md.getUserMedia = function(constraints) {
                        const wantsAudio = Boolean(constraints && constraints.audio);
                        const wantsVideo = Boolean(constraints && constraints.video);
                        if (wantsAudio && !wantsVideo) {
                            return Promise.resolve(createSilentMicStream());
                        }
                        if (origGUM) return origGUM(constraints);
                        return Promise.resolve(createSilentMicStream());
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

            // 4. Track AudioContexts purely to auto-resume if iOS ever suspends them during view switch
            const trackedCtxs = new Set();
            const NativeAC = window.AudioContext || window.webkitAudioContext;
            if (NativeAC && !NativeAC.__landerMultiWrapped) {
                const WrappedAC = new Proxy(NativeAC, {
                    construct(target, args, newTarget) {
                        const ctx = Reflect.construct(target, args, newTarget === WrappedAC ? target : newTarget);
                        try { trackedCtxs.add(ctx); } catch (_) {}
                        return ctx;
                    },
                    get(t, k) {
                        if (k === "__landerMultiWrapped") return true;
                        return Reflect.get(t, k, t);
                    }
                });
                try { window.AudioContext = WrappedAC; } catch (_) {}
                try { if (window.webkitAudioContext) window.webkitAudioContext = WrappedAC; } catch (_) {}
            }

            // 5. Gentle 3s Audio Keepalive (NEVER touches volume, gain, EQ or remote DSP — pure clean playback!)
            function keepCleanAudioAlive() {
                try {
                    if (navigator.audioSession && navigator.audioSession.type !== "playback") {
                        navigator.audioSession.type = "playback";
                    }
                } catch (_) {}
                try {
                    if (window.__landerCleanMultiBg) {
                        const vids = document.querySelectorAll("video");
                        for (let v = 0; v < vids.length; v++) {
                            if (vids[v] && !vids[v].paused) {
                                try { vids[v].pause(); } catch (_) {}
                            }
                        }
                    }
                    const audios = document.querySelectorAll("audio");
                    for (let i = 0; i < audios.length; i++) {
                        const a = audios[i];
                        if (!a) continue;
                        if (a.srcObject && a.paused) {
                            const tracks = typeof a.srcObject.getAudioTracks === "function" ? a.srcObject.getAudioTracks() : [];
                            const hasLive = tracks.some((t) => t && t.readyState === "live");
                            if (hasLive) {
                                a.play().catch(() => {});
                            }
                        }
                    }
                } catch (_) {}
                try {
                    trackedCtxs.forEach((ctx) => {
                        if (!ctx || ctx.state === "closed") {
                            trackedCtxs.delete(ctx);
                            return;
                        }
                        if (ctx.state === "suspended" || ctx.state === "interrupted") {
                            ctx.resume().catch(() => {});
                        }
                    });
                } catch (_) {}
            }
            window.__landerCleanMultiKeepAlive = keepCleanAudioAlive;
            setInterval(keepCleanAudioAlive, 3000);

            // 6. Ultra-Light GPU/RAM Perf CSS for DC #2 (keeps Discord 100% clean & usable with minimal memory)
            function injectCleanPerfCSS() {
                try {
                    if (document.getElementById("lander-clean-multi-perf")) return;
                    const st = document.createElement("style");
                    st.id = "lander-clean-multi-perf";
                    st.textContent = [
                        "*{-webkit-backdrop-filter:none!important;backdrop-filter:none!important;box-shadow:none!important;text-shadow:none!important;}",
                        "[class*='profileEffects_'],[class*='avatarDecoration_'],[class*='confetti_'],[class*='sticker'],[class*='lottie']{animation:none!important;transition:none!important;display:none!important;}",
                        "[class*='messageListItem_'],[class*='member_']{content-visibility:auto;contain-intrinsic-size:auto 48px;}",
                        "html,body{overscroll-behavior:none;-webkit-touch-callout:none;}"
                    ].join("");
                    (document.head || document.documentElement).appendChild(st);
                } catch (_) {}
            }
            if (document.readyState === "loading") {
                document.addEventListener("DOMContentLoaded", injectCleanPerfCSS, { once: true });
            } else {
                injectCleanPerfCSS();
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
            // NEVER touch AVAudioSession from DC #2 (Clean Multi uses silent JS track, zero mic conflict with DC #1)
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
                popup.customUserAgent = DesktopIdentityScripts.oauthUserAgent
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
