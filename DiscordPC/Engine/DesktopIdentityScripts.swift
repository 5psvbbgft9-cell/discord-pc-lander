import CoreGraphics
import Foundation

enum DesktopIdentityScripts {
    // Clean Windows Desktop Chrome 138 UA (matches real Equibop/Vesktop):
    // Ensures platform.js detects Chrome 138 on Windows so Discord enables WebRTC VIDEO (ec.g7),
    // Go Live Screen Share (DESKTOP_CAPTURE), DAVE E2EE (RTCRtpScriptTransform), and connection state events (ec.LU).
    static let desktopUserAgent: String =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.7204.243 Safari/537.36"

    static let oauthUserAgent: String =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36"

    static let discordDesktopVersion: String = "1.0.9256"

    static let nativeBridgeHandlerName: String = "discordNative"
    static let audioStateHandlerName: String = "audioState"
    static let nativeFetchHandlerName: String = "nativeFetch"
    static let nativeAudioPullHandlerName: String = "landerAudioPull"
    static let opusTxHandlerName: String = "landerOpusTx"

    static func identityBootstrapScript(
        releaseChannel: String,
        enableFullDiscordNative: Bool,
        moduleVersionsJSON: String,
        persistedSettingsJSON: String,
        initialRPCJSON: String,
        voiceX10ConfigJSON: String
    ) -> String {
        let safeChannel: String
        switch releaseChannel.lowercased() {
        case "canary":
            safeChannel = "canary"
        case "ptb":
            safeChannel = "ptb"
        default:
            safeChannel = "stable"
        }

        let nativeFlag = enableFullDiscordNative ? "true" : "false"
        let versionLiteral = discordDesktopVersion
        let nativeHandler = nativeBridgeHandlerName
        let audioHandler = audioStateHandlerName
        let fetchHandler = nativeFetchHandlerName
        let safeModuleVersions = sanitizedJSONLiteral(moduleVersionsJSON, requireObject: true, fallback: "{}")
        let safePersistedSettings = sanitizedJSONLiteral(persistedSettingsJSON, requireObject: true, fallback: "{}")
        let safeInitialRPC = sanitizedJSONLiteral(initialRPCJSON, requireObject: false, fallback: "null")
        let safeVoiceX10 = sanitizedJSONLiteral(
            voiceX10ConfigJSON,
            requireObject: true,
            fallback: "{\"enabled\":true,\"gain\":1,\"stereo\":true,\"bypassProcessing\":false,\"overdrive\":false,\"bitrateKbps\":510}"
        )
        let safeRuntimeConfig = sanitizedJSONLiteral(
            LanderOTAUpdater.currentRuntimeConfigJSON(),
            requireObject: true,
            fallback: "{}"
        )

        let bootConfigHeader = ##"""
        window.__landerBootConfig = {
            releaseChannel: "\##(safeChannel)",
            desktopVersion: "\##(versionLiteral)",
            enableFullDiscordNative: \##(nativeFlag),
            nativeHandler: "\##(nativeHandler)",
            audioHandler: "\##(audioHandler)",
            fetchHandler: "\##(fetchHandler)",
            moduleVersions: \##(safeModuleVersions),
            persistedSettings: \##(safePersistedSettings),
            initialRPC: \##(safeInitialRPC),
            voiceX10: \##(safeVoiceX10),
            runtimeConfig: \##(safeRuntimeConfig)
        };
        """##

        if let otaIdentityJS = LanderOTAUpdater.loadActiveIdentityBootstrapJS() {
            return bootConfigHeader + "\n" + otaIdentityJS
        }

        return bootConfigHeader + "\n" + ##"""
        (() => {
            "use strict";

            const host = (window.location && window.location.hostname || "").toLowerCase();
            const isDiscordHost =
                host === "discord.com" ||
                host.endsWith(".discord.com") ||
                host === "discordapp.com" ||
                host.endsWith(".discordapp.com");

            if (!isDiscordHost) {
                return;
            }

            if (window.__landerIdentityBootstrapped) {
                return;
            }
            window.__landerIdentityBootstrapped = true;

            // v12.38 Dual-DC 1Hz Background rAF Throttle + Instant Foreground Flush (~98% less bg CPU/GPU, 0ms wake & ZERO voice cut!)
            try {
                const origRAF = window.requestAnimationFrame;
                const origCAF = window.cancelAnimationFrame;
                if (typeof origRAF === "function") {
                    const bgTimers = new Map();
                    let bgSeq = 1;
                    window.requestAnimationFrame = function (cb) {
                        if (window.__landerDualDCBg && typeof cb === "function") {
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
                    window.__landerFlushDC1BgRAF = function () {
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
                        window.cancelAnimationFrame = function (id) {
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

            const __BC = window.__landerBootConfig || {};
            const RELEASE_CHANNEL = typeof __BC.releaseChannel === "string" ? __BC.releaseChannel : "\##(safeChannel)";
            const DESKTOP_VERSION = typeof __BC.desktopVersion === "string" ? __BC.desktopVersion : "\##(versionLiteral)";
            const ENABLE_FULL_DISCORD_NATIVE = typeof __BC.enableFullDiscordNative === "boolean" ? __BC.enableFullDiscordNative : \##(nativeFlag);
            const NATIVE_HANDLER = typeof __BC.nativeHandler === "string" ? __BC.nativeHandler : "\##(nativeHandler)";
            const AUDIO_HANDLER = typeof __BC.audioHandler === "string" ? __BC.audioHandler : "\##(audioHandler)";
            const FETCH_HANDLER = typeof __BC.fetchHandler === "string" ? __BC.fetchHandler : "\##(fetchHandler)";
            const MODULE_VERSIONS = (__BC.moduleVersions && typeof __BC.moduleVersions === "object") ? __BC.moduleVersions : \##(safeModuleVersions);
            const PERSISTED_SETTINGS = (__BC.persistedSettings && typeof __BC.persistedSettings === "object") ? __BC.persistedSettings : \##(safePersistedSettings);
            const INITIAL_RPC = __BC.initialRPC !== undefined ? __BC.initialRPC : \##(safeInitialRPC);
            let VOICE_X10_CONFIG = Object.assign({
                enabled: true,
                nativeUdpEnabled: false,
                gain: 1.0,
                stereo: true,
                bypassProcessing: false,
                overdrive: false,
                bitrateKbps: 510,
                moduleName: "Shakaz Voice Engine 510k"
            }, (__BC.voiceX10 && typeof __BC.voiceX10 === "object") ? __BC.voiceX10 : \##(safeVoiceX10));
            window.__landerVoiceX10Config = VOICE_X10_CONFIG;

            function postNative(handlerName, payload) {
                try {
                    const handlers = window.webkit && window.webkit.messageHandlers;
                    if (handlers && handlers[handlerName] && typeof handlers[handlerName].postMessage === "function") {
                        handlers[handlerName].postMessage(payload);
                        return true;
                    }
                } catch (_) {}
                return false;
            }

            function defineGetter(target, prop, getter) {
                if (!target) return;
                try {
                    Object.defineProperty(target, prop, {
                        configurable: true,
                        enumerable: true,
                        get: getter
                    });
                } catch (_) {
                    try {
                        Object.defineProperty(window.navigator, prop, {
                            configurable: true,
                            enumerable: true,
                            get: getter
                        });
                    } catch (_) {}
                }
            }

            // 1. Desktop Windows/Chrome identity overrides (defeats Apple vendor + maxTouchPoints iOS checks)
            const navProto = Object.getPrototypeOf(window.navigator);
            defineGetter(navProto, "platform", () => "Win32");
            defineGetter(navProto, "vendor", () => "Google Inc.");
            defineGetter(navProto, "maxTouchPoints", () => 0);

            const uaBrands = [
                { brand: "Chromium", version: "138" },
                { brand: "Google Chrome", version: "138" },
                { brand: "Not_A Brand", version: "99" }
            ];
            const uaFullVersions = [
                { brand: "Chromium", version: "138.0.7204.243" },
                { brand: "Google Chrome", version: "138.0.7204.243" },
                { brand: "Not_A Brand", version: "99.0.0.0" }
            ];
            const fakeUAData = {
                brands: uaBrands,
                mobile: false,
                platform: "Windows",
                toJSON() {
                    return { brands: uaBrands, mobile: false, platform: "Windows" };
                },
                getHighEntropyValues: async (hints) => {
                    const full = {
                        architecture: "x86",
                        bitness: "64",
                        brands: uaBrands,
                        formFactors: ["Desktop"],
                        fullVersionList: uaFullVersions,
                        mobile: false,
                        model: "",
                        platform: "Windows",
                        platformVersion: "15.0.0",
                        uaFullVersion: "138.0.7204.243",
                        wow64: false
                    };
                    if (!Array.isArray(hints) || hints.length === 0) return full;
                    const out = { brands: uaBrands, mobile: false, platform: "Windows" };
                    for (const h of hints) {
                        if (Object.prototype.hasOwnProperty.call(full, h)) {
                            out[h] = full[h];
                        }
                    }
                    return out;
                }
            };
            defineGetter(navProto, "userAgentData", () => fakeUAData);

            // Desktop screen floor (>= 1280x720)
            try {
                const screenProto = Object.getPrototypeOf(window.screen);
                const origW = Object.getOwnPropertyDescriptor(screenProto, "width")?.get;
                const origH = Object.getOwnPropertyDescriptor(screenProto, "height")?.get;
                const origAW = Object.getOwnPropertyDescriptor(screenProto, "availWidth")?.get;
                const origAH = Object.getOwnPropertyDescriptor(screenProto, "availHeight")?.get;

                const desktopW = () => Math.max(origW ? origW.call(window.screen) : 0, window.innerWidth || 0, 1920);
                const desktopH = () => Math.max(origH ? origH.call(window.screen) : 0, window.innerHeight || 0, 1080);
                const desktopAW = () => Math.max(origAW ? origAW.call(window.screen) : 0, window.innerWidth || 0, 1920);
                const desktopAH = () => Math.max(origAH ? origAH.call(window.screen) : 0, window.innerHeight || 0, 1080);

                Object.defineProperty(screenProto, "width", { configurable: true, get: desktopW });
                Object.defineProperty(screenProto, "height", { configurable: true, get: desktopH });
                Object.defineProperty(screenProto, "availWidth", { configurable: true, get: desktopAW });
                Object.defineProperty(screenProto, "availHeight", { configurable: true, get: desktopAH });
            } catch (_) {}

            // 2. Binary <-> Base64 helpers
            function bytesToBase64(input) {
                try {
                    let bytes;
                    if (input instanceof Uint8Array) {
                        bytes = input;
                    } else if (ArrayBuffer.isView(input)) {
                        bytes = new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
                    } else if (input instanceof ArrayBuffer) {
                        bytes = new Uint8Array(input);
                    } else if (typeof input === "string") {
                        bytes = new TextEncoder().encode(input);
                    } else {
                        return "";
                    }
                    let binary = "";
                    const chunkSize = 0x8000;
                    for (let i = 0; i < bytes.length; i += chunkSize) {
                        const slice = bytes.subarray(i, Math.min(i + chunkSize, bytes.length));
                        binary += String.fromCharCode.apply(null, slice);
                    }
                    return btoa(binary);
                } catch (_) {
                    return "";
                }
            }

            function base64ToBytes(b64) {
                if (!b64) return new Uint8Array(0);
                const bin = atob(b64);
                const out = new Uint8Array(bin.length);
                for (let i = 0; i < bin.length; i++) {
                    out[i] = bin.charCodeAt(i);
                }
                return out;
            }

            // 3. CORS-free nativeFetch bridge for Equicord plugins & themes
            const pendingFetches = new Map();
            let fetchSeq = 1;

            window.__landerResolveNativeFetch = (id, rawResponse) => {
                const key = String(id);
                const entry = pendingFetches.get(key);
                if (!entry) return;
                pendingFetches.delete(key);
                clearTimeout(entry.timer);

                let resp = rawResponse;
                if (typeof rawResponse === "string") {
                    try {
                        resp = JSON.parse(rawResponse);
                    } catch (err) {
                        entry.reject(new Error("Invalid nativeFetch JSON response: " + String(err)));
                        return;
                    }
                }
                if (!resp || typeof resp !== "object") {
                    entry.reject(new Error("Empty nativeFetch response"));
                    return;
                }
                if (resp.error && !resp.ok && (!resp.status || resp.status === 0)) {
                    entry.reject(new Error(String(resp.error)));
                    return;
                }

                const bodyB64 = typeof resp.bodyBase64 === "string" ? resp.bodyBase64 : "";
                const headersMap = resp.headers && typeof resp.headers === "object" ? resp.headers : {};
                const wrapped = {
                    ok: Boolean(resp.ok),
                    status: Number(resp.status || 0),
                    statusText: String(resp.statusText || ""),
                    headers: headersMap,
                    bodyBase64: bodyB64,
                    async arrayBuffer() {
                        return base64ToBytes(bodyB64).buffer;
                    },
                    async text() {
                        return new TextDecoder("utf-8").decode(base64ToBytes(bodyB64));
                    },
                    async json() {
                        const txt = new TextDecoder("utf-8").decode(base64ToBytes(bodyB64));
                        return JSON.parse(txt);
                    },
                    async blob() {
                        const ct = headersMap["Content-Type"] || headersMap["content-type"] || "application/octet-stream";
                        return new Blob([base64ToBytes(bodyB64)], { type: ct });
                    }
                };
                entry.resolve(wrapped);
            };

            window.__landerNativeFetch = (url, options = {}) => {
                return new Promise((resolve, reject) => {
                    const id = "nf_" + (fetchSeq++) + "_" + Date.now();
                    const method = String((options && options.method) || "GET").toUpperCase();
                    const headers = {};
                    if (options && options.headers) {
                        if (typeof Headers !== "undefined" && options.headers instanceof Headers) {
                            options.headers.forEach((v, k) => { headers[String(k)] = String(v); });
                        } else if (typeof options.headers === "object") {
                            for (const [k, v] of Object.entries(options.headers)) {
                                if (v != null) headers[String(k)] = String(v);
                            }
                        }
                    }

                    let bodyBase64 = null;
                    if (options && options.body != null) {
                        bodyBase64 = bytesToBase64(options.body);
                    }

                    const timer = setTimeout(() => {
                        if (pendingFetches.has(id)) {
                            pendingFetches.delete(id);
                            reject(new Error("nativeFetch timed out"));
                        }
                    }, 30000);

                    pendingFetches.set(id, { resolve, reject, timer });

                    const payload = {
                        id,
                        url: String(url),
                        method,
                        headers
                    };
                    if (bodyBase64 !== null) {
                        payload.bodyBase64 = bodyBase64;
                    }

                    if (!postNative(FETCH_HANDLER, payload)) {
                        clearTimeout(timer);
                        pendingFetches.delete(id);
                        reject(new Error("nativeFetch message handler unavailable"));
                    }
                });
            };

            // 4. Voice Modules x10b + Yeti X Spoofing + Input Volume Dropout Guard + Opus 510kbps Stereo Engine
            const YETI_X_LABEL = "Micrófono (Yeti X)";
            const activeAudioTracks = new Set();
            const rawPassthroughTracks = new Set();
            const activeX10Pipelines = new Set();
            const trackedAudioContexts = new Set();
            let sharedX10Ctx = null;
            let nativeMicCtx = null;
            let nativeMicDest = null;
            let nativeMicVolGain = null;
            let nativeMicRunning = false;
            let resetNativeMicRingStateFn = null;
            let callNotifiedActive = false;
            let audioWatchdogTimer = null;

            function enforceA2DPPlaybackSession(active) {
                try {
                    if (navigator.audioSession && "type" in navigator.audioSession) {
                        if (active) {
                            if (navigator.audioSession.type !== "playback") {
                                navigator.audioSession.type = "playback";
                            }
                        } else if (navigator.audioSession.type === "playback") {
                            navigator.audioSession.type = "auto";
                        }
                    }
                } catch (_) {}
            }
            window.__landerEnforceA2DPPlaybackSession = enforceA2DPPlaybackSession;

            function getOrCreateSharedAudioContext() {
                const Ctx = window.AudioContext || window.webkitAudioContext;
                if (!Ctx) return null;
                let ctx = window.__landerSharedAudioCtx || window.__landerPreUnlockedCtx || sharedX10Ctx || nativeMicCtx;
                if (!ctx || ctx.state === "closed") {
                    try {
                        ctx = new Ctx({ latencyHint: "interactive", sampleRate: 48000 });
                    } catch (_) {
                        ctx = new Ctx();
                    }
                }
                window.__landerSharedAudioCtx = ctx;
                window.__landerPreUnlockedCtx = ctx;
                sharedX10Ctx = ctx;
                return ctx;
            }

            function resumeAllAudioContexts() {
                if (nativeMicRunning) {
                    enforceA2DPPlaybackSession(true);
                }
                for (const ctx of Array.from(trackedAudioContexts)) {
                    if (!ctx || ctx.state === "closed") {
                        trackedAudioContexts.delete(ctx);
                        continue;
                    }
                    if (ctx.state === "suspended" || ctx.state === "interrupted") {
                        try { ctx.resume().catch(() => {}); } catch (_) {}
                    }
                }
                try {
                    if (window.__landerHookBridge && typeof window.__landerHookBridge.resumeAudio === "function") {
                        window.__landerHookBridge.resumeAudio();
                    }
                } catch (_) {}
            }

            // Track WebKit AudioContexts & guard AudioParam against NaN/Infinity on slider drags
            try {
                const NativeAudioCtx = window.AudioContext || window.webkitAudioContext;
                if (NativeAudioCtx && !NativeAudioCtx.__landerTracked) {
                    const TrackedAudioCtx = function (...args) {
                        let instance;
                        try {
                            instance = new NativeAudioCtx(...args);
                        } catch (_) {
                            instance = new NativeAudioCtx();
                        }
                        try {
                            trackedAudioContexts.add(instance);
                            instance.addEventListener("statechange", () => {
                                if (instance.state === "closed") {
                                    trackedAudioContexts.delete(instance);
                                } else if (
                                    activeAudioTracks.size > 0 &&
                                    (instance.state === "suspended" || instance.state === "interrupted")
                                ) {
                                    instance.resume().catch(() => {});
                                }
                            });
                        } catch (_) {}
                        return instance;
                    };
                    TrackedAudioCtx.prototype = NativeAudioCtx.prototype;
                    Object.setPrototypeOf(TrackedAudioCtx, NativeAudioCtx);
                    TrackedAudioCtx.__landerTracked = true;
                    window.AudioContext = TrackedAudioCtx;
                    if (window.webkitAudioContext) {
                        window.webkitAudioContext = TrackedAudioCtx;
                    }
                }
            } catch (_) {}

            try {
                if (typeof AudioParam !== "undefined" && AudioParam.prototype && !AudioParam.prototype.__landerSafeParam) {
                    AudioParam.prototype.__landerSafeParam = true;
                    for (const fnName of ["setValueAtTime", "linearRampToValueAtTime", "exponentialRampToValueAtTime"]) {
                        const origParamFn = AudioParam.prototype[fnName];
                        if (typeof origParamFn !== "function") continue;
                        AudioParam.prototype[fnName] = function (value, time) {
                            const safeVal = Number.isFinite(value) ? value : 1.0;
                            const safeTime = Number.isFinite(time) ? Math.max(0, time) : 0;
                            if (fnName === "exponentialRampToValueAtTime" && safeVal <= 0) {
                                return origParamFn.call(this, 0.0001, safeTime);
                            }
                            return origParamFn.call(this, safeVal, safeTime);
                        };
                    }
                    const origTarget = AudioParam.prototype.setTargetAtTime;
                    if (typeof origTarget === "function") {
                        AudioParam.prototype.setTargetAtTime = function (target, startTime, timeConstant) {
                            const safeTarget = Number.isFinite(target) ? target : 1.0;
                            const safeStart = Number.isFinite(startTime) ? Math.max(0, startTime) : 0;
                            const safeTc = Number.isFinite(timeConstant) && timeConstant > 0 ? timeConstant : 0.015;
                            return origTarget.call(this, safeTarget, safeStart, safeTc);
                        };
                    }
                }
            } catch (_) {}

            // v12.35 SAFARI-CLEAN COREAUDIO:
            // NEVER spawn or prime an AudioContext on ctx.destination BEFORE a voice call starts!
            // Claiming CoreAudio in Playback mode before getUserMedia breaks WebKit VoiceProcessingIO
            // (causing muffled speakerphone audio or Error: 3002 silent capture on iOS 17/18/26).
            // Only resume already-created AudioContexts when DSP or voice audio is actually active.
            let lastGestureAudioResumeAt = 0;
            for (const evName of ["pointerdown", "touchstart", "click", "keydown"]) {
                window.addEventListener(evName, () => {
                    const now = Date.now();
                    if (now - lastGestureAudioResumeAt < 1500) return;
                    lastGestureAudioResumeAt = now;
                    if (trackedAudioContexts.size > 0 && (activeAudioTracks.size > 0 || window.__landerHookDspEngaged === true)) {
                        resumeAllAudioContexts();
                    }
                }, { capture: true, passive: true });
            }

            // Track real audio devices (iPhone Built-in Mic vs Bluetooth HFP) so iOS stays in A2DP Hi-Fi!
            const knownAudioDevices = new Map();
            let origEnumerateDevicesFn = null;
            window.__landerAudioRouteConfig = window.__landerAudioRouteConfig || {
                inputRoute: "builtInMic",
                outputRoute: "auto",
                bluetoothConnected: false
            };
            window.__landerBuiltInMicDeviceId = null;
            window.__landerBtMicDeviceId = null;

            function classifyMicLabel(rawLabel) {
                const low = String(rawLabel || "").toLowerCase();
                const isBT = /bluetooth|airpods|hands[- ]?free|hfp|headset|buds|beats|bose|sony|jbl|earbuds|galaxy|wh-|wf-|freebuds/i.test(low);
                const isBuiltIn = !isBT && (/iphone|built[- ]?in|interno|integrado|ipad|microphone|micr[oó]fono/i.test(low) || low.length === 0);
                return { isBT, isBuiltIn };
            }

            let cachedDeviceList = null;
            let cachedDeviceListAt = 0;
            let deviceCacheInFlight = null;

            async function refreshAudioDeviceCache(forceRefresh) {
                if (!origEnumerateDevicesFn) return [];
                const nowMs = Date.now();
                if (!forceRefresh && cachedDeviceList && (nowMs - cachedDeviceListAt) < 3000) {
                    return cachedDeviceList;
                }
                if (deviceCacheInFlight) {
                    return deviceCacheInFlight;
                }
                deviceCacheInFlight = (async () => {
                    try {
                        const list = await Promise.race([
                            origEnumerateDevicesFn(),
                            new Promise((resolve) => setTimeout(() => resolve(cachedDeviceList || []), 1400))
                        ]);
                        if (!Array.isArray(list)) return cachedDeviceList || [];
                        let foundBuiltIn = null;
                        let foundBT = null;
                        let fallbackFirst = null;
                        for (const dev of list) {
                            if (!dev || (dev.kind !== "audioinput" && dev.kind !== "audiooutput")) continue;
                            const id = dev.deviceId || "default";
                            const rawLabel = String(dev.label || "");
                            const cls = classifyMicLabel(rawLabel);
                            knownAudioDevices.set(id, {
                                kind: dev.kind,
                                realLabel: rawLabel,
                                isBT: cls.isBT,
                                isBuiltIn: cls.isBuiltIn
                            });
                            if (dev.kind === "audioinput") {
                                if (!fallbackFirst && id) fallbackFirst = id;
                                if (cls.isBT && !foundBT) foundBT = id;
                                else if (cls.isBuiltIn && !foundBuiltIn) foundBuiltIn = id;
                            }
                        }
                        window.__landerBuiltInMicDeviceId = foundBuiltIn || (!foundBT ? fallbackFirst : null);
                        window.__landerBtMicDeviceId = foundBT;
                        cachedDeviceList = list;
                        cachedDeviceListAt = Date.now();
                        return list;
                    } catch (_) {
                        return cachedDeviceList || [];
                    } finally {
                        deviceCacheInFlight = null;
                    }
                })();
                return deviceCacheInFlight;
            }

            try {
                if (navigator.mediaDevices && typeof navigator.mediaDevices.enumerateDevices === "function") {
                    origEnumerateDevicesFn = navigator.mediaDevices.enumerateDevices.bind(navigator.mediaDevices);
                    try {
                        if (typeof navigator.mediaDevices.addEventListener === "function") {
                            navigator.mediaDevices.addEventListener("devicechange", () => { cachedDeviceListAt = 0; });
                        }
                    } catch (_) {}
                    navigator.mediaDevices.enumerateDevices = async function () {
                        const list = await refreshAudioDeviceCache(false);
                        const srcList = Array.isArray(list) ? list : [];
                        let builtInCount = 0;
                        let hasAudioInput = false;
                        const mapped = srcList.map((dev) => {
                            if (!dev || dev.kind !== "audioinput") return dev;
                            hasAudioInput = true;
                            const rawLabel = String(dev.label || "");
                            const cls = classifyMicLabel(rawLabel);
                            let displayLabel;
                            if (cls.isBT) {
                                displayLabel = (rawLabel || "Audífonos Bluetooth") + " (HFP)";
                            } else {
                                builtInCount++;
                                displayLabel = builtInCount === 1
                                    ? YETI_X_LABEL
                                    : YETI_X_LABEL + " #" + builtInCount;
                            }
                            return {
                                deviceId: dev.deviceId || "default",
                                groupId: dev.groupId || "lander-yeti-x",
                                kind: "audioinput",
                                label: displayLabel,
                                toJSON() {
                                    return {
                                        deviceId: this.deviceId,
                                        groupId: this.groupId,
                                        kind: this.kind,
                                        label: this.label
                                    };
                                }
                            };
                        });
                        // Guarantee Discord always sees "Micrófono (Yeti X)" + ALL real iOS physical microphones
                        // (iPhone built-in, AirPods/Bluetooth HFP, USB/Wired mics, & Shakaz Virtual Stereo)
                        if (!hasAudioInput) {
                            mapped.unshift({
                                deviceId: "default",
                                groupId: "lander-yeti-x",
                                kind: "audioinput",
                                label: YETI_X_LABEL,
                                toJSON() {
                                    return {
                                        deviceId: this.deviceId,
                                        groupId: this.groupId,
                                        kind: this.kind,
                                        label: this.label
                                    };
                                }
                            });
                        }
                        try {
                            const existingIds = new Set(mapped.filter((d) => d && d.kind === "audioinput").map((d) => String(d.deviceId || "")));
                            const existingLabels = new Set(mapped.filter((d) => d && d.kind === "audioinput").map((d) => String(d.label || "").toLowerCase()));
                            const nativeInputs = Array.isArray(window.__landerNativeInputs) ? window.__landerNativeInputs : [];
                            for (const ni of nativeInputs) {
                                if (!ni || !ni.name) continue;
                                const uid = "lander-ios-" + String(ni.uid || ni.name);
                                const lbl = ni.tag === "bt"
                                    ? (ni.name + " (Bluetooth HFP)")
                                    : (ni.tag === "builtin" ? (ni.name + " (iPhone)") : String(ni.name));
                                if (existingIds.has(uid) || existingLabels.has(lbl.toLowerCase())) continue;
                                existingIds.add(uid);
                                existingLabels.add(lbl.toLowerCase());
                                mapped.push({
                                    deviceId: uid,
                                    groupId: "lander-ios-inputs",
                                    kind: "audioinput",
                                    label: lbl,
                                    toJSON() {
                                        return { deviceId: this.deviceId, groupId: this.groupId, kind: this.kind, label: this.label };
                                    }
                                });
                            }
                            if (!existingIds.has("lander-shakaz-stereo")) {
                                mapped.push({
                                    deviceId: "lander-shakaz-stereo",
                                    groupId: "lander-yeti-x",
                                    kind: "audioinput",
                                    label: "Shakaz 510k Stereo (Hook DSP)",
                                    toJSON() {
                                        return { deviceId: this.deviceId, groupId: this.groupId, kind: this.kind, label: this.label };
                                    }
                                });
                            }
                        } catch (_) {}
                        return mapped;
                    };
                }
            } catch (_) {}

            function spoofAudioTrack(track, protectConstraints) {
                if (!track || track.kind !== "audio") return;
                try {
                    Object.defineProperty(track, "label", {
                        configurable: true,
                        get: () => YETI_X_LABEL
                    });
                } catch (_) {}
                if (!track.__landerSafeConstraints) {
                    track.__landerSafeConstraints = true;
                    const origApply = typeof track.applyConstraints === "function"
                        ? track.applyConstraints.bind(track)
                        : null;
                    // v12.23: Obey real Discord Voice Settings toggles (EC/NS/AGC) instead of swallowing them!
                    track.applyConstraints = function (nextC) {
                        resumeAllAudioContexts();
                        try {
                            if (nextC && typeof nextC === "object") {
                                const prefs = window.__landerDiscordVoicePrefs || (window.__landerDiscordVoicePrefs = {
                                    noiseSuppression: true,
                                    echoCancellation: true,
                                    autoGainControl: true,
                                    noiseCancellation: false,
                                    inputProfile: "custom"
                                });
                                let prefChanged = false;
                                if (typeof nextC.echoCancellation === "boolean" && prefs.echoCancellation !== nextC.echoCancellation) {
                                    prefs.echoCancellation = nextC.echoCancellation;
                                    prefChanged = true;
                                }
                                if (typeof nextC.noiseSuppression === "boolean" && prefs.noiseSuppression !== nextC.noiseSuppression) {
                                    prefs.noiseSuppression = nextC.noiseSuppression;
                                    prefChanged = true;
                                }
                                if (typeof nextC.autoGainControl === "boolean" && prefs.autoGainControl !== nextC.autoGainControl) {
                                    prefs.autoGainControl = nextC.autoGainControl;
                                    prefChanged = true;
                                }
                                if (prefChanged) {
                                    if (typeof window.__landerSyncNativeMicDsp === "function") {
                                        try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                                    }
                                    if (typeof window.__landerSyncNativeAudioState === "function") {
                                        try { window.__landerSyncNativeAudioState(); } catch (_) {}
                                    }
                                }
                                const x10Gain = Number((VOICE_X10_CONFIG && VOICE_X10_CONFIG.gain) || 1.0);
                                const x10Overdrive = Boolean(VOICE_X10_CONFIG && VOICE_X10_CONFIG.overdrive);
                                const shakazBypass = Boolean(
                                    VOICE_X10_CONFIG &&
                                    VOICE_X10_CONFIG.enabled &&
                                    (VOICE_X10_CONFIG.bypassProcessing || x10Overdrive || x10Gain > 1.05)
                                );
                                if (!shakazBypass) {
                                    const hasAny = (
                                        typeof nextC.echoCancellation === "boolean" ||
                                        typeof nextC.noiseSuppression === "boolean" ||
                                        typeof nextC.autoGainControl === "boolean"
                                    );
                                    if (hasAny) {
                                        const prev = Object.assign(
                                            { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
                                            window.__landerLastWebKitAudioConstraints || {},
                                            track.__landerAudioConstraints || {}
                                        );
                                        const rawNs = typeof nextC.noiseSuppression === "boolean" ? nextC.noiseSuppression : prev.noiseSuppression;
                                        const effNs = (rawNs === false && prefs.noiseCancellation === true && !window.__landerDiscordKrispLoaded) ? true : rawNs;
                                        const fullC = {
                                            echoCancellation: typeof nextC.echoCancellation === "boolean" ? nextC.echoCancellation : prev.echoCancellation,
                                            noiseSuppression: effNs,
                                            autoGainControl: typeof nextC.autoGainControl === "boolean" ? nextC.autoGainControl : prev.autoGainControl
                                        };
                                        track.__landerAudioConstraints = Object.assign({}, fullC);
                                        window.__landerLastWebKitAudioConstraints = Object.assign({}, fullC);
                                        if (origApply && !track.__landerIsVirtualOutTrack) {
                                            return Promise.resolve(origApply(fullC)).catch(() => {});
                                        }
                                    }
                                }
                            }
                        } catch (_) {}
                        return Promise.resolve();
                    };
                }
            }

            let isSwitchingMicRoute = false;
            let pendingCallEndedTimer = null;

            function hasActiveVoicePeerConnection() {
                try {
                    const checkPC = (pc) => {
                        if (!pc) return false;
                        const cs = pc.connectionState;
                        const ics = pc.iceConnectionState;
                        if (cs === "connected" || cs === "connecting") return true;
                        if (ics === "connected" || ics === "completed" || ics === "checking") return true;
                        return false;
                    };
                    if (window.__landerAllPCs && typeof window.__landerAllPCs.forEach === "function") {
                        for (const pc of window.__landerAllPCs) {
                            if (checkPC(pc)) return true;
                        }
                    }
                    if (Array.isArray(window.__yex_pcs)) {
                        for (const pc of window.__yex_pcs) {
                            if (checkPC(pc)) return true;
                        }
                    }
                } catch (_) {}
                return false;
            }

            function syncAudioSessionState() {
                const nowActive = activeAudioTracks.size > 0;
                if (nowActive) {
                    if (pendingCallEndedTimer) {
                        clearTimeout(pendingCallEndedTimer);
                        pendingCallEndedTimer = null;
                    }
                    try {
                        window.__landerInVCFlag = true;
                        if (document.body) document.body.classList.add("lander-in-vc");
                    } catch (_) {}
                    if (!callNotifiedActive) {
                        callNotifiedActive = true;
                        postNative(AUDIO_HANDLER, { event: "callStarted" });
                        if (!audioWatchdogTimer) {
                            audioWatchdogTimer = setInterval(() => {
                                resumeAllAudioContexts();
                                try {
                                    if (typeof healRemoteAudioElements === "function") {
                                        healRemoteAudioElements();
                                    }
                                } catch (_) {}
                            }, 6000);
                        }
                    }
                } else if (callNotifiedActive) {
                    // v10.11 CRITICAL FIX: NEVER kill AVAudioSession / nativeMicEngine while a voice
                    // RTCPeerConnection is STILL connected or during a mic popover / slider renegotiation!
                    if (isSwitchingMicRoute || hasActiveVoicePeerConnection()) {
                        return;
                    }
                    if (!pendingCallEndedTimer) {
                        pendingCallEndedTimer = setTimeout(() => {
                            pendingCallEndedTimer = null;
                            if (activeAudioTracks.size > 0 || isSwitchingMicRoute || hasActiveVoicePeerConnection()) {
                                return;
                            }
                            callNotifiedActive = false;
                            try {
                                window.__landerInVCFlag = false;
                                if (document.body) document.body.classList.remove("lander-in-vc");
                            } catch (_) {}
                            if (nativeMicRunning) {
                                nativeMicRunning = false;
                                if (typeof resetNativeMicRingStateFn === "function") {
                                    resetNativeMicRingStateFn();
                                }
                                enforceA2DPPlaybackSession(false);
                            }
                            postNative(AUDIO_HANDLER, { event: "callEnded" });
                            if (audioWatchdogTimer) {
                                clearInterval(audioWatchdogTimer);
                                audioWatchdogTimer = null;
                            }
                            try {
                                if (typeof window.__landerTrimWebMemory === "function") {
                                    window.__landerTrimWebMemory();
                                }
                            } catch (_) {}
                        }, 1600);
                    }
                }
            }

            function trackAudioStream(stream) {
                if (!stream || typeof stream.getAudioTracks !== "function") return;
                const tracks = stream.getAudioTracks();
                if (!tracks || tracks.length === 0) return;

                for (const track of tracks) {
                    if (!track || track.readyState === "ended" || activeAudioTracks.has(track)) continue;
                    activeAudioTracks.add(track);

                    const onTrackDone = () => {
                        rawPassthroughTracks.delete(track);
                        if (activeAudioTracks.delete(track)) {
                            syncAudioSessionState();
                        }
                    };

                    try {
                        track.addEventListener("ended", onTrackDone, { once: true });
                    } catch (_) {}

                    if (typeof track.stop === "function" && !track.__landerWrappedStop) {
                        const origStop = track.stop.bind(track);
                        track.__landerWrappedStop = true;
                        track.stop = function () {
                            try {
                                return origStop();
                            } finally {
                                // v10.11: If protectOutTrack prevented stopping the master output track,
                                // readyState stays "live" — NEVER drop it from activeAudioTracks or fire callEnded!
                                if (track.readyState === "ended") {
                                    onTrackDone();
                                }
                            }
                        };
                    }
                }
                syncAudioSessionState();
            }

            window.__landerFinalizeAudioStream = function (stream, isRawPassthrough) {
                try {
                    if (!stream || typeof stream.getAudioTracks !== "function") return stream;
                    stream.__landerIsLocalMic = true;
                    if (!isRawPassthrough) {
                        // DSP discordInputVolGain now owns volume scaling: restore any volume-muted
                        // raw input tracks so createMediaStreamSource never stays silenced behind DSP!
                        for (const tr of Array.from(rawPassthroughTracks)) {
                            if (tr && tr.__landerVolMuted && tr.readyState !== "ended") {
                                try {
                                    tr.__landerVolMuted = false;
                                    tr.enabled = true;
                                } catch (_) {}
                            }
                        }
                        rawPassthroughTracks.clear();
                    }
                    const tracks = stream.getAudioTracks();
                    for (const t of tracks) {
                        if (!t) continue;
                        t.__landerIsLocalMic = true;
                        spoofAudioTrack(t, !isRawPassthrough);
                        if (isRawPassthrough && !stream.__landerIsNativeMicStream && t.readyState !== "ended") {
                            rawPassthroughTracks.add(t);
                            if (currentDiscordInputVol === 0.0) {
                                try {
                                    t.__landerVolMuted = true;
                                    t.enabled = false;
                                } catch (_) {}
                            }
                        } else {
                            rawPassthroughTracks.delete(t);
                        }
                    }
                    trackAudioStream(stream);
                    if (!isRawPassthrough) {
                        resumeAllAudioContexts();
                    }
                } catch (_) {}
                return stream;
            };

            function makeX10ShaperCurve(overdrive, gain) {
                const samples = 2048;
                const curve = new Float32Array(samples);
                const drive = overdrive ? Math.max(1.8, Math.min(14.0, gain * 1.25)) : 1.0;
                for (let i = 0; i < samples; i++) {
                    const x = (i * 2) / (samples - 1) - 1;
                    if (overdrive && gain > 3.0) {
                        // Authentic x10b loud hard-clip saturation curve
                        const v = x * drive;
                        curve[i] = Math.max(-0.995, Math.min(0.995, v));
                    } else {
                        curve[i] = Math.tanh(x * drive);
                    }
                }
                return curve;
            }

            let currentDiscordInputVol = 1.0;

            function parseDiscordMediaEngineVolume(rawStr) {
                if (typeof rawStr !== "string" || !rawStr) return null;
                try {
                    const parsed = JSON.parse(rawStr);
                    const state = (parsed && parsed._state) ? parsed._state : parsed;
                    if (!state || typeof state !== "object") return null;
                    const ctxDef = state.settingsByContext && state.settingsByContext.default;
                    const rawVol = (ctxDef && typeof ctxDef.inputVolume === "number")
                        ? ctxDef.inputVolume
                        : (typeof state.inputVolume === "number" ? state.inputVolume : null);
                    const inputDev = (ctxDef && typeof ctxDef.inputDeviceId === "string") ? ctxDef.inputDeviceId : null;
                    const outputDev = (ctxDef && typeof ctxDef.outputDeviceId === "string") ? ctxDef.outputDeviceId : null;
                    const rawOutVol = (ctxDef && typeof ctxDef.outputVolume === "number")
                        ? ctxDef.outputVolume
                        : (typeof state.outputVolume === "number" ? state.outputVolume : null);
                    const localMutes = (ctxDef && ctxDef.localMutes && typeof ctxDef.localMutes === "object") ? ctxDef.localMutes : null;
                    const localVolumes = (ctxDef && ctxDef.localVolumes && typeof ctxDef.localVolumes === "object") ? ctxDef.localVolumes : null;
                    const modeOpts = (ctxDef && ctxDef.modeOptions && typeof ctxDef.modeOptions === "object") ? ctxDef.modeOptions : (state.modeOptions || null);
                    const rawVadAuto = (modeOpts && typeof modeOpts.autoThreshold === "boolean")
                        ? modeOpts.autoThreshold
                        : ((modeOpts && typeof modeOpts.vadAutoThreshold === "boolean") ? modeOpts.vadAutoThreshold : null);
                    const rawVadThresh = (modeOpts && typeof modeOpts.threshold === "number" && Number.isFinite(modeOpts.threshold))
                        ? modeOpts.threshold
                        : ((modeOpts && typeof modeOpts.vadThreshold === "number" && Number.isFinite(modeOpts.vadThreshold)) ? modeOpts.vadThreshold : null);
                    const rawNS = (ctxDef && typeof ctxDef.noiseSuppression === "boolean") ? ctxDef.noiseSuppression
                        : (typeof state.noiseSuppression === "boolean" ? state.noiseSuppression : null);
                    const rawNC = (ctxDef && typeof ctxDef.noiseCancellation === "boolean") ? ctxDef.noiseCancellation
                        : (typeof state.noiseCancellation === "boolean" ? state.noiseCancellation : null);
                    const rawEC = (ctxDef && typeof ctxDef.echoCancellation === "boolean") ? ctxDef.echoCancellation
                        : (typeof state.echoCancellation === "boolean" ? state.echoCancellation : null);
                    const rawAGC = (ctxDef && typeof ctxDef.automaticGainControl === "boolean") ? ctxDef.automaticGainControl
                        : (typeof state.automaticGainControl === "boolean" ? state.automaticGainControl : null);
                    const rawProf = (ctxDef && typeof ctxDef.activeInputProfile === "string") ? ctxDef.activeInputProfile
                        : (typeof state.activeInputProfile === "string" ? state.activeInputProfile : null);
                    const inputProfile = rawProf ? rawProf.toLowerCase() : null;
                    // v12.30: Discord 2026 Custom profile can leave autoThreshold=true in persisted store while
                    // the visible "Sensibilidad de entrada" slider is manually set (e.g. parked at 0 dB)!
                    const vadThresholdDb = rawVadThresh;
                    const vadAuto = (inputProfile && inputProfile.includes("custom") && vadThresholdDb !== null && vadThresholdDb >= -0.5)
                        ? false
                        : rawVadAuto;
                    let noiseSuppression = rawNS;
                    let noiseCancellation = rawNC;
                    let echoCancellation = rawEC;
                    let autoGainControl = rawAGC;
                    if (inputProfile && inputProfile.includes("studio")) {
                        noiseSuppression = false;
                        noiseCancellation = false;
                        echoCancellation = false;
                        autoGainControl = false;
                    } else if (inputProfile && (inputProfile.includes("voice") || inputProfile.includes("isolation"))) {
                        noiseSuppression = true;
                        noiseCancellation = true;
                        echoCancellation = true;
                        autoGainControl = true;
                    }
                    return {
                        rawVol,
                        inputDev,
                        outputDev,
                        rawOutVol,
                        localMutes,
                        localVolumes,
                        vadAuto,
                        vadThresholdDb,
                        noiseSuppression,
                        noiseCancellation,
                        echoCancellation,
                        autoGainControl,
                        inputProfile
                    };
                } catch (_) {
                    return null;
                }
            }

            window.__landerParseMediaEngine = parseDiscordMediaEngineVolume;

            function scalarToProgressiveGain(v) {
                if (!Number.isFinite(v) || v <= 0.004) return 0.0;
                if (v <= 1.0) return Math.pow(v, 1.35);
                // v12.20: Clean PC Discord linear gain (100%..200% = 1.0x..2.0x; NEVER 8x/+18dB phantom inflation!)
                return Math.min(2.0, v);
            }

            function computeNativeMicGainValue(gainVal) {
                if (gainVal <= 0.004) return 0.0;
                // When Hook is active, Hook's fVol owns Discord Input Volume -> keep nativeMicVolGain strictly 1.0x (ZERO double gain!)
                const hookOwnsVol = Boolean(window.__landerHookActive || (window.BienNodes && window.BienNodes.dest));
                return hookOwnsVol ? 1.0 : gainVal;
            }

            window.__landerSyncNativeMicUnity = function () {
                if (!nativeMicVolGain || !nativeMicCtx || nativeMicCtx.state === "closed") return;
                try {
                    const g = computeNativeMicGainValue(scalarToProgressiveGain(currentDiscordInputVol));
                    const now = nativeMicCtx.currentTime || 0;
                    try { nativeMicVolGain.gain.cancelScheduledValues(now); } catch (_) {}
                    nativeMicVolGain.gain.setValueAtTime(g, now);
                    nativeMicVolGain.gain.value = g;
                } catch (_) {}
            };

            window.__landerSetDiscordInputVol = function (scalarVol) {
                let clamped = Number.isFinite(scalarVol) ? Math.max(0.0, Math.min(2.0, Number(scalarVol))) : 1.0;
                if (clamped <= 0.004) clamped = 0.0;
                const gainVal = scalarToProgressiveGain(clamped);
                const nativeGainVal = computeNativeMicGainValue(gainVal);
                currentDiscordInputVol = clamped;
                window.__landerDiscordInputVol = clamped;
                window.__landerDiscordInputGain = gainVal;

                // 1. Update BT A2DP Split nativeMicVolGain (strictly 1.0x when Hook owns volume -> zero double multiplication!)
                if (nativeMicVolGain && nativeMicCtx && nativeMicCtx.state !== "closed") {
                    try {
                        const now = nativeMicCtx.currentTime || 0;
                        try { nativeMicVolGain.gain.cancelScheduledValues(now); } catch (_) {}
                        if (nativeGainVal === 0.0) {
                            try { nativeMicVolGain.gain.setValueAtTime(0.0, now); } catch (_) {}
                            nativeMicVolGain.gain.value = 0.0;
                        } else {
                            nativeMicVolGain.gain.setTargetAtTime(nativeGainVal, now, 0.010);
                        }
                    } catch (_) {}
                }

                // 2. Update active x10b WebAudio pipelines
                for (const pipe of Array.from(activeX10Pipelines)) {
                    if (!pipe || pipe.closed || !pipe.discordVolGain || !pipe.ctx) continue;
                    try {
                        const now = pipe.ctx.currentTime || 0;
                        try { pipe.discordVolGain.gain.cancelScheduledValues(now); } catch (_) {}
                        if (gainVal === 0.0) {
                            try { pipe.discordVolGain.gain.setValueAtTime(0.0, now); } catch (_) {}
                            pipe.discordVolGain.gain.value = 0.0;
                        } else {
                            pipe.discordVolGain.gain.setTargetAtTime(gainVal, now, 0.010);
                        }
                    } catch (_) {}
                }

                // 2b. Update unified clean Safari/PC TX bus input volume gain immediately
                try {
                    const cBus = window.__landerCleanSafariTxBus;
                    if (cBus && cBus.gainNode && cBus.ctx && cBus.ctx.state !== "closed") {
                        const nowC = cBus.ctx.currentTime || 0;
                        try { cBus.gainNode.gain.cancelScheduledValues(nowC); } catch (_) {}
                        if (gainVal === 0.0) {
                            try { cBus.gainNode.gain.setValueAtTime(0.0, nowC); } catch (_) {}
                            cBus.gainNode.gain.value = 0.0;
                        } else {
                            cBus.gainNode.gain.setTargetAtTime(gainVal, nowC, 0.010);
                        }
                    }
                } catch (_) {}

                // 3. Forward perceptual gain to Hook Fast-Bus bridge (engages 4-node Fast-Bus cleanly if != 1.0)
                try {
                    if (window.__landerHookBridge && typeof window.__landerHookBridge.setDiscordInputVol === "function") {
                        window.__landerHookBridge.setDiscordInputVol(gainVal);
                    }
                } catch (_) {}

                // 4. Sync tracked raw passthrough mic tracks (instant hard mute at 0%, restore at > 0%)
                for (const tr of Array.from(rawPassthroughTracks)) {
                    if (!tr || tr.readyState === "ended") {
                        rawPassthroughTracks.delete(tr);
                        continue;
                    }
                    try {
                        if (gainVal === 0.0) {
                            tr.__landerVolMuted = true;
                            tr.enabled = false;
                        } else if (tr.__landerVolMuted) {
                            tr.__landerVolMuted = false;
                            tr.enabled = true;
                        }
                    } catch (_) {}
                }
            };

            // NOTE (v10.2): NEVER spy on Discord's internal AudioContext GainNodes!
            // Discord connects local mic MediaStreamSource to internal VAD-gate / keepalive / mute GainNodes
            // whose gain starts at 0. Mirroring those 0-gain nodes back into C.discordInputVolGain created a
            // permanent silence deadlock (Discord Error: 3002). Input Volume is synced EXCLUSIVELY from
            // MediaEngineStore, FluxDispatcher AUDIO_SET_INPUT_VOLUME, and the real Input Volume DOM slider.
            // v12.13 OUTPUT VOLUME + PER-USER LOCAL MUTE/VOLUME: applied straight from Discord's persisted
            // MediaEngineStore snapshot (works even when Webpack hooks are not wired yet / Discord renames internals).
            window.__landerSetDiscordOutputVol = function (norm) {
                try {
                    if (!Number.isFinite(norm)) return;
                    const v = Math.max(0.0, Math.min(2.0, Number(norm)));
                    const prev = window.__landerDiscordOutputVol;
                    const changed = (typeof prev !== "number") || Math.abs(prev - v) > 0.003;
                    window.__landerDiscordOutputVol = v;
                    if (!changed) return;
                    if (window.__landerHookBridge && typeof window.__landerHookBridge.syncOutputVol === "function") {
                        try { window.__landerHookBridge.syncOutputVol(v); } catch (_) {}
                    }
                    if (typeof window.__landerSyncNativeAudioState === "function") {
                        try { window.__landerSyncNativeAudioState(); } catch (_) {}
                    }
                    if (typeof window.__landerSyncWebKitOutputVol === "function") {
                        try { window.__landerSyncWebKitOutputVol(); } catch (_) {}
                    }
                } catch (_) {}
            };
            window.__landerLastLocalAudioIds = window.__landerLastLocalAudioIds || new Set();
            window.__landerDiscordVadAuto = true;
            window.__landerDiscordVadThresholdDb = -50.0;
            window.__landerManualSensDomActive = false;
            window.__landerManualSensDomAt = 0;
            window.__landerNativeSelfSpeaking = false;
            window.__landerSetDiscordVad = function (autoFlag, threshDb, source) {
                let changed = false;
                const src = source || "store";
                const isCustomProf = !window.__landerDiscordVoicePrefs
                    || !window.__landerDiscordVoicePrefs.inputProfile
                    || String(window.__landerDiscordVoicePrefs.inputProfile).includes("custom");
                if (src === "dom") {
                    window.__landerManualSensDomActive = true;
                    window.__landerManualSensDomAt = Date.now();
                } else if (src === "profile_auto" || src === "flux_auto_explicit") {
                    window.__landerManualSensDomActive = false;
                }
                let effAuto = autoFlag;
                // v12.30: NEVER let stale MediaEngineStore autoThreshold=true clobber a manual DOM sensitivity slider drag!
                if (src === "store" && effAuto === true && window.__landerManualSensDomActive && isCustomProf) {
                    effAuto = false;
                }
                if (typeof effAuto === "boolean" && window.__landerDiscordVadAuto !== effAuto) {
                    window.__landerDiscordVadAuto = effAuto;
                    changed = true;
                }
                if (typeof threshDb === "number" && Number.isFinite(threshDb)) {
                    const cl = Math.max(-100.0, Math.min(0.0, threshDb));
                    const prevT = (typeof window.__landerDiscordVadThresholdDb === "number" && Number.isFinite(window.__landerDiscordVadThresholdDb))
                        ? window.__landerDiscordVadThresholdDb
                        : -50.0;
                    // Guard against stale store threshold overwriting a fresh DOM drag within 4s
                    const freshDomLock = (src === "store" && window.__landerManualSensDomActive && (Date.now() - (window.__landerManualSensDomAt || 0)) < 4000);
                    if (!freshDomLock && Math.abs(prevT - cl) > 0.25) {
                        window.__landerDiscordVadThresholdDb = cl;
                        changed = true;
                    }
                }
                if (changed) {
                    if (typeof window.__landerSyncNativeMicDsp === "function") {
                        try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                    }
                    if (typeof window.__landerSyncWebKitVadGate === "function") {
                        try { window.__landerSyncWebKitVadGate(); } catch (_) {}
                    }
                    if (typeof window.__landerSyncNativeAudioState === "function") {
                        try { window.__landerSyncNativeAudioState(); } catch (_) {}
                    }
                }
            };
            window.__landerDiscordVoicePrefs = window.__landerDiscordVoicePrefs || {
                noiseSuppression: true,
                echoCancellation: true,
                autoGainControl: true,
                noiseCancellation: false,
                inputProfile: "custom"
            };
            window.__landerApplyVoicePrefs = function (patch) {
                if (!patch || typeof patch !== "object") return;
                const prefs = window.__landerDiscordVoicePrefs;
                let changed = false;
                if (typeof patch.noiseSuppression === "boolean" && prefs.noiseSuppression !== patch.noiseSuppression) {
                    prefs.noiseSuppression = patch.noiseSuppression;
                    changed = true;
                }
                if (typeof patch.noiseCancellation === "boolean" && prefs.noiseCancellation !== patch.noiseCancellation) {
                    prefs.noiseCancellation = patch.noiseCancellation;
                    changed = true;
                }
                if (typeof patch.echoCancellation === "boolean" && prefs.echoCancellation !== patch.echoCancellation) {
                    prefs.echoCancellation = patch.echoCancellation;
                    changed = true;
                }
                if (typeof patch.autoGainControl === "boolean" && prefs.autoGainControl !== patch.autoGainControl) {
                    prefs.autoGainControl = patch.autoGainControl;
                    changed = true;
                }
                if (typeof patch.inputProfile === "string" && patch.inputProfile && prefs.inputProfile !== patch.inputProfile) {
                    prefs.inputProfile = patch.inputProfile;
                    changed = true;
                }
                if (changed) {
                    if (typeof window.__landerSyncNativeMicDsp === "function") {
                        try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                    }
                    if (typeof window.__landerSyncNativeAudioState === "function") {
                        try { window.__landerSyncNativeAudioState(); } catch (_) {}
                    }
                    const hookBusyNow = Boolean(
                        window.__landerHookDspEngaged === true ||
                        window.__landerHookMp3Playing === true
                    );
                    if (!hookBusyNow && typeof window.__landerHotSwapWebKitConstraints === "function") {
                        const effWebKitNs = Boolean(
                            prefs.noiseSuppression === true ||
                            (prefs.noiseCancellation === true && !window.__landerDiscordKrispLoaded)
                        );
                        try {
                            window.__landerHotSwapWebKitConstraints({
                                echoCancellation: prefs.echoCancellation !== false,
                                noiseSuppression: effWebKitNs,
                                autoGainControl: prefs.autoGainControl !== false
                            });
                        } catch (_) {}
                    }
                }
            };

            window.__landerApplyMediaEngineSnapshot = function (info) {
                try {
                    if (!info) return;
                    if (typeof info.vadAuto === "boolean" || typeof info.vadThresholdDb === "number") {
                        window.__landerSetDiscordVad(info.vadAuto, info.vadThresholdDb);
                    }
                    window.__landerApplyVoicePrefs({
                        noiseSuppression: info.noiseSuppression,
                        noiseCancellation: info.noiseCancellation,
                        echoCancellation: info.echoCancellation,
                        autoGainControl: info.autoGainControl,
                        inputProfile: info.inputProfile
                    });
                    if (typeof info.rawOutVol === "number" && info.rawOutVol >= 0 && info.rawOutVol <= 200) {
                        window.__landerSetDiscordOutputVol(info.rawOutVol / 100.0);
                    }
                    if (info.localMutes || info.localVolumes) {
                        const ids = new Set(window.__landerLastLocalAudioIds);
                        if (info.localMutes) for (const k of Object.keys(info.localMutes)) ids.add(String(k));
                        if (info.localVolumes) for (const k of Object.keys(info.localVolumes)) ids.add(String(k));
                        if (window.__landerKnownVoiceUserIds) for (const k of window.__landerKnownVoiceUserIds) ids.add(String(k));
                        const list = [];
                        for (const uid of ids) {
                            const muted = Boolean(info.localMutes && info.localMutes[uid]);
                            let vol = 1.0;
                            if (info.localVolumes && typeof info.localVolumes[uid] === "number") {
                                const raw = info.localVolumes[uid];
                                vol = Math.max(0.0, Math.min(2.0, raw > 2.5 ? raw / 100.0 : raw));
                            }
                            list.push({ userId: uid, muted: muted, volume: vol });
                            if (muted || vol !== 1.0) window.__landerLastLocalAudioIds.add(uid);
                        }
                        if (list.length) {
                            const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.landerOpusTx;
                            if (h && typeof h.postMessage === "function") {
                                h.postMessage({ op: "nativeUserAudio", json: JSON.stringify(list) }).catch(() => {});
                            }
                        }
                    }
                } catch (_) {}
            };
            let initialRawInputDev = "";
            let initialRawOutputDev = "";
            try {
                const initEngine = parseDiscordMediaEngineVolume(window.localStorage && window.localStorage.getItem("MediaEngineStore"));
                if (initEngine) {
                    if (typeof initEngine.rawVol === "number" && initEngine.rawVol >= 0 && initEngine.rawVol <= 200) {
                        currentDiscordInputVol = initEngine.rawVol <= 0.4 ? 0.0 : Math.max(0.0, Math.min(2.0, initEngine.rawVol / 100.0));
                    }
                    if (typeof initEngine.inputDev === "string") initialRawInputDev = initEngine.inputDev;
                    if (typeof initEngine.outputDev === "string") initialRawOutputDev = initEngine.outputDev;
                    window.__landerApplyMediaEngineSnapshot(initEngine);
                }
            } catch (_) {}
            window.__landerDiscordInputVol = currentDiscordInputVol;
            window.__landerDiscordInputGain = scalarToProgressiveGain(currentDiscordInputVol);

            try {
                if (typeof Storage !== "undefined" && Storage.prototype && !Storage.prototype.__landerInputVolWrapped) {
                    Storage.prototype.__landerInputVolWrapped = true;
                    const origSetItem = Storage.prototype.setItem;
                    let lastRawInputDev = initialRawInputDev;
                    let lastRawOutputDev = initialRawOutputDev;
                    let lastSavedVol = currentDiscordInputVol * 100.0;
                    let lastSavedOutVol = (typeof window.__landerDiscordOutputVol === "number" ? window.__landerDiscordOutputVol : 1.0) * 100.0;
                    Storage.prototype.setItem = function (key, value) {
                        const res = origSetItem.call(this, key, value);
                        try {
                            if (key === "MediaEngineStore" && typeof value === "string") {
                                const info = parseDiscordMediaEngineVolume(value);
                                if (info) {
                                    let volChangedInWrite = false;
                                    if (typeof info.rawVol === "number" && info.rawVol >= 0 && info.rawVol <= 200) {
                                        if (Math.abs(info.rawVol - lastSavedVol) > 0.05) {
                                            volChangedInWrite = true;
                                            lastSavedVol = info.rawVol;
                                        }
                                        window.__landerSetDiscordInputVol(info.rawVol / 100.0);
                                    }
                                    if (typeof info.rawOutVol === "number" && info.rawOutVol >= 0 && info.rawOutVol <= 200) {
                                        if (Math.abs(info.rawOutVol - lastSavedOutVol) > 0.05) {
                                            volChangedInWrite = true;
                                            lastSavedOutVol = info.rawOutVol;
                                        }
                                        window.__landerSetDiscordOutputVol(info.rawOutVol / 100.0);
                                    }
                                    window.__landerApplyMediaEngineSnapshot(info);
                                    const rawIn = typeof info.inputDev === "string" ? info.inputDev : "";
                                    const rawOut = typeof info.outputDev === "string" ? info.outputDev : "";
                                    const inputActuallyChanged = Boolean(lastRawInputDev && rawIn && rawIn !== lastRawInputDev);
                                    const outputActuallyChanged = Boolean(lastRawOutputDev && rawOut && rawOut !== lastRawOutputDev);
                                    if (rawIn) lastRawInputDev = rawIn;
                                    if (rawOut) lastRawOutputDev = rawOut;
                                    // v10.13 CRITICAL FIX: NEVER trigger hardware deviceRoute / live mic switch when
                                    // volume changed in this write (moving the Input Volume slider must NEVER touch routes!)
                                    if (!volChangedInWrite && (inputActuallyChanged || outputActuallyChanged)) {
                                        const mappedIn = knownAudioDevices.get(rawIn);
                                        const mappedOut = knownAudioDevices.get(rawOut);
                                        const curCfg = window.__landerAudioRouteConfig || {};
                                        const nextInRoute = mappedIn ? (mappedIn.isBT ? "bluetoothHFP" : "builtInMic") : null;
                                        const realInRouteChange = Boolean(
                                            inputActuallyChanged &&
                                            nextInRoute &&
                                            nextInRoute !== (curCfg.inputRoute || "builtInMic")
                                        );
                                        const inH = realInRouteChange && mappedIn
                                            ? (mappedIn.isBT ? "bluetooth " + mappedIn.realLabel : "iphone " + mappedIn.realLabel)
                                            : "";
                                        const outH = outputActuallyChanged && mappedOut
                                            ? (mappedOut.isBT ? "bluetooth " + mappedOut.realLabel : mappedOut.realLabel || rawOut)
                                            : "";
                                        if (realInRouteChange) {
                                            window.__landerAudioRouteConfig.inputRoute = nextInRoute;
                                        }
                                        if (inH || outH) {
                                            postNative(AUDIO_HANDLER, {
                                                event: "deviceRoute",
                                                inputHint: inH,
                                                outputHint: outH
                                            });
                                        }
                                        if (realInRouteChange && typeof window.__landerSwitchLiveMicRoute === "function") {
                                            setTimeout(() => { window.__landerSwitchLiveMicRoute(); }, 220);
                                        }
                                    }
                                }
                            }
                        } catch (_) {}
                        return res;
                    };
                }
            } catch (_) {}

            // Event-driven Discord Input Volume Slider + Native Webpack FluxDispatcher & Go Live Quality Unlock
            try {
                const INPUT_VOL_MATCH_RE = /volumen de entrada|input volume|mic.*volume|volumen del micr[oó]fono/i;
                const INPUT_VOL_REJECT_RE = /dB|sensib|sensit|salida|output|atenuaci|attenuat|umbral|threshold|cu[aá]nto sonido|how much sound/i;
                const SENSITIVITY_MATCH_RE = /sensibilidad de entrada|input sensitivity|cu[aá]nto sonido transmite|how much sound.*transmit|umbral de voz|voice threshold/i;
                let activeInputSlider = null;
                let activeSliderObserver = null;
                let sliderRafPending = false;
                let sliderMoveBound = false;

                function isInputVolumeSlider(el) {
                    if (!el || typeof el.getAttribute !== "function") return false;
                    let labelled = "";
                    const lblBy = el.getAttribute("aria-labelledby");
                    if (lblBy) {
                        for (const id of lblBy.split(/\s+/)) {
                            const ref = id && document.getElementById(id);
                            if (ref) labelled += " " + (ref.textContent || "");
                        }
                    }
                    const aria = (
                        (el.getAttribute("aria-label") || "") + " " +
                        (el.getAttribute("aria-valuetext") || "") + " " +
                        labelled
                    ).trim();
                    if (INPUT_VOL_REJECT_RE.test(aria)) {
                        return false;
                    }
                    const minAttr = parseFloat(el.getAttribute("aria-valuemin") || el.min || "0");
                    if (Number.isFinite(minAttr) && minAttr < 0) {
                        return false;
                    }
                    if (INPUT_VOL_MATCH_RE.test(aria)) {
                        return true;
                    }
                    // Check closest Discord menu item / group container (works inside multi-slider ^ mic popout!)
                    try {
                        const menuItem = el.closest && el.closest('[role="menuitem"], [role="group"], [class*="sliderContainer"], [class*="control_"]');
                        if (menuItem) {
                            const mSliders = menuItem.querySelectorAll('[role="slider"], input[type="range"]').length;
                            if (mSliders <= 1) {
                                const mTxt = (menuItem.textContent || "").trim();
                                if (mTxt.length > 0 && mTxt.length <= 220) {
                                    if (INPUT_VOL_MATCH_RE.test(mTxt)) return true;
                                    if (INPUT_VOL_REJECT_RE.test(mTxt)) return false;
                                }
                            }
                        }
                    } catch (_) {}
                    // Check immediate preceding sibling label/heading
                    let sib = el.previousElementSibling;
                    for (let s = 0; s < 3 && sib; s++) {
                        const stxt = (sib.textContent || "").trim();
                        if (stxt.length > 0 && stxt.length <= 140) {
                            if (INPUT_VOL_MATCH_RE.test(stxt)) return true;
                            if (INPUT_VOL_REJECT_RE.test(stxt)) return false;
                        }
                        sib = sib.previousElementSibling;
                    }
                    // Walk up ancestors while this container owns THIS single slider
                    let parent = el.parentElement;
                    for (let depth = 0; depth < 5 && parent; depth++) {
                        const slidersInContainer = parent.querySelectorAll
                            ? parent.querySelectorAll('[role="slider"], input[type="range"]').length
                            : 1;
                        if (slidersInContainer > 1) {
                            break;
                        }
                        const txt = (parent.textContent || "").trim();
                        if (txt.length > 0 && txt.length <= 220) {
                            if (INPUT_VOL_MATCH_RE.test(txt)) {
                                return true;
                            }
                            if (INPUT_VOL_REJECT_RE.test(txt)) {
                                return false;
                            }
                        }
                        parent = parent.parentElement;
                    }
                    return false;
                }

                function readSliderScalar(el) {
                    if (!el) return null;
                    const minAttr = parseFloat((el.getAttribute && el.getAttribute("aria-valuemin")) || el.min || "0");
                    if (Number.isFinite(minAttr) && minAttr < 0) return null;
                    const maxAttr = parseFloat((el.getAttribute && el.getAttribute("aria-valuemax")) || el.max || "200");
                    const rawTextCheck = String((el.getAttribute && el.getAttribute("aria-valuetext")) || "");
                    if (/dB/i.test(rawTextCheck)) return null;
                    // 1. Prefer explicit percentage text ("50%", "150%") — 100% scale-unambiguous!
                    if (rawTextCheck) {
                        const m = rawTextCheck.match(/(\d+(?:\.\d+)?)\s*%/);
                        if (m) {
                            const num = parseFloat(m[1]);
                            if (Number.isFinite(num) && num >= 0 && num <= 200) {
                                return num / 100.0;
                            }
                        }
                    }
                    // 2. Read aria-valuenow respecting aria-valuemax (0..1 / 0..2 vs 0..100 / 0..200!)
                    // Previously dividing a 0..1 slider by 100 silently muted the mic to 0.005!
                    const rawNow = el.getAttribute && el.getAttribute("aria-valuenow");
                    if (rawNow !== null && rawNow !== "") {
                        const num = parseFloat(rawNow);
                        if (Number.isFinite(num) && num >= 0) {
                            if (Number.isFinite(maxAttr) && maxAttr > 0 && maxAttr <= 2.5 && num <= 2.5) {
                                return Math.max(0, Math.min(2.0, num));
                            }
                            if (num <= 200) {
                                return num / 100.0;
                            }
                        }
                    }
                    if (typeof el.value === "string" && el.value !== "") {
                        const num = parseFloat(el.value);
                        if (Number.isFinite(num) && num >= 0) {
                            if (Number.isFinite(maxAttr) && maxAttr > 0 && maxAttr <= 2.5 && num <= 2.5) {
                                return Math.max(0, Math.min(2.0, num));
                            }
                            if (num <= 200) return num / 100.0;
                        }
                    }
                    return null;
                }

                function findSliderNear(target) {
                    if (!target || typeof target.closest !== "function") return null;
                    const direct = target.closest('[role="slider"], input[type="range"]');
                    if (direct) return direct;
                    // v10.19 FAST PATH: skip 3-level querySelector DOM walks on normal message sends, channel taps, and VC clicks
                    const container = target.closest('[class*="slider"], [role="menu"], [class*="voiceSettings"], [class*="audioSettings"]');
                    if (!container) return null;
                    let cur = target.parentElement;
                    for (let d = 0; d < 3 && cur; d++) {
                        const found = cur.querySelector('[role="slider"], input[type="range"]');
                        if (found) return found;
                        cur = cur.parentElement;
                    }
                    return null;
                }

                function isSensitivitySlider(el) {
                    if (!el || typeof el.getAttribute !== "function") return false;
                    let labelled = "";
                    const lblBy = el.getAttribute("aria-labelledby");
                    if (lblBy) {
                        for (const id of lblBy.split(/\s+/)) {
                            const ref = id && document.getElementById(id);
                            if (ref) labelled += " " + (ref.textContent || "");
                        }
                    }
                    const aria = (
                        (el.getAttribute("aria-label") || "") + " " +
                        (el.getAttribute("aria-valuetext") || "") + " " +
                        labelled
                    ).trim();
                    if (/dB/i.test(aria) || SENSITIVITY_MATCH_RE.test(aria)) return true;
                    const minAttr = parseFloat((el.getAttribute && el.getAttribute("aria-valuemin")) || el.min || "0");
                    if (Number.isFinite(minAttr) && minAttr < 0) return true;
                    let sib = el.previousElementSibling;
                    for (let s = 0; s < 3 && sib; s++) {
                        const stxt = (sib.textContent || "").trim();
                        if (stxt.length > 0 && stxt.length <= 240 && SENSITIVITY_MATCH_RE.test(stxt)) return true;
                        sib = sib.previousElementSibling;
                    }
                    let parent = el.parentElement;
                    for (let depth = 0; depth < 6 && parent; depth++) {
                        const slidersInContainer = parent.querySelectorAll
                            ? parent.querySelectorAll('[role="slider"], input[type="range"]').length
                            : 1;
                        if (slidersInContainer > 1) break;
                        const txt = (parent.textContent || "").trim();
                        if (txt.length > 0 && txt.length <= 320 && SENSITIVITY_MATCH_RE.test(txt)) return true;
                        parent = parent.parentElement;
                    }
                    return false;
                }

                function readSensitivityDb(el) {
                    if (!el || typeof el.getAttribute !== "function") return null;
                    const rawMin = el.getAttribute("aria-valuemin") || el.min;
                    const rawMax = el.getAttribute("aria-valuemax") || el.max;
                    const minAttr = (rawMin !== null && rawMin !== undefined && rawMin !== "") ? parseFloat(rawMin) : NaN;
                    const maxAttr = (rawMax !== null && rawMax !== undefined && rawMax !== "") ? parseFloat(rawMax) : NaN;
                    const rawText = String(el.getAttribute("aria-valuetext") || "");
                    const isDbScale = (Number.isFinite(minAttr) && minAttr < 0) || /dB/i.test(rawText);
                    const isSens = isDbScale || isSensitivitySlider(el);
                    if (!isSens) return null;

                    // 1) Explicit dB valuetext (e.g. "-45 dB" or "0 dB")
                    const mDb = rawText.match(/(-?\d+(?:\.\d+)?)\s*dB/i);
                    if (mDb) {
                        const num = parseFloat(mDb[1]);
                        if (Number.isFinite(num) && num <= 0 && num >= -100) return num;
                    }

                    // 2) Numeric aria-valuenow / input.value (supports BOTH -100..0 dB AND Discord 2026 0..100 / 0..1 blue sliders!)
                    const rawNow = el.getAttribute("aria-valuenow");
                    const numStr = (rawNow !== null && rawNow !== "") ? rawNow : (typeof el.value === "string" && el.value !== "" ? el.value : null);
                    if (numStr !== null) {
                        const num = parseFloat(numStr);
                        if (Number.isFinite(num)) {
                            if (num < 0 || isDbScale) {
                                return Math.max(-100.0, Math.min(0.0, num));
                            }
                            const lo = Number.isFinite(minAttr) ? minAttr : 0.0;
                            const hi = Number.isFinite(maxAttr) && maxAttr > lo ? maxAttr : (num <= 1.01 ? 1.0 : 100.0);
                            const ratio = Math.max(0.0, Math.min(1.0, (num - lo) / (hi - lo)));
                            // Left (0%) = -100 dB (transmit all), Right (100%) = 0 dB (block 100%)
                            return ratio * 100.0 - 100.0;
                        }
                    }

                    // 3) Percentage valuetext ("100%", "0%") on a confirmed sensitivity slider
                    const mPct = rawText.match(/(\d+(?:\.\d+)?)\s*%/);
                    if (mPct) {
                        const pct = parseFloat(mPct[1]);
                        if (Number.isFinite(pct) && pct >= 0 && pct <= 100) {
                            return pct - 100.0;
                        }
                    }

                    // 4) Visual fallback: read Discord's blue barFill width% or grabber left%
                    try {
                        const fill = el.querySelector && el.querySelector('[class*="barFill"], [class*="grabber"]');
                        if (fill && fill.style) {
                            const cssPct = String(fill.style.width || fill.style.left || "");
                            const mp = cssPct.match(/(\d+(?:\.\d+)?)\s*%/);
                            if (mp) {
                                const pct = parseFloat(mp[1]);
                                if (Number.isFinite(pct) && pct >= 0 && pct <= 100) {
                                    return pct - 100.0;
                                }
                            }
                        }
                    } catch (_) {}
                    return null;
                }

                function scanVisibleSensitivitySlider() {
                    try {
                        const sliders = document.querySelectorAll('[role="slider"], input[type="range"]');
                        for (let i = 0; i < sliders.length; i++) {
                            const sl = sliders[i];
                            const dbVal = readSensitivityDb(sl);
                            if (dbVal !== null) {
                                window.__landerSetDiscordVad(false, dbVal, "dom");
                                return true;
                            }
                        }
                    } catch (_) {}
                    return false;
                }
                window.__landerScanVisibleSensitivitySlider = scanVisibleSensitivitySlider;

                function applySliderReading(slider) {
                    if (!slider) return;
                    const dbVal = readSensitivityDb(slider);
                    if (dbVal !== null) {
                        window.__landerLastDomSensAt = Date.now();
                        window.__landerSetDiscordVad(false, dbVal, "dom");
                        return;
                    }
                    const val = readSliderScalar(slider);
                    if (val !== null) {
                        window.__landerSetDiscordInputVol(val);
                    }
                }

                function bindSlider(slider) {
                    activeInputSlider = slider;
                    applySliderReading(slider);
                    if (activeSliderObserver) {
                        try { activeSliderObserver.disconnect(); } catch (_) {}
                        activeSliderObserver = null;
                    }
                    try {
                        activeSliderObserver = new MutationObserver(() => {
                            applySliderReading(slider);
                        });
                        activeSliderObserver.observe(slider, {
                            attributes: true,
                            attributeFilter: ["aria-valuenow", "aria-valuetext", "style"]
                        });
                    } catch (_) {}
                }

                const scheduleActiveSliderSync = () => {
                    if (!activeInputSlider || sliderRafPending) return;
                    sliderRafPending = true;
                    const raf = window.requestAnimationFrame || ((cb) => setTimeout(cb, 16));
                    raf(() => {
                        sliderRafPending = false;
                        if (activeInputSlider) applySliderReading(activeInputSlider);
                    });
                };

                const detachSliderMove = () => {
                    if (!sliderMoveBound) return;
                    sliderMoveBound = false;
                    window.removeEventListener("pointermove", scheduleActiveSliderSync, { capture: true });
                    window.removeEventListener("touchmove", scheduleActiveSliderSync, { capture: true });
                };

                const onSliderStart = (e) => {
                    const slider = findSliderNear(e.target);
                    if (slider && (isInputVolumeSlider(slider) || readSensitivityDb(slider) !== null)) {
                        bindSlider(slider);
                        if (!sliderMoveBound) {
                            sliderMoveBound = true;
                            window.addEventListener("pointermove", scheduleActiveSliderSync, { capture: true, passive: true });
                            window.addEventListener("touchmove", scheduleActiveSliderSync, { capture: true, passive: true });
                        }
                    } else if (e && e.type === "click" && e.target && typeof e.target.closest === "function") {
                        // Lightweight scan ONLY when user clicks inside Discord Settings / Voice & Video layer
                        if (e.target.closest('[class*="layer_"], [class*="standardSidebarView"], [role="dialog"], [role="radiogroup"]')) {
                            setTimeout(scanVisibleSensitivitySlider, 120);
                        }
                    }
                };

                const onSliderEnd = (e) => {
                    detachSliderMove();
                    const sl = activeInputSlider || findSliderNear(e && e.target);
                    if (sl && (sl === activeInputSlider || isInputVolumeSlider(sl) || readSensitivityDb(sl) !== null)) {
                        applySliderReading(sl);
                        const raf = window.requestAnimationFrame || ((cb) => setTimeout(cb, 16));
                        raf(() => { applySliderReading(sl); });
                        setTimeout(() => {
                            applySliderReading(sl);
                            if (activeInputSlider === sl && !document.contains(sl)) {
                                activeInputSlider = null;
                            }
                        }, 80);
                    }
                };

                const onSliderInputOrChange = (e) => {
                    const slider = findSliderNear(e.target);
                    if (slider && (isInputVolumeSlider(slider) || readSensitivityDb(slider) !== null)) {
                        activeInputSlider = slider;
                        scheduleActiveSliderSync();
                    }
                };

                window.addEventListener("pointerdown", onSliderStart, { capture: true, passive: true });
                window.addEventListener("touchstart", onSliderStart, { capture: true, passive: true });
                window.addEventListener("click", onSliderStart, { capture: true, passive: true });
                window.addEventListener("pointerup", onSliderEnd, { capture: true, passive: true });
                window.addEventListener("pointercancel", onSliderEnd, { capture: true, passive: true });
                window.addEventListener("touchend", onSliderEnd, { capture: true, passive: true });
                window.addEventListener("input", onSliderInputOrChange, { capture: true, passive: true });
                window.addEventListener("change", onSliderInputOrChange, { capture: true, passive: true });

                // v12.13 OUTPUT VOLUME SLIDER (Volumen de salida): live DOM tracking at 60 fps, mirrors the input slider.
                const OUTPUT_VOL_MATCH_RE = /volumen de salida|output volume|volumen del altavoz|speaker volume/i;
                const OUTPUT_VOL_REJECT_RE = /dB|sensib|sensit|entrada|input|mic|umbral|threshold|atenuaci|attenuat/i;
                let activeOutputSlider = null;
                let outRafPending = false;
                let outMoveBound = false;
                function isOutputVolumeSlider(el) {
                    if (!el || typeof el.getAttribute !== "function") return false;
                    const minA = parseFloat(el.getAttribute("aria-valuemin") || el.min || "0");
                    if (Number.isFinite(minA) && minA < 0) return false;
                    let t = (el.getAttribute("aria-label") || "") + " " + (el.getAttribute("aria-valuetext") || "");
                    const lb = el.getAttribute("aria-labelledby");
                    if (lb) {
                        for (const id of lb.split(/\s+/)) {
                            const r = id && document.getElementById(id);
                            if (r) t += " " + (r.textContent || "");
                        }
                    }
                    if (OUTPUT_VOL_REJECT_RE.test(t)) return false;
                    if (OUTPUT_VOL_MATCH_RE.test(t)) return true;
                    let parent = el.parentElement;
                    for (let d = 0; d < 5 && parent; d++) {
                        if (parent.querySelectorAll('[role="slider"], input[type="range"]').length > 1) break;
                        const txt = (parent.textContent || "").trim();
                        if (txt.length > 0 && txt.length <= 220) {
                            if (OUTPUT_VOL_MATCH_RE.test(txt)) return true;
                            if (INPUT_VOL_MATCH_RE.test(txt)) return false;
                        }
                        parent = parent.parentElement;
                    }
                    return false;
                }
                function applyOutputSlider(sl) {
                    if (!sl) return;
                    const v = readSliderScalar(sl);
                    if (v !== null && typeof window.__landerSetDiscordOutputVol === "function") {
                        window.__landerSetDiscordOutputVol(v);
                    }
                }
                const scheduleOutputSliderSync = () => {
                    if (!activeOutputSlider || outRafPending) return;
                    outRafPending = true;
                    const raf = window.requestAnimationFrame || ((cb) => setTimeout(cb, 16));
                    raf(() => { outRafPending = false; applyOutputSlider(activeOutputSlider); });
                };
                const onOutStart = (e) => {
                    const sl = findSliderNear(e.target);
                    if (sl && isOutputVolumeSlider(sl)) {
                        activeOutputSlider = sl;
                        applyOutputSlider(sl);
                        if (!outMoveBound) {
                            outMoveBound = true;
                            window.addEventListener("pointermove", scheduleOutputSliderSync, { capture: true, passive: true });
                            window.addEventListener("touchmove", scheduleOutputSliderSync, { capture: true, passive: true });
                        }
                    }
                };
                const onOutEnd = (e) => {
                    if (outMoveBound) {
                        outMoveBound = false;
                        window.removeEventListener("pointermove", scheduleOutputSliderSync, { capture: true });
                        window.removeEventListener("touchmove", scheduleOutputSliderSync, { capture: true });
                    }
                    const sl = activeOutputSlider;
                    if (!sl) return;
                    applyOutputSlider(sl);
                    setTimeout(() => { applyOutputSlider(sl); if (!document.contains(sl)) activeOutputSlider = null; }, 90);
                };
                const onOutInput = (e) => {
                    const sl = findSliderNear(e.target);
                    if (sl && isOutputVolumeSlider(sl)) {
                        activeOutputSlider = sl;
                        scheduleOutputSliderSync();
                    }
                };
                window.addEventListener("pointerdown", onOutStart, { capture: true, passive: true });
                window.addEventListener("touchstart", onOutStart, { capture: true, passive: true });
                window.addEventListener("click", onOutStart, { capture: true, passive: true });
                window.addEventListener("pointerup", onOutEnd, { capture: true, passive: true });
                window.addEventListener("pointercancel", onOutEnd, { capture: true, passive: true });
                window.addEventListener("touchend", onOutEnd, { capture: true, passive: true });
                window.addEventListener("input", onOutInput, { capture: true, passive: true });
                window.addEventListener("change", onOutInput, { capture: true, passive: true });

                // v12.29 DIRECT VOICE SETTINGS CLICK/CHANGE SYNC (0% polling, fires ONLY on click/change of Settings toggles/radios/options):
                // Guarantees toggling Krisp / Estándar / Ninguno, Cancelación de eco, AGC, Auto-Sensitivity, or Perfil de entrada
                // reaches Swift within 15ms even if Discord renames a Flux action or delays localStorage persistence!
                const syncVoiceControlFromDomEvent = (e) => {
                    try {
                        const rawTarget = e && e.target;
                        if (!rawTarget || typeof rawTarget.closest !== "function") return;
                        const ctrl = rawTarget.closest('[role="option"], [role="radio"], [role="switch"], [role="menuitemradio"], input[type="checkbox"], input[type="radio"]');
                        if (!ctrl) return;
                        const role = (ctrl.getAttribute && ctrl.getAttribute("role")) || "";
                        const txt = String(ctrl.textContent || "").trim();
                        const lowTxt = txt.toLowerCase();

                        // 1) Noise Suppression dropdown options (Krisp / Estándar / Ninguno)
                        if (role === "option" || role === "menuitemradio") {
                            if (lowTxt.length > 0 && lowTxt.length <= 80) {
                                if (/\bkrisp\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: false, noiseCancellation: true });
                                } else if (/^(est[aá]ndar|standard)\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: true, noiseCancellation: false });
                                } else if (/^(ningun[oa]?|none|desactivad[oa]?)\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: false, noiseCancellation: false });
                                }
                            }
                        }

                        // 2) Input Profile radio cards (Aislamiento de voz / Estudio / Personalizado)
                        if (role === "radio" || ctrl.type === "radio") {
                            if (lowTxt.length > 0 && lowTxt.length <= 220) {
                                if (/aislamiento de voz|voice isolation/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({
                                        inputProfile: "voice_isolation",
                                        noiseSuppression: true,
                                        noiseCancellation: true,
                                        echoCancellation: true,
                                        autoGainControl: true
                                    });
                                } else if (/\bestudio\b|\bstudio\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({
                                        inputProfile: "studio",
                                        noiseSuppression: false,
                                        noiseCancellation: false,
                                        echoCancellation: false,
                                        autoGainControl: false
                                    });
                                } else if (/\bkrisp\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: false, noiseCancellation: true });
                                } else if (/^(est[aá]ndar|standard)\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: true, noiseCancellation: false });
                                } else if (/^(ningun[oa]?|none)\b/i.test(lowTxt)) {
                                    window.__landerApplyVoicePrefs({ noiseSuppression: false, noiseCancellation: false });
                                }
                            }
                        }

                        // 3) Switches/Checkboxes (Echo Cancellation, AGC, Auto Input Sensitivity) — read post-toggle state on next tick
                        if (role === "switch" || ctrl.type === "checkbox") {
                            setTimeout(() => {
                                try {
                                    const checked = (ctrl.type === "checkbox")
                                        ? Boolean(ctrl.checked)
                                        : (ctrl.getAttribute && ctrl.getAttribute("aria-checked") === "true");
                                    let rowTxt = String((ctrl.getAttribute && ctrl.getAttribute("aria-label")) || "");
                                    let p = ctrl.parentElement;
                                    for (let d = 0; d < 4 && p; d++) {
                                        const pt = String(p.textContent || "").trim();
                                        if (pt.length > rowTxt.length && pt.length <= 280) rowTxt = pt;
                                        p = p.parentElement;
                                    }
                                    if (/cancelaci[oó]n de eco|echo cancellation/i.test(rowTxt)) {
                                        window.__landerApplyVoicePrefs({ echoCancellation: checked });
                                    } else if (/control autom[aá]tico de ganancia|automatic gain control/i.test(rowTxt)) {
                                        window.__landerApplyVoicePrefs({ autoGainControl: checked });
                                    } else if (/determinar autom[aá]ticamente la sensibilidad|automatically determine input sensitivity/i.test(rowTxt)) {
                                        window.__landerSetDiscordVad(checked, null);
                                    }
                                } catch (_) {}
                            }, 25);
                        }

                        // Canonical store + localStorage re-sync 55ms after click so Discord's store always wins
                        setTimeout(() => {
                            try {
                                if (typeof window.__landerSyncFromMediaEngineStore === "function") {
                                    window.__landerSyncFromMediaEngineStore();
                                }
                                const snap = parseDiscordMediaEngineVolume(window.localStorage && window.localStorage.getItem("MediaEngineStore"));
                                if (snap) window.__landerApplyMediaEngineSnapshot(snap);
                            } catch (_) {}
                        }, 55);
                    } catch (_) {}
                };
                window.addEventListener("click", syncVoiceControlFromDomEvent, { capture: true, passive: true });
                window.addEventListener("change", syncVoiceControlFromDomEvent, { capture: true, passive: true });

                // v10.13 ROCK-SOLID NATIVE WEBPACK HOOK (Webpack 5 numeric chunk ID + dispatch intercept + persistent retry):
                // 1) Hooks FluxDispatcher (subscribe + dispatch wrap) AND MediaEngineStore.addChangeListener(getInputVolume)
                //    so BOTH Discord's ^ mic-dropdown slider AND Voice Settings slider scale smoothly 0%-200% with ZERO audio drop!
                // 2) Tracks real self-mute state (AUDIO_TOGGLE_SELF_MUTE / AUDIO_SET_SELF_MUTE).
                // 3) Unlocks Discord's Go Live stream quality selector (720p/1080p/Source & 30/60fps) natively!
                let nativeWebpackWired = false;
                let nativeMediaStoreWired = false;
                let nativeUserStorePatched = false;
                let nativeStreamPermsPatched = false;
                let nativeGoLiveUnlocked = false;
                let cachedMediaEngineStore = null;

                function notifyHookTxGate() {
                    try {
                        if (typeof window.__landerSyncMasterBusDeaf === "function") {
                            window.__landerSyncMasterBusDeaf();
                        }
                    } catch (_) {}
                    try {
                        if (window.__landerHookBridge && typeof window.__landerHookBridge.syncTxGate === "function") {
                            window.__landerHookBridge.syncTxGate();
                        }
                    } catch (_) {}
                }

                window.__landerKnownVoiceUserIds = window.__landerKnownVoiceUserIds || new Set();
                window.__landerActiveRemoteSpeakers = window.__landerActiveRemoteSpeakers || new Set();

                function postNativeUserAudioPayload(payload) {
                    try {
                        const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.landerOpusTx;
                        if (h && typeof h.postMessage === "function") {
                            h.postMessage(payload).catch(() => {});
                        }
                    } catch (_) {}
                }

                function readUserAudioFromStore(store, uid) {
                    let muted = false;
                    let vol = 1.0;
                    if (!uid) return { muted, volume: vol };
                    const sUid = String(uid);
                    if (!store || (typeof store.isLocalMute !== "function" && typeof store.getLocalVolume !== "function")) {
                        // v12.13: Webpack store not wired yet -> read Discord's persisted MediaEngineStore snapshot instead
                        try {
                            const snap = window.__landerParseMediaEngine && window.__landerParseMediaEngine(window.localStorage.getItem("MediaEngineStore"));
                            if (snap) {
                                if (snap.localMutes) muted = Boolean(snap.localMutes[sUid]);
                                if (snap.localVolumes && typeof snap.localVolumes[sUid] === "number") {
                                    const rawV = snap.localVolumes[sUid];
                                    vol = Math.max(0.0, Math.min(2.0, rawV > 2.5 ? rawV / 100.0 : rawV));
                                }
                            }
                        } catch (_) {}
                        return { muted, volume: vol };
                    }
                    try {
                        if (typeof store.isLocalMute === "function") {
                            muted = Boolean(store.isLocalMute(sUid, "default"));
                        }
                    } catch (_) {}
                    try {
                        if (typeof store.getLocalVolume === "function") {
                            const raw = Number(store.getLocalVolume(sUid, "default"));
                            if (Number.isFinite(raw)) {
                                vol = raw > 2.5 ? (raw / 100.0) : raw;
                                vol = Math.max(0.0, Math.min(2.0, vol));
                            }
                        }
                    } catch (_) {}
                    return { muted, volume: vol };
                }

                window.__landerSyncUserAudioToNative = function (uid, overrideMuted, overrideVol) {
                    if (!uid) return;
                    const sUid = String(uid);
                    window.__landerKnownVoiceUserIds.add(sUid);
                    const store = cachedMediaEngineStore || window.__landerMediaEngineStore || null;
                    const cur = readUserAudioFromStore(store, sUid);
                    const finalMuted = (typeof overrideMuted === "boolean") ? overrideMuted : cur.muted;
                    let finalVol = cur.volume;
                    if (typeof overrideVol === "number" && Number.isFinite(overrideVol)) {
                        finalVol = Math.max(0.0, Math.min(2.0, overrideVol > 2.5 ? (overrideVol / 100.0) : overrideVol));
                    }
                    postNativeUserAudioPayload({
                        op: "nativeUserAudio",
                        userId: sUid,
                        muted: finalMuted,
                        volume: finalVol
                    });
                };

                window.__landerSyncAllUsersAudioToNative = function (extraUserIds) {
                    try {
                        const store = cachedMediaEngineStore || window.__landerMediaEngineStore || null;
                        const idSet = new Set();
                        if (Array.isArray(extraUserIds)) {
                            for (const id of extraUserIds) {
                                if (id) {
                                    const s = String(id);
                                    idSet.add(s);
                                    window.__landerKnownVoiceUserIds.add(s);
                                }
                            }
                        }
                        for (const id of window.__landerKnownVoiceUserIds) idSet.add(id);
                        if (!store || typeof store.getState !== "function") {
                            try {
                                const snap = window.__landerParseMediaEngine && window.__landerParseMediaEngine(window.localStorage.getItem("MediaEngineStore"));
                                if (snap && snap.localMutes) for (const k of Object.keys(snap.localMutes)) idSet.add(String(k));
                                if (snap && snap.localVolumes) for (const k of Object.keys(snap.localVolumes)) idSet.add(String(k));
                            } catch (_) {}
                        }
                        if (store && typeof store.getState === "function") {
                            try {
                                const st = store.getState();
                                const ctxDef = st && st.settingsByContext && st.settingsByContext.default;
                                if (ctxDef && ctxDef.localMutes && typeof ctxDef.localMutes === "object") {
                                    for (const k of Object.keys(ctxDef.localMutes)) idSet.add(String(k));
                                }
                                if (ctxDef && ctxDef.localVolumes && typeof ctxDef.localVolumes === "object") {
                                    for (const k of Object.keys(ctxDef.localVolumes)) idSet.add(String(k));
                                }
                            } catch (_) {}
                        }
                        if (idSet.size === 0) return;
                        const list = [];
                        for (const uid of idSet) {
                            const info = readUserAudioFromStore(store, uid);
                            list.push({ userId: uid, muted: info.muted, volume: info.volume });
                        }
                        postNativeUserAudioPayload({
                            op: "nativeUserAudio",
                            json: JSON.stringify(list)
                        });
                    } catch (_) {}
                };

                window.__landerDispatchRemoteSpeaking = function (uid, speakingFlags) {
                    try {
                        if (!uid) return;
                        const sUid = String(uid);
                        if (window.__landerSelfUserId && sUid === String(window.__landerSelfUserId)) return;
                        const flags = Number(speakingFlags || 0);
                        if (flags > 0) window.__landerActiveRemoteSpeakers.add(sUid);
                        else window.__landerActiveRemoteSpeakers.delete(sUid);
                        const disp = window.__landerFluxDispatcher
                            || (window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher)
                            || null;
                        if (disp && typeof disp.dispatch === "function") {
                            const fn = disp.__landerOrigDispatch || disp.dispatch.bind(disp);
                            fn({
                                type: "SPEAKING",
                                context: "default",
                                userId: sUid,
                                speakingFlags: flags
                            });
                        }
                    } catch (_) {}
                };

                window.__landerClearAllRemoteSpeaking = function () {
                    try {
                        const prev = Array.from(window.__landerActiveRemoteSpeakers || []);
                        for (const uid of prev) {
                            window.__landerDispatchRemoteSpeaking(uid, 0);
                        }
                        if (window.__landerActiveRemoteSpeakers) window.__landerActiveRemoteSpeakers.clear();
                    } catch (_) {}
                };

                function scheduleCanonicalStoreResync() {
                    if (typeof window.__landerSyncFromMediaEngineStore === "function") {
                        setTimeout(() => {
                            try { window.__landerSyncFromMediaEngineStore(); } catch (_) {}
                        }, 30);
                    }
                }

                function handleFluxAudioAction(action) {
                    if (!action || typeof action !== "object") return;
                    const t = action.type;
                    if (t === "SPEAKING") {
                        if (window.__landerSelfUserId && action.userId && String(action.userId) === String(window.__landerSelfUserId)) {
                            const spkBool = Boolean(action.speakingFlags);
                            const changed = (window.__landerDiscordWebSpeaking !== spkBool) || !window.__landerDiscordWebSpeakingKnown;
                            window.__landerDiscordWebSpeaking = spkBool;
                            window.__landerDiscordWebSpeakingKnown = true;
                            if (changed) {
                                if (typeof window.__landerSyncWebKitVadGate === "function") {
                                    try { window.__landerSyncWebKitVadGate(); } catch (_) {}
                                }
                                if (typeof window.__landerSyncNativeAudioState === "function") {
                                    try { window.__landerSyncNativeAudioState(); } catch (_) {}
                                }
                            }
                        }
                    } else if (t === "AUDIO_SET_MODE") {
                        const opts = action.options && typeof action.options === "object" ? action.options : null;
                        if (opts) {
                            const autoFlag = (typeof opts.autoThreshold === "boolean")
                                ? opts.autoThreshold
                                : ((typeof opts.vadAutoThreshold === "boolean") ? opts.vadAutoThreshold : null);
                            const threshDb = (typeof opts.threshold === "number" && Number.isFinite(opts.threshold))
                                ? opts.threshold
                                : ((typeof opts.vadThreshold === "number" && Number.isFinite(opts.vadThreshold)) ? opts.vadThreshold : null);
                            const recentDomDrag = (Date.now() - (window.__landerManualSensDomAt || 0)) < 1200;
                            if (threshDb !== null && (autoFlag === false || !recentDomDrag)) {
                                window.__landerSetDiscordVad(autoFlag === true ? false : autoFlag, threshDb, "flux");
                            } else if (autoFlag !== null) {
                                window.__landerSetDiscordVad(autoFlag, threshDb, autoFlag === true && !recentDomDrag ? "flux_auto_explicit" : "flux");
                            }
                        }
                        scheduleCanonicalStoreResync();
                    } else if (t === "AUDIO_SET_INPUT_VOLUME") {
                        const vol = typeof action.volume === "number" ? action.volume : null;
                        if (vol !== null && Number.isFinite(vol) && vol >= 0 && vol <= 200) {
                            window.__landerSetDiscordInputVol(vol / 100.0);
                        }
                    } else if (t === "AUDIO_SET_OUTPUT_VOLUME") {
                        const ovol = typeof action.volume === "number" ? action.volume : null;
                        if (ovol !== null && Number.isFinite(ovol) && ovol >= 0 && ovol <= 200) {
                            const normOut = ovol / 100.0;
                            window.__landerDiscordOutputVol = normOut;
                            if (window.__landerHookBridge && typeof window.__landerHookBridge.syncOutputVol === "function") {
                                try { window.__landerHookBridge.syncOutputVol(normOut); } catch (_) {}
                            }
                            if (typeof window.__landerSyncNativeAudioState === "function") {
                                try { window.__landerSyncNativeAudioState(); } catch (_) {}
                            }
                        }
                    } else if (t === "AUDIO_TOGGLE_LOCAL_MUTE" || t === "AUDIO_RESET_LOCAL_VOLUME") {
                        const uid = action.userId ? String(action.userId) : "";
                        if (uid) {
                            setTimeout(() => { window.__landerSyncUserAudioToNative(uid); }, 18);
                        }
                    } else if (t === "AUDIO_SET_LOCAL_VOLUME") {
                        const uid = action.userId ? String(action.userId) : "";
                        if (uid) {
                            const v = typeof action.volume === "number" ? action.volume : undefined;
                            window.__landerSyncUserAudioToNative(uid, undefined, v);
                            setTimeout(() => { window.__landerSyncUserAudioToNative(uid); }, 25);
                        }
                    } else if (t === "AUDIO_SET_SELF_MUTE") {
                        if (typeof action.mute === "boolean") {
                            window.__yexSelfMuted = action.mute;
                            window.__landerDiscordSelfMuted = action.mute;
                            if (typeof window.__landerOnDiscordSelfMute === "function") {
                                try { window.__landerOnDiscordSelfMute(action.mute); } catch (_) {}
                            }
                            notifyHookTxGate();
                        }
                    } else if (t === "AUDIO_SET_SELF_DEAF") {
                        if (typeof action.deaf === "boolean") {
                            window.__yexSelfDeaf = action.deaf;
                            notifyHookTxGate();
                        }
                    } else if (t === "AUDIO_SET_NOISE_SUPPRESSION") {
                        const flag = (typeof action.enabled === "boolean") ? action.enabled
                            : (typeof action.noiseSuppression === "boolean") ? action.noiseSuppression
                            : (typeof action.value === "boolean") ? action.value : null;
                        if (flag !== null) {
                            window.__landerApplyVoicePrefs({ noiseSuppression: flag });
                        }
                        scheduleCanonicalStoreResync();
                    } else if (t === "AUDIO_SET_NOISE_CANCELLATION") {
                        const flag = (typeof action.enabled === "boolean") ? action.enabled
                            : (typeof action.noiseCancellation === "boolean") ? action.noiseCancellation
                            : (typeof action.value === "boolean") ? action.value : null;
                        if (flag !== null) {
                            window.__landerApplyVoicePrefs({ noiseCancellation: flag });
                            if (flag) {
                                // v12.23 Jetsam guard: shed cached chat bitmaps before Krisp WASM AudioWorklet allocates RAM
                                try { postNative(NATIVE_HANDLER, { event: "chatNavInVC" }); } catch (_) {}
                            }
                        }
                        scheduleCanonicalStoreResync();
                    } else if (t === "AUDIO_SET_ECHO_CANCELLATION") {
                        const flag = (typeof action.enabled === "boolean") ? action.enabled
                            : (typeof action.echoCancellation === "boolean") ? action.echoCancellation
                            : (typeof action.value === "boolean") ? action.value : null;
                        if (flag !== null) {
                            window.__landerApplyVoicePrefs({ echoCancellation: flag });
                        }
                        scheduleCanonicalStoreResync();
                    } else if (t === "AUDIO_SET_AUTOMATIC_GAIN_CONTROL") {
                        const flag = (typeof action.enabled === "boolean") ? action.enabled
                            : (typeof action.automaticGainControl === "boolean") ? action.automaticGainControl
                            : (typeof action.value === "boolean") ? action.value : null;
                        if (flag !== null) {
                            window.__landerApplyVoicePrefs({ autoGainControl: flag });
                        }
                        scheduleCanonicalStoreResync();
                    } else if (t === "AUDIO_SET_ACTIVE_INPUT_PROFILE" || t === "AUDIO_SET_INPUT_PROFILE") {
                        const prof = String(action.inputProfile || action.profile || "").toLowerCase();
                        if (prof) {
                            window.__landerApplyVoicePrefs({ inputProfile: prof });
                            if (prof.includes("studio")) {
                                window.__landerApplyVoicePrefs({
                                    noiseSuppression: false,
                                    noiseCancellation: false,
                                    echoCancellation: false,
                                    autoGainControl: false
                                });
                                window.__landerSetDiscordVad(true, null, "profile_auto");
                            } else if (prof.includes("voice") || prof.includes("isolation")) {
                                window.__landerApplyVoicePrefs({
                                    noiseSuppression: true,
                                    noiseCancellation: true,
                                    echoCancellation: true,
                                    autoGainControl: true
                                });
                                window.__landerSetDiscordVad(true, null, "profile_auto");
                            } else if (prof.includes("custom")) {
                                setTimeout(() => {
                                    if (typeof window.__landerScanVisibleSensitivitySlider === "function") {
                                        window.__landerScanVisibleSensitivitySlider();
                                    }
                                }, 140);
                            }
                        }
                        scheduleCanonicalStoreResync();
                        // v12.23 Jetsam guard: flush bitmap cache proactively on Input Profile transitions
                        try { postNative(NATIVE_HANDLER, { event: "chatNavInVC" }); } catch (_) {}
                    } else if (t === "AUDIO_TOGGLE_SELF_MUTE" || t === "AUDIO_TOGGLE_SELF_DEAF") {
                        if (cachedMediaEngineStore) {
                            setTimeout(() => {
                                try {
                                    if (typeof cachedMediaEngineStore.isSelfMute === "function") {
                                        const sm = Boolean(cachedMediaEngineStore.isSelfMute());
                                        window.__yexSelfMuted = sm;
                                        window.__landerDiscordSelfMuted = sm;
                                        if (typeof window.__landerOnDiscordSelfMute === "function") {
                                            try { window.__landerOnDiscordSelfMute(sm); } catch (_) {}
                                        }
                                    }
                                    if (typeof cachedMediaEngineStore.isSelfDeaf === "function") {
                                        window.__yexSelfDeaf = Boolean(cachedMediaEngineStore.isSelfDeaf());
                                    }
                                    notifyHookTxGate();
                                } catch (_) {}
                            }, 15);
                        }
                    }
                }

                function attachFluxSubscriber(disp) {
                    if (!disp || typeof disp.subscribe !== "function" || typeof disp.dispatch !== "function") return false;
                    window.__landerFluxDispatcher = disp;
                    if (disp.__landerInputVolSubscribed) return true;
                    disp.__landerInputVolSubscribed = true;
                    try {
                        disp.subscribe("SPEAKING", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_MODE", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_INPUT_VOLUME", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_OUTPUT_VOLUME", handleFluxAudioAction);
                        disp.subscribe("AUDIO_TOGGLE_LOCAL_MUTE", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_LOCAL_VOLUME", handleFluxAudioAction);
                        disp.subscribe("AUDIO_RESET_LOCAL_VOLUME", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_SELF_MUTE", handleFluxAudioAction);
                        disp.subscribe("AUDIO_TOGGLE_SELF_MUTE", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_SELF_DEAF", handleFluxAudioAction);
                        disp.subscribe("AUDIO_TOGGLE_SELF_DEAF", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_NOISE_SUPPRESSION", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_NOISE_CANCELLATION", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_ECHO_CANCELLATION", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_AUTOMATIC_GAIN_CONTROL", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_ACTIVE_INPUT_PROFILE", handleFluxAudioAction);
                        disp.subscribe("AUDIO_SET_INPUT_PROFILE", handleFluxAudioAction);
                    } catch (_) {}
                    try {
                        if (!disp.__landerDispatchWrapped) {
                            disp.__landerDispatchWrapped = true;
                            const origDispatch = disp.dispatch.bind(disp);
                            disp.__landerOrigDispatch = origDispatch;
                            disp.dispatch = function (action) {
                                try { handleFluxAudioAction(action); } catch (_) {}
                                return origDispatch.apply(this, arguments);
                            };
                        }
                    } catch (_) {}
                    return true;
                }

                function attachMediaEngineStoreListener(store) {
                    if (!store || typeof store.getInputVolume !== "function" || typeof store.addChangeListener !== "function") return false;
                    cachedMediaEngineStore = store;
                    window.__landerMediaEngineStore = store;
                    if (store.__landerVolListenerAttached) return true;
                    store.__landerVolListenerAttached = true;
                    let lastStoreVol = null;
                    const syncFromStore = () => {
                        try {
                            const rawV = store.getInputVolume();
                            if (typeof rawV === "number" && Number.isFinite(rawV) && rawV >= 0 && rawV <= 200) {
                                if (lastStoreVol === null || Math.abs(rawV - lastStoreVol) > 0.05) {
                                    lastStoreVol = rawV;
                                    window.__landerSetDiscordInputVol(rawV / 100.0);
                                }
                            }
                            if (typeof store.getOutputVolume === "function") {
                                const rawOut = store.getOutputVolume();
                                if (typeof rawOut === "number" && Number.isFinite(rawOut) && rawOut >= 0 && rawOut <= 200) {
                                    const normOut = rawOut / 100.0;
                                    if (window.__landerDiscordOutputVol !== normOut) {
                                        window.__landerDiscordOutputVol = normOut;
                                        if (window.__landerHookBridge && typeof window.__landerHookBridge.syncOutputVol === "function") {
                                            try { window.__landerHookBridge.syncOutputVol(normOut); } catch (_) {}
                                        }
                                        if (typeof window.__landerSyncNativeAudioState === "function") {
                                            try { window.__landerSyncNativeAudioState(); } catch (_) {}
                                        }
                                    }
                                }
                            }
                            if (typeof store.getModeOptions === "function") {
                                const mOpts = store.getModeOptions();
                                if (mOpts && typeof mOpts === "object") {
                                    const va = (typeof mOpts.autoThreshold === "boolean")
                                        ? mOpts.autoThreshold
                                        : ((typeof mOpts.vadAutoThreshold === "boolean") ? mOpts.vadAutoThreshold : null);
                                    const vt = (typeof mOpts.threshold === "number" && Number.isFinite(mOpts.threshold))
                                        ? mOpts.threshold
                                        : ((typeof mOpts.vadThreshold === "number" && Number.isFinite(mOpts.vadThreshold)) ? mOpts.vadThreshold : null);
                                    const curProf = (typeof store.getActiveInputProfile === "function" ? String(store.getActiveInputProfile() || "").toLowerCase() : "");
                                    const recentDomSens = Boolean(window.__landerLastDomSensAt && (Date.now() - window.__landerLastDomSensAt) < 10000);
                                    const effVa = (va === false || (curProf.includes("custom") && (recentDomSens || (vt !== null && vt >= -0.5)))) ? false : va;
                                    if (effVa !== null || vt !== null) {
                                        window.__landerSetDiscordVad(effVa, vt, "store");
                                    }
                                }
                            }
                            // v12.29: Sync real Krisp / Noise Suppression / Echo Cancellation / AGC / Input Profile straight from MediaEngineStore (+ getState fallback)!
                            const prefPatch = {};
                            let hasPrefPatch = false;
                            let stateCtxDef = null;
                            if (typeof store.getState === "function") {
                                try {
                                    const st = store.getState();
                                    stateCtxDef = (st && st.settingsByContext && st.settingsByContext.default) ? st.settingsByContext.default : st;
                                } catch (_) {}
                            }
                            if (typeof store.getNoiseSuppression === "function") {
                                prefPatch.noiseSuppression = Boolean(store.getNoiseSuppression());
                                hasPrefPatch = true;
                            } else if (stateCtxDef && typeof stateCtxDef.noiseSuppression === "boolean") {
                                prefPatch.noiseSuppression = stateCtxDef.noiseSuppression;
                                hasPrefPatch = true;
                            }
                            if (typeof store.getNoiseCancellation === "function") {
                                prefPatch.noiseCancellation = Boolean(store.getNoiseCancellation());
                                hasPrefPatch = true;
                            } else if (stateCtxDef && typeof stateCtxDef.noiseCancellation === "boolean") {
                                prefPatch.noiseCancellation = stateCtxDef.noiseCancellation;
                                hasPrefPatch = true;
                            }
                            if (typeof store.getEchoCancellation === "function") {
                                prefPatch.echoCancellation = Boolean(store.getEchoCancellation());
                                hasPrefPatch = true;
                            } else if (stateCtxDef && typeof stateCtxDef.echoCancellation === "boolean") {
                                prefPatch.echoCancellation = stateCtxDef.echoCancellation;
                                hasPrefPatch = true;
                            }
                            if (typeof store.getAutomaticGainControl === "function") {
                                prefPatch.autoGainControl = Boolean(store.getAutomaticGainControl());
                                hasPrefPatch = true;
                            } else if (stateCtxDef && typeof stateCtxDef.automaticGainControl === "boolean") {
                                prefPatch.autoGainControl = stateCtxDef.automaticGainControl;
                                hasPrefPatch = true;
                            }
                            if (typeof store.getActiveInputProfile === "function") {
                                const prof = store.getActiveInputProfile();
                                if (typeof prof === "string" && prof) {
                                    prefPatch.inputProfile = prof.toLowerCase();
                                    hasPrefPatch = true;
                                }
                            } else if (stateCtxDef && typeof stateCtxDef.activeInputProfile === "string" && stateCtxDef.activeInputProfile) {
                                prefPatch.inputProfile = stateCtxDef.activeInputProfile.toLowerCase();
                                hasPrefPatch = true;
                            }
                            if (hasPrefPatch && typeof window.__landerApplyVoicePrefs === "function") {
                                window.__landerApplyVoicePrefs(prefPatch);
                            }
                            let changedGate = false;
                            if (typeof store.isSelfMute === "function") {
                                const nextMute = Boolean(store.isSelfMute());
                                if (window.__yexSelfMuted !== nextMute) {
                                    window.__yexSelfMuted = nextMute;
                                    changedGate = true;
                                }
                            }
                            if (typeof store.isSelfDeaf === "function") {
                                const nextDeaf = Boolean(store.isSelfDeaf());
                                if (window.__yexSelfDeaf !== nextDeaf) {
                                    window.__yexSelfDeaf = nextDeaf;
                                    changedGate = true;
                                }
                            }
                            if (changedGate) notifyHookTxGate();
                        } catch (_) {}
                    };
                    // v12.35 PC Voice & Video Capabilities (safe WebKit-compatible features only — preserves libdave WASM E2EE!)
                    if (typeof store.supports === "function" && !store.__landerSupportsPatched) {
                        try {
                            const origSupports = store.supports.bind(store);
                            const safePCFeatures = new Set([
                                "INPUT_VOLUME", "OUTPUT_VOLUME",
                                "AUDIO_INPUT_DEVICE", "AUDIO_OUTPUT_DEVICE",
                                "AUTOMATIC_GAIN_CONTROL", "ECHO_CANCELLATION",
                                "NOISE_SUPPRESSION", "DESKTOP_CAPTURE",
                                "DESKTOP_CAPTURE_FORMAT", "SCREEN_SOUNDSHARE",
                                "VIDEO", "GO_LIVE_HARDWARE", "MEDIAPIPE"
                            ]);
                            store.supports = function (feature) {
                                try {
                                    if (typeof feature === "string" && safePCFeatures.has(feature.toUpperCase())) {
                                        return true;
                                    }
                                } catch (_) {}
                                return origSupports(feature);
                            };
                            store.__landerSupportsPatched = true;
                        } catch (_) {}
                    }
                    window.__landerSyncFromMediaEngineStore = syncFromStore;
                    syncFromStore();
                    try { store.addChangeListener(syncFromStore); } catch (_) {}
                    return true;
                }

                let cachedWpRequire = null;
                let cachedStoreRegistry = null;
                let scannedWebpackKeys = new Set();
                let wpScanDoneAfterCore = 0;
                function tryNativeWebpackHooks() {
                    try {
                        const vcDisp = window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher;
                        if (vcDisp && attachFluxSubscriber(vcDisp)) {
                            nativeWebpackWired = true;
                        }
                        if (nativeWebpackWired && nativeMediaStoreWired && nativeGoLiveUnlocked) return true;

                        if (!cachedWpRequire) {
                            const chunkArr = window.webpackChunkdiscord_app;
                            if (!chunkArr || typeof chunkArr.push !== "function") return false;
                            // CRITICAL: Webpack 5 throws TypeError on Symbol chunk IDs — MUST use numeric ID!
                            const probeId = Math.floor(Math.random() * 700000000) + 100000000;
                            try {
                                chunkArr.push([[probeId], {}, (req) => { cachedWpRequire = req; }]);
                                chunkArr.pop();
                            } catch (_) {}
                        }
                        const cache = cachedWpRequire && cachedWpRequire.c;
                        if (!cache || typeof cache !== "object") return false;

                        const keys = Object.keys(cache);
                        let checkedAllStores = false;
                        const inspectObj = (obj) => {
                            if (!obj || (typeof obj !== "object" && typeof obj !== "function")) return;
                            if (!nativeWebpackWired && typeof obj.subscribe === "function" && typeof obj.dispatch === "function" && typeof obj.unsubscribe === "function") {
                                if (attachFluxSubscriber(obj)) nativeWebpackWired = true;
                            }
                            if (!nativeMediaStoreWired && typeof obj.getInputVolume === "function" && typeof obj.addChangeListener === "function") {
                                if (attachMediaEngineStoreListener(obj)) nativeMediaStoreWired = true;
                            }
                            if (!window.__landerChannelActions && typeof obj.selectVoiceChannel === "function") {
                                window.__landerChannelActions = obj;
                            }
                            if (!window.__landerSelectedChannelStore && typeof obj.getVoiceChannelId === "function" && typeof obj.getChannelId === "function") {
                                window.__landerSelectedChannelStore = obj;
                            }
                            if ((typeof obj.canStreamHighQuality === "function" || typeof obj.canUseHighVideoUploadQuality === "function" || typeof obj.canStreamMidQuality === "function") && !obj.__landerGoLivePatched) {
                                try {
                                    obj.__landerGoLivePatched = true;
                                    if (typeof obj.canStreamHighQuality === "function") obj.canStreamHighQuality = () => true;
                                    if (typeof obj.canStreamMidQuality === "function") obj.canStreamMidQuality = () => true;
                                    if (typeof obj.canUseHighVideoUploadQuality === "function") obj.canUseHighVideoUploadQuality = () => true;
                                    if (typeof obj.canStreamSource === "function") obj.canStreamSource = () => true;
                                    nativeStreamPermsPatched = true;
                                    nativeGoLiveUnlocked = nativeUserStorePatched && nativeStreamPermsPatched;
                                } catch (_) {}
                            }
                            // Unlock Discord Go Live stream quality presets (1080p60 / 1440p60 / Source 60fps) on WebKit!
                            if (Array.isArray(obj.ApplicationStreamSettingRequirements) && !obj.__landerStreamReqPatched) {
                                try {
                                    obj.__landerStreamReqPatched = true;
                                    for (const req of obj.ApplicationStreamSettingRequirements) {
                                        if (req && typeof req === "object") {
                                            delete req.userPremiumType;
                                            delete req.guildPremiumTier;
                                        }
                                    }
                                } catch (_) {}
                            }
                            if (!nativeUserStorePatched && typeof obj.getName === "function" && obj.getName() === "UserStore" && typeof obj.getCurrentUser === "function" && !obj.__landerUserPatched) {
                                try {
                                    const me = obj.getCurrentUser();
                                    if (me && typeof me === "object") {
                                        obj.__landerUserPatched = true;
                                        if (me.premiumType == null || me.premiumType < 2) {
                                            const origGetMe = obj.getCurrentUser.bind(obj);
                                            obj.getCurrentUser = function () {
                                                const u = origGetMe();
                                                if (u && (u.premiumType == null || u.premiumType < 2)) {
                                                    try { u.premiumType = 2; } catch (_) {}
                                                }
                                                return u;
                                            };
                                            try { me.premiumType = 2; } catch (_) {}
                                        }
                                        nativeUserStorePatched = true;
                                        nativeGoLiveUnlocked = nativeUserStorePatched && nativeStreamPermsPatched;
                                    }
                                } catch (_) {}
                            }
                        };

                        // O(1) fast-path via cached Store.getAll() (~150 stores, <0.3ms, zero freeze!)
                        if (cachedStoreRegistry && typeof cachedStoreRegistry.getAll === "function") {
                            try {
                                const allStores = cachedStoreRegistry.getAll();
                                if (Array.isArray(allStores)) {
                                    for (let a = 0; a < allStores.length; a++) inspectObj(allStores[a]);
                                }
                            } catch (_) {}
                            if (nativeWebpackWired && nativeMediaStoreWired && nativeGoLiveUnlocked) return true;
                        }
                        // v12.28 Budgeted incremental delta scan: inspect at most 2,400 newly-loaded modules per tick
                        // so opening Settings (which loads big lazy webpack chunks) NEVER stalls the JS thread!
                        let scannedThisTick = 0;
                        for (let i = 0; i < keys.length; i++) {
                            const modKey = keys[i];
                            if (scannedWebpackKeys.has(modKey)) continue;
                            const mod = cache[modKey];
                            if (!mod || mod.loaded === false) continue;
                            scannedWebpackKeys.add(modKey);
                            scannedThisTick++;
                            const ex = mod && mod.exports;
                            if (!ex || (typeof ex !== "object" && typeof ex !== "function")) {
                                if (scannedThisTick >= 2400) break;
                                continue;
                            }
                            inspectObj(ex);
                            let exKeys = [];
                            try { exKeys = Object.getOwnPropertyNames(ex); } catch (_) {}
                            for (let j = 0; j < exKeys.length; j++) {
                                const k = exKeys[j];
                                if (k === "prototype" || k === "__esModule" || k === "length" || k === "name" || k === "caller" || k === "arguments") continue;
                                let v;
                                try { v = ex[k]; } catch (_) { continue; }
                                if (!v || (typeof v !== "object" && typeof v !== "function")) continue;
                                if (!checkedAllStores && typeof v.getAll === "function") {
                                    try {
                                        const all = v.getAll();
                                        if (Array.isArray(all) && all.length > 20 && all[0] && typeof all[0].getName === "function") {
                                            checkedAllStores = true;
                                            cachedStoreRegistry = v;
                                            for (let a = 0; a < all.length; a++) inspectObj(all[a]);
                                        }
                                    } catch (_) {}
                                }
                                inspectObj(v);
                            }
                            if (nativeWebpackWired && nativeMediaStoreWired && nativeGoLiveUnlocked) return true;
                            if (scannedThisTick >= 2400) break;
                        }
                        if (nativeWebpackWired && nativeMediaStoreWired) {
                            wpScanDoneAfterCore++;
                            if (wpScanDoneAfterCore >= 2) return true;
                        }
                        return nativeWebpackWired && nativeMediaStoreWired && nativeGoLiveUnlocked;
                    } catch (_) {
                        return false;
                    }
                }
                window.__landerEnsureWebpackHooks = tryNativeWebpackHooks;
                window.__landerFindVoiceReconnectTools = function () {
                    try {
                        if (window.__landerChannelActions && window.__landerSelectedChannelStore) return true;
                        tryNativeWebpackHooks();
                        if (window.__landerChannelActions && window.__landerSelectedChannelStore) return true;
                        if (cachedStoreRegistry && typeof cachedStoreRegistry.getAll === "function") {
                            try {
                                const all = cachedStoreRegistry.getAll();
                                if (Array.isArray(all)) {
                                    for (let i = 0; i < all.length; i++) {
                                        const st = all[i];
                                        if (st && typeof st.getVoiceChannelId === "function" && typeof st.getChannelId === "function") {
                                            window.__landerSelectedChannelStore = st;
                                            break;
                                        }
                                    }
                                }
                            } catch (_) {}
                        }
                        const cache = cachedWpRequire && cachedWpRequire.c;
                        if (!cache || typeof cache !== "object") return Boolean(window.__landerChannelActions);
                        const keys = Object.keys(cache);
                        for (let i = 0; i < keys.length; i++) {
                            const mod = cache[keys[i]];
                            const ex = mod && mod.exports;
                            if (!ex || (typeof ex !== "object" && typeof ex !== "function")) continue;
                            if (!window.__landerChannelActions && typeof ex.selectVoiceChannel === "function") {
                                window.__landerChannelActions = ex;
                            }
                            if (!window.__landerSelectedChannelStore && typeof ex.getVoiceChannelId === "function" && typeof ex.getChannelId === "function") {
                                window.__landerSelectedChannelStore = ex;
                            }
                            if (window.__landerChannelActions && window.__landerSelectedChannelStore) return true;
                            let exKeys = [];
                            try { exKeys = Object.getOwnPropertyNames(ex); } catch (_) {}
                            for (let j = 0; j < exKeys.length; j++) {
                                const k = exKeys[j];
                                if (k === "prototype" || k === "__esModule" || k === "length" || k === "name" || k === "caller" || k === "arguments") continue;
                                let v;
                                try { v = ex[k]; } catch (_) { continue; }
                                if (!v || (typeof v !== "object" && typeof v !== "function")) continue;
                                if (!window.__landerChannelActions && typeof v.selectVoiceChannel === "function") {
                                    window.__landerChannelActions = v;
                                }
                                if (!window.__landerSelectedChannelStore && typeof v.getVoiceChannelId === "function" && typeof v.getChannelId === "function") {
                                    window.__landerSelectedChannelStore = v;
                                }
                                if (window.__landerChannelActions && window.__landerSelectedChannelStore) return true;
                            }
                        }
                        return Boolean(window.__landerChannelActions || window.__landerSelectedChannelStore);
                    } catch (_) {
                        return false;
                    }
                };

                if (!tryNativeWebpackHooks()) {
                    let wpTries = 0;
                    const wpTimer = setInterval(() => {
                        wpTries++;
                        if (tryNativeWebpackHooks() || wpTries >= 24) {
                            clearInterval(wpTimer);
                        }
                    }, 3200);
                }

                // Preserve __landerIsLocalMic flag if Discord clones the audio track before createMediaStreamSource
                if (typeof MediaStreamTrack !== "undefined" && MediaStreamTrack.prototype && typeof MediaStreamTrack.prototype.clone === "function" && !MediaStreamTrack.prototype.__landerClonePatched) {
                    MediaStreamTrack.prototype.__landerClonePatched = true;
                    const origClone = MediaStreamTrack.prototype.clone;
                    MediaStreamTrack.prototype.clone = function () {
                        const cloned = origClone.apply(this, arguments);
                        try {
                            if (this && this.__landerIsLocalMic && cloned) {
                                cloned.__landerIsLocalMic = true;
                            }
                            if (this && this.__landerIsScreenShare && cloned) {
                                cloned.__landerIsScreenShare = true;
                            }
                        } catch (_) {}
                        return cloned;
                    };
                }
            } catch (_) {}

            // Anti-Jetsam WebContent RAM saver: frees stale resources & offscreen media without ever reloading
            // the page or disturbing active WebRTC streams/tracks!
            const landerTrackedStaleBlobUrls = new Set();
            window.__landerRegisterTrimBlobUrl = function (url) {
                if (typeof url === "string" && url.startsWith("blob:")) {
                    landerTrackedStaleBlobUrls.add(url);
                }
            };

            window.__landerTrimWebMemory = function () {
                try {
                    for (const ctx of Array.from(trackedAudioContexts)) {
                        if (!ctx || ctx.state === "closed") {
                            trackedAudioContexts.delete(ctx);
                        }
                    }
                    if (window.__landerAllPCs && typeof window.__landerAllPCs.forEach === "function") {
                        for (const pc of Array.from(window.__landerAllPCs)) {
                            if (!pc || pc.connectionState === "closed" || pc.signalingState === "closed") {
                                window.__landerAllPCs.delete(pc);
                            }
                        }
                    }
                    if (window.__landerHookBridge && typeof window.__landerHookBridge.relieveMemory === "function") {
                        window.__landerHookBridge.relieveMemory();
                    }
                    // Revoke registered stale blob URLs no longer referenced by live media elements
                    if (landerTrackedStaleBlobUrls.size > 0) {
                        const activeSrcs = new Set();
                        document.querySelectorAll("audio[src^='blob:'], video[src^='blob:'], img[src^='blob:']").forEach((el) => {
                            if (el.src) activeSrcs.add(el.src);
                        });
                        for (const url of Array.from(landerTrackedStaleBlobUrls)) {
                            if (!activeSrcs.has(url)) {
                                try { URL.revokeObjectURL(url); } catch (_) {}
                                landerTrackedStaleBlobUrls.delete(url);
                            }
                        }
                    }
                    if (typeof trackedRemoteAudioEls !== "undefined" && trackedRemoteAudioEls.size > 0) {
                        for (const el of Array.from(trackedRemoteAudioEls)) {
                            const st = el && el.srcObject;
                            const tracks = st && typeof st.getAudioTracks === "function" ? st.getAudioTracks() : [];
                            const alive = tracks.some((t) => t && t.readyState !== "ended");
                            if (!el || !st || !alive) {
                                trackedRemoteAudioEls.delete(el);
                                teardownBoostForAudioEl(el);
                            }
                        }
                    }
                    // Pause detached, ended, or excess autoplaying chat GIF <video> elements WITHOUT calling getBoundingClientRect()
                    // (zero forced synchronous layout reflows; caps iOS VideoToolbox decoders while in VC!)
                    const inVcNow = Boolean(window.__landerInVCFlag || window.__landerLowMemFlag);
                    const videos = document.querySelectorAll("video");
                    let liveChatGifVideos = 0;
                    for (let i = 0; i < videos.length; i++) {
                        const v = videos[i];
                        if (!v || v.srcObject) continue;
                        const isChatGifLoop = Boolean(v.muted && !v.controls && (v.autoplay || v.loop));
                        if (!v.isConnected || v.ended) {
                            if (!v.paused) {
                                try { v.pause(); } catch (_) {}
                            }
                            if (v.readyState > 0) {
                                try { v.preload = "none"; } catch (_) {}
                            }
                        } else if (inVcNow && isChatGifLoop) {
                            if (!v.paused) {
                                liveChatGifVideos++;
                                if (liveChatGifVideos > 1) {
                                    try { v.pause(); } catch (_) {}
                                    try { v.preload = "none"; } catch (_) {}
                                }
                            } else if (v.readyState > 0 && v.preload !== "none") {
                                try { v.preload = "none"; } catch (_) {}
                            }
                        } else if (v.paused && v.readyState > 0 && v.preload !== "none") {
                            try { v.preload = "none"; } catch (_) {}
                        }
                    }
                } catch (_) {}
            };
            window.__landerRelieveMemory = window.__landerTrimWebMemory;

            // v10.15 ZERO-REFLOW ANTI-JETSAM TRIMMER (EVERY 45s — ZERO DOM REFLOW, ZERO CACHE THRASH):
            try {
                if (!window.__landerPeriodicTrimTimer) {
                    window.__landerPeriodicTrimTimer = setInterval(() => {
                        if (!document.hidden && !window.__landerDualDCBg && typeof window.__landerTrimWebMemory === "function") {
                            window.__landerTrimWebMemory();
                        }
                    }, 45000);
                }
            } catch (_) {}

            // v11.2 PRO — ZERO-CHOP 1:1 NATIVE VC LISTENING (EXACT MULTI BALANCE, ZERO PUMPING):
            // - At <= 103% remote boost (default 100%): ALL remote VC <audio> elements play 100% natively in WebKit/CoreAudio
            //   (NEVER hijacked or muted when Autoescucha is ON -> zero WebAudio render-thread starvation, zero 20:1 compressor
            //   pumping/chopping when 2+ people saturate, and exact 1:1 CoreAudio summing identical to a multi in the VC!).
            // - Only when the user explicitly raises Remote Voice Boost > 103% do we route up to 4 live remote streams through
            //   ONE lightweight shared GainNode -> transparent soft-ceiling (oversample='none', NO 20:1 compressor!).
            let remoteVoiceBoostPct = (typeof window.__landerRemoteVoiceBoostPct === "number" && Number.isFinite(window.__landerRemoteVoiceBoostPct))
                ? Math.max(50.0, Math.min(300.0, window.__landerRemoteVoiceBoostPct))
                : 100.0;
            window.__landerRemoteVoiceBoostPct = remoteVoiceBoostPct;
            const trackedRemoteAudioEls = new Set();
            let sharedMasterListenBus = null;
            let selfMonitorSharedActive = false;
            window.__landerRemoteRoutedToMasterBus = true;

            function makeTransparentCeilingCurve(len, kneeStart, ceilMax) {
                const n = len || 4096;
                const k = (typeof kneeStart === "number") ? kneeStart : 0.92;
                const c = (typeof ceilMax === "number") ? ceilMax : 0.992;
                const head = Math.max(0.005, c - k);
                const curve = new Float32Array(n);
                for (let i = 0; i < n; i++) {
                    const x = (i * 2) / (n - 1) - 1;
                    const ax = Math.abs(x);
                    if (ax <= k) {
                        curve[i] = x;
                    } else {
                        const over = (ax - k) / head;
                        const y = k + head * Math.tanh(over);
                        curve[i] = x < 0 ? -Math.min(c, y) : Math.min(c, y);
                    }
                }
                return curve;
            }

            function computeRemoteBusGain(scalar) {
                if (window.__yexSelfDeaf) return 0.0;
                return Math.max(0.0, Math.min(3.0, Number.isFinite(scalar) ? scalar : (remoteVoiceBoostPct / 100.0)));
            }

            function getOrCreateMasterListenBus(ctx, scalar) {
                const targetRemoteGain = computeRemoteBusGain(
                    typeof scalar === "number" ? scalar : (remoteVoiceBoostPct / 100.0)
                );
                if (sharedMasterListenBus && sharedMasterListenBus.ctx === ctx && ctx.state !== "closed") {
                    try {
                        sharedMasterListenBus.remoteGain.gain.setTargetAtTime(targetRemoteGain, ctx.currentTime || 0, 0.012);
                    } catch (_) {
                        try { sharedMasterListenBus.remoteGain.gain.value = targetRemoteGain; } catch (__) {}
                    }
                    return sharedMasterListenBus;
                }
                if (sharedMasterListenBus) {
                    try { sharedMasterListenBus.remoteGain.disconnect(); } catch (_) {}
                    try { sharedMasterListenBus.sum.disconnect(); } catch (_) {}
                    try { sharedMasterListenBus.dcBlock.disconnect(); } catch (_) {}
                    try { sharedMasterListenBus.ceil.disconnect(); } catch (_) {}
                    sharedMasterListenBus = null;
                }
                const st2 = (node) => {
                    try {
                        node.channelCount = 2;
                        node.channelCountMode = "explicit";
                        node.channelInterpretation = "speakers";
                    } catch (_) {}
                    return node;
                };
                const remoteGain = st2(ctx.createGain());
                remoteGain.gain.value = targetRemoteGain;
                const sum = st2(ctx.createGain());
                sum.gain.value = 1.0;
                const dcBlock = st2(ctx.createBiquadFilter());
                dcBlock.type = "highpass";
                dcBlock.frequency.value = 20;
                dcBlock.Q.value = 0.707;
                const ceil = st2(ctx.createWaveShaper());
                try {
                    ceil.curve = makeTransparentCeilingCurve(4096, 0.92, 0.992);
                    ceil.oversample = "none";
                } catch (_) {}

                remoteGain.connect(sum);
                sum.connect(dcBlock);
                dcBlock.connect(ceil);
                ceil.connect(ctx.destination);

                sharedMasterListenBus = {
                    ctx,
                    gain: remoteGain,
                    remoteGain,
                    sum,
                    dcBlock,
                    ceil
                };
                return sharedMasterListenBus;
            }

            window.__landerGetMasterListenBus = function (ctx) {
                const targetCtx = ctx || getOrCreateSharedAudioContext();
                if (!targetCtx || targetCtx.state === "closed") return null;
                return getOrCreateMasterListenBus(targetCtx, remoteVoiceBoostPct / 100.0);
            };

            window.__landerSyncMasterBusDeaf = function () {
                if (!sharedMasterListenBus || !sharedMasterListenBus.ctx || sharedMasterListenBus.ctx.state === "closed") return;
                const target = computeRemoteBusGain(remoteVoiceBoostPct / 100.0);
                try {
                    sharedMasterListenBus.remoteGain.gain.setTargetAtTime(target, sharedMasterListenBus.ctx.currentTime || 0, 0.010);
                } catch (_) {
                    try { sharedMasterListenBus.remoteGain.gain.value = target; } catch (__) {}
                }
            };

            const MAX_WEBAUDIO_REMOTE_BOOST_STREAMS = 4;
            const origMediaVolDesc = (typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype)
                ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "volume")
                : null;

            function readRealElementVolume(el) {
                if (!el) return 1.0;
                if (typeof el.__landerDiscordVol === "number" && Number.isFinite(el.__landerDiscordVol)) {
                    return Math.max(0.0, Math.min(1.0, el.__landerDiscordVol));
                }
                try {
                    const raw = origMediaVolDesc && origMediaVolDesc.get ? origMediaVolDesc.get.call(el) : el.volume;
                    if (typeof raw === "number" && Number.isFinite(raw)) {
                        return Math.max(0.0, Math.min(1.0, raw));
                    }
                } catch (_) {}
                return 1.0;
            }

            function writeNativeElementVolume(el, vol) {
                if (!el) return;
                const clamped = Math.max(0.0, Math.min(1.0, Number.isFinite(vol) ? vol : 1.0));
                try {
                    el.__landerSettingInternalVol = true;
                    if (origMediaVolDesc && origMediaVolDesc.set) {
                        origMediaVolDesc.set.call(el, clamped);
                    } else {
                        el.volume = clamped;
                    }
                } catch (_) {} finally {
                    el.__landerSettingInternalVol = false;
                }
            }

            function teardownBoostForAudioEl(el) {
                const st = el && el.__landerBoostState;
                if (st) {
                    el.__landerBoostState = null;
                    try { if (st.src) st.src.disconnect(); } catch (_) {}
                    try { if (st.perElGain) st.perElGain.disconnect(); } catch (_) {}
                }
                try {
                    if (el && el.__landerMutedByBooster) {
                        el.__landerMutedByBooster = false;
                        el.muted = false;
                    }
                } catch (_) {}
            }

            function countLiveTrackedRemoteAudioEls() {
                let count = 0;
                for (const el of Array.from(trackedRemoteAudioEls)) {
                    const st = el && el.srcObject;
                    const tracks = st && typeof st.getAudioTracks === "function" ? st.getAudioTracks() : [];
                    if (!el || !st || !tracks.some((t) => t && t.readyState !== "ended")) {
                        trackedRemoteAudioEls.delete(el);
                        teardownBoostForAudioEl(el);
                        continue;
                    }
                    count++;
                }
                return count;
            }

            function bypassAllRemoteWebAudioBoost() {
                const scalar = Math.max(0.5, Math.min(1.0, remoteVoiceBoostPct / 100.0));
                for (const el of Array.from(trackedRemoteAudioEls)) {
                    teardownBoostForAudioEl(el);
                    try {
                        if (el && !el.__yexOwn && !el.__landerBoostAnchor) {
                            const baseVol = readRealElementVolume(el);
                            writeNativeElementVolume(el, baseVol * scalar);
                            if (window.__landerDualDCRemoteMuted) {
                                el.__landerMutedByDualDC = true;
                                el.muted = true;
                            } else if (el.__landerMutedByDualDC) {
                                el.__landerMutedByDualDC = false;
                                el.muted = false;
                            }
                        }
                    } catch (_) {}
                }
                window.__landerRemoteRoutedToMasterBus = true;
            }

            function healRemoteAudioElements() {
                const liveCount = countLiveTrackedRemoteAudioEls();
                const scalar = Math.max(0.5, Math.min(3.0, remoteVoiceBoostPct / 100.0));
                const needRemoteBoost = (scalar > 1.03);
                const crowdedVC = liveCount > MAX_WEBAUDIO_REMOTE_BOOST_STREAMS;
                const sharedCtx = window.__landerSharedAudioCtx || window.__landerPreUnlockedCtx || sharedX10Ctx || nativeMicCtx;
                const webAudioHealthy = Boolean(sharedCtx && sharedCtx.state === "running");

                if (!needRemoteBoost || crowdedVC || !webAudioHealthy) {
                    bypassAllRemoteWebAudioBoost();
                } else {
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        syncRemoteAudioElement(el);
                    }
                }

                for (const el of Array.from(trackedRemoteAudioEls)) {
                    try {
                        if (!el || el.__yexOwn || el.__landerBoostAnchor) continue;
                        if (window.__landerDualDCRemoteMuted) {
                            el.__landerMutedByDualDC = true;
                            if (!el.muted) el.muted = true;
                            continue;
                        } else if (el.__landerMutedByDualDC) {
                            el.__landerMutedByDualDC = false;
                            if (!el.__landerBoostState) el.muted = false;
                        }
                        if (!el.__landerBoostState && el.__landerMutedByBooster) {
                            el.__landerMutedByBooster = false;
                            el.muted = false;
                        }
                        if (!el.__landerBoostState && el.paused && el.readyState >= 2 && !window.__yexSelfDeaf) {
                            const playRes = el.play();
                            if (playRes && typeof playRes.catch === "function") {
                                playRes.catch(() => {});
                            }
                        }
                    } catch (_) {}
                }
            }

            function syncRemoteAudioElement(el) {
                if (!el) return;
                const stream = el.srcObject;
                if (!stream || stream.__landerIsLocalMic || el.__yexOwn || el.__landerBoostAnchor) {
                    teardownBoostForAudioEl(el);
                    return;
                }
                const tracks = typeof stream.getAudioTracks === "function" ? stream.getAudioTracks() : [];
                if (!tracks || tracks.length === 0 || tracks.some((t) => t && t.__landerIsLocalMic)) {
                    teardownBoostForAudioEl(el);
                    return;
                }
                if (window.__landerDualDCRemoteMuted) {
                    teardownBoostForAudioEl(el);
                    el.__landerMutedByDualDC = true;
                    el.muted = true;
                    window.__landerRemoteRoutedToMasterBus = true;
                    return;
                } else if (el.__landerMutedByDualDC) {
                    el.__landerMutedByDualDC = false;
                    el.muted = false;
                }
                const outVolNorm = (typeof window.__landerDiscordOutputVol === "number" && Number.isFinite(window.__landerDiscordOutputVol))
                    ? Math.max(0.0, Math.min(2.0, window.__landerDiscordOutputVol))
                    : 1.0;
                const scalar = Math.max(0.0, Math.min(3.0, (remoteVoiceBoostPct / 100.0) * outVolNorm));
                if (scalar <= 0.005) {
                    teardownBoostForAudioEl(el);
                    el.__landerMutedByOutVol = true;
                    el.muted = true;
                    window.__landerRemoteRoutedToMasterBus = true;
                    return;
                } else if (el.__landerMutedByOutVol) {
                    el.__landerMutedByOutVol = false;
                    el.muted = false;
                }
                const liveCount = countLiveTrackedRemoteAudioEls();
                // On iOS WebKit, HTMLMediaElement.volume is hardware read-only (always 1.0), so engage our
                // lightweight shared GainNode whenever Output Volume/Boost != 100% (< 0.98 or > 1.03)!
                const needRemoteBoost = (scalar < 0.98 || scalar > 1.03);

                if (!needRemoteBoost || liveCount > MAX_WEBAUDIO_REMOTE_BOOST_STREAMS) {
                    if (liveCount > MAX_WEBAUDIO_REMOTE_BOOST_STREAMS) {
                        bypassAllRemoteWebAudioBoost();
                    } else {
                        teardownBoostForAudioEl(el);
                        const baseVol = readRealElementVolume(el);
                        writeNativeElementVolume(el, baseVol * Math.max(0.0, Math.min(1.0, scalar)));
                        window.__landerRemoteRoutedToMasterBus = true;
                    }
                    return;
                }

                const ctx = getOrCreateSharedAudioContext();
                if (!ctx || ctx.state !== "running") {
                    if (ctx && ctx.state !== "closed") {
                        try { ctx.resume().catch(() => {}); } catch (_) {}
                    }
                    teardownBoostForAudioEl(el);
                    const baseVol = readRealElementVolume(el);
                    writeNativeElementVolume(el, baseVol * Math.max(0.0, Math.min(1.0, scalar)));
                    window.__landerRemoteRoutedToMasterBus = true;
                    return;
                }

                const elVol = readRealElementVolume(el);
                if (!el.__landerBoostState || el.__landerBoostState.stream !== stream || el.__landerBoostState.ctx !== ctx) {
                    teardownBoostForAudioEl(el);
                    try {
                        const bus = getOrCreateMasterListenBus(ctx, scalar);
                        const src = ctx.createMediaStreamSource(stream);
                        const perElGain = ctx.createGain();
                        perElGain.gain.value = elVol;
                        src.connect(perElGain);
                        perElGain.connect(bus.remoteGain);
                        el.__landerMutedByBooster = true;
                        el.muted = true;
                        el.__landerBoostState = { ctx, stream, src, perElGain };
                        window.__landerRemoteRoutedToMasterBus = true;
                    } catch (_) {
                        teardownBoostForAudioEl(el);
                        window.__landerRemoteRoutedToMasterBus = true;
                    }
                } else {
                    const st = el.__landerBoostState;
                    try {
                        if (st.ctx) {
                            getOrCreateMasterListenBus(st.ctx, scalar);
                        }
                        if (st.perElGain && st.perElGain.gain) {
                            st.perElGain.gain.setTargetAtTime(elVol, (st.ctx && st.ctx.currentTime) || 0, 0.010);
                        }
                        if (!el.muted) {
                            el.__landerMutedByBooster = true;
                            el.muted = true;
                        }
                        window.__landerRemoteRoutedToMasterBus = true;
                    } catch (_) {}
                }
            }

            // Mirror Discord per-user <audio>.volume changes into perElGain when Remote Boost > 103% is active
            try {
                if (origMediaVolDesc && origMediaVolDesc.set && origMediaVolDesc.get && !HTMLMediaElement.prototype.__landerVolHooked) {
                    HTMLMediaElement.prototype.__landerVolHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "volume", {
                        configurable: true,
                        get() {
                            return origMediaVolDesc.get.call(this);
                        },
                        set(val) {
                            const num = Number(val);
                            const clamped = Number.isFinite(num) ? Math.max(0.0, Math.min(1.0, num)) : 1.0;
                            if (!this.__landerSettingInternalVol) {
                                this.__landerDiscordVol = clamped;
                                const st = this.__landerBoostState;
                                if (st && st.perElGain && st.perElGain.gain) {
                                    try {
                                        st.perElGain.gain.setTargetAtTime(clamped, (st.ctx && st.ctx.currentTime) || 0, 0.010);
                                    } catch (_) {
                                        try { st.perElGain.gain.value = clamped; } catch (__) {}
                                    }
                                }
                            }
                            return origMediaVolDesc.set.call(this, clamped);
                        }
                    });
                }
            } catch (_) {}

            try {
                const srcObjDesc = typeof HTMLMediaElement !== "undefined" && HTMLMediaElement.prototype
                    ? Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype, "srcObject")
                    : null;
                if (srcObjDesc && srcObjDesc.set && srcObjDesc.get && !HTMLMediaElement.prototype.__landerSrcObjHooked) {
                    HTMLMediaElement.prototype.__landerSrcObjHooked = true;
                    Object.defineProperty(HTMLMediaElement.prototype, "srcObject", {
                        configurable: true,
                        get() {
                            return srcObjDesc.get.call(this);
                        },
                        set(val) {
                            srcObjDesc.set.call(this, val);
                            try {
                                if (this && this.tagName === "AUDIO" && !this.__yexOwn && !this.__landerBoostAnchor) {
                                    if (val && typeof val.getAudioTracks === "function" && !val.__landerIsLocalMic) {
                                        if (typeof this.__landerDiscordVol !== "number") {
                                            this.__landerDiscordVol = readRealElementVolume(this);
                                        }
                                        trackedRemoteAudioEls.add(this);
                                        const selfEl = this;
                                        const aTracks = val.getAudioTracks();
                                        for (let i = 0; i < aTracks.length; i++) {
                                            const tk = aTracks[i];
                                            if (tk && !tk.__landerEndBound) {
                                                tk.__landerEndBound = true;
                                                tk.addEventListener("ended", () => {
                                                    try {
                                                        const cur = selfEl.srcObject;
                                                        const curTracks = cur && typeof cur.getAudioTracks === "function" ? cur.getAudioTracks() : [];
                                                        if (!cur || !curTracks.some((t) => t && t.readyState !== "ended")) {
                                                            trackedRemoteAudioEls.delete(selfEl);
                                                            teardownBoostForAudioEl(selfEl);
                                                        }
                                                    } catch (_) {}
                                                }, { once: true });
                                            }
                                        }
                                        syncRemoteAudioElement(this);
                                    } else {
                                        trackedRemoteAudioEls.delete(this);
                                        teardownBoostForAudioEl(this);
                                    }
                                }
                            } catch (_) {}
                        }
                    });
                }
            } catch (_) {}

            window.__landerSetSelfMonitorActive = function (active) {
                selfMonitorSharedActive = Boolean(active);
                // Keep remote <audio> elements 100% pure native when boost <= 103% (zero chopping!)
                if (remoteVoiceBoostPct <= 103.0) {
                    bypassAllRemoteWebAudioBoost();
                }
            };

            window.__landerSyncWebKitOutputVol = function () {
                try {
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        if (el) syncRemoteAudioElement(el);
                    }
                } catch (_) {}
            };

            window.__landerSetRemoteVoiceBoost = function (percent) {
                const clamped = Number.isFinite(Number(percent)) ? Math.max(50.0, Math.min(300.0, Number(percent))) : 100.0;
                remoteVoiceBoostPct = clamped;
                window.__landerRemoteVoiceBoostPct = clamped;
                const liveCount = countLiveTrackedRemoteAudioEls();
                if (clamped <= 103.0 || liveCount > MAX_WEBAUDIO_REMOTE_BOOST_STREAMS) {
                    bypassAllRemoteWebAudioBoost();
                } else {
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        syncRemoteAudioElement(el);
                    }
                }
                if (window.__landerHookBridge && typeof window.__landerHookBridge.syncTxGate === "function") {
                    try { window.__landerHookBridge.syncTxGate(); } catch (_) {}
                }
            };
            window.__landerSetDualDCRemoteMuted = function (muted) {
                const m = Boolean(muted);
                window.__landerDualDCRemoteMuted = m;
                if (m) {
                    bypassAllRemoteWebAudioBoost();
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        try {
                            if (!el || el.__yexOwn || el.__landerBoostAnchor || el.__landerSelfMonEl) continue;
                            el.__landerMutedByDualDC = true;
                            el.muted = true;
                        } catch (_) {}
                    }
                } else {
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        try {
                            if (!el || el.__yexOwn || el.__landerBoostAnchor || el.__landerSelfMonEl) continue;
                            if (el.__landerMutedByDualDC) {
                                el.__landerMutedByDualDC = false;
                                el.muted = false;
                            }
                        } catch (_) {}
                    }
                    healRemoteAudioElements();
                }
                return m;
            };

            function applyX10ToPipeline(pipe) {
                if (!pipe || pipe.closed) return;
                try {
                    const cfg = VOICE_X10_CONFIG;
                    const activeGain = cfg.enabled ? Math.max(1.0, Math.min(10.0, Number(cfg.gain) || 1.0)) : 1.0;
                    const now = pipe.ctx.currentTime || 0;
                    const stage1 = Math.sqrt(activeGain);
                    const stage2 = stage1;
                    pipe.gain1.gain.setValueAtTime(stage1, now);
                    pipe.gain2.gain.setValueAtTime(stage2, now);
                    pipe.shaper.curve = (cfg.enabled && Boolean(cfg.overdrive) && activeGain > 1.05)
                        ? makeX10ShaperCurve(true, activeGain)
                        : null;
                    if (pipe.discordVolGain) {
                        pipe.discordVolGain.gain.setTargetAtTime(scalarToProgressiveGain(currentDiscordInputVol), now, 0.012);
                    }
                    if (pipe.ctx.state !== "running" && pipe.ctx.state !== "closed" && typeof pipe.ctx.resume === "function") {
                        pipe.ctx.resume().catch(() => {});
                    }
                } catch (_) {}
            }

            window.__landerUpdateVoiceX10 = function (nextCfg) {
                if (nextCfg && typeof nextCfg === "object") {
                    const prevNativeUdp = Boolean(VOICE_X10_CONFIG && VOICE_X10_CONFIG.nativeUdpEnabled);
                    VOICE_X10_CONFIG = Object.assign({}, VOICE_X10_CONFIG, nextCfg);
                    window.__landerVoiceX10Config = VOICE_X10_CONFIG;
                    if (typeof nextCfg.nativeUdpEnabled === "boolean" && nextCfg.nativeUdpEnabled !== prevNativeUdp) {
                        if (typeof window.__landerSetNativeVoiceEnabled === "function") {
                            try { window.__landerSetNativeVoiceEnabled(nextCfg.nativeUdpEnabled, true); } catch (_) {}
                        }
                    }
                    for (const pipe of Array.from(activeX10Pipelines)) {
                        applyX10ToPipeline(pipe);
                    }
                    try {
                        if (typeof window.__landerRefreshNativeTxTap === "function") { try { window.__landerRefreshNativeTxTap(); } catch (_) {} }
                        if (window.__landerHookBridge && typeof window.__landerHookBridge.syncX10 === "function") {
                            window.__landerHookBridge.syncX10(VOICE_X10_CONFIG);
                        }
                    } catch (_) {}
                }
            };

            function getSharedX10Context() {
                const ctx = getOrCreateSharedAudioContext();
                if (!ctx) return null;
                ctx.__landerX10Ctx = true;
                if (ctx.state !== "running" && typeof ctx.resume === "function") {
                    ctx.resume().catch(() => {});
                }
                return ctx;
            }

            function processStreamWithVoiceX10(rawStream) {
                if (!rawStream) {
                    return rawStream;
                }
                if (window.__landerHookActive) {
                    return rawStream;
                }
                const x10BoostActive = Boolean(
                    VOICE_X10_CONFIG &&
                    VOICE_X10_CONFIG.enabled &&
                    (Number(VOICE_X10_CONFIG.gain || 1.0) > 1.05 || VOICE_X10_CONFIG.overdrive)
                );
                const rawNeedsVolGain = !rawStream.__landerIsNativeMicStream && Math.abs(currentDiscordInputVol - 1.0) > 0.03;
                if (!x10BoostActive && !rawNeedsVolGain) {
                    return rawStream;
                }
                const rawAudioTracks = typeof rawStream.getAudioTracks === "function" ? rawStream.getAudioTracks() : [];
                if (!rawAudioTracks || rawAudioTracks.length === 0) {
                    return rawStream;
                }

                try {
                    const ctx = getSharedX10Context();
                    if (!ctx) return rawStream;

                    const source = (rawStream.__landerIsNativeMicStream && typeof window.__landerCreateNativeMicNode === "function")
                        ? window.__landerCreateNativeMicNode(ctx)
                        : ctx.createMediaStreamSource(rawStream);
                    const gain1 = ctx.createGain();
                    const shaper = ctx.createWaveShaper();
                    shaper.oversample = "none";
                    const gain2 = ctx.createGain();
                    const discordVolGain = ctx.createGain();
                    discordVolGain.gain.value = scalarToProgressiveGain(currentDiscordInputVol);
                    const dest = ctx.createMediaStreamDestination();
                    dest.__landerX10TxDest = true;
                    const wantStereo = Boolean(VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled && VOICE_X10_CONFIG.stereo);
                    dest.channelCount = wantStereo ? 2 : 1;

                    source.connect(gain1);
                    gain1.connect(shaper);
                    shaper.connect(gain2);
                    gain2.connect(discordVolGain);

                    let merger = null;
                    if (wantStereo && typeof ctx.createChannelMerger === "function") {
                        merger = ctx.createChannelMerger(2);
                        discordVolGain.connect(merger, 0, 0);
                        discordVolGain.connect(merger, 0, 1);
                        merger.connect(dest);
                    } else {
                        discordVolGain.connect(dest);
                    }

                    const pipe = { ctx, source, gain1, shaper, gain2, discordVolGain, merger, dest, closed: false };
                    applyX10ToPipeline(pipe);
                    activeX10Pipelines.add(pipe);

                    const outTrack = dest.stream.getAudioTracks()[0];
                    if (!outTrack) {
                        pipe.closed = true;
                        activeX10Pipelines.delete(pipe);
                        return rawStream;
                    }

                    const rawTrack = rawAudioTracks[0];
                    spoofAudioTrack(outTrack, true);

                    const teardown = () => {
                        if (pipe.closed) return;
                        pipe.closed = true;
                        activeX10Pipelines.delete(pipe);
                        try { source.disconnect(); } catch (_) {}
                        try { gain1.disconnect(); } catch (_) {}
                        try { shaper.disconnect(); } catch (_) {}
                        try { gain2.disconnect(); } catch (_) {}
                        try { discordVolGain.disconnect(); } catch (_) {}
                        try { if (merger) merger.disconnect(); } catch (_) {}
                        try { rawTrack.stop(); } catch (_) {}
                    };

                    const enabledDesc = Object.getOwnPropertyDescriptor(MediaStreamTrack.prototype, "enabled");
                    if (enabledDesc && enabledDesc.get && enabledDesc.set) {
                        try {
                            Object.defineProperty(outTrack, "enabled", {
                                configurable: true,
                                get() {
                                    return enabledDesc.get.call(outTrack);
                                },
                                set(val) {
                                    enabledDesc.set.call(outTrack, Boolean(val));
                                    try { rawTrack.enabled = Boolean(val); } catch (_) {}
                                }
                            });
                        } catch (_) {}
                    }

                    const origOutStop = outTrack.stop.bind(outTrack);
                    outTrack.stop = function () {
                        try {
                            return origOutStop();
                        } finally {
                            teardown();
                        }
                    };
                    try {
                        outTrack.addEventListener("ended", teardown, { once: true });
                        rawTrack.addEventListener("ended", teardown, { once: true });
                    } catch (_) {}

                    const combinedTracks = [outTrack];
                    const rawVideoTracks = typeof rawStream.getVideoTracks === "function" ? rawStream.getVideoTracks() : [];
                    for (const vt of rawVideoTracks) {
                        combinedTracks.push(vt);
                    }
                    return new MediaStream(combinedTracks);
                } catch (_) {
                    return rawStream;
                }
            }

            // Opus Stereo + 510kbps High-Bitrate SDP patcher matching PC discord_voice x10b
            function mungeOpusStereoSDP(sdp) {
                if (typeof sdp !== "string" || !sdp) {
                    return sdp;
                }
                const sep = sdp.indexOf("\r\n") !== -1 ? "\r\n" : "\n";
                const lines = sdp.split(sep);
                const opusPayloads = [];
                for (let i = 0; i < lines.length; i++) {
                    const m = lines[i].match(/^a=rtpmap:(\d+)\s+opus\/48000(?:\/[12])?(?:\s|$)/i);
                    if (m && opusPayloads.indexOf(m[1]) === -1) {
                        opusPayloads.push(m[1]);
                    }
                }

                // v12.31 ZERO-DROPOUT SAFARI SDP:
                // In default Safari Real WebRTC mode (Shakaz UDP OFF & Gain <= 1x & Overdrive OFF),
                // NEVER force 510 kbps CBR / DTX-OFF / strip b=AS: caps (which chokes mobile Wi-Fi/LTE uplink
                // and causes voice cutouts!). Preserve Discord's native Safari Opus negotiation + FEC!
                const wantHighBitrateShakaz = Boolean(
                    window.__landerNativeVoiceEnabled === true ||
                    window.__landerHookDspEngaged === true ||
                    (VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled && (VOICE_X10_CONFIG.overdrive || Number(VOICE_X10_CONFIG.gain || 1.0) > 1.05))
                );
                // v12.36.2 TRUE 1:1 SAFARI SDP: In clean mode (no Shakaz / no Hook FX / no x10 overdrive),
                // NEVER munge SDP or force usedtx=0! Return Discord's native Safari Opus negotiation untouched!
                if (!wantHighBitrateShakaz) {
                    return sdp;
                }
                const bitrateKbps = Math.max(64, Math.min(510, Math.round(Number(VOICE_X10_CONFIG.bitrateKbps || 510))));
                const bitrateBps = bitrateKbps * 1000;
                const wantStereo = VOICE_X10_CONFIG.stereo !== false;
                const desiredParams = {
                    "useinbandfec": "1",
                    "usedtx": "0",
                    "cbr": "1",
                    "stereo": wantStereo ? "1" : "0",
                    "sprop-stereo": wantStereo ? "1" : "0",
                    "maxaveragebitrate": String(bitrateBps),
                    "maxplaybackrate": "48000"
                };

                for (const opusPayload of opusPayloads) {
                    let foundFmtp = false;
                    const fmtpPrefix = "a=fmtp:" + opusPayload + " ";
                    for (let i = 0; i < lines.length; i++) {
                        if (lines[i].startsWith(fmtpPrefix)) {
                            foundFmtp = true;
                            const existing = lines[i].slice(fmtpPrefix.length).split(";").filter(Boolean);
                            const map = {};
                            for (const kv of existing) {
                                const idx = kv.indexOf("=");
                                if (idx > 0) {
                                    map[kv.slice(0, idx).trim()] = kv.slice(idx + 1).trim();
                                }
                            }
                            if (wantHighBitrateShakaz) {
                                delete map["minptime"];
                            }
                            Object.assign(map, desiredParams);
                            lines[i] = fmtpPrefix + Object.entries(map).map(([k, v]) => k + "=" + v).join(";");
                            break;
                        }
                    }
                    if (!foundFmtp) {
                        const rtpmapIdx = lines.findIndex((l) => l.startsWith("a=rtpmap:" + opusPayload + " "));
                        if (rtpmapIdx !== -1) {
                            lines.splice(
                                rtpmapIdx + 1,
                                0,
                                fmtpPrefix + Object.entries(desiredParams).map(([k, v]) => k + "=" + v).join(";")
                            );
                        }
                    }
                }

                // Strip audio-section b=AS:/b=TIAS: uplink caps ONLY when Shakaz 510k high-bitrate mode is explicitly active
                if (wantHighBitrateShakaz) {
                    const outLines = [];
                    let inAudio = false;
                    for (let i = 0; i < lines.length; i++) {
                        const ln = lines[i];
                        if (ln.startsWith("m=")) {
                            inAudio = ln.startsWith("m=audio ");
                            outLines.push(ln);
                            continue;
                        }
                        if (inAudio && /^b=(?:AS|TIAS):/i.test(ln)) {
                            continue;
                        }
                        outLines.push(ln);
                    }
                    return outLines.join(sep);
                }

                return lines.join(sep);
            }

            if (!window.__landerAllPCs) {
                window.__landerAllPCs = new Set();
            }

            // v10.21 VC-SWITCH CLEANUP: Immediately release dead PCs & detached remote <audio> decoders
            // when jumping rapidly between multiple Voice Channels so WebKit audio/WASM RAM never piles up.
            window.__landerCleanupPreviousVC = function (newPc) {
                try {
                    if (window.__landerAllPCs && typeof window.__landerAllPCs.forEach === "function") {
                        for (const oldPc of Array.from(window.__landerAllPCs)) {
                            if (!oldPc || oldPc === newPc) continue;
                            const st = oldPc.connectionState;
                            const ist = oldPc.iceConnectionState;
                            if (st === "closed" || st === "failed" || st === "disconnected" || ist === "closed" || ist === "failed") {
                                window.__landerAllPCs.delete(oldPc);
                            }
                        }
                    }
                    for (const el of Array.from(trackedRemoteAudioEls)) {
                        if (!el) {
                            trackedRemoteAudioEls.delete(el);
                            continue;
                        }
                        const st = el.srcObject;
                        const tracks = st && typeof st.getAudioTracks === "function" ? st.getAudioTracks() : [];
                        const hasLive = tracks.some((t) => t && t.readyState === "live");
                        if (!hasLive || (!el.isConnected && el.paused)) {
                            trackedRemoteAudioEls.delete(el);
                            teardownBoostForAudioEl(el);
                            try {
                                el.pause();
                                el.srcObject = null;
                            } catch (_) {}
                        }
                    }
                } catch (_) {}
            };

            // v12.2 PRO SHAKAZ NATIVE VOICE v8 ENGINE BRIDGE (CLEAN-SLATE REBUILD):
            // 1) Completely bypasses WKWebView's closed ±1.0 (0.0 dBFS) WebRTC clamp via native Rust+Swift
            //    UDP (Apple Network.framework NWConnection IPv4/IPv6/NAT64) + AEAD + davey DAVE MLS E2EE +
            //    libopus 1.5.2 Float32 unclipped 510 kbps CBR Stereo Fullband (up to +30.1 dBFS).
            // 2) Captures the REAL unstripped RFC 4566 Offer SDP from RTCPeerConnection.setLocalDescription
            //    (NEVER passing Discord's stripped op:1 fragment to sinkPC!), builds a genuine local loopback
            //    Answer SDP + Discord's exact compact server op:4 SDP, and hands sinkPC's exact Answer SDP
            //    directly into voicePC.setRemoteDescription -> instant green "Voz conectada" (<30ms), ZERO "Reconectando"!
            // 3) Captures exact voice channel_id, self_mute, self_deaf directly via NativeWS.prototype.send.
            (function installShakazOpusInjector() {
                if (window.__landerShakazOpusInjector) return;
                var isActive = false;
                var framesPushed = 0;

                window.__landerAttachDirectShakazNow = function (_pc) {};
                window.__landerAttachShakazToPC = function (_pc) {};
                window.__landerSetShakazTxMode = function (_m) {
                    // v12.5: Shakaz Native Voice is ALWAYS ON like PC discord_voice.node (legacy "safe" calls cannot disable it!)
                    window.__landerNativeVoiceFallback = false;
                    window.__landerNativeVoiceFallbackAt = 0;
                    return "native-udp-v8";
                };
                window.__landerGetShakazEncodeBitrate = function () {
                    return Math.max(64000, Math.min(510000, Math.round(Number((VOICE_X10_CONFIG && VOICE_X10_CONFIG.bitrateKbps) || 510)) * 1000));
                };
                window.__landerSetShakazOpusActive = function (on) {
                    isActive = Boolean(on);
                };
                window.__landerSetShakazInjectorEnabled = function (_on) {
                    window.__landerNativeVoiceFallback = false;
                    window.__landerNativeVoiceFallbackAt = 0;
                    return true;
                };
                window.__landerPushShakazOpusPacket = function (u8) {
                    if (!isActive || !u8 || !u8.byteLength) return;
                    framesPushed++;
                };
                window.__landerGetShakazOpusState = function () {
                    var ns = window.__landerNativeVoiceStats || {};
                    var natReady = Boolean(ns.ready);
                    var natTx = Number(ns.txPackets || 0);
                    return {
                        supported: true,
                        mode: natReady ? "native-udp-v8" : "safe",
                        encodeBitrate: window.__landerGetShakazEncodeBitrate(),
                        enabled: true,
                        active: natReady || isActive,
                        nativeVoiceReady: natReady,
                        ports: natReady ? 1 : 0,
                        txPorts: natReady ? 1 : 0,
                        daveWorkersWrapped: 0,
                        attachedSenders: natReady ? 1 : 0,
                        framesPushed: natReady ? natTx : framesPushed,
                        packetsReplaced: natReady ? natTx : 0,
                        packetsPassed: 0,
                        packetsDroppedMtu: 0,
                        lastLen: natReady ? 1275 : 0,
                        lastToc: natReady ? 0xFC : -1,
                        origLen: 0,
                        origToc: -1,
                        lastErr: String(ns.fallbackReason || ns.lastError || ""),
                        fallbackDisabled: Boolean(window.__landerNativeVoiceFallback),
                        daveSafePassthrough: !natReady
                    };
                };
                window.__landerShakazOpusInjector = true;
            })();

            (function installNativeVoiceBypass() {
                if (window.__landerNativeVoiceInstalled) return;
                window.__landerNativeVoiceInstalled = true;
                // v12.31 SAFARI-REAL WEBRTC DEFAULT + ON-DEMAND SHAKAZ UDP TOGGLE:
                // Default OFF (false) so normal calls use 100% real Discord WebRTC (real Krisp, real Echo Cancellation,
                // real Input Sensitivity, 100% Safari-identical voice on speaker & headphones).
                // User can switch live to SHAKAZ UDP (>0 dBFS) in one tap from Hook HUD or Control Center!
                // v12.39 SINGLE UNIFIED UNLIMITED MODE: Always ON (>0 dBFS Float32 510k + DAVE),
                // tapping post-Discord-processing (Krisp/NS/Sensitivity/InputVol) + Hook!
                var STORAGE_KEY = "lander_native_voice_v1";
                window.__landerNativeVoiceEnabled = true;
                try { localStorage.setItem(STORAGE_KEY, "1"); } catch (_) {}
                window.__landerNativeVoiceFallback = false;
                window.__landerNativeVoiceFallbackAt = 0;
                window.__landerVoiceChannelId = window.__landerVoiceChannelId || "";
                window.__landerVoiceGuildId = window.__landerVoiceGuildId || "";
                window.__landerVoiceSelfMute = false;
                window.__landerVoiceSelfDeaf = false;
                window.__landerLatestVoiceOffer = null;
                window.__landerActiveVoiceProxy = null;
                window.__landerNativeOp4Delivered = false;
                window.__landerVirtualVoicePC = null;
                window.__landerLastSRDError = "";
                window.__landerNativeVoiceStats = {
                    ready: false, active: false, txPackets: 0, rxPackets: 0,
                    daveReady: false, daveProto: 0, daveEpoch: 0,
                    txPeakDb: -80, rxPeakDb: -80, fallbackReason: "", lastError: ""
                };

                var getHandler = function () {
                    try {
                        return (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.landerOpusTx) || null;
                    } catch (_) { return null; }
                };

                function sendNativeTrace(stage, detail, isError) {
                    var h = getHandler();
                    if (!h) return;
                    try {
                        h.postMessage({
                            op: "nativeTrace",
                            stage: String(stage || "trace"),
                            detail: String(detail || ""),
                            isError: Boolean(isError)
                        }).catch(function () {});
                    } catch (_) {}
                }

                function syncNativeAudioState() {
                    var h = getHandler();
                    if (!h) return;
                    try {
                        var outVol = (typeof window.__landerDiscordOutputVol === "number" && isFinite(window.__landerDiscordOutputVol))
                            ? Math.max(0.0, Math.min(2.0, window.__landerDiscordOutputVol))
                            : 1.0;
                        var boostPct = (typeof window.__landerRemoteVoiceBoostPct === "number" && isFinite(window.__landerRemoteVoiceBoostPct))
                            ? Math.max(0.0, Math.min(300.0, window.__landerRemoteVoiceBoostPct))
                            : 100.0;
                        var effRemoteGain = Math.max(0.0, Math.min(3.0, outVol * (boostPct / 100.0)));
                        var vp = window.__landerDiscordVoicePrefs || {};
                        var effSelfMute = Boolean(
                            window.__landerVoiceSelfMute ||
                            window.__landerDiscordSelfMuted ||
                            window.__yexSelfMuted ||
                            (window.__landerHookAllMuted && !window.__landerHookMp3Playing) ||
                            (window.__landerHookMicHardMuted && !window.__landerHookMp3Playing)
                        );
                        var effNS = (vp.noiseSuppression === undefined) ? true : Boolean(vp.noiseSuppression);
                        var effNC = Boolean(vp.noiseCancellation);
                        var vadLoopAlive = Boolean(window.__landerDiscordVadLoopAliveAt && (Date.now() - window.__landerDiscordVadLoopAliveAt) < 1800);
                        if (vadLoopAlive && window.__landerNativeOp4Delivered && !window.__landerDiscordWebSpeakingKnown) {
                            window.__landerDiscordWebSpeakingKnown = true;
                        }
                        h.postMessage({
                            op: "nativeState",
                            selfMute: effSelfMute,
                            selfDeaf: Boolean(window.__landerVoiceSelfDeaf),
                            remoteGain: effRemoteGain,
                            vadAuto: window.__landerDiscordVadAuto !== false,
                            vadThresholdDb: (typeof window.__landerDiscordVadThresholdDb === "number" && isFinite(window.__landerDiscordVadThresholdDb))
                                ? window.__landerDiscordVadThresholdDb
                                : -50.0,
                            mp3Playing: Boolean(window.__landerHookMp3Playing),
                            noiseSuppression: effNS,
                            noiseCancellation: effNC,
                            echoCancellation: vp.echoCancellation !== false,
                            autoGainControl: vp.autoGainControl !== false,
                            discordWebSpeaking: Boolean(window.__landerDiscordWebSpeaking),
                            discordWebSpeakingKnown: Boolean(window.__landerDiscordWebSpeakingKnown)
                        }).catch(function () {});
                    } catch (_) {}
                }
                window.__landerSyncNativeAudioState = syncNativeAudioState;

                var activeRealVoiceWS = null;
                var voiceModeSwitchTimer = null;
                function getActiveVoiceChannelIdNow() {
                    try {
                        if (window.__landerSelectedChannelStore && typeof window.__landerSelectedChannelStore.getVoiceChannelId === "function") {
                            var scid = window.__landerSelectedChannelStore.getVoiceChannelId();
                            if (scid) return String(scid);
                        }
                    } catch (_) {}
                    if (window.__landerVoiceChannelId) return String(window.__landerVoiceChannelId);
                    if (window.__yexVoiceChannelId) return String(window.__yexVoiceChannelId);
                    return "";
                }
                window.__landerGetActiveVoiceChannelId = getActiveVoiceChannelIdNow;
                window.__landerSetNativeVoiceEnabled = function (on, reconnectIfInCall) {
                    var nextVal = Boolean(on);
                    var prevVal = Boolean(window.__landerNativeVoiceEnabled);
                    window.__landerNativeVoiceEnabled = nextVal;
                    window.__landerNativeVoiceFallback = false;
                    window.__landerNativeVoiceFallbackAt = 0;
                    if (voiceModeSwitchTimer) {
                        clearTimeout(voiceModeSwitchTimer);
                        voiceModeSwitchTimer = null;
                    }
                    try { localStorage.setItem(STORAGE_KEY, nextVal ? "1" : "0"); } catch (_) {}
                    syncNativeAudioState();
                    if (reconnectIfInCall && prevVal !== nextVal) {
                        if (typeof window.__landerFindVoiceReconnectTools === "function") {
                            try { window.__landerFindVoiceReconnectTools(); } catch (_) {}
                        }
                        var activeCid = getActiveVoiceChannelIdNow();
                        var hasLiveSocket = Boolean(
                            (activeProxy && activeProxy.readyState < 2) ||
                            (activeRealVoiceWS && activeRealVoiceWS.readyState < 2) ||
                            hasActiveVoicePeerConnection()
                        );
                        if (activeCid || hasLiveSocket) {
                            window.__landerVoiceModeSwitchingUntil = Date.now() + 4000;
                            // v12.33 GUARANTEED 1-TAP VOICE MODE SWITCH (SAFARI REAL <-> SHAKAZ UDP):
                            // Tier 1: Official Discord ChannelActions.selectVoiceChannel(null) -> 420ms -> rejoin(cid)
                            //         so Discord Gateway issues a fresh VOICE_SERVER_UPDATE + op:0 Identify (zero stuck state!).
                            if (activeCid && window.__landerChannelActions && typeof window.__landerChannelActions.selectVoiceChannel === "function") {
                                var ca = window.__landerChannelActions;
                                var rejoinCid = activeCid;
                                try { ca.selectVoiceChannel(null); } catch (_) {}
                                voiceModeSwitchTimer = setTimeout(function () {
                                    voiceModeSwitchTimer = null;
                                    if (window.__landerNativeVoiceEnabled !== nextVal) return;
                                    try { ca.selectVoiceChannel(rejoinCid); } catch (_) {}
                                }, 420);
                            } else if (activeCid && window.__landerMainGatewayWS && window.__landerMainGatewayWS.readyState === 1) {
                                // Tier 2: Direct Main Gateway op:4 leave -> 420ms -> rejoin fallback
                                var gw = window.__landerMainGatewayWS;
                                var gid = window.__landerVoiceGuildId || null;
                                var cid2 = activeCid;
                                try {
                                    gw.send(JSON.stringify({
                                        op: 4,
                                        d: {
                                            guild_id: null,
                                            channel_id: null,
                                            self_mute: Boolean(window.__landerVoiceSelfMute),
                                            self_deaf: Boolean(window.__landerVoiceSelfDeaf)
                                        }
                                    }));
                                } catch (_) {}
                                voiceModeSwitchTimer = setTimeout(function () {
                                    voiceModeSwitchTimer = null;
                                    if (window.__landerNativeVoiceEnabled !== nextVal) return;
                                    try {
                                        if (gw.readyState === 1) {
                                            gw.send(JSON.stringify({
                                                op: 4,
                                                d: {
                                                    guild_id: gid,
                                                    channel_id: cid2,
                                                    self_mute: Boolean(window.__landerVoiceSelfMute),
                                                    self_deaf: Boolean(window.__landerVoiceSelfDeaf)
                                                }
                                            }));
                                        }
                                    } catch (_) {}
                                }, 420);
                            } else {
                                // Tier 3: Last-resort direct socket close
                                if (!nextVal && activeProxy && activeProxy.readyState < 2) {
                                    try { activeProxy.close(4006, "switch_to_safari_webrtc"); } catch (_) {}
                                } else if (nextVal && activeRealVoiceWS && activeRealVoiceWS.readyState === 1) {
                                    var wsToClose = activeRealVoiceWS;
                                    activeRealVoiceWS = null;
                                    try { wsToClose.close(4000, "switch_to_shakaz_udp"); } catch (_) {}
                                }
                            }
                        }
                    }
                    return nextVal;
                };

                var NativeWS = window.WebSocket;
                if (typeof NativeWS !== "function") return;

                // Passively wrap NativeWS.prototype.send so Gateway op:4 (channel_id, self_mute, self_deaf)
                // is captured 100% of the time regardless of how Discord instantiates or calls WebSocket.send!
                if (NativeWS.prototype && !NativeWS.prototype.__landerGwOp4Sniff && typeof NativeWS.prototype.send === "function") {
                    NativeWS.prototype.__landerGwOp4Sniff = true;
                    var origProtoSend = NativeWS.prototype.send;
                    NativeWS.prototype.send = function (payload) {
                        if (typeof payload === "string" && payload.indexOf('"op":4') !== -1) {
                            try {
                                var m = JSON.parse(payload);
                                if (m && m.op === 4 && m.d && typeof m.d === "object" && ("channel_id" in m.d || "self_mute" in m.d)) {
                                    window.__landerMainGatewayWS = this;
                                    if (m.d.channel_id) {
                                        var cid = String(m.d.channel_id);
                                        if (cid !== window.__landerVoiceChannelId) {
                                            window.__landerNativeVoiceFallback = false;
                                            window.__landerNativeVoiceFallbackAt = 0;
                                        }
                                        window.__landerVoiceChannelId = cid;
                                        window.__yexVoiceChannelId = cid;
                                        window.__landerVoiceGuildId = m.d.guild_id ? String(m.d.guild_id) : "";
                                    } else if (m.d.channel_id === null) {
                                        window.__landerVoiceChannelId = "";
                                        window.__yexVoiceChannelId = "";
                                        window.__landerNativeVoiceFallback = false;
                                        window.__landerNativeVoiceFallbackAt = 0;
                                    }
                                    if (typeof m.d.self_mute === "boolean") {
                                        window.__landerVoiceSelfMute = m.d.self_mute;
                                    }
                                    if (typeof m.d.self_deaf === "boolean") {
                                        window.__landerVoiceSelfDeaf = m.d.self_deaf;
                                    }
                                    syncNativeAudioState();
                                }
                            } catch (_) {}
                        }
                        return origProtoSend.apply(this, arguments);
                    };
                }

                // v12.10 AUTHORITATIVE TX BUS RESOLVER + DC #1 GREEN RING + ZERO-BLEED LOUDMAX GUARD:
                // 1) Records exact dest -> bus mapping for EVERY MediaStreamAudioDestinationNode so Hook's real
                //    `window.BienNodes.dest` (master.bus, post-mute + post-MP3 + post-FX) ALWAYS beats nativeMicDest / X10 / recDest!
                // 2) Tags Discord Web's local mic VAD AnalyserNode so getFloatFrequencyData reflects real Shakaz UDP TX.
                // 3) Isolates any tiny pull-anchor GainNode (0 < gain <= 1e-5, like Hook's `anchor = 1e-8`) connecting to
                //    `ctx.destination` behind a ±1e-7 WaveShaperNode -> 1e-4 Gain (-220 dBFS ceiling!) so +80..+200 dB
                //    LoudMax NEVER bleeds distorted self-audio into headphones when Autoescuchar is OFF!
                var txDestToBus = typeof WeakMap !== "undefined" ? new WeakMap() : null;
                var latestHookOrGenericBus = null;
                var latestX10Bus = null;
                var latestRawNativeMicBus = null;
                var zeroBleedCurve = new Float32Array([-1e-7, 1e-7]);

                if (typeof AudioNode !== "undefined" && AudioNode.prototype && !AudioNode.prototype.__landerTxBusSniff) {
                    AudioNode.prototype.__landerTxBusSniff = true;
                    var origConnect = AudioNode.prototype.connect;
                    AudioNode.prototype.connect = function (dest) {
                        try {
                            // Zero-bleed guard for tiny pull-anchor GainNodes (e.g. anchor = 1e-8) going to ctx.destination
                            if (dest && this.context && dest === this.context.destination && !this.__landerZeroBleedIsolated && typeof GainNode !== "undefined" && this instanceof GainNode && this.gain && this.gain.value > 0 && this.gain.value <= 1e-5) {
                                var ctxZB = this.context;
                                var wsZB = ctxZB.createWaveShaper();
                                wsZB.curve = zeroBleedCurve;
                                wsZB.oversample = "none";
                                var gZB = ctxZB.createGain();
                                gZB.gain.value = 1e-4;
                                gZB.__landerZeroBleedIsolated = true;
                                this.__landerZeroBleedIsolated = true;
                                origConnect.call(this, wsZB);
                                origConnect.call(wsZB, gZB);
                                return origConnect.call(gZB, dest);
                            }
                            if (dest && typeof MediaStreamAudioDestinationNode !== "undefined" && dest instanceof MediaStreamAudioDestinationNode && dest.context && this !== dest) {
                                var entry = { ctx: dest.context, bus: this, dest: dest };
                                if (dest.__landerNativeMicRawDest) {
                                    latestRawNativeMicBus = entry;
                                } else if (!dest.__landerIgnoreTxSniff) {
                                    if (txDestToBus) txDestToBus.set(dest, entry);
                                    if (dest.__landerX10TxDest) {
                                        latestX10Bus = entry;
                                    } else {
                                        latestHookOrGenericBus = entry;
                                    }
                                    var curBus = window.__landerMasterTxBus;
                                    var hookOwnsLive = Boolean(curBus && curBus.hookOwned === true && curBus.ctx && curBus.ctx.state !== "closed");
                                    if (!hookOwnsLive && !dest.__landerX10TxDest) {
                                        window.__landerMasterTxBus = entry;
                                    }
                                }
                            } else if (dest && typeof dest === "object") {
                                var srcIsLocal = Boolean(this.__landerIsLocalMicNode);
                                if (!srcIsLocal && typeof MediaStreamAudioSourceNode !== "undefined" && this instanceof MediaStreamAudioSourceNode) {
                                    var ms = this.mediaStream;
                                    srcIsLocal = Boolean(ms && (ms.__landerIsLocalMic || (window.BienNodes && window.BienNodes.dest && window.BienNodes.dest.stream === ms)));
                                    if (!srcIsLocal && ms && typeof ms.getAudioTracks === "function") {
                                        var trs = ms.getAudioTracks();
                                        for (var ti = 0; ti < trs.length; ti++) {
                                            if (trs[ti] && trs[ti].__landerIsLocalMic) { srcIsLocal = true; break; }
                                        }
                                    }
                                    if (srcIsLocal) this.__landerIsLocalMicNode = true;
                                }
                                if (srcIsLocal) {
                                    // v12.23: Propagate local mic ancestry through Krisp AudioWorkletNode / GainNode / BiquadFilterNode
                                    // so Discord Web's Input Sensitivity & VAD AnalyserNode is ALWAYS tagged even with Krisp ON!
                                    if (!(dest instanceof MediaStreamAudioDestinationNode) && dest !== (dest.context && dest.context.destination)) {
                                        dest.__landerIsLocalMicNode = true;
                                    }
                                    if (typeof AnalyserNode !== "undefined" && dest instanceof AnalyserNode) {
                                        dest.__landerIsDiscordMicAnalyser = true;
                                    }
                                }
                            }
                        } catch (_) {}
                        return origConnect.apply(this, arguments);
                    };
                }

                if (typeof AnalyserNode !== "undefined" && AnalyserNode.prototype && typeof AnalyserNode.prototype.getFloatFrequencyData === "function" && !AnalyserNode.prototype.__landerVadRingPatched) {
                    AnalyserNode.prototype.__landerVadRingPatched = true;
                    var origGetFloatFreq = AnalyserNode.prototype.getFloatFrequencyData;
                    AnalyserNode.prototype.getFloatFrequencyData = function (arr) {
                        origGetFloatFreq.call(this, arr);
                        if (!arr || !arr.length) return;
                        // v12.31 SAFARI REAL WEBRTC PASSTHROUGH:
                        // When Shakaz UDP is NOT active, NEVER touch or tamper with Discord Web's AnalyserNode!
                        // Let Discord's native WebRTC mic/Krisp/Sensitivity meter run 100% identically to Safari.
                        if (!window.__landerNativeVoiceStats || !window.__landerNativeVoiceStats.ready) {
                            return;
                        }
                        try {
                            var isMicAn = Boolean(this.__landerIsDiscordMicAnalyser);
                            if (isMicAn) {
                                window.__landerDiscordVadLoopAliveAt = Date.now();
                                if (window.__landerNativeOp4Delivered && !window.__landerDiscordWebSpeakingKnown) {
                                    window.__landerDiscordWebSpeakingKnown = true;
                                    syncNativeAudioState();
                                }
                            }
                            var hardMuted = Boolean(
                                window.__landerVoiceSelfMute ||
                                window.__landerDiscordSelfMuted ||
                                window.__yexSelfMuted ||
                                (window.__landerHookAllMuted && !window.__landerHookMp3Playing) ||
                                (window.__landerHookMicHardMuted && !window.__landerHookMp3Playing)
                            );
                            var manualGateClosed = Boolean(
                                window.__landerDiscordVadAuto === false &&
                                (Number(window.__landerDiscordVadThresholdDb) >= -0.5 || window.__landerNativeSelfSpeaking === false)
                            );
                            if (isMicAn && (hardMuted || manualGateClosed)) {
                                for (var mi = 0; mi < arr.length; mi++) arr[mi] = -100;
                                return;
                            }

                            var fresh = (Date.now() - (window.__landerLiveTxPeakAt || 0)) < 240;
                            var liveRmsDb = fresh ? Number(window.__landerLiveTxRmsDb) : -80;
                            var allowHotClamp = Boolean(fresh && isFinite(liveRmsDb) && liveRmsDb > -42 && !hardMuted);

                            for (var fi = 0; fi < arr.length; fi++) {
                                var v = arr[fi];
                                if (!isFinite(v)) {
                                    arr[fi] = -100;
                                } else if (isMicAn && fi < 2) {
                                    if (v > -65) arr[fi] = -65;
                                } else if (v >= 0) {
                                    arr[fi] = (allowHotClamp && v < 36) ? -0.5 : -100;
                                }
                            }

                            if (isMicAn) {
                                var maxExisting = -100;
                                var hiCheck = Math.min(arr.length, 32);
                                for (var ci = 2; ci < hiCheck; ci++) {
                                    if (arr[ci] > maxExisting) maxExisting = arr[ci];
                                }
                                if (fresh && isFinite(liveRmsDb) && liveRmsDb <= -68 && maxExisting > -35) {
                                    for (var si = 0; si < arr.length; si++) arr[si] = -100;
                                } else if (maxExisting <= -92 && fresh && isFinite(liveRmsDb) && liveRmsDb > -52) {
                                    var injectDb = Math.min(-12.0, Math.max(-72, liveRmsDb - 10.0));
                                    var hi = Math.min(arr.length, 24);
                                    for (var bi = 4; bi < hi; bi++) {
                                        if (!(arr[bi] > injectDb && arr[bi] < 0)) arr[bi] = injectDb;
                                    }
                                }
                            }
                        } catch (_) {}
                    };
                }

                function resolveAuthoritativeTxBus() {
                    // v12.39 UNIFIED TX BUS:
                    // Only tap Hook's BienNodes.dest when Hook DSP or MP3 is actually engaged!
                    // When Hook is idle (normal talking), tap Discord's real post-Krisp / clean Safari mic bus!
                    var hookNeedsTx = Boolean(window.__landerHookDspEngaged === true || window.__landerHookMp3Playing === true);
                    if (hookNeedsTx) {
                        try {
                            var bn = window.BienNodes;
                            if (bn && bn.dest && txDestToBus) {
                                var hookEntry = txDestToBus.get(bn.dest);
                                if (hookEntry && hookEntry.ctx && hookEntry.bus && hookEntry.ctx.state !== "closed") {
                                    return hookEntry;
                                }
                            }
                        } catch (_) {}
                        var cur = window.__landerMasterTxBus;
                        if (cur && cur.hookOwned === true && cur.ctx && cur.bus && cur.ctx.state !== "closed") {
                            return cur;
                        }
                    }
                    // Priority 3: Latest non-X10, non-raw-mic destination (skip idle Hook dest when hookNeedsTx is false!)
                    if (latestHookOrGenericBus && latestHookOrGenericBus.ctx && latestHookOrGenericBus.bus && latestHookOrGenericBus.ctx.state !== "closed") {
                        var isStaleHookDest = Boolean(!hookNeedsTx && window.BienNodes && window.BienNodes.dest && latestHookOrGenericBus.dest === window.BienNodes.dest);
                        if (!isStaleHookDest) {
                            return latestHookOrGenericBus;
                        }
                    }
                    // Priority 4: X10 bus (when Hook is disabled)
                    if (latestX10Bus && latestX10Bus.ctx && latestX10Bus.bus && latestX10Bus.ctx.state !== "closed") {
                        return latestX10Bus;
                    }
                    // Priority 5 (v12.39): Clean BT A2DP native mic bus OR pure Safari WebKit getUserMedia stream
                    // through a single unity/Input-Volume GainNode so normal clean talking (Hook OFF/idle)
                    // ALWAYS flows into our unclipped Float32 510k UDP sender with 100% Safari clarity!
                    if (latestRawNativeMicBus && latestRawNativeMicBus.ctx && latestRawNativeMicBus.bus && latestRawNativeMicBus.ctx.state !== "closed") {
                        return latestRawNativeMicBus;
                    }
                    try {
                        var rawMs = window.__landerLiveWebKitMicStream;
                        if (rawMs && typeof rawMs.getAudioTracks === "function") {
                            var liveTr = rawMs.getAudioTracks().find(function (t) { return t && t.readyState === "live"; });
                            if (liveTr) {
                                var existingClean = window.__landerCleanSafariTxBus;
                                if (existingClean && existingClean.stream === rawMs && existingClean.ctx && existingClean.ctx.state !== "closed") {
                                    return existingClean;
                                }
                                var cCtx = typeof getOrCreateSharedAudioContext === "function" ? getOrCreateSharedAudioContext() : null;
                                if (cCtx && cCtx.state !== "closed") {
                                    if (cCtx.state === "suspended") { try { cCtx.resume().catch(function () {}); } catch (_) {} }
                                    if (existingClean) {
                                        try { if (existingClean.src) existingClean.src.disconnect(); } catch (_) {}
                                        try { if (existingClean.gainNode) existingClean.gainNode.disconnect(); } catch (_) {}
                                    }
                                    var cSrc = cCtx.createMediaStreamSource(rawMs);
                                    cSrc.__landerIsLocalMicNode = true;
                                    var cGain = cCtx.createGain();
                                    var initG = (typeof window.__landerDiscordInputGain === "number" && isFinite(window.__landerDiscordInputGain))
                                        ? window.__landerDiscordInputGain : 1.0;
                                    cGain.gain.value = initG;
                                    cSrc.connect(cGain);
                                    var cEntry = { ctx: cCtx, bus: cGain, gainNode: cGain, src: cSrc, stream: rawMs };
                                    window.__landerCleanSafariTxBus = cEntry;
                                    return cEntry;
                                }
                            }
                        }
                    } catch (_) {}
                    return null;
                }

                var v129WorkletCode = [
                    "class LanderNativeTxV129 extends AudioWorkletProcessor {",
                    "  constructor(){",
                    "    super();",
                    "    this.step = sampleRate / 48000;",
                    "    this.direct = Math.abs(sampleRate - 48000) < 10;",
                    "    this.ph = 0; this.pL = 0; this.pR = 0;",
                    "    this.batch = new Float32Array(3840); this.idx = 0; this.pk = 0;",
                    "  }",
                    "  process(inputs){",
                    "    var inp = inputs && inputs[0];",
                    "    if(!inp || !inp.length || !inp[0]) return true;",
                    "    var iL = inp[0], iR = inp.length > 1 && inp[1] ? inp[1] : iL;",
                    "    var len = iL.length, b = this.batch;",
                    "    if(this.direct){",
                    "      for(var k = 0; k < len; k++){",
                    "        var l = iL[k]; if(l !== l) l = 0;",
                    "        var r = iR[k]; if(r !== r) r = 0;",
                    "        var aL = l < 0 ? -l : l; if(aL > this.pk) this.pk = aL;",
                    "        var aR = r < 0 ? -r : r; if(aR > this.pk) this.pk = aR;",
                    "        b[this.idx++] = l; b[this.idx++] = r;",
                    "        if(this.idx >= 3840){",
                    "          var out = new Float32Array(b);",
                    "          this.port.postMessage({ buf: out.buffer, pk: this.pk }, [out.buffer]);",
                    "          this.idx = 0; this.pk = 0;",
                    "        }",
                    "      }",
                    "    }else{",
                    "      while(this.ph < len){",
                    "        var i0 = this.ph | 0, frac = this.ph - i0;",
                    "        var s0L = i0 === 0 ? this.pL : iL[i0 - 1], s1L = iL[i0];",
                    "        var s0R = i0 === 0 ? this.pR : iR[i0 - 1], s1R = iR[i0];",
                    "        var sL = s0L + (s1L - s0L) * frac, sR = s0R + (s1R - s0R) * frac;",
                    "        if(sL !== sL) sL = 0; if(sR !== sR) sR = 0;",
                    "        var xL = sL < 0 ? -sL : sL; if(xL > this.pk) this.pk = xL;",
                    "        var xR = sR < 0 ? -sR : sR; if(xR > this.pk) this.pk = xR;",
                    "        b[this.idx++] = sL; b[this.idx++] = sR;",
                    "        if(this.idx >= 3840){",
                    "          var out2 = new Float32Array(b);",
                    "          this.port.postMessage({ buf: out2.buffer, pk: this.pk }, [out2.buffer]);",
                    "          this.idx = 0; this.pk = 0;",
                    "        }",
                    "        this.ph += this.step;",
                    "      }",
                    "      this.ph -= len; this.pL = iL[len - 1] || 0; this.pR = iR[len - 1] || 0;",
                    "    }",
                    "    return true;",
                    "  }",
                    "}",
                    "try { registerProcessor('lander-native-tx-v129', LanderNativeTxV129); } catch(_) {}"
                ].join("\n");

                var fallbackTapState = null;
                var tapAttachInFlight = false;
                var tapWorkletLoadedCtx = typeof WeakSet !== "undefined" ? new WeakSet() : null;
                function stopFallbackNativeTxTap() {
                    window.__landerNativeV129TxTapActive = false;
                    if (typeof window.__landerSyncShakazTapPause === "function") {
                        try { window.__landerSyncShakazTapPause(false); } catch (_) {}
                    }
                    window.__landerLiveTxPeakDb = -80;
                    window.__landerLiveTxRmsDb = -80;
                    window.__landerLiveTxPeakAt = 0;
                    if (window.__landerShakazTapStats) {
                        window.__landerShakazTapStats.peakF32 = 0;
                        window.__landerShakazTapStats.peakDb = -80;
                        window.__landerShakazTapStats.peakAt = 0;
                    }
                    if (!fallbackTapState) return;
                    try { fallbackTapState.bus.disconnect(fallbackTapState.node); } catch (_) {}
                    try { if (fallbackTapState.node && fallbackTapState.node.port) fallbackTapState.node.port.onmessage = null; } catch (_) {}
                    try { fallbackTapState.node.disconnect(); } catch (_) {}
                    try { fallbackTapState.sink.disconnect(); } catch (_) {}
                    fallbackTapState = null;
                }
                window.__landerRefreshNativeTxTap = function () { try { ensureFallbackNativeTxTap(); } catch (_) {} };
                function ensureFallbackNativeTxTap() {
                    var ref = resolveAuthoritativeTxBus();
                    if (!ref || !ref.ctx || !ref.bus || ref.ctx.state === "closed") return;
                    if (fallbackTapState && fallbackTapState.bus === ref.bus && fallbackTapState.ctx === ref.ctx) return;
                    if (tapAttachInFlight) return;
                    var h = getHandler();
                    if (!h) return;
                    stopFallbackNativeTxTap();

                    var ctx = ref.ctx;
                    var bus = ref.bus;
                    var inFlight = 0;
                    var quietBatches = 99;
                    var u8ToB64 = function (u8) {
                        var ch = "", i = 0, n = u8.length;
                        for (; i < n; i += 3072) {
                            ch += String.fromCharCode.apply(null, u8.subarray(i, Math.min(n, i + 3072)));
                        }
                        return btoa(ch);
                    };
                    var pumpBatch40ms = function (buf, pk) {
                        if (!window.__landerNativeVoiceStats || !window.__landerNativeVoiceStats.ready) return;
                        var inDb = pk > 0.00001 ? Math.max(-80, Math.min(30.1, 20 * Math.log10(pk))) : -80;
                        var rmsDb = -80;
                        try {
                            var f32 = new Float32Array(buf);
                            var sq = 0, cnt = 0;
                            for (var ri = 0; ri < f32.length; ri += 4) {
                                var sv = f32[ri];
                                sq += sv * sv;
                                cnt++;
                            }
                            if (cnt > 0) {
                                var rv = Math.sqrt(sq / cnt);
                                if (rv > 0.00001) rmsDb = Math.max(-80, Math.min(20, 20 * Math.log10(rv)));
                            }
                        } catch (_) {}
                        var isHardMuted = Boolean(
                            window.__landerVoiceSelfMute ||
                            window.__landerDiscordSelfMuted ||
                            window.__yexSelfMuted ||
                            (window.__landerHookAllMuted && !window.__landerHookMp3Playing) ||
                            (window.__landerHookMicHardMuted && !window.__landerHookMp3Playing)
                        );
                        if (isHardMuted) {
                            window.__landerLiveTxPeakDb = -80;
                            window.__landerLiveTxRmsDb = -80;
                            window.__landerLiveTxPeakAt = 0;
                            if (window.__landerShakazTapStats) {
                                window.__landerShakazTapStats.peakF32 = 0;
                                window.__landerShakazTapStats.peakDb = -80;
                                window.__landerShakazTapStats.peakAt = 0;
                            }
                            quietBatches = 99;
                            return;
                        }
                        var nowPeakMs = Date.now();
                        window.__landerLiveTxPeakDb = inDb;
                        window.__landerLiveTxRmsDb = rmsDb;
                        window.__landerLiveTxPeakAt = nowPeakMs;
                        if (window.__landerShakazTapStats) {
                            window.__landerShakazTapStats.peakF32 = pk;
                            window.__landerShakazTapStats.peakDb = inDb;
                            window.__landerShakazTapStats.peakAt = nowPeakMs;
                        }
                        if (pk >= 0.00025 || window.__landerHookMp3Playing) { quietBatches = 0; }
                        else { quietBatches++; if (quietBatches > 15) return; }
                        if (inFlight >= 6) return;
                        inFlight++;
                        try {
                            var br = Math.max(64000, Math.min(510000, Math.round(Number((VOICE_X10_CONFIG && VOICE_X10_CONFIG.bitrateKbps) || 510)) * 1000));
                            var bytes = new Uint8Array(buf);
                            var prom = h.postMessage({ op: "encode", src: "v129_tx", pcm: u8ToB64(bytes), gain: 1.0, bitrate: br, loopback: false });
                            if (prom && typeof prom.then === "function") {
                                prom.then(function () { inFlight = Math.max(0, inFlight - 1); })
                                    .catch(function () { inFlight = Math.max(0, inFlight - 1); });
                            } else { inFlight = Math.max(0, inFlight - 1); }
                        } catch (_) { inFlight = Math.max(0, inFlight - 1); }
                    };

                    var attachScriptFallback = function () {
                        if (typeof ctx.createScriptProcessor !== "function" || ctx.state === "closed") return;
                        try {
                            var sp = ctx.createScriptProcessor(2048, 2, 2);
                            var sink = ctx.createGain();
                            sink.gain.value = 1e-8;
                            var sr = ctx.sampleRate || 48000;
                            var step = sr / 48000;
                            var ph = 0, pL = 0, pR = 0, idx = 0, pk = 0;
                            var acc = new Float32Array(3840);
                            sp.onaudioprocess = function (ev) {
                                var inp = ev.inputBuffer, out = ev.outputBuffer;
                                if (out) { for (var c = 0; c < out.numberOfChannels; c++) out.getChannelData(c).fill(0); }
                                if (!inp || !inp.numberOfChannels) return;
                                var iL = inp.getChannelData(0);
                                var iR = inp.numberOfChannels > 1 ? inp.getChannelData(1) : iL;
                                var len = iL.length;
                                if (Math.abs(sr - 48000) < 10) {
                                    for (var k = 0; k < len; k++) {
                                        var l = iL[k]; if (l !== l) l = 0;
                                        var r = iR[k]; if (r !== r) r = 0;
                                        var aL = l < 0 ? -l : l; if (aL > pk) pk = aL;
                                        var aR = r < 0 ? -r : r; if (aR > pk) pk = aR;
                                        acc[idx++] = l; acc[idx++] = r;
                                        if (idx >= 3840) {
                                            pumpBatch40ms(new Float32Array(acc).buffer, pk);
                                            idx = 0; pk = 0;
                                        }
                                    }
                                } else {
                                    while (ph < len) {
                                        var i0 = ph | 0, frac = ph - i0;
                                        var s0L = i0 === 0 ? pL : iL[i0 - 1], s1L = iL[i0];
                                        var s0R = i0 === 0 ? pR : iR[i0 - 1], s1R = iR[i0];
                                        var sL = s0L + (s1L - s0L) * frac, sR = s0R + (s1R - s0R) * frac;
                                        if (sL !== sL) sL = 0; if (sR !== sR) sR = 0;
                                        var xL = sL < 0 ? -sL : sL; if (xL > pk) pk = xL;
                                        var xR = sR < 0 ? -sR : sR; if (xR > pk) pk = xR;
                                        acc[idx++] = sL; acc[idx++] = sR;
                                        if (idx >= 3840) {
                                            pumpBatch40ms(new Float32Array(acc).buffer, pk);
                                            idx = 0; pk = 0;
                                        }
                                        ph += step;
                                    }
                                    ph -= len; pL = iL[len - 1] || 0; pR = iR[len - 1] || 0;
                                }
                            };
                            bus.connect(sp);
                            sp.connect(sink);
                            sink.connect(ctx.destination);
                            fallbackTapState = { ctx: ctx, bus: bus, node: sp, sink: sink };
                            window.__landerNativeV129TxTapActive = true;
                            if (typeof window.__landerSyncShakazTapPause === "function") {
                                try { window.__landerSyncShakazTapPause(true); } catch (_) {}
                            }
                        } catch (_) {}
                    };

                    if (!ctx.audioWorklet || typeof AudioWorkletNode !== "function") {
                        attachScriptFallback();
                        return;
                    }

                    if (ctx.state === "suspended") {
                        try { ctx.resume().catch(function () {}); } catch (_) {}
                    }
                    var mountWorkletNode = function () {
                        try {
                            if (ctx.state === "closed") return;
                            var tap = new AudioWorkletNode(ctx, "lander-native-tx-v129", {
                                numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [2],
                                channelCount: 2, channelCountMode: "explicit", channelInterpretation: "speakers"
                            });
                            tap.__landerIsNativeTxTap = true;
                            var sink = ctx.createGain();
                            sink.gain.value = 1e-8;
                            tap.port.onmessage = function (ev) {
                                var d = ev && ev.data;
                                if (d && d.buf) pumpBatch40ms(d.buf, Number(d.pk || 0));
                            };
                            bus.connect(tap);
                            tap.connect(sink);
                            sink.connect(ctx.destination);
                            fallbackTapState = { ctx: ctx, bus: bus, node: tap, sink: sink };
                            window.__landerNativeV129TxTapActive = true;
                            if (typeof window.__landerSyncShakazTapPause === "function") {
                                try { window.__landerSyncShakazTapPause(true); } catch (_) {}
                            }
                        } catch (_) {
                            attachScriptFallback();
                        }
                    };

                    if (tapWorkletLoadedCtx && tapWorkletLoadedCtx.has(ctx)) {
                        mountWorkletNode();
                        return;
                    }

                    tapAttachInFlight = true;
                    var blobUrl = "";
                    try { blobUrl = URL.createObjectURL(new Blob([v129WorkletCode], { type: "application/javascript" })); } catch (_) {}
                    var dataUrl = "data:application/javascript;base64," + btoa(unescape(encodeURIComponent(v129WorkletCode)));
                    var loadP = blobUrl
                        ? ctx.audioWorklet.addModule(blobUrl).catch(function () { return ctx.audioWorklet.addModule(dataUrl); })
                        : ctx.audioWorklet.addModule(dataUrl);
                    loadP.then(function () {
                        tapAttachInFlight = false;
                        if (blobUrl) { try { URL.revokeObjectURL(blobUrl); } catch (_) {} }
                        if (tapWorkletLoadedCtx) tapWorkletLoadedCtx.add(ctx);
                        mountWorkletNode();
                    }).catch(function () {
                        tapAttachInFlight = false;
                        if (blobUrl) { try { URL.revokeObjectURL(blobUrl); } catch (_) {} }
                        attachScriptFallback();
                    });
                }

                var activeProxy = null;
                var pollTimer = null;

                // Formats a valid 7-line Discord server WebRTC op:4 `d.sdp` answer
                // (verified against live Discord SFU captures: starts directly at `m=audio <port> ICE/SDP`, NO v=0/o=/s=/t=!)
                function formatDiscordCompactAnswerSDP(fullAnswerSdp) {
                    var s = String(fullAnswerSdp || "");
                    var ufragM = s.match(/^a=ice-ufrag:(\S+)/m);
                    var pwdM = s.match(/^a=ice-pwd:(\S+)/m);
                    var fpM = s.match(/^a=fingerprint:([^\r\n]+)/m);
                    var ipv4Cand = s.match(/^a=candidate:\S+\s+1\s+udp\s+\d+\s+(\d+\.\d+\.\d+\.\d+)\s+(\d+)\s+typ\s+host/im);
                    var anyCand = s.match(/^a=candidate:\S+\s+1\s+udp\s+\d+\s+(\S+)\s+(\d+)\s+typ\s+host/im);
                    var ufrag = ufragM ? ufragM[1] : "lndr8v9a";
                    var pwd = pwdM ? pwdM[1] : "landerShakazNativeUDP0000000000";
                    var fp = fpM ? fpM[1].trim() : "sha-256 6E:62:BB:29:B3:09:0B:B2:01:46:D9:23:F1:A3:3C:45:D2:5B:56:E4:B4:4C:3B:62:CF:09:74:E2:96:75:DA:F3";
                    var ip = ipv4Cand ? ipv4Cand[1] : "127.0.0.1";
                    var port = ipv4Cand ? ipv4Cand[2] : (anyCand ? anyCand[2] : "50000");
                    return [
                        "m=audio " + port + " ICE/SDP",
                        "c=IN IP4 " + ip,
                        "a=rtcp:" + port,
                        "a=ice-ufrag:" + ufrag,
                        "a=ice-pwd:" + pwd,
                        "a=fingerprint:" + fp,
                        "a=candidate:1 1 UDP 2130706431 " + ip + " " + port + " typ host"
                    ].join("\n") + "\n";
                }

                // Synthesizes a valid WebRTC RTCStatsReport (Map) fed directly by live Rust/Swift Shakaz UDP telemetry
                // so Discord Web's RTC watchdog & green signal bars stay permanently green with real packet counters!
                function buildNativeStatsReport() {
                    var ns = window.__landerNativeVoiceStats || {};
                    var now = Date.now();
                    var txPkts = Math.max(1, Number(ns.txPackets || 0));
                    var rxPkts = Math.max(0, Number(ns.rxPackets || 0));
                    var txBytes = txPkts * 1240;
                    var rxBytes = rxPkts * 220;
                    var localSSRC = Number(ns.ssrc || 10001);
                    var m = new Map();
                    m.set("lc-1", {
                        id: "lc-1", timestamp: now, type: "local-candidate",
                        transportId: "tr-1", address: "127.0.0.1", ip: "127.0.0.1",
                        port: 50000, protocol: "udp", candidateType: "host", priority: 2130706431
                    });
                    m.set("rc-1", {
                        id: "rc-1", timestamp: now, type: "remote-candidate",
                        transportId: "tr-1", address: "127.0.0.1", ip: "127.0.0.1",
                        port: 50000, protocol: "udp", candidateType: "host", priority: 2130706431
                    });
                    m.set("cp-1", {
                        id: "cp-1", timestamp: now, type: "candidate-pair",
                        transportId: "tr-1", localCandidateId: "lc-1", remoteCandidateId: "rc-1",
                        state: "succeeded", nominated: true, selected: true, writable: true,
                        bytesSent: txBytes, bytesReceived: rxBytes,
                        packetsSent: txPkts, packetsReceived: rxPkts,
                        currentRoundTripTime: 0.022, totalRoundTripTime: 0.022 * Math.max(1, txPkts),
                        responsesReceived: Math.max(1, Math.floor(txPkts / 10)),
                        availableOutgoingBitrate: 510000
                    });
                    m.set("tr-1", {
                        id: "tr-1", timestamp: now, type: "transport",
                        bytesSent: txBytes, bytesReceived: rxBytes,
                        dtlsState: "connected", iceState: "connected",
                        selectedCandidatePairId: "cp-1",
                        dtlsCipher: "TLS_ECDHE_ECDSA_WITH_AES_128_GCM_SHA256",
                        srtpCipher: "AES_CM_128_HMAC_SHA1_80"
                    });
                    m.set("codec-opus", {
                        id: "codec-opus", timestamp: now, type: "codec",
                        payloadType: 120, mimeType: "audio/opus", clockRate: 48000, channels: 2
                    });
                    m.set("out-audio", {
                        id: "out-audio", timestamp: now, type: "outbound-rtp",
                        kind: "audio", mediaType: "audio", ssrc: localSSRC,
                        transportId: "tr-1", codecId: "codec-opus",
                        packetsSent: txPkts, bytesSent: txBytes, active: true
                    });
                    m.set("in-audio", {
                        id: "in-audio", timestamp: now, type: "inbound-rtp",
                        kind: "audio", mediaType: "audio", ssrc: localSSRC + 1,
                        transportId: "tr-1", codecId: "codec-opus",
                        packetsReceived: rxPkts, bytesReceived: rxBytes,
                        packetsLost: 0, jitter: 0.004
                    });
                    return m;
                }

                // v12.6 DETERMINISTIC VIRTUALIZED voicePC (ZERO iOS mDNS .local loopback stall!):
                // Because 100% of real TX/RX voice + DAVE MLS E2EE runs natively over Swift NWConnection UDP + Rust libopus 1.5.2,
                // virtualizing the voice channel's browser RTCPeerConnection transitions Discord Web to GREEN "Voz conectada"
                // in <20ms with zero SDP rejections, zero ICE timeouts, and zero duplicate WebRTC audio/CPU!
                function emitPCStateEvents(pc, names, delayMs) {
                    setTimeout(function () {
                        if (!pc || (pc.__landerVirtState && pc.__landerVirtState.closed)) return;
                        for (var i = 0; i < names.length; i++) {
                            try { pc.dispatchEvent(new Event(names[i])); } catch (_) {}
                        }
                    }, typeof delayMs === "number" ? delayMs : 15);
                }

                window.__landerVirtualizeVoicePC = function (pc, answerDesc) {
                    if (!pc) return Promise.resolve();
                    var ansObj = {
                        type: (answerDesc && answerDesc.type) || "answer",
                        sdp: String((answerDesc && answerDesc.sdp) || "")
                    };
                    if (!pc.__landerVirtState) {
                        var existingLocal = null;
                        try { existingLocal = pc.localDescription; } catch (_) {}
                        if (!existingLocal && window.__landerLatestVoiceOffer && window.__landerLatestVoiceOffer.pc === pc) {
                            existingLocal = { type: "offer", sdp: window.__landerLatestVoiceOffer.offerSDP };
                        }
                        var st = {
                            signalingState: "stable",
                            iceGatheringState: "gathering",
                            iceConnectionState: "checking",
                            connectionState: "connecting",
                            localDesc: existingLocal,
                            remoteDesc: ansObj,
                            closed: false
                        };
                        pc.__landerVirtState = st;
                        var defProp = function (name, getter) {
                            try {
                                Object.defineProperty(pc, name, { configurable: true, enumerable: true, get: getter });
                            } catch (_) {}
                        };
                        defProp("signalingState", function () { return st.closed ? "closed" : st.signalingState; });
                        defProp("iceGatheringState", function () { return st.closed ? "complete" : st.iceGatheringState; });
                        defProp("iceConnectionState", function () { return st.closed ? "closed" : st.iceConnectionState; });
                        defProp("connectionState", function () { return st.closed ? "closed" : st.connectionState; });
                        defProp("remoteDescription", function () { return st.remoteDesc; });
                        defProp("currentRemoteDescription", function () { return st.remoteDesc; });
                        defProp("pendingRemoteDescription", function () { return null; });
                        defProp("localDescription", function () { return st.localDesc; });
                        defProp("currentLocalDescription", function () { return st.localDesc; });
                        defProp("pendingLocalDescription", function () { return st.signalingState === "have-local-offer" ? st.localDesc : null; });

                        pc.addIceCandidate = function () { return Promise.resolve(); };
                        pc.getStats = function () { return Promise.resolve(buildNativeStatsReport()); };

                        var origCreateOffer = (typeof pc.createOffer === "function") ? pc.createOffer.bind(pc) : null;
                        pc.createOffer = function () {
                            if (origCreateOffer) {
                                try {
                                    var p = origCreateOffer.apply(pc, arguments);
                                    if (p && typeof p.catch === "function") {
                                        return p.catch(function () {
                                            return { type: "offer", sdp: (st.localDesc && st.localDesc.sdp) || "" };
                                        });
                                    }
                                    return p;
                                } catch (_) {}
                            }
                            return Promise.resolve({ type: "offer", sdp: (st.localDesc && st.localDesc.sdp) || "" });
                        };

                        var origClose = (typeof pc.close === "function") ? pc.close.bind(pc) : null;
                        pc.close = function () {
                            st.closed = true;
                            if (window.__landerVirtualVoicePC === pc) window.__landerVirtualVoicePC = null;
                            if (origClose) { try { return origClose(); } catch (_) {} }
                        };

                        emitPCStateEvents(pc, ["signalingstatechange", "iceconnectionstatechange"], 5);
                        setTimeout(function () {
                            if (st.closed) return;
                            st.iceGatheringState = "complete";
                            st.iceConnectionState = "connected";
                            emitPCStateEvents(pc, ["icegatheringstatechange", "iceconnectionstatechange"], 0);
                        }, 15);
                        setTimeout(function () {
                            if (st.closed) return;
                            st.connectionState = "connected";
                            sendNativeTrace("rtc_connected", "Voz conectada · Shakaz UDP", false);
                            emitPCStateEvents(pc, ["connectionstatechange"], 0);
                        }, 25);
                    } else {
                        pc.__landerVirtState.remoteDesc = ansObj;
                        pc.__landerVirtState.signalingState = "stable";
                        pc.__landerVirtState.iceGatheringState = "complete";
                        pc.__landerVirtState.iceConnectionState = "connected";
                        pc.__landerVirtState.connectionState = "connected";
                        emitPCStateEvents(pc, ["signalingstatechange"], 5);
                    }
                    return Promise.resolve();
                };

                function resolveVoiceChannelId(identifyData) {
                    if (identifyData && identifyData.channel_id) return String(identifyData.channel_id);
                    var activeCh = getActiveVoiceChannelIdNow();
                    if (activeCh) return activeCh;
                    try {
                        var m = String(window.location && window.location.pathname || "").match(/^\/channels\/(?:@me|\d+)\/(\d+)/);
                        if (m && m[1]) return m[1];
                    } catch (_) {}
                    return String((identifyData && identifyData.server_id) || "");
                }

                function createVoiceProxy(url, protocols) {
                    // Pure-JS WebSocket-compatible proxy (NEVER Object.create(EventTarget.prototype), which throws
                    // Illegal invocation in iOS WebKit and fails `instanceof WebSocket`!)
                    var self = {
                        __landerVoiceProxy: true,
                        url: String(url),
                        protocol: "",
                        extensions: "",
                        bufferedAmount: 0,
                        binaryType: "arraybuffer",
                        readyState: 0, // CONNECTING
                        onopen: null,
                        onmessage: null,
                        onerror: null,
                        onclose: null,
                        CONNECTING: 0,
                        OPEN: 1,
                        CLOSING: 2,
                        CLOSED: 3
                    };

                    var listeners = Object.create(null);
                    self.addEventListener = function (t, fn) {
                        if (typeof t !== "string" || typeof fn !== "function") return;
                        if (!listeners[t]) listeners[t] = [];
                        if (listeners[t].indexOf(fn) === -1) listeners[t].push(fn);
                    };
                    self.removeEventListener = function (t, fn) {
                        if (!listeners[t]) return;
                        listeners[t] = listeners[t].filter(function (f) { return f !== fn; });
                    };
                    self.dispatchEvent = function (ev) {
                        if (!ev || !ev.type) return true;
                        emit(ev.type, ev);
                        return true;
                    };
                    function emit(type, ev) {
                        try { if (typeof self["on" + type] === "function") self["on" + type].call(self, ev); } catch (_) {}
                        var arr = listeners[type] ? listeners[type].slice() : [];
                        for (var i = 0; i < arr.length; i++) {
                            try { arr[i].call(self, ev); } catch (_) {}
                        }
                    }
                    function deliverJSON(obj) {
                        if (self.readyState !== 1) return;
                        try {
                            var raw = (typeof obj === "string") ? obj : JSON.stringify(obj);
                            emit("message", new MessageEvent("message", { data: raw }));
                        } catch (_) {}
                    }

                    var lastOp1Data = "";
                    var deliveredOp1Data = "";
                    var op1AudioCodec = "opus";
                    var op1VideoCodec = "H264";
                    var nativeConnected = false;
                    var nativeMediaSessionId = "";
                    var nativeDaveProto = 1;
                    var identified = false;
                    var closedByUser = false;
                    var connectWatchdog = null;
                    var currentPollMs = 80;
                    var endpointHost = "";
                    var gatewayVersion = 9;
                    try {
                        var parsedUrl = new URL(String(url));
                        endpointHost = parsedUrl.host;
                        var vParam = parseInt(parsedUrl.searchParams.get("v") || "9", 10);
                        if (vParam >= 8) gatewayVersion = Math.min(9, vParam);
                    } catch (_) {}

                    function clearVirtualVoiceState() {
                        if (window.__landerActiveVoiceProxy === self) {
                            window.__landerActiveVoiceProxy = null;
                            window.__landerNativeOp4Delivered = false;
                            window.__landerVirtualVoicePC = null;
                            window.__landerDiscordWebSpeaking = false;
                            window.__landerDiscordWebSpeakingKnown = false;
                            window.__landerDiscordVadLoopAliveAt = 0;
                        }
                        if (typeof window.__landerClearAllRemoteSpeaking === "function") {
                            try { window.__landerClearAllRemoteSpeaking(); } catch (_) {}
                        }
                    }

                    function clearTimers() {
                        if (connectWatchdog) { clearTimeout(connectWatchdog); connectWatchdog = null; }
                        if (pollTimer) { clearInterval(pollTimer); pollTimer = null; }
                    }

                    function deliverOp4ForOffer() {
                        if (!nativeConnected || !lastOp1Data || self.readyState !== 1) return;
                        if (lastOp1Data === deliveredOp1Data) return;
                        deliveredOp1Data = lastOp1Data;
                        window.__landerActiveVoiceProxy = self;
                        window.__landerNativeOp4Delivered = true;
                        if (window.__landerLatestVoiceOffer && window.__landerLatestVoiceOffer.pc && window.__landerLatestVoiceOffer.pc.signalingState !== "closed") {
                            window.__landerVirtualVoicePC = window.__landerLatestVoiceOffer.pc;
                        }
                        // Exact 7-line Discord WebRTC op:4 Session Description schema (NO UDP `mode` field!)
                        // CRITICAL (v12.7): MUST pass real DAVE protocol version (>= 1 on normal VCs/DMs) — sending 0 causes
                        // Discord Web's _ensureDaveProtocolVersionAllowed("init", 0) to disconnect IMMEDIATELY with close code 4804!
                        sendNativeTrace("op4_sent", "op:4 SDP (DAVE v" + nativeDaveProto + ") -> virtualizando RTC", false);
                        deliverJSON({
                            op: 4,
                            d: {
                                audio_codec: op1AudioCodec || "opus",
                                video_codec: op1VideoCodec || "H264",
                                media_session_id: nativeMediaSessionId || "a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4",
                                sdp: formatDiscordCompactAnswerSDP(""),
                                keyframe_interval: 0,
                                dave_protocol_version: nativeDaveProto
                            }
                        });
                        if (window.__landerDiscordVadLoopAliveAt && (Date.now() - window.__landerDiscordVadLoopAliveAt) < 1800 && !window.__landerDiscordWebSpeakingKnown) {
                            window.__landerDiscordWebSpeakingKnown = true;
                            syncNativeAudioState();
                        }
                    }

                    function reidentifyAndClose(code, reason) {
                        if (self.readyState >= 2) return;
                        var nowMs = Date.now();
                        if (!window.__landerVoiceReidentifyAt || (nowMs - window.__landerVoiceReidentifyAt) > 12000) {
                            window.__landerVoiceReidentifyCount = 0;
                            window.__landerVoiceReidentifyAt = nowMs;
                        }
                        window.__landerVoiceReidentifyCount = (window.__landerVoiceReidentifyCount || 0) + 1;
                        if (window.__landerVoiceReidentifyCount > 3) {
                            fallbackAndClose("reid_limit");
                            return;
                        }
                        var wasActive = (activeProxy === self);
                        closedByUser = true;
                        self.readyState = 2;
                        clearTimers();
                        var cNum = Number(code || 4006);
                        if (wasActive) {
                            clearVirtualVoiceState();
                            stopFallbackNativeTxTap();
                            // Keep __landerNativeVoiceFallback = false so Discord Web immediately reconnects on SHAKAZ UDP!
                            window.__landerNativeVoiceStats = Object.assign({}, window.__landerNativeVoiceStats, {
                                ready: false, active: false, fallbackReason: ""
                            });
                            var h = getHandler();
                            if (h) {
                                try { h.postMessage({ op: "nativeStop", code: 1000, reason: "" }).catch(function () {}); } catch (_) {}
                            }
                            activeProxy = null;
                        }
                        self.readyState = 3;
                        emit("close", new CloseEvent("close", { code: cNum, reason: String(reason || ""), wasClean: false }));
                    }

                    function fallbackAndClose(reason) {
                        var wasActive = (activeProxy === self);
                        clearTimers();
                        var rStr = String(reason || "fallback");
                        if (wasActive) {
                            clearVirtualVoiceState();
                            stopFallbackNativeTxTap();
                            window.__landerNativeVoiceFallback = true;
                            window.__landerNativeVoiceFallbackAt = Date.now();
                            window.__landerNativeVoiceStats = Object.assign({}, window.__landerNativeVoiceStats, {
                                ready: false, active: false, fallbackReason: rStr
                            });
                            var h = getHandler();
                            if (h) { try { h.postMessage({ op: "nativeStop", code: 4000, reason: rStr }).catch(function () {}); } catch (_) {} }
                            activeProxy = null;
                        }
                        if (self.readyState < 3) {
                            self.readyState = 3;
                            emit("close", new CloseEvent("close", { code: 4000, reason: rStr, wasClean: false }));
                        }
                    }

                    function schedulePolling(intervalMs) {
                        if (pollTimer) clearInterval(pollTimer);
                        currentPollMs = intervalMs;
                        pollTimer = setInterval(function () {
                            if (self.readyState !== 1 || activeProxy !== self) {
                                clearTimers();
                                return;
                            }
                            if (nativeConnected) {
                                var wantMs = (document.hidden || window.__landerDualDCBg) ? 1500 : 380;
                                if (currentPollMs !== wantMs) {
                                    schedulePolling(wantMs);
                                    return;
                                }
                                // If DC #1's local AnalyserNode loop paused (e.g. backgrounded while using DC #2),
                                // hand VAD control cleanly back to Swift's synced vadThresholdDb / 0 dB cutoff!
                                if (window.__landerDiscordWebSpeakingKnown && window.__landerDiscordVadLoopAliveAt > 0 && (Date.now() - window.__landerDiscordVadLoopAliveAt) > 2200) {
                                    window.__landerDiscordWebSpeakingKnown = false;
                                    syncNativeAudioState();
                                }
                            }
                            var h = getHandler();
                            if (!h) { fallbackAndClose("no_handler"); return; }
                            try {
                                h.postMessage({ op: "nativePoll" }).then(function (res) {
                                    if (!res || !res.ok || self.readyState !== 1) return;
                                    var parsed = {};
                                    try { parsed = JSON.parse(res.stats || "{}"); } catch (_) {}
                                    window.__landerNativeVoiceStats = Object.assign(parsed, {
                                        ready: Boolean(res.ready),
                                        active: Boolean(res.active),
                                        fallbackReason: ""
                                    });
                                    if (res.ready) {
                                        ensureFallbackNativeTxTap();
                                    }
                                    var evts = Array.isArray(res.events) ? res.events : [];
                                    for (var i = 0; i < evts.length; i++) {
                                        var ev = evts[i];
                                        if (!ev) continue;
                                        if (ev.type === "fallback") {
                                            fallbackAndClose(ev.reason || "native_err");
                                            return;
                                        }
                                        if (ev.type === "reconnect") {
                                            reidentifyAndClose(ev.code || 4006, ev.reason || "native_reconnect");
                                            return;
                                        }
                                        if (ev.type === "status" && ev.state === "stopped" && nativeConnected) {
                                            reidentifyAndClose(4006, "native_stopped");
                                            return;
                                        }
                                        if (ev.type === "status" && ev.state === "connected") {
                                            nativeConnected = true;
                                            self.__landerNativeConnected = true;
                                            window.__landerVoiceReidentifyCount = 0;
                                            if (typeof ev.mediaSessionId === "string" && ev.mediaSessionId) {
                                                nativeMediaSessionId = ev.mediaSessionId;
                                            }
                                            if (typeof ev.daveProto === "number" && ev.daveProto >= 0) {
                                                nativeDaveProto = ev.daveProto;
                                            }
                                            if (connectWatchdog) { clearTimeout(connectWatchdog); connectWatchdog = null; }
                                            schedulePolling((document.hidden || window.__landerDualDCBg) ? 1500 : 380);
                                            if (typeof window.__landerSyncFromMediaEngineStore === "function") {
                                                try { window.__landerSyncFromMediaEngineStore(); } catch (_) {}
                                            } else if (typeof window.__landerParseMediaEngine === "function" && typeof window.__landerApplyMediaEngineSnapshot === "function") {
                                                try {
                                                    var snapOnConn = window.__landerParseMediaEngine(window.localStorage && window.localStorage.getItem("MediaEngineStore"));
                                                    if (snapOnConn) window.__landerApplyMediaEngineSnapshot(snapOnConn);
                                                } catch (_) {}
                                            }
                                            syncNativeAudioState();
                                            if (typeof window.__landerSyncAllUsersAudioToNative === "function") {
                                                try { window.__landerSyncAllUsersAudioToNative(); } catch (_) {}
                                            }
                                            ensureFallbackNativeTxTap();
                                            deliverOp4ForOffer();
                                        }
                                        if (ev.type === "selfSpeaking" && typeof ev.speaking === "boolean") {
                                            window.__landerNativeSelfSpeaking = ev.speaking;
                                            // v12.30: In manual sensitivity mode, drive DC 1's green ring 1:1 from native SHAKAZ UDP TX!
                                            if (window.__landerDiscordVadAuto === false && window.__landerSelfUserId) {
                                                try {
                                                    var dispSelf = window.__landerFluxDispatcher
                                                        || (window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher)
                                                        || null;
                                                    if (dispSelf && typeof dispSelf.dispatch === "function") {
                                                        var fnSelf = dispSelf.__landerOrigDispatch || dispSelf.dispatch.bind(dispSelf);
                                                        fnSelf({
                                                            type: "SPEAKING",
                                                            context: "default",
                                                            userId: String(window.__landerSelfUserId),
                                                            speakingFlags: ev.speaking ? 1 : 0
                                                        });
                                                    }
                                                } catch (_) {}
                                            }
                                        }
                                        if (ev.type === "ws_relay" && typeof ev.raw === "string") {
                                            try {
                                                var parsedMsg = JSON.parse(ev.raw);
                                                if (parsedMsg.op === 2 || parsedMsg.op === 5 || parsedMsg.op === 11 || parsedMsg.op === 13 || parsedMsg.op === 18 || parsedMsg.op === 20) {
                                                    deliverJSON(ev.raw);
                                                }
                                                if (parsedMsg.op === 11 && parsedMsg.d && Array.isArray(parsedMsg.d.user_ids)) {
                                                    if (typeof window.__landerSyncAllUsersAudioToNative === "function") {
                                                        try { window.__landerSyncAllUsersAudioToNative(parsedMsg.d.user_ids); } catch (_) {}
                                                    }
                                                } else if (parsedMsg.op === 5 && parsedMsg.d && parsedMsg.d.user_id) {
                                                    var spkUid = String(parsedMsg.d.user_id);
                                                    if (window.__landerKnownVoiceUserIds && !window.__landerKnownVoiceUserIds.has(spkUid)) {
                                                        if (typeof window.__landerSyncUserAudioToNative === "function") {
                                                            try { window.__landerSyncUserAudioToNative(spkUid); } catch (_) {}
                                                        }
                                                    }
                                                    if (typeof window.__landerDispatchRemoteSpeaking === "function") {
                                                        try { window.__landerDispatchRemoteSpeaking(spkUid, parsedMsg.d.speaking); } catch (_) {}
                                                    }
                                                } else if (parsedMsg.op === 13 && parsedMsg.d && parsedMsg.d.user_id) {
                                                    if (typeof window.__landerDispatchRemoteSpeaking === "function") {
                                                        try { window.__landerDispatchRemoteSpeaking(String(parsedMsg.d.user_id), 0); } catch (_) {}
                                                    }
                                                }
                                            } catch (_) {}
                                        }
                                    }
                                }).catch(function () {});
                            } catch (_) {}
                        }, intervalMs);
                    }

                    self.send = function (data) {
                        if (self.readyState !== 1) return;
                        if (typeof data !== "string") return;
                        var msg = null;
                        try { msg = JSON.parse(data); } catch (_) { return; }
                        if (!msg || typeof msg.op !== "number") return;
                        if (msg.op === 0 && msg.d && !identified) {
                            identified = true;
                            window.__landerDiscordWebSpeaking = false;
                            window.__landerDiscordWebSpeakingKnown = false;
                            window.__landerDiscordVadLoopAliveAt = 0;
                            if (msg.d.user_id) window.__landerSelfUserId = String(msg.d.user_id);
                            var h = getHandler();
                            if (!h) { fallbackAndClose("no_bridge"); return; }
                            var chId = resolveVoiceChannelId(msg.d);
                            try {
                                h.postMessage({
                                    op: "nativeStart",
                                    endpoint: endpointHost,
                                    serverId: String(msg.d.server_id || ""),
                                    channelId: chId,
                                    userId: String(msg.d.user_id || ""),
                                    sessionId: String(msg.d.session_id || ""),
                                    token: String(msg.d.token || ""),
                                    gatewayVersion: gatewayVersion
                                }).catch(function () { fallbackAndClose("start_failed"); });
                            } catch (_) { fallbackAndClose("start_exc"); return; }
                            schedulePolling(80);
                            connectWatchdog = setTimeout(function () {
                                if (!nativeConnected && !window.__landerNativeVoiceStats.ready) {
                                    fallbackAndClose("connect_timeout");
                                }
                            }, 10500);
                        } else if (msg.op === 1 && msg.d) {
                            if (Array.isArray(msg.d.codecs)) {
                                var pickedVideo = false;
                                for (var ci = 0; ci < msg.d.codecs.length; ci++) {
                                    var c = msg.d.codecs[ci];
                                    if (!c || !c.name) continue;
                                    if (c.type === "audio") op1AudioCodec = String(c.name);
                                    else if (c.type === "video" && !pickedVideo) {
                                        op1VideoCodec = String(c.name);
                                        pickedVideo = true;
                                    }
                                }
                            }
                            var sdpStr = (typeof msg.d.sdp === "string" && msg.d.sdp)
                                ? msg.d.sdp
                                : (typeof msg.d.data === "string" ? msg.d.data : "op1_ready");
                            lastOp1Data = sdpStr;
                            sendNativeTrace("op1_webrtc", "Recibido op:1 WebRTC de Discord Web", false);
                            deliverOp4ForOffer();
                        } else if (msg.op === 3) {
                            var isV8Obj = (gatewayVersion >= 8) || (msg.d && typeof msg.d === "object");
                            var tVal = (msg.d && typeof msg.d === "object" && msg.d.t !== undefined) ? msg.d.t : msg.d;
                            var nonce = tVal || Date.now();
                            deliverJSON({ op: 6, d: isV8Obj ? { t: nonce } : nonce });
                        } else if (msg.op === 5 && msg.d) {
                            // v12.27 1:1 SPEAKING LOCK: Discord Web's exact speaking decision (Input Sensitivity 0..-100 dB,
                            // Auto Sensitivity, Krisp, PTT & Mute) drives SHAKAZ UDP TX directly so DC 1's green ring and
                            // what other users hear match 100% with ZERO ghost voice and ZERO choppy cuts!
                            var spkBool = Boolean(msg.d.speaking);
                            var spkChanged = (window.__landerDiscordWebSpeaking !== spkBool) || !window.__landerDiscordWebSpeakingKnown;
                            window.__landerDiscordWebSpeaking = spkBool;
                            window.__landerDiscordWebSpeakingKnown = true;
                            if (spkChanged) syncNativeAudioState();
                        } else if (msg.op === 7) {
                            // v12.21: Handle Discord Voice Gateway Resume cleanly -> close with 4006 (NO fallback)
                            // so Discord Web immediately sends fresh op:0 Identify -> reconnects on SHAKAZ UDP in <250ms!
                            sendNativeTrace("ws_resume_reid", "Resume op:7 -> re-identificando SHAKAZ UDP", false);
                            reidentifyAndClose(4006, "resume_reidentify");
                        } else if (msg.op === 16) {
                            deliverJSON({ op: 16, d: { voice: "0.9.56", rtc_worker: "0.5.41" } });
                        }
                    };

                    self.close = function (code, reason) {
                        if (self.readyState >= 2) return;
                        var wasActive = (activeProxy === self);
                        closedByUser = true;
                        self.readyState = 2;
                        clearTimers();
                        var cNum = Number(code || 1000);
                        if (wasActive) {
                            clearVirtualVoiceState();
                            stopFallbackNativeTxTap();
                            // Only internal Discord client errors (4800..4899) allow temporary WebKit fallback.
                            // Recoverable Voice Gateway codes (4006/4009/4014/4015) MUST NOT poison SHAKAZ UDP!
                            if (cNum >= 4800 && cNum <= 4899) {
                                window.__landerNativeVoiceFallback = true;
                                window.__landerNativeVoiceFallbackAt = Date.now();
                            }
                            var isRecoverable = (cNum === 1000 || cNum === 1001 || cNum === 4006 || cNum === 4009 || cNum === 4014 || cNum === 4015);
                            var errInfo = (!isRecoverable && cNum >= 4000)
                                ? ("ws_close_" + cNum + (window.__landerLastSRDError ? ("_" + window.__landerLastSRDError) : ""))
                                : "";
                            window.__landerNativeVoiceStats = Object.assign({}, window.__landerNativeVoiceStats, {
                                ready: false, active: false, fallbackReason: errInfo
                            });
                            var h = getHandler();
                            if (h) {
                                try {
                                    h.postMessage({ op: "nativeStop", code: isRecoverable ? 1000 : cNum, reason: errInfo }).catch(function () {});
                                } catch (_) {}
                            }
                            activeProxy = null;
                        }
                        self.readyState = 3;
                        emit("close", new CloseEvent("close", { code: cNum, reason: reason || "", wasClean: cNum === 1000 }));
                    };

                    // v12.21: Swap activeProxy FIRST so closing prevProxy sees wasActive === false
                    // and NEVER races an async nativeStop against the new proxy's nativeStart!
                    var prevProxy = activeProxy;
                    activeProxy = self;
                    if (prevProxy && prevProxy.readyState < 3) {
                        try { prevProxy.close(1000, "replaced"); } catch (_) {}
                    }
                    window.__landerActiveVoiceProxy = self;
                    window.__landerNativeOp4Delivered = false;
                    window.__landerVirtualVoicePC = null;
                    window.__yexVoiceWS = self;

                    setTimeout(function () {
                        if (closedByUser || self.readyState !== 0) return;
                        self.readyState = 1;
                        emit("open", new Event("open"));
                        deliverJSON({ op: 8, d: { v: gatewayVersion, heartbeat_interval: 13750 } });
                    }, 10);

                    return self;
                }

                function WrappedVoiceWebSocket(url, protocols) {
                    var u = String(url || "");
                    var isVoiceMedia = /^\s*wss:\/\/[^/]*\.discord\.media(?::\d+)?(?:\/|\?|$)/i.test(u);
                    // Auto-clear transient fallback after 15s so a single hiccup never locks out Native Voice
                    if (window.__landerNativeVoiceFallback && window.__landerNativeVoiceFallbackAt > 0 && (Date.now() - window.__landerNativeVoiceFallbackAt) > 15000) {
                        window.__landerNativeVoiceFallback = false;
                        window.__landerNativeVoiceFallbackAt = 0;
                    }
                    if (isVoiceMedia) {
                        if (window.__landerNativeVoiceEnabled === true) {
                            // v12.21: Only skip interception for a secondary Go Live stream WS when the primary
                            // SHAKAZ UDP voice session is genuinely CONNECTED & READY.
                            var hasLiveVoiceProxy = Boolean(
                                activeProxy &&
                                activeProxy.readyState === 1 &&
                                activeProxy.__landerNativeConnected === true &&
                                window.__landerNativeVoiceStats &&
                                window.__landerNativeVoiceStats.ready === true &&
                                window.__landerNativeVoiceStats.active === true
                            );
                            var hasHandlerNow = Boolean(getHandler());
                            if (!hasLiveVoiceProxy && hasHandlerNow && window.__landerNativeVoiceFallback !== true) {
                                sendNativeTrace("ws_intercept", "Interceptando " + u.replace(/^wss:\/\//i, "").split("/")[0], false);
                                return createVoiceProxy(url, protocols);
                            }
                            if (!hasHandlerNow) {
                                sendNativeTrace("ws_skip", "Omitido (no_handler)", true);
                            }
                        } else {
                            // v12.31 SAFARI REAL WEBRTC MODE: pass voice WS 100% natively to Discord WebRTC,
                            // tracking the primary voice socket only so toggling Shakaz UDP ON mid-call can reconnect cleanly!
                            var realWs = protocols !== undefined ? new NativeWS(url, protocols) : new NativeWS(url);
                            if (!activeRealVoiceWS || activeRealVoiceWS.readyState >= 2) {
                                activeRealVoiceWS = realWs;
                                try {
                                    realWs.addEventListener("close", function () {
                                        if (activeRealVoiceWS === realWs) activeRealVoiceWS = null;
                                    }, { once: true });
                                } catch (_) {}
                            }
                            return realWs;
                        }
                    }
                    return protocols !== undefined ? new NativeWS(url, protocols) : new NativeWS(url);
                }
                WrappedVoiceWebSocket.prototype = NativeWS.prototype;
                WrappedVoiceWebSocket.CONNECTING = NativeWS.CONNECTING;
                WrappedVoiceWebSocket.OPEN = NativeWS.OPEN;
                WrappedVoiceWebSocket.CLOSING = NativeWS.CLOSING;
                WrappedVoiceWebSocket.CLOSED = NativeWS.CLOSED;
                try {
                    Object.defineProperty(WrappedVoiceWebSocket, Symbol.hasInstance, {
                        value: function (inst) {
                            return Boolean(inst && (inst.__landerVoiceProxy === true || (inst instanceof NativeWS)));
                        }
                    });
                } catch (_) {}
                // Lock window.WebSocket so NO legacy Lander Guard lander_hook.js can overwrite our clean-slate Voice v8/v9 engine!
                Object.defineProperty(window, "WebSocket", {
                    configurable: false,
                    writable: false,
                    value: WrappedVoiceWebSocket
                });
            })();

            function registerTrackedPC(pc) {
                if (!pc || pc.__landerSelfLoopback || pc.__landerTrackedPC) return;
                pc.__landerTrackedPC = true;
                pc.__landerGatheredCandidates = [];
                try {
                    pc.addEventListener("icecandidate", function (ev) {
                        if (ev && ev.candidate && pc.__landerGatheredCandidates.length < 32) {
                            pc.__landerGatheredCandidates.push(ev.candidate);
                        }
                    });
                } catch (_) {}
                window.__landerAllPCs.add(pc);
                if (typeof window.__landerCleanupPreviousVC === "function") {
                    window.__landerCleanupPreviousVC(pc);
                }
                if (typeof window.__landerAttachShakazToPC === "function") {
                    window.__landerAttachShakazToPC(pc);
                }
                // v12.13 GO LIVE QUALITY: the screen-share sender is created AFTER the PC connected, so the old
                // one-shot unlock never touched it (WebRTC then starts at ~300 kbps and downscales to 320p).
                // Re-apply on every (re)negotiation / track attach with retries until encodings exist.
                pc.__landerApplyScreenShareBitrate = () => {
                    try {
                        const senders = typeof pc.getSenders === "function" ? pc.getSenders() : [];
                        for (const s of senders) {
                            if (!s || !s.track || s.track.kind !== "video" || !s.track.__landerIsScreenShare) continue;
                            if (typeof s.getParameters !== "function" || typeof s.setParameters !== "function") continue;
                            const params = s.getParameters();
                            if (!params || !Array.isArray(params.encodings) || params.encodings.length === 0) continue;
                            let tw = 1280;
                            try { tw = Math.max(Number(s.track.getSettings().width) || 1280, 640); } catch (_) {}
                            const bps = tw >= 1800 ? 8000000 : (tw >= 1200 ? 5500000 : 3500000);
                            const enc = params.encodings[0];
                            if (params.degradationPreference === "maintain-resolution" && enc.maxBitrate === bps && enc.scaleResolutionDownBy === 1.0) continue;
                            params.degradationPreference = "maintain-resolution";
                            enc.scaleResolutionDownBy = 1.0;
                            enc.maxBitrate = bps;
                            try { enc.networkPriority = "high"; enc.priority = "high"; } catch (_) {}
                            s.setParameters(params).catch(() => {});
                        }
                    } catch (_) {}
                };
                pc.__landerScheduleScreenShareBitrate = () => {
                    for (const d of [0, 250, 900, 2200, 5000, 10000]) {
                        setTimeout(() => { if (pc.__landerApplyScreenShareBitrate) pc.__landerApplyScreenShareBitrate(); }, d);
                    }
                };
                try {
                    pc.addEventListener("negotiationneeded", () => pc.__landerScheduleScreenShareBitrate());
                    pc.addEventListener("signalingstatechange", () => {
                        if (pc.signalingState === "stable") pc.__landerScheduleScreenShareBitrate();
                    });
                } catch (_) {}
                const applyBitrateCapUnlock = () => {
                    if (pc.__landerBitrateApplied) { pc.__landerScheduleScreenShareBitrate(); return; }
                    pc.__landerBitrateApplied = true;
                    try {
                        const senders = typeof pc.getSenders === "function" ? pc.getSenders() : [];
                        for (const s of senders) {
                            if (!s || !s.track || typeof s.getParameters !== "function" || typeof s.setParameters !== "function") continue;
                            const wantAudio510k = Boolean(
                                window.__landerNativeVoiceEnabled === true ||
                                window.__landerHookDspEngaged === true ||
                                (VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled && (VOICE_X10_CONFIG.overdrive || Number(VOICE_X10_CONFIG.gain || 1.0) > 1.05))
                            );
                            if (s.track.kind === "audio" && wantAudio510k) {
                                try {
                                    const bps = Math.max(64000, Math.min(510000, Math.round(Number(VOICE_X10_CONFIG.bitrateKbps || 510)) * 1000));
                                    const params = s.getParameters();
                                    if (params && Array.isArray(params.encodings) && params.encodings.length > 0 && params.encodings[0].maxBitrate !== bps) {
                                        params.encodings[0].maxBitrate = bps;
                                        s.setParameters(params).catch(() => {});
                                    }
                                } catch (_) {}
                            } else if (s.track.kind === "video" && s.track.__landerIsScreenShare) {
                                try {
                                    const params = s.getParameters();
                                    if (params && Array.isArray(params.encodings) && params.encodings.length > 0) {
                                        params.degradationPreference = "maintain-resolution";
                                        params.encodings[0].scaleResolutionDownBy = 1.0;
                                        params.encodings[0].maxBitrate = Math.max(Number(params.encodings[0].maxBitrate) || 0, 4500000);
                                        s.setParameters(params).catch(() => {});
                                    }
                                } catch (_) {}
                            }
                        }
                    } catch (_) {}
                };
                try {
                    pc.addEventListener("connectionstatechange", () => {
                        if (pc.connectionState === "closed" || pc.connectionState === "failed") {
                            window.__landerAllPCs.delete(pc);
                            syncAudioSessionState();
                        } else if (pc.connectionState === "connected") {
                            applyBitrateCapUnlock();
                            if (typeof window.__landerSyncWebKitVadGate === "function") {
                                try { window.__landerSyncWebKitVadGate(); } catch (_) {}
                            }
                        }
                    });
                    pc.addEventListener("iceconnectionstatechange", () => {
                        if (pc.iceConnectionState === "closed" || pc.iceConnectionState === "failed") {
                            window.__landerAllPCs.delete(pc);
                            syncAudioSessionState();
                        }
                    });
                } catch (_) {}
            }

            if (typeof RTCPeerConnection !== "undefined" && RTCPeerConnection.prototype && !RTCPeerConnection.prototype.__landerX10SDPWrapped) {
                RTCPeerConnection.prototype.__landerX10SDPWrapped = true;
                for (const trackMethod of ["addTrack", "addTransceiver"]) {
                    const origTrackFn = RTCPeerConnection.prototype[trackMethod];
                    if (typeof origTrackFn !== "function") continue;
                    RTCPeerConnection.prototype[trackMethod] = function (...args) {
                        const res = origTrackFn.apply(this, args);
                        if (this && !this.__landerSelfLoopback) {
                            registerTrackedPC(this);
                            try {
                                const a0 = args[0];
                                const tk = (a0 && a0.kind) ? a0 : null;
                                if (tk && tk.kind === "video" && tk.__landerIsScreenShare && this.__landerScheduleScreenShareBitrate) {
                                    this.__landerScheduleScreenShareBitrate();
                                }
                            } catch (_) {}
                            if (typeof window.__landerAttachDirectShakazNow === "function") {
                                const pcRef = this;
                                Promise.resolve().then(() => {
                                    try { window.__landerAttachDirectShakazNow(pcRef); } catch (_) {}
                                });
                            }
                        }
                        return res;
                    };
                }
                // v10.19 CROWDED-VC FIX: Patch Opus 510kbps stereo + DTX-OFF ONLY on UPLINK (setLocalDescription)!
                // Leaving DOWNLINK (setRemoteDescription) native prevents iOS WebKit libwebrtc from allocating
                // 20-60 full 510k stereo DTX-off decoders & NetEQ buffers when many users are in VC (stopping both
                // crowded-VC Jetsam crashes AND CoreAudio playout deadlocks / total silence!).
                function mungeDownlinkStereoOnlySDP(sdp) {
                    if (typeof sdp !== "string" || !sdp) return sdp;
                    const wantHighDownlink = Boolean(
                        window.__landerNativeVoiceEnabled === true ||
                        window.__landerHookDspEngaged === true ||
                        (VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled && (VOICE_X10_CONFIG.overdrive || Number(VOICE_X10_CONFIG.gain || 1.0) > 1.05))
                    );
                    if (!wantHighDownlink) return sdp;
                    const sep = sdp.indexOf("\r\n") !== -1 ? "\r\n" : "\n";
                    const lines = sdp.split(sep);
                    const opusPayloads = [];
                    for (let i = 0; i < lines.length; i++) {
                        const m = lines[i].match(/^a=rtpmap:(\d+)\s+opus\/48000(?:\/2)?(?:\s|$)/i);
                        if (m && opusPayloads.indexOf(m[1]) === -1) {
                            opusPayloads.push(m[1]);
                        }
                    }
                    if (opusPayloads.length === 0) return sdp;
                    let changed = false;
                    for (const pl of opusPayloads) {
                        const fmtpPrefix = "a=fmtp:" + pl + " ";
                        let found = false;
                        for (let i = 0; i < lines.length; i++) {
                            if (lines[i].startsWith(fmtpPrefix)) {
                                found = true;
                                if (!/(?:^|;)stereo=1(?:;|$)/.test(lines[i].slice(fmtpPrefix.length))) {
                                    const clean = lines[i].slice(fmtpPrefix.length).replace(/(?:^|;)stereo=\d+/g, "").replace(/^;/, "");
                                    lines[i] = fmtpPrefix + (clean ? clean + ";stereo=1" : "stereo=1");
                                    changed = true;
                                }
                                break;
                            }
                        }
                        if (!found) {
                            const rtpmapIdx = lines.findIndex((l) => l.startsWith("a=rtpmap:" + pl + " "));
                            if (rtpmapIdx !== -1) {
                                lines.splice(rtpmapIdx + 1, 0, fmtpPrefix + "stereo=1");
                                changed = true;
                            }
                        }
                    }
                    return changed ? lines.join(sep) : sdp;
                }

                for (const methodName of ["setLocalDescription", "setRemoteDescription"]) {
                    const origFn = RTCPeerConnection.prototype[methodName];
                    if (typeof origFn !== "function") continue;
                    const isLocal = (methodName === "setLocalDescription");
                    RTCPeerConnection.prototype[methodName] = function (desc, ...rest) {
                        if (this && this.__landerSelfLoopback) {
                            return origFn.call(this, desc, ...rest);
                        }
                        registerTrackedPC(this);
                        try {
                            // v12.6: Renegotiation path for an already-virtualized voice channel PC (e.g. users joining/leaving VC)
                            if (this && this.__landerVirtState) {
                                const st = this.__landerVirtState;
                                if (isLocal) {
                                    const nextLocal = (desc && typeof desc.sdp === "string")
                                        ? { type: desc.type || "offer", sdp: mungeOpusStereoSDP(desc.sdp) || desc.sdp }
                                        : (st.localDesc || { type: "offer", sdp: "" });
                                    st.localDesc = nextLocal;
                                    st.signalingState = (nextLocal.type === "offer") ? "have-local-offer" : "stable";
                                    const selfPC = this;
                                    setTimeout(() => {
                                        if (!st.closed) {
                                            try { selfPC.dispatchEvent(new Event("signalingstatechange")); } catch (_) {}
                                        }
                                    }, 5);
                                    return Promise.resolve();
                                } else if (typeof window.__landerVirtualizeVoicePC === "function") {
                                    return window.__landerVirtualizeVoicePC(this, desc);
                                }
                            }
                            if (desc && typeof desc.sdp === "string") {
                                // v12.6: Deterministic virtualization for the voice channel PC once Shakaz Native UDP delivered op:4
                                // Eliminates iOS WKWebView .local mDNS loopback stalls & "Reconectando -> fallback WebKit" loops!
                                if (!isLocal && desc.type === "answer") {
                                    const proxyLive = Boolean(
                                        window.__landerActiveVoiceProxy &&
                                        window.__landerActiveVoiceProxy.readyState === 1 &&
                                        window.__landerNativeOp4Delivered === true
                                    );
                                    const isTargetVoicePC =
                                        (window.__landerVirtualVoicePC === this) ||
                                        (!window.__landerVirtualVoicePC && (!window.__landerLatestVoiceOffer || window.__landerLatestVoiceOffer.pc === this));
                                    if (proxyLive && isTargetVoicePC && typeof window.__landerVirtualizeVoicePC === "function") {
                                        window.__landerVirtualVoicePC = this;
                                        return window.__landerVirtualizeVoicePC(this, desc);
                                    }
                                }
                                const patchedSdp = isLocal
                                    ? mungeOpusStereoSDP(desc.sdp)
                                    : mungeDownlinkStereoOnlySDP(desc.sdp);
                                const effectiveSdp = patchedSdp || desc.sdp;
                                // Capture the REAL unstripped RFC 4566 Offer SDP for the voice channel PC (never overwrite with Go Live 2nd PC)
                                const hasOtherVirtPC = Boolean(
                                    window.__landerVirtualVoicePC &&
                                    window.__landerVirtualVoicePC !== this &&
                                    window.__landerVirtualVoicePC.connectionState !== "closed"
                                );
                                if (isLocal && !hasOtherVirtPC && (desc.type === "offer" || !desc.type) && effectiveSdp.indexOf("v=0") === 0 && effectiveSdp.indexOf("m=audio ") !== -1) {
                                    window.__landerLatestVoiceOffer = { pc: this, offerSDP: effectiveSdp, ts: Date.now() };
                                }
                                if (patchedSdp && patchedSdp !== desc.sdp) {
                                    const nextDesc = { type: desc.type, sdp: patchedSdp };
                                    return origFn.call(this, nextDesc, ...rest);
                                }
                            } else if (isLocal) {
                                // Implicit setLocalDescription() without arguments (modern WebRTC): capture resolved offer SDP!
                                const selfPC = this;
                                const p = origFn.call(selfPC, desc, ...rest);
                                if (p && typeof p.then === "function") {
                                    p.then(() => {
                                        try {
                                            const hasOtherVirtPC = Boolean(
                                                window.__landerVirtualVoicePC &&
                                                window.__landerVirtualVoicePC !== selfPC &&
                                                window.__landerVirtualVoicePC.connectionState !== "closed"
                                            );
                                            const ld = selfPC.localDescription;
                                            if (!hasOtherVirtPC && ld && ld.type === "offer" && typeof ld.sdp === "string" && ld.sdp.indexOf("v=0") === 0 && ld.sdp.indexOf("m=audio ") !== -1) {
                                                window.__landerLatestVoiceOffer = { pc: selfPC, offerSDP: ld.sdp, ts: Date.now() };
                                            }
                                        } catch (_) {}
                                    }, () => {});
                                }
                                return p;
                            }
                        } catch (_) {}
                        return origFn.call(this, desc, ...rest);
                    };
                }
            }

            let KRISP_CONFIG = { enabled: false, noiseGateDB: -45.0 };
            window.__landerKrispConfig = KRISP_CONFIG;
            window.__landerUpdateKrisp = function (cfg) {
                if (!cfg || typeof cfg !== "object") return;
                KRISP_CONFIG.enabled = Boolean(cfg.enabled);
                if (typeof cfg.noiseGateDB === "number" && Number.isFinite(cfg.noiseGateDB)) {
                    KRISP_CONFIG.noiseGateDB = Math.max(-70.0, Math.min(-10.0, cfg.noiseGateDB));
                }
                window.__landerKrispConfig = Object.assign({}, KRISP_CONFIG);
                try {
                    if (window.__landerHookBridge && typeof window.__landerHookBridge.syncKrisp === "function") {
                        window.__landerHookBridge.syncKrisp(KRISP_CONFIG);
                    }
                } catch (_) {}
            };

            // v12.36.2: Detect whether Discord's Krisp WASM AudioWorklet actually loaded in WKWebView.
            // If user has Krisp selected in Discord UI but WKWebView couldn't boot Krisp WASM,
            // keep hardware noiseSuppression=true so Apple VoiceProcessingIO still kills fan/room noise!
            window.__landerDiscordKrispLoaded = Boolean(window.__landerDiscordKrispLoaded);
            try {
                if (typeof AudioWorklet !== "undefined" && AudioWorklet.prototype && typeof AudioWorklet.prototype.addModule === "function" && !AudioWorklet.prototype.__landerKrispSniff) {
                    AudioWorklet.prototype.__landerKrispSniff = true;
                    const origAddMod = AudioWorklet.prototype.addModule;
                    AudioWorklet.prototype.addModule = function (moduleURL) {
                        const urlStr = String(moduleURL || "").toLowerCase();
                        const isKrispMod = urlStr.indexOf("krisp") !== -1;
                        const p = origAddMod.apply(this, arguments);
                        if (isKrispMod && p && typeof p.then === "function") {
                            p.then(() => {
                                window.__landerDiscordKrispLoaded = true;
                                if (typeof window.__landerSyncNativeMicDsp === "function") {
                                    try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                                }
                            }).catch(() => {});
                        }
                        return p;
                    };
                }
            } catch (_) {}

            function buildUncappedAudioConstraints(constraints) {
                if (!constraints || !constraints.audio) {
                    return constraints;
                }
                const x10Gain = Number((VOICE_X10_CONFIG && VOICE_X10_CONFIG.gain) || 1.0);
                const x10Overdrive = Boolean(VOICE_X10_CONFIG && VOICE_X10_CONFIG.overdrive);
                const shakazBypass = Boolean(
                    VOICE_X10_CONFIG &&
                    VOICE_X10_CONFIG.enabled &&
                    (VOICE_X10_CONFIG.bypassProcessing || x10Overdrive || x10Gain > 1.05)
                );
                if (shakazBypass) {
                    const rawAudio = typeof constraints.audio === "object" ? Object.assign({}, constraints.audio) : {};
                    rawAudio.echoCancellation = false;
                    rawAudio.noiseSuppression = false;
                    rawAudio.autoGainControl = false;
                    rawAudio.googAutoGainControl = false;
                    rawAudio.googNoiseSuppression = false;
                    rawAudio.googHighpassFilter = false;
                    rawAudio.googTypingNoiseDetection = false;
                    delete rawAudio.channelCount;
                    delete rawAudio.sampleRate;
                    delete rawAudio.sampleSize;
                    return Object.assign({}, constraints, { audio: rawAudio });
                }
                // v12.35 SAFARI-IDENTICAL CLEAN CONSTRAINTS:
                // Strip desktop-only sampleRate/sampleSize/channelCount/latency/goog* hints that force
                // CoreAudio resampling/muffling in iOS WKWebView, and pass Discord's exact EC/NS/AGC
                // booleans cleanly WITHOUT double-suppressing on top of Krisp WASM!
                if (typeof constraints.audio === "object") {
                    const srcA = constraints.audio;
                    const cleanAudio = Object.assign({}, srcA);
                    const optList = Array.isArray(srcA.optional) ? srcA.optional : [];
                    const extractOptBool = (keys) => {
                        for (const k of keys) {
                            if (typeof srcA[k] === "boolean") return srcA[k];
                            if (srcA[k] && typeof srcA[k] === "object" && typeof srcA[k].exact === "boolean") return srcA[k].exact;
                            if (srcA[k] && typeof srcA[k] === "object" && typeof srcA[k].ideal === "boolean") return srcA[k].ideal;
                        }
                        for (const item of optList) {
                            if (!item || typeof item !== "object") continue;
                            for (const k of keys) {
                                if (typeof item[k] === "boolean") return item[k];
                            }
                        }
                        return null;
                    };
                    const ecVal = extractOptBool(["echoCancellation", "googEchoCancellation", "googEchoCancellation2"]);
                    const nsVal = extractOptBool(["noiseSuppression", "googNoiseSuppression", "googNoiseSuppression2"]);
                    const agcVal = extractOptBool(["autoGainControl", "googAutoGainControl", "googAutoGainControl2"]);
                    if (ecVal !== null) cleanAudio.echoCancellation = ecVal;
                    if (nsVal !== null) cleanAudio.noiseSuppression = nsVal;
                    if (agcVal !== null) cleanAudio.autoGainControl = agcVal;
                    delete cleanAudio.optional;
                    delete cleanAudio.mandatory;
                    delete cleanAudio.sampleRate;
                    delete cleanAudio.sampleSize;
                    delete cleanAudio.channelCount;
                    delete cleanAudio.latency;
                    delete cleanAudio.googEchoCancellation;
                    delete cleanAudio.googEchoCancellation2;
                    delete cleanAudio.googNoiseSuppression;
                    delete cleanAudio.googNoiseSuppression2;
                    delete cleanAudio.googAutoGainControl;
                    delete cleanAudio.googAutoGainControl2;
                    delete cleanAudio.googHighpassFilter;
                    delete cleanAudio.googTypingNoiseDetection;
                    const vpNow = window.__landerDiscordVoicePrefs || {};
                    if (vpNow.noiseCancellation === true && !window.__landerDiscordKrispLoaded && cleanAudio.noiseSuppression === false) {
                        cleanAudio.noiseSuppression = true;
                    }
                    return Object.assign({}, constraints, { audio: cleanAudio });
                }
                return Object.assign({}, constraints, { audio: true });
            }

            if (navigator.mediaDevices && typeof navigator.mediaDevices.getUserMedia === "function") {
                const origGetUserMedia = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);

                function markLocalMicStream(stream) {
                    if (!stream) return stream;
                    try {
                        stream.__landerIsLocalMic = true;
                        const tracks = typeof stream.getAudioTracks === "function" ? stream.getAudioTracks() : [];
                        for (const t of tracks) {
                            if (t) t.__landerIsLocalMic = true;
                        }
                    } catch (_) {}
                    return stream;
                }

                // v12.24 Click-Free Continuous AudioWorkletNode Ring Buffer (with seamless AudioBufferSourceNode fallback)
                // Eliminates 47-nodes/sec createBufferSource() boundary clicks, clock drift, and 64ms hard jumps!
                let nativeMicPacketCount = 0;
                let nativeMicScheduledCount = 0;
                let nativeMicFallbackUntil = 0;
                let nativeMicNextPlayTime = 0.0;
                let nativeMicBusHolder = null;
                let nativeMicDirectTap = null;
                const nativeMicBufferPool = [];
                window.__landerNativeMicTargetSR = 48000;

                const NATIVE_MIC_WORKLET_CODE = [
                    "class LanderNativeMicRingProcessor extends AudioWorkletProcessor {",
                    "  constructor() {",
                    "    super();",
                    "    // v12.37 Broadcast Adaptive Anti-Stutter Ring Buffer (ZERO JS SNR chopper, ZERO 85ms silence drops!)",
                    "    // All studio DSP (Apple Neural Engine AUSoundIsolation / Swift vDSP STFT / Broadcast AGC / Manual Sensitivity Gate)",
                    "    // now runs natively in Swift CoreAudio BEFORE this ring buffer at 20 ms Opus cadence.",
                    "    this.cap = 32768;",
                    "    this.mask = 32767;",
                    "    this.ring = new Float32Array(this.cap);",
                    "    this.rPos = 0;",
                    "    this.wPos = 0;",
                    "    this.avail = 0;",
                    "    this.primed = false;",
                    "    this.lastOut = 0.0;",
                    "    this.prevInSample = 0.0;",
                    "    this.hasPrevIn = false;",
                    "    this.muted = false;",
                    "    this.hardZeroMute = false;",
                    "    this.sr = sampleRate || 48000;",
                    "    this.basePre = Math.max(1536, Math.round(this.sr * 0.072));",
                    "    this.targetPre = this.basePre;",
                    "    this.maxPre = Math.max(6144, Math.round(this.sr * 0.192));",
                    "    this.cleanBlocks = 0;",
                    "    this.fadeLen = Math.max(64, Math.round(this.sr * 0.005));",
                    "    this.fadePos = this.fadeLen;",
                    "    this.inFadeIn = false;",
                    "    this.xfadeTail = new Float32Array(64);",
                    "    this.xfadePos = 64;",
                    "    this.port.onmessage = (e) => {",
                    "      const d = e.data;",
                    "      if (!d) return;",
                    "      if (d.cmd === 'reset') {",
                    "        this.rPos = 0; this.wPos = 0; this.avail = 0; this.primed = false;",
                    "        this.lastOut = 0.0; this.prevInSample = 0.0; this.hasPrevIn = false;",
                    "        this.targetPre = this.basePre; this.cleanBlocks = 0; this.inFadeIn = false; this.xfadePos = 64;",
                    "        return;",
                    "      }",
                    "      if (d.cmd === 'mute') {",
                    "        this.muted = Boolean(d.v);",
                    "        if (this.muted) { this.rPos = 0; this.wPos = 0; this.avail = 0; this.primed = false; this.lastOut = 0.0; }",
                    "        return;",
                    "      }",
                    "      if (d.cmd === 'dsp') {",
                    "        const vadAuto = (typeof d.vadAuto === 'boolean') ? d.vadAuto : true;",
                    "        const vadDb = (typeof d.vadThreshDb === 'number' && isFinite(d.vadThreshDb)) ? d.vadThreshDb : -60.0;",
                    "        this.hardZeroMute = (!vadAuto && vadDb >= -0.5);",
                    "        return;",
                    "      }",
                    "      const src = d.samples;",
                    "      if (!src || !src.length || this.muted) return;",
                    "      const inSr = (d.sr >= 8000 && d.sr <= 96000) ? d.sr : this.sr;",
                    "      const ratio = inSr / this.sr;",
                    "      if (Math.abs(ratio - 1.0) < 0.002) {",
                    "        for (let i = 0; i < src.length; i++) {",
                    "          this.ring[this.wPos] = src[i];",
                    "          this.wPos = (this.wPos + 1) & this.mask;",
                    "          if (this.avail < this.cap - 1) { this.avail++; } else { this.rPos = (this.rPos + 1) & this.mask; }",
                    "        }",
                    "        this.prevInSample = src[src.length - 1];",
                    "        this.hasPrevIn = true;",
                    "      } else {",
                    "        const outLen = Math.max(1, Math.round(src.length / ratio));",
                    "        const lastIdx = src.length - 1;",
                    "        const prevS = this.hasPrevIn ? this.prevInSample : src[0];",
                    "        for (let i = 0; i < outLen; i++) {",
                    "          const pos = i * ratio;",
                    "          const idx = pos | 0;",
                    "          const frac = pos - idx;",
                    "          const s0 = idx === 0 && frac < 0.5 && this.hasPrevIn ? (prevS * (1.0 - frac) + src[0] * frac) : src[idx < lastIdx ? idx : lastIdx];",
                    "          const s1 = src[(idx + 1) < lastIdx ? (idx + 1) : lastIdx];",
                    "          this.ring[this.wPos] = s0 + (s1 - s0) * frac;",
                    "          this.wPos = (this.wPos + 1) & this.mask;",
                    "          if (this.avail < this.cap - 1) { this.avail++; } else { this.rPos = (this.rPos + 1) & this.mask; }",
                    "        }",
                    "        this.prevInSample = src[lastIdx];",
                    "        this.hasPrevIn = true;",
                    "      }",
                    "      const maxLag = Math.max(this.targetPre + 6400, Math.round(this.sr * 0.300));",
                    "      if (this.avail > maxLag) {",
                    "        // Clickless 64-sample crossfade trim (never hard-jumps waveform!)",
                    "        for (let k = 0; k < 64; k++) {",
                    "          this.xfadeTail[k] = this.ring[(this.rPos + k) & this.mask];",
                    "        }",
                    "        this.xfadePos = 0;",
                    "        const drop = this.avail - this.targetPre;",
                    "        this.rPos = (this.rPos + drop) & this.mask;",
                    "        this.avail -= drop;",
                    "      }",
                    "    };",
                    "  }",
                    "  process(inputs, outputs) {",
                    "    const out = outputs[0];",
                    "    if (!out || !out.length) return true;",
                    "    const ch0 = out[0];",
                    "    const ch1 = out.length > 1 ? out[1] : null;",
                    "    const n = ch0.length;",
                    "    if (this.muted || this.hardZeroMute) {",
                    "      if (this.hardZeroMute && this.avail > 0) {",
                    "        const consume = Math.min(this.avail, n);",
                    "        this.rPos = (this.rPos + consume) & this.mask;",
                    "        this.avail -= consume;",
                    "      }",
                    "      ch0.fill(0); if (ch1) ch1.fill(0); this.lastOut = 0.0; return true;",
                    "    }",
                    "    if (!this.primed) {",
                    "      const resumeNeed = this.targetPre;",
                    "      if (this.avail >= resumeNeed) {",
                    "        this.primed = true;",
                    "        this.inFadeIn = true;",
                    "        this.fadePos = 0;",
                    "      } else {",
                    "        ch0.fill(0); if (ch1) ch1.fill(0); return true;",
                    "      }",
                    "    }",
                    "    if (this.avail >= n) {",
                    "      for (let i = 0; i < n; i++) {",
                    "        let v = this.ring[this.rPos];",
                    "        this.rPos = (this.rPos + 1) & this.mask;",
                    "        if (this.xfadePos < 64) {",
                    "          const t = this.xfadePos / 64.0;",
                    "          v = this.xfadeTail[this.xfadePos] * (1.0 - t) + v * t;",
                    "          this.xfadePos++;",
                    "        }",
                    "        if (this.inFadeIn) {",
                    "          const w = 0.5 - 0.5 * Math.cos(Math.PI * (this.fadePos / this.fadeLen));",
                    "          v *= w;",
                    "          this.fadePos++;",
                    "          if (this.fadePos >= this.fadeLen) this.inFadeIn = false;",
                    "        }",
                    "        ch0[i] = v;",
                    "        if (ch1) ch1[i] = v;",
                    "      }",
                    "      this.avail -= n;",
                    "      this.lastOut = ch0[n - 1];",
                    "      this.cleanBlocks++;",
                    "      if (this.cleanBlocks >= 3000 && this.targetPre > this.basePre) {",
                    "        this.cleanBlocks = 0;",
                    "        this.targetPre = Math.max(this.basePre, this.targetPre - Math.round(this.sr * 0.016));",
                    "      }",
                    "    } else {",
                    "      // Smooth clickless fade-out on transient XPC jitter + expand adaptive cushion for background bursts",
                    "      let i = 0;",
                    "      while (i < n && this.avail > 0) {",
                    "        const v = this.ring[this.rPos];",
                    "        this.rPos = (this.rPos + 1) & this.mask;",
                    "        this.avail--;",
                    "        ch0[i] = v; if (ch1) ch1[i] = v;",
                    "        this.lastOut = v;",
                    "        i++;",
                    "      }",
                    "      while (i < n) {",
                    "        this.lastOut *= 0.94;",
                    "        if (Math.abs(this.lastOut) < 1e-5) this.lastOut = 0.0;",
                    "        ch0[i] = this.lastOut; if (ch1) ch1[i] = this.lastOut;",
                    "        i++;",
                    "      }",
                    "      this.primed = false;",
                    "      this.cleanBlocks = 0;",
                    "      this.targetPre = Math.min(this.maxPre, this.targetPre + Math.round(this.sr * 0.032));",
                    "    }",
                    "    return true;",
                    "  }",
                    "}",
                    "registerProcessor('lander-native-mic-ring', LanderNativeMicRingProcessor);"
                ].join("\n");

                function attachNativeMicRingWorklet(holder) {
                    try {
                        if (!holder || !holder.ctx || !holder.ctx.audioWorklet || typeof AudioWorkletNode !== "function") return;
                        if (holder.workletInitStarted) return;
                        holder.workletInitStarted = true;
                        const ctx = holder.ctx;
                        const blobUrl = URL.createObjectURL(new Blob([NATIVE_MIC_WORKLET_CODE], { type: "application/javascript" }));
                        ctx.audioWorklet.addModule(blobUrl).then(() => {
                            try { URL.revokeObjectURL(blobUrl); } catch (_) {}
                            if (!nativeMicBusHolder || nativeMicBusHolder !== holder || ctx.state === "closed") return;
                            try {
                                const wNode = new AudioWorkletNode(ctx, "lander-native-mic-ring", {
                                    numberOfInputs: 0,
                                    numberOfOutputs: 1,
                                    outputChannelCount: [2]
                                });
                                wNode.connect(holder.bus);
                                holder.workletNode = wNode;
                                holder.workletReady = true;
                                if (window.__landerHookMicHardMuted) {
                                    try { wNode.port.postMessage({ cmd: "mute", v: true }); } catch (_) {}
                                }
                                if (typeof window.__landerSyncNativeMicDsp === "function") {
                                    try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                                }
                            } catch (_) {
                                holder.workletReady = false;
                            }
                        }).catch(() => {
                            try { URL.revokeObjectURL(blobUrl); } catch (_) {}
                            holder.workletReady = false;
                        });
                    } catch (_) {}
                }

                window.__landerSyncNativeMicDsp = function () {
                    try {
                        const vp = window.__landerDiscordVoicePrefs || {};
                        const hookBusy = Boolean(
                            window.__landerHookDspEngaged === true ||
                            window.__landerHookMp3Playing === true ||
                            (VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled && (VOICE_X10_CONFIG.bypassProcessing || VOICE_X10_CONFIG.overdrive || Number(VOICE_X10_CONFIG.gain || 1.0) > 1.05))
                        );
                        // v12.39: NEVER force Swift AUSoundIsolation on top of loaded Discord Krisp WASM!
                        // When Krisp WASM is loaded & selected, pass raw 48 kHz iPhone mic straight to Krisp.
                        // When Standard NS is selected (or Krisp hasn't booted), use our clean open 55% studio blend.
                        const wantNs = Boolean(
                            !hookBusy && (
                                vp.noiseSuppression === true ||
                                (vp.noiseCancellation === true && !window.__landerDiscordKrispLoaded)
                            )
                        );
                        const wantEc = Boolean(vp.echoCancellation !== false);
                        const wantAgc = Boolean(vp.autoGainControl !== false);
                        const vadAuto = hookBusy ? true : (window.__landerDiscordVadAuto !== false);
                        const vadThreshDb = (typeof window.__landerDiscordVadThresholdDb === "number" && Number.isFinite(window.__landerDiscordVadThresholdDb))
                            ? window.__landerDiscordVadThresholdDb
                            : -60.0;
                        postNative(AUDIO_HANDLER, {
                            event: "syncNativeMicDsp",
                            ns: wantNs,
                            ec: wantEc,
                            agc: wantAgc,
                            vadAuto: vadAuto,
                            vadThreshDb: vadThreshDb,
                            hookBusy: hookBusy
                        });
                        if (nativeMicBusHolder && nativeMicBusHolder.workletReady && nativeMicBusHolder.workletNode) {
                            nativeMicBusHolder.workletNode.port.postMessage({ cmd: "dsp", vadAuto: vadAuto, vadThreshDb: vadThreshDb });
                        }
                    } catch (_) {}
                };

                // v12.36.3 NON-BT WEBKIT MANUAL SENSITIVITY GATE (Zero AudioContext detour, zero hark deadlock!):
                window.__landerSyncWebKitVadGate = function () {
                    try {
                        const hookBusy = Boolean(
                            window.__landerHookDspEngaged === true ||
                            window.__landerHookMp3Playing === true ||
                            window.__landerNativeVoiceEnabled === true ||
                            nativeMicRunning
                        );
                        const manualVad = !hookBusy && window.__landerDiscordVadAuto === false;
                        const threshMax = manualVad && typeof window.__landerDiscordVadThresholdDb === "number" && window.__landerDiscordVadThresholdDb >= -0.5;
                        const shouldBlock = Boolean(
                            manualVad && (
                                threshMax ||
                                (window.__landerDiscordWebSpeakingKnown === true && window.__landerDiscordWebSpeaking === false)
                            )
                        );
                        const wantActive = !shouldBlock;
                        const pcs = new Set();
                        if (window.__landerAllPCs) window.__landerAllPCs.forEach((p) => pcs.add(p));
                        if (Array.isArray(window.__yex_pcs)) window.__yex_pcs.forEach((p) => pcs.add(p));
                        for (const pc of pcs) {
                            if (!pc || pc.__landerSelfLoopback || pc.connectionState === "closed" || pc.signalingState === "closed") continue;
                            const senders = typeof pc.getSenders === "function" ? pc.getSenders() : [];
                            for (const snd of senders) {
                                if (!snd || !snd.track || snd.track.kind !== "audio" || typeof snd.getParameters !== "function" || typeof snd.setParameters !== "function") continue;
                                if (snd.__landerVadActive === wantActive) continue;
                                const params = snd.getParameters();
                                if (!params || !Array.isArray(params.encodings) || params.encodings.length === 0) continue;
                                if (params.encodings[0].active === wantActive) {
                                    snd.__landerVadActive = wantActive;
                                    continue;
                                }
                                params.encodings[0].active = wantActive;
                                snd.__landerVadActive = wantActive;
                                snd.setParameters(params).catch(() => {
                                    snd.__landerVadActive = undefined;
                                });
                            }
                        }
                    } catch (_) {}
                };

                function resetNativeMicRingState() {
                    nativeMicNextPlayTime = 0.0;
                    nativeMicBufferPool.length = 0;
                    try {
                        if (nativeMicBusHolder && nativeMicBusHolder.workletReady && nativeMicBusHolder.workletNode) {
                            nativeMicBusHolder.workletNode.port.postMessage({ cmd: "reset" });
                        }
                    } catch (_) {}
                }
                resetNativeMicRingStateFn = resetNativeMicRingState;

                // Returns a per-caller unity stereo GainNode fanned out from ONE persistent nativeMicBus
                // inside the shared AudioContext — backed by our click-free AudioWorklet ring buffer!
                window.__landerCreateNativeMicNode = function (ctx) {
                    if (!ctx) return null;
                    window.__landerNativeMicTargetSR = ctx.sampleRate || 48000;

                    if (!nativeMicBusHolder || nativeMicBusHolder.ctx !== ctx || ctx.state === "closed") {
                        if (nativeMicBusHolder) {
                            try { if (nativeMicBusHolder.workletNode) nativeMicBusHolder.workletNode.disconnect(); } catch (_) {}
                            try { nativeMicBusHolder.bus.disconnect(); } catch (_) {}
                            try { nativeMicBusHolder.keepAliveSink.disconnect(); } catch (_) {}
                            nativeMicBusHolder = null;
                        }
                        const bus = ctx.createGain();
                        bus.gain.value = 1.0;
                        try {
                            bus.channelCount = 2;
                            bus.channelCountMode = "explicit";
                            bus.channelInterpretation = "speakers";
                        } catch (_) {}

                        // Subtle pull-graph anchor (1e-8) keeps WebKit's audio render thread clocked continuously
                        const keepAliveSink = ctx.createGain();
                        keepAliveSink.gain.value = 1e-8;
                        bus.gain.value = window.__landerHookMicHardMuted ? 0.0 : 1.0;
                        bus.connect(keepAliveSink);
                        keepAliveSink.connect(ctx.destination);

                        nativeMicBusHolder = {
                            ctx,
                            bus,
                            keepAliveSink,
                            workletNode: null,
                            workletReady: false,
                            workletInitStarted: false
                        };
                        nativeMicNextPlayTime = 0.0;
                        nativeMicBufferPool.length = 0;
                        ctx.__landerNativeMicKeepAlive = nativeMicBusHolder;
                        attachNativeMicRingWorklet(nativeMicBusHolder);
                    }

                    const tap = ctx.createGain();
                    tap.gain.value = 1.0;
                    try {
                        tap.channelCount = 2;
                        tap.channelCountMode = "explicit";
                        tap.channelInterpretation = "speakers";
                    } catch (_) {}
                    nativeMicBusHolder.bus.connect(tap);
                    return tap;
                };

                window.__landerSetHookMicHardMuted = function (muted) {
                    const m = Boolean(muted);
                    window.__landerHookMicHardMuted = m;
                    if (m && !window.__landerHookMp3Playing) {
                        window.__landerLiveTxPeakDb = -80;
                        window.__landerLiveTxRmsDb = -80;
                        window.__landerLiveTxPeakAt = 0;
                        if (window.__landerShakazTapStats) {
                            window.__landerShakazTapStats.peakF32 = 0;
                            window.__landerShakazTapStats.peakDb = -80;
                            window.__landerShakazTapStats.peakAt = 0;
                        }
                    }
                    try {
                        if (nativeMicBusHolder && nativeMicBusHolder.workletReady && nativeMicBusHolder.workletNode) {
                            nativeMicBusHolder.workletNode.port.postMessage({ cmd: "mute", v: m });
                        }
                    } catch (_) {}
                    try {
                        if (nativeMicBusHolder && nativeMicBusHolder.bus && nativeMicBusHolder.ctx && nativeMicBusHolder.ctx.state !== "closed") {
                            const t0 = nativeMicBusHolder.ctx.currentTime || 0;
                            try { nativeMicBusHolder.bus.gain.cancelScheduledValues(t0); } catch (_) {}
                            try { nativeMicBusHolder.bus.gain.setValueAtTime(m ? 0.0 : 1.0, t0); } catch (_) {}
                            nativeMicBusHolder.bus.gain.value = m ? 0.0 : 1.0;
                        }
                    } catch (_) {}
                    try {
                        const bn = window.BienNodes;
                        const srcStream = bn && bn.source && bn.source.mediaStream;
                        const outStream = bn && bn.dest && bn.dest.stream;
                        if (srcStream && srcStream !== outStream && typeof srcStream.getAudioTracks === "function") {
                            const trs = srcStream.getAudioTracks();
                            for (let i = 0; i < trs.length; i++) {
                                const tr = trs[i];
                                if (tr && !tr.__yexHooked && tr.readyState === "live") {
                                    tr.enabled = !m;
                                }
                            }
                        }
                    } catch (_) {}
                };

                function acquireNativeMicBuffer(ctx, count, sr, now) {
                    for (let i = 0; i < nativeMicBufferPool.length; i++) {
                        const slot = nativeMicBufferPool[i];
                        if (slot.ctx === ctx && slot.count === count && slot.sr === sr && slot.busyUntil <= now) {
                            return slot;
                        }
                    }
                    const buf = ctx.createBuffer(1, count, sr);
                    const fresh = { ctx, count, sr, buf, busyUntil: 0 };
                    if (nativeMicBufferPool.length < 14) {
                        nativeMicBufferPool.push(fresh);
                    } else {
                        let oldestIdx = 0;
                        for (let i = 1; i < nativeMicBufferPool.length; i++) {
                            if (nativeMicBufferPool[i].busyUntil < nativeMicBufferPool[oldestIdx].busyUntil) {
                                oldestIdx = i;
                            }
                        }
                        nativeMicBufferPool[oldestIdx] = fresh;
                    }
                    return fresh;
                }

                window.__landerPushNativeMicPCM = function (b64, srcSampleRate) {
                    if (!nativeMicRunning || !b64) return;
                    if (window.__landerHookMicHardMuted) return;
                    if (nativeMicVolGain && (window.__landerHookActive || (window.BienNodes && window.BienNodes.dest))) {
                        if (Math.abs(nativeMicVolGain.gain.value - 1.0) > 0.01) {
                            window.__landerSyncNativeMicUnity();
                        }
                    }
                    nativeMicPacketCount++;
                    const activeCtx = (nativeMicBusHolder && nativeMicBusHolder.ctx && nativeMicBusHolder.ctx.state !== "closed")
                        ? nativeMicBusHolder.ctx
                        : nativeMicCtx;
                    if (!activeCtx || activeCtx.state === "closed") return;
                    if (activeCtx.state !== "running") {
                        try { activeCtx.resume().catch(() => {}); } catch (_) {}
                    }
                    if (!nativeMicBusHolder || nativeMicBusHolder.ctx !== activeCtx) {
                        window.__landerCreateNativeMicNode(activeCtx);
                    }
                    if (!nativeMicBusHolder || !nativeMicBusHolder.bus) return;
                    try {
                        const bin = atob(b64);
                        const len = bin.length;
                        const count = len >> 1;
                        if (count <= 0) return;
                        const inSr = (typeof srcSampleRate === "number" && srcSampleRate >= 8000 && srcSampleRate <= 96000)
                            ? srcSampleRate
                            : (activeCtx.sampleRate || 48000);

                        // v12.38 PRIMARY PATH: Fast branchless Int16->Float32 decode to click-free AudioWorklet ring buffer!
                        if (nativeMicBusHolder.workletReady && nativeMicBusHolder.workletNode) {
                            const f32 = new Float32Array(count);
                            const inv32768 = 1.0 / 32768.0;
                            let j = 0;
                            for (let i = 0; i < count; i++, j += 2) {
                                f32[i] = (((bin.charCodeAt(j + 1) << 24) >> 16) | bin.charCodeAt(j)) * inv32768;
                            }
                            nativeMicBusHolder.workletNode.port.postMessage({ samples: f32, sr: inSr }, [f32.buffer]);
                            nativeMicScheduledCount++;
                            return;
                        }

                        // Fallback while AudioWorklet module is initializing (~30ms)
                        const now = activeCtx.currentTime || 0;
                        const poolSlot = acquireNativeMicBuffer(activeCtx, count, inSr, now);
                        const buf = poolSlot.buf;
                        const ch0 = buf.getChannelData(0);
                        for (let i = 0; i < count; i++) {
                            const lo = bin.charCodeAt(i * 2);
                            const hi = bin.charCodeAt(i * 2 + 1);
                            let s = (hi << 8) | lo;
                            if (s >= 32768) s -= 65536;
                            ch0[i] = s / 32768.0;
                        }

                        const src = activeCtx.createBufferSource();
                        src.buffer = buf;
                        src.connect(nativeMicBusHolder.bus);

                        if (!Number.isFinite(nativeMicNextPlayTime) || nativeMicNextPlayTime < now + 0.005) {
                            nativeMicNextPlayTime = now + 0.048;
                        } else if (nativeMicNextPlayTime > now + 0.240) {
                            nativeMicNextPlayTime = now + 0.064;
                        }
                        const startAt = nativeMicNextPlayTime;
                        nativeMicNextPlayTime = startAt + buf.duration;
                        poolSlot.busyUntil = startAt + buf.duration + 0.04;
                        src.onended = () => {
                            src.onended = null;
                            try {
                                src.disconnect();
                                src.buffer = null;
                            } catch (_) {}
                        };
                        src.start(startAt);
                        nativeMicScheduledCount++;
                    } catch (_) {}
                };

                // v12.21: Zero-drop FIFO batch consumer — plays every queued 21 ms chunk back-to-back seamlessly
                window.__landerPushNativeMicBatch = function (items) {
                    if (!Array.isArray(items) || !items.length) return;
                    for (let i = 0; i < items.length; i++) {
                        const it = items[i];
                        if (it && it.b) {
                            window.__landerPushNativeMicPCM(it.b, it.s);
                        }
                    }
                };

                window.__landerGetMicDiagnostics = function () {
                    const activeCtx = (nativeMicBusHolder && nativeMicBusHolder.ctx) || nativeMicCtx;
                    return {
                        nativeMicRunning: Boolean(nativeMicRunning),
                        packets: nativeMicPacketCount,
                        scheduled: nativeMicScheduledCount,
                        ctxState: activeCtx ? activeCtx.state : "none",
                        activeTracks: activeAudioTracks.size,
                        route: window.__landerAudioRouteConfig || null
                    };
                };

                function stopNativeMicBridge() {
                    nativeMicRunning = false;
                    window.__landerLiveTxPeakDb = -80;
                    window.__landerLiveTxRmsDb = -80;
                    window.__landerLiveTxPeakAt = 0;
                    if (window.__landerShakazTapStats) {
                        window.__landerShakazTapStats.peakF32 = 0;
                        window.__landerShakazTapStats.peakDb = -80;
                        window.__landerShakazTapStats.peakAt = 0;
                    }
                    resetNativeMicRingState();
                    enforceA2DPPlaybackSession(false);
                    postNative(AUDIO_HANDLER, { event: "stopNativeMic" });
                }

                function acquireNativeBuiltInMicStream() {
                    const ctx = getOrCreateSharedAudioContext();
                    if (!ctx) return null;
                    try {
                        // CRITICAL: Lock WebKit audioSession to "playback" (NEVER "play-and-record")
                        // so WebKit GPUProcess keeps Bluetooth in 48kHz Stereo A2DP!
                        enforceA2DPPlaybackSession(true);

                        const existingTrack = nativeMicDest && nativeMicDest.stream && nativeMicDest.stream.getAudioTracks && nativeMicDest.stream.getAudioTracks()[0];
                        const needRebuild = !nativeMicCtx || nativeMicCtx !== ctx || nativeMicCtx.state === "closed" || !nativeMicDest || !nativeMicVolGain || !existingTrack || existingTrack.readyState === "ended";
                        if (needRebuild) {
                            nativeMicCtx = ctx;
                            nativeMicCtx.__landerNativeMicCtx = true;
                            if (nativeMicDirectTap) {
                                try { nativeMicDirectTap.disconnect(); } catch (_) {}
                                nativeMicDirectTap = null;
                            }
                            if (nativeMicVolGain) {
                                try { nativeMicVolGain.disconnect(); } catch (_) {}
                                nativeMicVolGain = null;
                            }
                            nativeMicDest = nativeMicCtx.createMediaStreamDestination();
                            nativeMicDest.__landerIgnoreTxSniff = true;
                            nativeMicDest.__landerNativeMicRawDest = true;
                            nativeMicDest.channelCount = 2;
                            nativeMicDest.channelCountMode = "explicit";
                            nativeMicDest.channelInterpretation = "speakers";

                            nativeMicVolGain = nativeMicCtx.createGain();
                            nativeMicVolGain.channelCount = 2;
                            nativeMicVolGain.channelCountMode = "explicit";
                            nativeMicVolGain.channelInterpretation = "speakers";
                            nativeMicVolGain.gain.value = computeNativeMicGainValue(scalarToProgressiveGain(currentDiscordInputVol));

                            // Immediately attach live native mic node -> nativeMicVolGain -> nativeMicDest
                            // so BOTH Raw Passthrough AND Hook-disabled modes output 100% live iPhone mic audio!
                            nativeMicDirectTap = window.__landerCreateNativeMicNode(nativeMicCtx);
                            if (nativeMicDirectTap) {
                                nativeMicDirectTap.connect(nativeMicVolGain);
                            }
                            nativeMicVolGain.connect(nativeMicDest);
                            nativeMicCtx.__landerNativeMicPipeline = { nativeMicDirectTap, nativeMicVolGain, nativeMicDest };
                        } else if (nativeMicVolGain) {
                            nativeMicVolGain.gain.value = computeNativeMicGainValue(scalarToProgressiveGain(currentDiscordInputVol));
                        }

                        if (nativeMicCtx.state !== "running") {
                            nativeMicCtx.resume().catch(() => {});
                            setTimeout(() => {
                                try {
                                    if (nativeMicCtx && nativeMicCtx.state !== "running" && nativeMicCtx.state !== "closed") {
                                        nativeMicCtx.resume().catch(() => {});
                                    }
                                } catch (_) {}
                            }, 200);
                        }
                        nativeMicRunning = true;
                        nativeMicPacketCount = 0;
                        resetNativeMicRingState();
                        postNative(AUDIO_HANDLER, { event: "startNativeMic" });
                        if (typeof window.__landerSyncNativeMicDsp === "function") {
                            try { window.__landerSyncNativeMicDsp(); } catch (_) {}
                        }

                        const outStream = nativeMicDest.stream;
                        const track = outStream && outStream.getAudioTracks && outStream.getAudioTracks()[0];
                        if (!track) return null;
                        outStream.__landerIsNativeMicStream = true;
                        spoofAudioTrack(track, true);
                        try {
                            const baseSettings = typeof track.getSettings === "function" ? track.getSettings() : {};
                            track.getSettings = function () {
                                const vp = window.__landerDiscordVoicePrefs || {};
                                return Object.assign({}, baseSettings, {
                                    deviceId: "default",
                                    groupId: "lander-yeti-x",
                                    channelCount: 2,
                                    sampleRate: 48000,
                                    autoGainControl: Boolean(vp.autoGainControl),
                                    echoCancellation: Boolean(vp.echoCancellation),
                                    noiseSuppression: Boolean(vp.noiseSuppression || vp.noiseCancellation)
                                });
                            };
                        } catch (_) {}
                        // v10.7: NEVER hook track.stop() to kill AVAudioEngine synchronously!
                        // Stopping native mic is handled cleanly by debounced syncAudioSessionState()
                        // when the voice call actually ends, or explicitly when switching to non-BT/HFP.
                        return markLocalMicStream(outStream);
                    } catch (_) {
                        return null;
                    }
                }

                let pendingAudioGUMPromise = null;
                let liveWebKitRawMicStream = null;
                let liveWebKitMicAcquiredAt = 0;
                let lastWebKitMicStopAt = 0;

                function registerLiveWebKitRawMic(stream) {
                    if (!stream || stream.__landerIsNativeMicStream) return stream;
                    liveWebKitRawMicStream = stream;
                    window.__landerLiveWebKitMicStream = stream;
                    liveWebKitMicAcquiredAt = Date.now();
                    if (typeof window.__landerRefreshNativeTxTap === "function") {
                        setTimeout(() => { try { window.__landerRefreshNativeTxTap(); } catch (_) {} }, 60);
                    }
                    try {
                        const tracks = typeof stream.getAudioTracks === "function" ? stream.getAudioTracks() : [];
                        for (const tr of tracks) {
                            if (!tr || tr.__landerStopStampHooked) continue;
                            tr.__landerStopStampHooked = true;
                            tr.__landerRefCount = 1;
                            const origStop = typeof tr.stop === "function" ? tr.stop.bind(tr) : null;
                            tr.__landerForceStop = function () {
                                tr.__landerRefCount = 0;
                                lastWebKitMicStopAt = Date.now();
                                if (liveWebKitRawMicStream && liveWebKitRawMicStream.getAudioTracks && liveWebKitRawMicStream.getAudioTracks().includes(tr)) {
                                    liveWebKitRawMicStream = null;
                                }
                                if (origStop) return origStop();
                            };
                            if (origStop) {
                                tr.stop = function () {
                                    const refs = Number(tr.__landerRefCount || 1);
                                    if (refs > 1) {
                                        tr.__landerRefCount = refs - 1;
                                        return;
                                    }
                                    tr.__landerRefCount = 0;
                                    lastWebKitMicStopAt = Date.now();
                                    if (liveWebKitRawMicStream && liveWebKitRawMicStream.getAudioTracks && liveWebKitRawMicStream.getAudioTracks().includes(tr)) {
                                        liveWebKitRawMicStream = null;
                                    }
                                    return origStop();
                                };
                            }
                            tr.addEventListener("ended", () => {
                                tr.__landerRefCount = 0;
                                lastWebKitMicStopAt = Date.now();
                                if (liveWebKitRawMicStream && liveWebKitRawMicStream.getAudioTracks && liveWebKitRawMicStream.getAudioTracks().includes(tr)) {
                                    liveWebKitRawMicStream = null;
                                }
                            }, { once: true });
                        }
                    } catch (_) {}
                    return stream;
                }
                function wrapLiveHardwareMicStream(rawStream, fullFlags) {
                    try {
                        const tr = rawStream && typeof rawStream.getAudioTracks === "function"
                            ? rawStream.getAudioTracks().find((t) => t && t.readyState === "live" && !t.muted)
                            : null;
                        if (!tr) return markLocalMicStream(rawStream);
                        tr.__landerRefCount = Math.min(8, Number(tr.__landerRefCount || 1) + 1);
                        if (fullFlags) {
                            tr.__landerAudioConstraints = Object.assign({}, fullFlags);
                            rawStream.__landerAudioConstraints = Object.assign({}, fullFlags);
                            window.__landerLastWebKitAudioConstraints = Object.assign({}, fullFlags);
                        }
                        const wrapped = new MediaStream([tr]);
                        wrapped.__landerAudioConstraints = Object.assign({}, tr.__landerAudioConstraints || rawStream.__landerAudioConstraints || {});
                        wrapped.__landerSharesRawTrack = true;
                        return markLocalMicStream(wrapped);
                    } catch (_) {
                        return markLocalMicStream(rawStream);
                    }
                }

                async function acquireRawUncappedMedia(constraints) {
                    const wantsAudio = Boolean(constraints && constraints.audio);
                    const wantsVideo = Boolean(constraints && constraints.video);
                    if (wantsAudio && !wantsVideo && pendingAudioGUMPromise) {
                        try { await pendingAudioGUMPromise; } catch (_) {}
                    }
                    const execAcquire = async () => {
                    if (wantsAudio && typeof window.__landerEnsureWebpackHooks === "function") {
                        try { window.__landerEnsureWebpackHooks(); } catch (_) {}
                    }
                    const routeCfg = window.__landerAudioRouteConfig || {
                        inputRoute: "builtInMic",
                        outputRoute: "auto",
                        bluetoothConnected: false
                    };

                    // ONLY engage the Native Swift AVAudioEngine Bluetooth A2DP Split bridge when
                    // Bluetooth headphones are ACTUALLY connected AND user wants iPhone Built-in Mic!
                    // When on iPhone speakers, wired headphones, or Bluetooth HFP, ALWAYS use real native
                    // WebKit origGetUserMedia directly — 100% reliable hardware mic!
                    const shouldUseNativeBTSplit = wantsAudio
                        && routeCfg.bluetoothConnected === true
                        && routeCfg.inputRoute !== "bluetoothHFP"
                        && routeCfg.outputRoute !== "speaker"
                        && routeCfg.outputRoute !== "receiver"
                        && Date.now() >= nativeMicFallbackUntil;

                    if (shouldUseNativeBTSplit) {
                        const nativeStream = acquireNativeBuiltInMicStream();
                        if (nativeStream) {
                            if (wantsVideo) {
                                try {
                                    const vidOnly = await origGetUserMedia({ video: constraints.video, audio: false });
                                    const tracks = nativeStream.getAudioTracks().concat(vidOnly.getVideoTracks());
                                    const merged = new MediaStream(tracks);
                                    merged.__landerIsNativeMicStream = true;
                                    return markLocalMicStream(merged);
                                } catch (_) {
                                    return nativeStream;
                                }
                            }
                            return nativeStream;
                        }
                    }

                    // v12.36 ZERO-SILENCE + ZERO-AGC-RESET SINGLE-CAPTURE GUARD:
                    // On iOS 17/18/26 WKWebView, stopping a hardware mic track and calling origGetUserMedia() a
                    // second time triggers CoreAudioCaptureSource silent-zeros / "no detecta mi micro" (Error 3002).
                    // Instead: ALWAYS keep the single live hardware track alive, merge ALL 3 EC/NS/AGC booleans
                    // together on applyConstraints (never partial!), and return a fresh MediaStream([liveTrack])
                    // wrapper whenever constraints changed so Discord cleanly re-mounts Krisp & Input Sensitivity!
                    if (wantsAudio && !wantsVideo && !isSwitchingMicRoute && !nativeMicRunning && liveWebKitRawMicStream && !liveWebKitRawMicStream.__landerDeadSilence) {
                        try {
                            const existingTracks = typeof liveWebKitRawMicStream.getAudioTracks === "function"
                                ? liveWebKitRawMicStream.getAudioTracks()
                                : [];
                            const liveTrack = existingTracks.find((t) => t && t.readyState === "live" && !t.muted);
                            if (liveTrack) {
                                const normReq = buildUncappedAudioConstraints(
                                    (constraints && typeof constraints === "object") ? Object.assign({}, constraints) : { audio: true }
                                );
                                const reqA = (normReq && typeof normReq.audio === "object") ? normReq.audio : null;
                                const prevC = Object.assign(
                                    { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
                                    window.__landerLastWebKitAudioConstraints || {},
                                    liveWebKitRawMicStream.__landerAudioConstraints || {},
                                    liveTrack.__landerAudioConstraints || {}
                                );
                                const nextC = {
                                    echoCancellation: (reqA && typeof reqA.echoCancellation === "boolean") ? reqA.echoCancellation : prevC.echoCancellation,
                                    noiseSuppression: (reqA && typeof reqA.noiseSuppression === "boolean") ? reqA.noiseSuppression : prevC.noiseSuppression,
                                    autoGainControl: (reqA && typeof reqA.autoGainControl === "boolean") ? reqA.autoGainControl : prevC.autoGainControl
                                };
                                const changed = (
                                    nextC.echoCancellation !== prevC.echoCancellation ||
                                    nextC.noiseSuppression !== prevC.noiseSuppression ||
                                    nextC.autoGainControl !== prevC.autoGainControl
                                );
                                if (changed) {
                                    const ageMs = Date.now() - (liveWebKitMicAcquiredAt || 0);
                                    if (ageMs < 1600) {
                                        liveWebKitRawMicStream.__landerAudioConstraints = Object.assign({}, nextC);
                                        liveTrack.__landerAudioConstraints = Object.assign({}, nextC);
                                        window.__landerLastWebKitAudioConstraints = Object.assign({}, nextC);
                                        if (typeof liveTrack.applyConstraints === "function") {
                                            try { await liveTrack.applyConstraints(nextC); } catch (_) {}
                                        }
                                        return wrapLiveHardwareMicStream(liveWebKitRawMicStream, nextC);
                                    }
                                    try {
                                        if (typeof liveTrack.__landerForceStop === "function") liveTrack.__landerForceStop();
                                        else liveTrack.stop();
                                    } catch (_) {}
                                    liveWebKitRawMicStream = null;
                                    await new Promise((r) => setTimeout(r, 420));
                                } else {
                                    return markLocalMicStream(liveWebKitRawMicStream);
                                }
                            }
                            liveWebKitRawMicStream = null;
                        } catch (_) {
                            liveWebKitRawMicStream = null;
                        }
                    }

                    if (wantsAudio) {
                        // v10.8 CRITICAL FIX FOR "Micrófono no encontrado" WITH BLUETOOTH:
                        // UNCONDITIONALLY release navigator.audioSession.type = "playback" (even if
                        // nativeMicRunning was already false!) so WebKit NEVER hides microphones!
                        const wasPlaybackLocked = Boolean(navigator.audioSession && navigator.audioSession.type === "playback");
                        if (nativeMicRunning) {
                            stopNativeMicBridge();
                        } else {
                            enforceA2DPPlaybackSession(false);
                        }
                        if (wasPlaybackLocked) {
                            await new Promise((r) => setTimeout(r, 80));
                        }
                        // v12.33 iOS WKWebView CoreAudio release cooldown after a hardware track stops
                        const sinceStop = Date.now() - (lastWebKitMicStopAt || 0);
                        if (lastWebKitMicStopAt > 0 && sinceStop >= 0 && sinceStop < 380) {
                            await new Promise((r) => setTimeout(r, 380 - sinceStop));
                        }
                        if (routeCfg.bluetoothConnected === true) {
                            postNative(AUDIO_HANDLER, { event: "callStarting" });
                        }
                        if (routeCfg.inputRoute === "bluetoothHFP" && !window.__landerBtMicDeviceId) {
                            await refreshAudioDeviceCache();
                        }
                    }

                    // v10.8 REAL x10b UNCAPPED CONSTRAINTS + ZERO NotFoundError FALLBACK CHAIN:
                    const baseConstraints = buildUncappedAudioConstraints(
                        (constraints && typeof constraints === "object") ? Object.assign({}, constraints) : { audio: true }
                    );
                    if (wantsAudio && baseConstraints.audio && typeof baseConstraints.audio === "object") {
                        const cleanAudio = Object.assign({}, baseConstraints.audio);
                        if (routeCfg.inputRoute === "bluetoothHFP" && window.__landerBtMicDeviceId) {
                            cleanAudio.deviceId = { ideal: window.__landerBtMicDeviceId };
                        } else {
                            delete cleanAudio.deviceId;
                        }
                        baseConstraints.audio = cleanAudio;
                    }
                    try {
                        const gotStream = registerLiveWebKitRawMic(markLocalMicStream(await origGetUserMedia(baseConstraints)));
                        try {
                            const reqA = (baseConstraints && typeof baseConstraints.audio === "object") ? baseConstraints.audio : {};
                            const fullFlags = {
                                echoCancellation: typeof reqA.echoCancellation === "boolean" ? reqA.echoCancellation : true,
                                noiseSuppression: typeof reqA.noiseSuppression === "boolean" ? reqA.noiseSuppression : true,
                                autoGainControl: typeof reqA.autoGainControl === "boolean" ? reqA.autoGainControl : true
                            };
                            gotStream.__landerAudioConstraints = Object.assign({}, fullFlags);
                            const gTracks = typeof gotStream.getAudioTracks === "function" ? gotStream.getAudioTracks() : [];
                            for (const gt of gTracks) {
                                if (gt) gt.__landerAudioConstraints = Object.assign({}, fullFlags);
                            }
                            window.__landerLastWebKitAudioConstraints = Object.assign({}, fullFlags);
                        } catch (_) {}
                        return gotStream;
                    } catch (err1) {
                        // Fallback 1: plain uncapped audio without any deviceId/channel constraints
                        try {
                            const fb1 = {};
                            if (wantsAudio) fb1.audio = { echoCancellation: true, noiseSuppression: true, autoGainControl: true };
                            if (wantsVideo) fb1.video = { facingMode: "user" };
                            if (fb1.audio || fb1.video) {
                                return registerLiveWebKitRawMic(markLocalMicStream(await origGetUserMedia(fb1)));
                            }
                        } catch (_) {}

                        // Fallback 2: bare { audio: true } (100% Safari compatible)
                        try {
                            const fb2 = {};
                            if (wantsAudio) fb2.audio = true;
                            if (wantsVideo) fb2.video = { facingMode: "user" };
                            if (fb2.audio || fb2.video) {
                                return registerLiveWebKitRawMic(markLocalMicStream(await origGetUserMedia(fb2)));
                            }
                        } catch (_) {}

                        // Fallback 3: if WebKit STILL threw NotFoundError while Bluetooth is connected,
                        // return our guaranteed live native iPhone mic bridge so Discord NEVER shows "Micrófono no encontrado"!
                        if (wantsAudio) {
                            const emergencyNative = acquireNativeBuiltInMicStream();
                            if (emergencyNative) {
                                return emergencyNative;
                            }
                        }
                        throw err1;
                    }
                    };
                    if (wantsAudio && !wantsVideo) {
                        const run = execAcquire();
                        pendingAudioGUMPromise = run;
                        try {
                            return await run;
                        } finally {
                            if (pendingAudioGUMPromise === run) {
                                pendingAudioGUMPromise = null;
                            }
                        }
                    }
                    return await execAcquire();
                }

                // Universal Self-Healing Promoter: if WebKit's GPUProcess getUserMedia stream
                // outputs strictly 0.0000 digital silence on iOS 17/18/26, seamlessly promote
                // to Swift's in-process AVAudioEngine PCM bridge inside the live AudioContext!
                let lastNativePromoteAt = 0;
                window.__landerPromoteToNativeSwiftMic = function () {
                    try {
                        const now = Date.now();
                        if (nativeMicRunning || (now - lastNativePromoteAt) < 12000 || now < nativeMicFallbackUntil) {
                            return false;
                        }
                        lastNativePromoteAt = now;
                        try {
                            const stopStale = (ms) => {
                                if (!ms || ms.__landerIsNativeMicStream || typeof ms.getAudioTracks !== "function") return;
                                ms.getAudioTracks().forEach((t) => {
                                    try {
                                        if (typeof t.__landerForceStop === "function") t.__landerForceStop();
                                        else t.stop();
                                    } catch (_) {}
                                });
                            };
                            if (liveWebKitRawMicStream) {
                                stopStale(liveWebKitRawMicStream);
                                liveWebKitRawMicStream = null;
                            }
                            if (window.BienNodes && window.BienNodes.source && window.BienNodes.source.mediaStream) {
                                stopStale(window.BienNodes.source.mediaStream);
                            }
                        } catch (_) {}
                        setTimeout(() => {
                            try {
                                const nativeStream = acquireNativeBuiltInMicStream();
                                if (!nativeStream) return;
                                if (window.__landerHookBridge && typeof window.__landerHookBridge.switchMicStream === "function") {
                                    if (window.__landerHookBridge.switchMicStream(nativeStream)) return;
                                }
                                for (const pipe of Array.from(activeX10Pipelines)) {
                                    if (!pipe || pipe.closed || !pipe.ctx || !pipe.gain1) continue;
                                    try {
                                        const newSrc = window.__landerCreateNativeMicNode(pipe.ctx);
                                        if (!newSrc) continue;
                                        try { pipe.source.disconnect(pipe.gain1); } catch (_) {}
                                        pipe.source = newSrc;
                                        newSrc.connect(pipe.gain1);
                                        if (pipe.ctx.state !== "running") pipe.ctx.resume().catch(() => {});
                                        return;
                                    } catch (_) {}
                                }
                                const nTrack = nativeStream.getAudioTracks && nativeStream.getAudioTracks()[0];
                                if (nTrack) {
                                    const pcs = new Set();
                                    if (window.__landerAllPCs) window.__landerAllPCs.forEach((p) => pcs.add(p));
                                    if (Array.isArray(window.__yex_pcs)) window.__yex_pcs.forEach((p) => pcs.add(p));
                                    for (const pc of pcs) {
                                        if (!pc || pc.__landerSelfLoopback || pc.connectionState === "closed") continue;
                                        try {
                                            for (const s of (pc.getSenders ? pc.getSenders() : [])) {
                                                if (s && s.track && s.track.kind === "audio" && typeof s.replaceTrack === "function") {
                                                    s.replaceTrack(nTrack).catch(() => {});
                                                }
                                            }
                                        } catch (_) {}
                                    }
                                    window.__landerFinalizeAudioStream(nativeStream, false);
                                }
                            } catch (_) {}
                        }, 240);
                        return true;
                    } catch (_) {
                        return false;
                    }
                };

                window.__landerNativeMicFallback = async function () {
                    try {
                        nativeMicFallbackUntil = Date.now() + 10000;
                        stopNativeMicBridge();
                        enforceA2DPPlaybackSession(false);
                        // Wait briefly for iOS CoreAudio + WebKit audioSession to leave playback lock before getUserMedia
                        await new Promise((r) => setTimeout(r, 120));
                        postNative(AUDIO_HANDLER, { event: "callStarting" });
                        let fallbackRaw = null;
                        try {
                            fallbackRaw = markLocalMicStream(await origGetUserMedia({
                                audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false }
                            }));
                        } catch (_) {
                            fallbackRaw = markLocalMicStream(await origGetUserMedia({ audio: true }));
                        }
                        if (!fallbackRaw) return;
                        if (window.__landerHookBridge && typeof window.__landerHookBridge.switchMicStream === "function") {
                            if (window.__landerHookBridge.switchMicStream(fallbackRaw)) {
                                return;
                            }
                        }
                        for (const pipe of Array.from(activeX10Pipelines)) {
                            if (!pipe || pipe.closed || !pipe.ctx || !pipe.gain1) continue;
                            try {
                                const newSrc = pipe.ctx.createMediaStreamSource(fallbackRaw);
                                try { pipe.source.disconnect(pipe.gain1); } catch (_) {}
                                pipe.source = newSrc;
                                newSrc.connect(pipe.gain1);
                                return;
                            } catch (_) {}
                        }
                    } catch (_) {}
                };

                window.__landerSwitchLiveMicRoute = async function () {
                    const hasLivePC = (() => {
                        try {
                            if (window.__landerAllPCs && window.__landerAllPCs.size > 0) return true;
                            if (typeof window.__yex_pcs !== "undefined" && Array.isArray(window.__yex_pcs) && window.__yex_pcs.length > 0) return true;
                            if (window.BienNodes && window.BienNodes.dest) return true;
                        } catch (_) {}
                        return false;
                    })();
                    if (!callNotifiedActive && activeAudioTracks.size === 0 && !hasLivePC) return;

                    isSwitchingMicRoute = true;
                    if (pendingCallEndedTimer) {
                        clearTimeout(pendingCallEndedTimer);
                        pendingCallEndedTimer = null;
                    }
                    try {
                        const routeCfg = window.__landerAudioRouteConfig || {};
                        const wantsNativeSplit = routeCfg.bluetoothConnected === true
                            && routeCfg.inputRoute !== "bluetoothHFP"
                            && routeCfg.outputRoute !== "speaker"
                            && routeCfg.outputRoute !== "receiver";

                        if (wantsNativeSplit) {
                            // Release any old WebKit getUserMedia HFP hardware tracks BEFORE starting
                            // Swift AVAudioEngine so iOS CoreAudio immediately drops 8kHz HFP SCO!
                            for (const tr of Array.from(rawPassthroughTracks)) {
                                try {
                                    if (tr && tr.readyState !== "ended") tr.stop();
                                } catch (_) {}
                            }
                            rawPassthroughTracks.clear();
                            for (const tr of Array.from(activeAudioTracks)) {
                                try {
                                    if (tr && tr.readyState !== "ended" && !(nativeMicDest && nativeMicDest.stream && nativeMicDest.stream.getAudioTracks().includes(tr))) {
                                        if (!(window.BienNodes && window.BienNodes.dest && window.BienNodes.dest.stream && window.BienNodes.dest.stream.getAudioTracks().includes(tr))) {
                                            tr.stop();
                                        }
                                    }
                                } catch (_) {}
                            }
                            await new Promise((r) => setTimeout(r, 140));
                        } else {
                            await refreshAudioDeviceCache();
                        }

                        const freshRaw = await acquireRawUncappedMedia({ audio: true });
                        if (window.__landerHookBridge && typeof window.__landerHookBridge.switchMicStream === "function") {
                            if (window.__landerHookBridge.switchMicStream(freshRaw)) {
                                return;
                            }
                        }
                        for (const pipe of Array.from(activeX10Pipelines)) {
                            if (!pipe || pipe.closed || !pipe.ctx || !pipe.gain1) continue;
                            try {
                                const newSrc = (freshRaw.__landerIsNativeMicStream && typeof window.__landerCreateNativeMicNode === "function")
                                    ? window.__landerCreateNativeMicNode(pipe.ctx)
                                    : pipe.ctx.createMediaStreamSource(freshRaw);
                                try { pipe.source.disconnect(pipe.gain1); } catch (_) {}
                                pipe.source = newSrc;
                                newSrc.connect(pipe.gain1);
                                if (pipe.ctx.state !== "running") pipe.ctx.resume().catch(() => {});
                                return;
                            } catch (_) {}
                        }
                    } catch (_) {
                    } finally {
                        setTimeout(() => {
                            isSwitchingMicRoute = false;
                        }, 450);
                    }
                };

                // v12.33 SAFE IN-PLACE CONSTRAINT SYNC (ZERO SECOND-gUM SILENCE BUG):
                // NEVER call origGetUserMedia() again mid-call while a WebKit hardware mic track is already live
                // (that triggers iOS WKWebView's CoreAudioCaptureSource silent-zeros Error 3002 bug!).
                // Instead, forward constraints in-place to the active raw track safely.
                window.__landerHotSwapWebKitConstraints = function (partial) {
                    try {
                        if (!partial || typeof partial !== "object" || nativeMicRunning || !liveWebKitRawMicStream) return;
                        const tr = liveWebKitRawMicStream.getAudioTracks && liveWebKitRawMicStream.getAudioTracks()[0];
                        if (!tr || tr.readyState !== "live" || typeof tr.applyConstraints !== "function") return;
                        const hasAny = (
                            typeof partial.echoCancellation === "boolean" ||
                            typeof partial.noiseSuppression === "boolean" ||
                            typeof partial.autoGainControl === "boolean"
                        );
                        if (hasAny) {
                            const prev = Object.assign(
                                { echoCancellation: true, noiseSuppression: true, autoGainControl: true },
                                window.__landerLastWebKitAudioConstraints || {},
                                liveWebKitRawMicStream.__landerAudioConstraints || {},
                                tr.__landerAudioConstraints || {}
                            );
                            const fullC = {
                                echoCancellation: typeof partial.echoCancellation === "boolean" ? partial.echoCancellation : prev.echoCancellation,
                                noiseSuppression: typeof partial.noiseSuppression === "boolean" ? partial.noiseSuppression : prev.noiseSuppression,
                                autoGainControl: typeof partial.autoGainControl === "boolean" ? partial.autoGainControl : prev.autoGainControl
                            };
                            if (fullC.echoCancellation === prev.echoCancellation &&
                                fullC.noiseSuppression === prev.noiseSuppression &&
                                fullC.autoGainControl === prev.autoGainControl &&
                                tr.__landerAudioConstraints) {
                                return;
                            }
                            liveWebKitRawMicStream.__landerAudioConstraints = Object.assign({}, fullC);
                            tr.__landerAudioConstraints = Object.assign({}, fullC);
                            window.__landerLastWebKitAudioConstraints = Object.assign({}, fullC);
                            Promise.resolve(tr.applyConstraints(fullC)).catch(() => {});
                        }
                    } catch (_) {}
                };

                // Expose uncapped raw getUserMedia so the bundled Safari WebKit Hook builds ONE unified AudioContext
                // with all Discord/WebRTC mic limiters already stripped (zero double-processing).
                window.__landerRawGetUserMedia = acquireRawUncappedMedia;

                navigator.mediaDevices.getUserMedia = async function (constraints) {
                    const rawStream = await acquireRawUncappedMedia(constraints);
                    let stream = rawStream;
                    try {
                        if (constraints && constraints.audio) {
                            stream = processStreamWithVoiceX10(rawStream);
                            window.__landerFinalizeAudioStream(stream, stream === rawStream);
                        }
                    } catch (_) {}
                    return stream;
                };

                // v12.35.1 PASSIVE SAFARI DIRECT MIC METER + STRICT ERROR-3002-ONLY RECOVERY:
                // 1) Polls live WebRTC RTCPeerConnection.getStats() (`media-source` audioLevel) across connected
                //    voice PCs so the Hook pill displays real dB in Safari Direct mode with ZERO AudioContext.
                // 2) NEVER kills/re-acquires a healthy mic during normal listening pauses or Krisp AudioWorklet calls!
                //    Recovery fires ONLY if Discord ACTUALLY displays Error: 3002 (or the hardware track is ended/muted).
                window.__landerDirectMicStats = { peakF32: 0, peakAt: 0, energy: 0 };
                let deadMicBannerStartAt = 0;
                let deadMicHealStage = 0;
                let deadMicHealing = false;
                let lastDeadMicHealAt = 0;
                let everHadAudioEnergy = false;

                window.__landerHealDeadHardwareMic = function (reason) {
                    try {
                        if (deadMicHealing || nativeMicRunning || window.__landerNativeVoiceEnabled === true) return;
                        if (deadMicHealStage >= 2) return;
                        deadMicHealStage++;
                        healDeadWebKitMic(deadMicHealStage);
                    } catch (_) {}
                };

                async function healDeadWebKitMic(stage) {
                    if (deadMicHealing) return;
                    const now = Date.now();
                    if (now - lastDeadMicHealAt < 6000) return;
                    deadMicHealing = true;
                    lastDeadMicHealAt = now;
                    try {
                        if (liveWebKitRawMicStream) {
                            liveWebKitRawMicStream.__landerDeadSilence = true;
                        }
                        if (stage <= 1) {
                            // Tier 1: Clean CoreAudio release (420ms) + fresh WebKit hardware mic track swap
                            const stale = liveWebKitRawMicStream;
                            liveWebKitRawMicStream = null;
                            if (stale && typeof stale.getAudioTracks === "function") {
                                stale.getAudioTracks().forEach((t) => {
                                    try {
                                        if (typeof t.__landerForceStop === "function") t.__landerForceStop();
                                        else t.stop();
                                    } catch (_) {}
                                });
                            }
                            enforceA2DPPlaybackSession(false);
                            await new Promise((r) => setTimeout(r, 420));
                            let fresh = null;
                            try {
                                const curFlags = window.__landerLastWebKitAudioConstraints || { echoCancellation: true, noiseSuppression: true, autoGainControl: true };
                                fresh = registerLiveWebKitRawMic(markLocalMicStream(await origGetUserMedia({ audio: Object.assign({}, curFlags) })));
                            } catch (_) {
                                try { fresh = registerLiveWebKitRawMic(markLocalMicStream(await origGetUserMedia({ audio: true }))); } catch (_) {}
                            }
                            if (fresh) {
                                const newTrack = fresh.getAudioTracks && fresh.getAudioTracks()[0];
                                if (window.__landerHookBridge && typeof window.__landerHookBridge.switchMicStream === "function") {
                                    window.__landerHookBridge.switchMicStream(fresh);
                                } else if (newTrack) {
                                    const pcs = new Set();
                                    if (window.__landerAllPCs) window.__landerAllPCs.forEach((p) => pcs.add(p));
                                    if (Array.isArray(window.__yex_pcs)) window.__yex_pcs.forEach((p) => pcs.add(p));
                                    for (const pc of pcs) {
                                        if (!pc || pc.__landerSelfLoopback || pc.connectionState === "closed") continue;
                                        try {
                                            for (const s of (pc.getSenders ? pc.getSenders() : [])) {
                                                if (s && s.track && s.track.kind === "audio" && typeof s.replaceTrack === "function") {
                                                    s.replaceTrack(newTrack).catch(() => {});
                                                }
                                            }
                                        } catch (_) {}
                                    }
                                }
                                everHadAudioEnergy = false;
                                window.__landerFinalizeAudioStream(fresh, !window.__landerHookDspEngaged);
                                deadMicBannerStartAt = Date.now();
                                return;
                            }
                        }
                        // Tier 2: ONLY if Error: 3002 STILL persists after Tier 1 WebKit recovery
                        if (typeof window.__landerPromoteToNativeSwiftMic === "function") {
                            window.__landerPromoteToNativeSwiftMic();
                        }
                    } catch (_) {
                    } finally {
                        deadMicHealing = false;
                    }
                }

                let statsPollBusy = false;
                let lastHealthyStatsPollAt = 0;
                setInterval(() => {
                    if (document.hidden || window.__landerDualDCBg || !window.__landerInVCFlag || statsPollBusy) {
                        if (!window.__landerInVCFlag) {
                            deadMicBannerStartAt = 0;
                            deadMicHealStage = 0;
                            everHadAudioEnergy = false;
                        }
                        return;
                    }
                    const pcs = [];
                    try {
                        const seen = new Set();
                        const addIfConnected = (p) => {
                            if (!p || p.__landerSelfLoopback || seen.has(p)) return;
                            if (p.connectionState === "connected" || p.iceConnectionState === "connected" || p.iceConnectionState === "completed") {
                                seen.add(p);
                                pcs.push(p);
                            }
                        };
                        if (window.__landerAllPCs) window.__landerAllPCs.forEach(addIfConnected);
                        if (Array.isArray(window.__yex_pcs)) window.__yex_pcs.forEach(addIfConnected);
                    } catch (_) {}
                    if (pcs.length === 0) return;
                    // v12.38: Once mic energy is verified & healthy, back off from 500ms -> 3000ms (6x fewer getStats IPC calls!)
                    const pollNow = Date.now();
                    if (everHadAudioEnergy && deadMicBannerStartAt === 0 && (pollNow - lastHealthyStatsPollAt) < 3000) {
                        return;
                    }
                    lastHealthyStatsPollAt = pollNow;

                    statsPollBusy = true;
                    Promise.all(pcs.map((pc) => (pc && typeof pc.getStats === "function") ? pc.getStats().catch(() => null) : Promise.resolve(null))).then((reports) => {
                        let bestLvl = 0;
                        let maxEnergy = 0;
                        let maxSamplesDur = 0;
                        let sawMediaSource = false;
                        for (let r = 0; r < reports.length; r++) {
                            const report = reports[r];
                            if (!report || typeof report.forEach !== "function") continue;
                            report.forEach((stat) => {
                                if (!stat) return;
                                if (stat.type === "media-source" && stat.kind === "audio") {
                                    sawMediaSource = true;
                                    if (typeof stat.audioLevel === "number" && isFinite(stat.audioLevel) && stat.audioLevel > bestLvl) {
                                        bestLvl = stat.audioLevel;
                                    }
                                    if (typeof stat.totalAudioEnergy === "number" && isFinite(stat.totalAudioEnergy) && stat.totalAudioEnergy > maxEnergy) {
                                        maxEnergy = stat.totalAudioEnergy;
                                    }
                                    if (typeof stat.totalSamplesDuration === "number" && isFinite(stat.totalSamplesDuration) && stat.totalSamplesDuration > maxSamplesDur) {
                                        maxSamplesDur = stat.totalSamplesDuration;
                                    }
                                }
                            });
                        }
                        if (bestLvl > 0 || maxEnergy > 0) {
                            everHadAudioEnergy = true;
                        }
                        const now = Date.now();
                        window.__landerDirectMicStats = {
                            peakF32: bestLvl,
                            peakAt: now,
                            energy: maxEnergy
                        };
                        const isMuted = Boolean(
                            window.__landerVoiceSelfMute ||
                            window.__landerDiscordSelfMuted ||
                            window.__yexSelfMuted ||
                            (window.__landerHookAllMuted && !window.__landerHookMp3Playing) ||
                            (window.__landerHookMicHardMuted && !window.__landerHookMp3Playing)
                        );
                        if (isMuted || window.__landerNativeVoiceEnabled === true || nativeMicRunning) {
                            deadMicBannerStartAt = 0;
                            return;
                        }
                        let has3002Banner = false;
                        // v12.38: Skip full-DOM notice/banner scan when live mic audio is actively flowing!
                        if (bestLvl <= 0.0005) try {
                            const notices = document.querySelectorAll("[class*='notice_'], [class*='banner_']");
                            for (let i = 0; i < notices.length; i++) {
                                const txt = notices[i] && notices[i].textContent;
                                if (txt && (/3002|no detecta|micr[oó]fono no|not detecting any input|microphone.*unavailable/i.test(txt))) {
                                    has3002Banner = true;
                                    break;
                                }
                            }
                        } catch (_) {}
                        let rawTrackHardwareDead = false;
                        try {
                            if (liveWebKitRawMicStream && !liveWebKitRawMicStream.__landerIsNativeMicStream && typeof liveWebKitRawMicStream.getAudioTracks === "function") {
                                const t0 = liveWebKitRawMicStream.getAudioTracks()[0];
                                if (t0 && (t0.readyState === "ended" || t0.muted === true)) {
                                    rawTrackHardwareDead = true;
                                }
                            }
                        } catch (_) {}
                        // v12.36.1 ZERO-FALSE-POSITIVE BIT-EXACT 0.00000000 DETECTOR:
                        // A live iPhone hardware mic ALWAYS produces non-zero ADC thermal noise (energy > 0 in <0.3s).
                        // Only a stalled WKWebView CoreAudioCaptureSource outputs bit-exact 0.00000000 totalAudioEnergy
                        // across >= 2.5s of captured samples on a fresh call! Once any non-zero sample is seen,
                        // everHadAudioEnergy=true permanently suppresses false triggers during silent listening pauses.
                        let senderAudioEnabled = false;
                        try {
                            for (let pi = 0; pi < pcs.length; pi++) {
                                const snds = pcs[pi] && typeof pcs[pi].getSenders === "function" ? pcs[pi].getSenders() : [];
                                for (let si = 0; si < snds.length; si++) {
                                    const st = snds[si] && snds[si].track;
                                    if (st && st.kind === "audio" && st.readyState === "live" && st.enabled !== false && snds[si].__landerVadActive !== false) {
                                        senderAudioEnabled = true;
                                        break;
                                    }
                                }
                                if (senderAudioEnabled) break;
                            }
                        } catch (_) {}
                        const gatedByDiscordVad = Boolean(
                            window.__landerDiscordVadAuto === false &&
                            (
                                (typeof window.__landerDiscordVadThresholdDb === "number" && window.__landerDiscordVadThresholdDb >= -0.5) ||
                                (window.__landerDiscordWebSpeakingKnown === true && window.__landerDiscordWebSpeaking === false)
                            )
                        );
                        const zeroEnergyDead = Boolean(
                            !window.__landerHookDspEngaged &&
                            !everHadAudioEnergy &&
                            senderAudioEnabled &&
                            !gatedByDiscordVad &&
                            sawMediaSource &&
                            bestLvl === 0 &&
                            maxEnergy === 0 &&
                            maxSamplesDur >= 4.0
                        );

                        if (bestLvl > 0.0005 || (!has3002Banner && !rawTrackHardwareDead && !zeroEnergyDead)) {
                            deadMicBannerStartAt = 0;
                            if (bestLvl > 0.0005) deadMicHealStage = 0;
                        } else {
                            if (!deadMicBannerStartAt) deadMicBannerStartAt = now;
                            const faultMs = now - deadMicBannerStartAt;
                            const thresholdMs = deadMicHealStage === 0 ? ((has3002Banner || zeroEnergyDead) ? 1200 : 2200) : 3400;
                            if (faultMs >= thresholdMs && deadMicHealStage < 2) {
                                deadMicHealStage++;
                                healDeadWebKitMic(deadMicHealStage);
                            }
                        }
                    }).catch(() => {}).finally(() => {
                        statsPollBusy = false;
                    });
                }, 500);
            }

            // 4b. Native Full-Screen getDisplayMedia Bridge (Keyboard-Free + Overlay-Free Go Live Streaming!)
            // Captures WKWebView's full virtual PC monitor from Swift GPU compositor so:
            //   - iOS system keyboard (UIRemoteKeyboardWindow) NEVER appears in the stream
            //   - Floating zoom pill / HUD overlays NEVER appear in the stream
            //   - Opening the keyboard NEVER crops the full-screen broadcast
            try {
                if (!navigator.mediaDevices) {
                    Object.defineProperty(navigator, "mediaDevices", {
                        configurable: true,
                        writable: true,
                        value: {}
                    });
                }

                let screenShareSeq = 1;
                const activeScreenSessions = new Map();

                const BLANK_GIF_1X1 = "data:image/gif;base64,R0lGODlhAQABAAD/ACwAAAAAAQABAAACADs=";

                function stopScreenSession(sessionId) {
                    const session = activeScreenSessions.get(sessionId);
                    if (!session) return;
                    activeScreenSessions.delete(sessionId);
                    session.active = false;
                    try {
                        if (session.heartbeatTimer) {
                            clearInterval(session.heartbeatTimer);
                            session.heartbeatTimer = null;
                        }
                    } catch (_) {}
                    try {
                        if (session.silentOsc) {
                            try { session.silentOsc.stop(); } catch (_) {}
                            try { session.silentOsc.disconnect(); } catch (_) {}
                            session.silentOsc = null;
                        }
                        if (session.silentGain) {
                            try { session.silentGain.disconnect(); } catch (_) {}
                            session.silentGain = null;
                        }
                        if (session.silentDest) {
                            try { session.silentDest.stream.getTracks().forEach((t) => { try { t.stop(); } catch (_) {} }); } catch (_) {}
                            session.silentDest = null;
                        }
                    } catch (_) {}
                    try {
                        if (session.img) {
                            session.img.onload = null;
                            session.img.onerror = null;
                            session.img.src = BLANK_GIF_1X1;
                        }
                    } catch (_) {}
                    try {
                        if (session.canvas) {
                            session.canvas.width = 2;
                            session.canvas.height = 2;
                        }
                    } catch (_) {}
                    postNative(NATIVE_HANDLER, {
                        type: "screenShareStop",
                        sessionId: sessionId
                    });
                }

                let lastRemoteVideoActive = false;
                let remoteVideoActiveNow = false;
                function syncRemoteVideoState() {
                    try {
                        const vids = document.querySelectorAll("video");
                        let active = false;
                        for (const v of vids) {
                            if (v && v.srcObject && !v.paused && !v.ended && v.readyState >= 2) {
                                const vTracks = typeof v.srcObject.getVideoTracks === "function" ? v.srcObject.getVideoTracks() : [];
                                if (vTracks.some((t) => t && t.__landerIsScreenShare)) {
                                    continue;
                                }
                                active = true;
                                break;
                            }
                        }
                        if (active !== remoteVideoActiveNow) {
                            remoteVideoActiveNow = active;
                            postNative(NATIVE_HANDLER, {
                                type: "remoteVideoState",
                                active: active
                            });
                        }
                    } catch (_) {}
                }
                for (const evName of ["play", "playing", "pause", "ended", "emptied"]) {
                    document.addEventListener(evName, (e) => {
                        if (e && e.target && e.target.tagName === "VIDEO") {
                            setTimeout(syncRemoteVideoState, 60);
                        }
                    }, true);
                }

                function drawFrameToSessionCanvas(session, drawable, iw, ih) {
                    const ctx = session.ctx;
                    let tw = iw || session.canvas.width;
                    let th = ih || session.canvas.height;
                    const requestedCap = session.maxDim || 960;
                    const maxDim = remoteVideoActiveNow ? Math.min(requestedCap, 960) : requestedCap;
                    if (tw > maxDim || th > maxDim) {
                        const ratio = maxDim / Math.max(tw, th);
                        tw = Math.round(tw * ratio);
                        th = Math.round(th * ratio);
                    }
                    tw = Math.max(320, tw - (tw % 2));
                    th = Math.max(240, th - (th % 2));

                    if (session.canvas.width !== tw || session.canvas.height !== th) {
                        session.canvas.width = tw;
                        session.canvas.height = th;
                    }
                    ctx.imageSmoothingEnabled = true;
                    try { ctx.imageSmoothingQuality = "high"; } catch (_) {}
                    ctx.drawImage(drawable, 0, 0, tw, th);
                    session.lastFrameAt = Date.now();
                }

                window.__landerPushScreenFrame = function (sessionId, dataUrl) {
                    const sid = String(sessionId);
                    const session = activeScreenSessions.get(sid);
                    if (!session || !session.active) return;
                    if (!dataUrl || typeof dataUrl !== "string") {
                        postNative(NATIVE_HANDLER, { type: "screenShareAck", sessionId: sid });
                        return;
                    }

                    // v10.13 ZERO-LEAK GPU BITMAP PIPELINE:
                    // Decode base64 JPEG -> Blob -> createImageBitmap -> drawImage -> bmp.close() IMMEDIATELY!
                    // Completely bypasses WebKit's leaking img.src MemoryCache (which previously accumulated
                    // 20-70 MB/sec of decoded RGBA IOSurfaces until Jetsam killed WebContent during Go Live!).
                    if (typeof createImageBitmap === "function") {
                        try {
                            const commaIdx = dataUrl.indexOf(",");
                            const b64 = commaIdx >= 0 ? dataUrl.slice(commaIdx + 1) : dataUrl;
                            const bin = atob(b64);
                            const len = bin.length;
                            const bytes = new Uint8Array(len);
                            // 8x unrolled copy (the plain per-byte loop dominated main-thread time at high fps)
                            let bi = 0;
                            for (; bi + 8 <= len; bi += 8) {
                                bytes[bi] = bin.charCodeAt(bi);
                                bytes[bi + 1] = bin.charCodeAt(bi + 1);
                                bytes[bi + 2] = bin.charCodeAt(bi + 2);
                                bytes[bi + 3] = bin.charCodeAt(bi + 3);
                                bytes[bi + 4] = bin.charCodeAt(bi + 4);
                                bytes[bi + 5] = bin.charCodeAt(bi + 5);
                                bytes[bi + 6] = bin.charCodeAt(bi + 6);
                                bytes[bi + 7] = bin.charCodeAt(bi + 7);
                            }
                            for (; bi < len; bi++) bytes[bi] = bin.charCodeAt(bi);
                            const blob = new Blob([bytes], { type: "image/jpeg" });
                            createImageBitmap(blob).then((bmp) => {
                                try {
                                    if (session.active) {
                                        drawFrameToSessionCanvas(session, bmp, bmp.width, bmp.height);
                                    }
                                } catch (_) {
                                } finally {
                                    try { if (bmp && typeof bmp.close === "function") bmp.close(); } catch (_) {}
                                    if (session.active) {
                                        postNative(NATIVE_HANDLER, { type: "screenShareAck", sessionId: sid });
                                    }
                                }
                            }).catch(() => {
                                if (session.active) {
                                    postNative(NATIVE_HANDLER, { type: "screenShareAck", sessionId: sid });
                                }
                            });
                            return;
                        } catch (_) {}
                    }

                    const img = session.img;
                    img.onload = () => {
                        if (!session.active) return;
                        try {
                            drawFrameToSessionCanvas(session, img, img.naturalWidth || img.width, img.naturalHeight || img.height);
                        } catch (_) {}
                        try { img.src = BLANK_GIF_1X1; } catch (_) {}
                        postNative(NATIVE_HANDLER, { type: "screenShareAck", sessionId: sid });
                    };
                    img.onerror = () => {
                        try { img.src = BLANK_GIF_1X1; } catch (_) {}
                        if (session.active) {
                            postNative(NATIVE_HANDLER, { type: "screenShareAck", sessionId: sid });
                        }
                    };
                    img.src = dataUrl;
                };

                navigator.mediaDevices.getDisplayMedia = async function (constraints) {
                    for (const existingId of Array.from(activeScreenSessions.keys())) {
                        stopScreenSession(existingId);
                    }
                    if (typeof window.__landerEnsureWebpackHooks === "function") {
                        try { window.__landerEnsureWebpackHooks(); } catch (_) {}
                    }
                    syncRemoteVideoState();
                    const vw = Math.max(320, window.innerWidth || 896);
                    const vh = Math.max(240, window.innerHeight || 414);
                    const isLandscape = vw >= vh;
                    const aspect = vw / vh;

                    // Read requested stream quality constraints (720p / 1080p / Source, 15/30/60fps)
                    const vCfg = (constraints && typeof constraints.video === "object") ? constraints.video : {};
                    const reqFpsRaw = typeof vCfg.frameRate === "number" ? vCfg.frameRate : (vCfg.frameRate && (vCfg.frameRate.ideal || vCfg.frameRate.max));
                    const reportedFps = (typeof reqFpsRaw === "number" && reqFpsRaw >= 10 && reqFpsRaw <= 60) ? Math.round(reqFpsRaw) : 30;
                    const reqW = typeof vCfg.width === "number" ? vCfg.width : (vCfg.width && (vCfg.width.ideal || vCfg.width.max));
                    const reqH = typeof vCfg.height === "number" ? vCfg.height : (vCfg.height && (vCfg.height.ideal || vCfg.height.max));

                    // v10.22 CRISP HD GO LIVE (zero-leak createImageBitmap + bmp.close()):
                    // 720p -> 1280px @ 15 FPS, 1080p/Source -> 1600px @ 15-20 FPS (960px @ 10 FPS on real dual-stream).
                    const computeGoLiveTargets = (cObj) => {
                        const vc = (cObj && typeof cObj === "object") ? cObj : {};
                        const rFps = typeof vc.frameRate === "number" ? vc.frameRate : (vc.frameRate && (vc.frameRate.ideal || vc.frameRate.max || vc.frameRate.exact));
                        const repFps = (typeof rFps === "number" && rFps >= 10 && rFps <= 60) ? Math.round(rFps) : 30;
                        const rW = typeof vc.width === "number" ? vc.width : (vc.width && (vc.width.ideal || vc.width.max || vc.width.exact));
                        const rH = typeof vc.height === "number" ? vc.height : (vc.height && (vc.height.ideal || vc.height.max || vc.height.exact));
                        // v12.13: NEVER allocate a 2560x1440 encode canvas (instant Jetsam at 2K/3K/4K virtual UI);
                        // 1080p max (1600 when the virtual UI is >= 2400px wide), 1280 while watching someone else's stream.
                        const vWide = Number(window.__landerVirtualWidth) || 0;
                        const hCap = remoteVideoActiveNow ? 1280 : (vWide >= 2400 ? 1600 : 1920);
                        let dLong = 1920;
                        if ((typeof rW === "number" && rW >= 2000) || (typeof rH === "number" && rH >= 1200)) {
                            dLong = 2560;
                        } else if ((typeof rW === "number" && rW >= 1400) || (typeof rH === "number" && rH >= 900)) {
                            dLong = 1920;
                        } else if ((typeof rW === "number" && rW >= 1000) || (typeof rH === "number" && rH >= 680)) {
                            dLong = 1280;
                        } else if (typeof rW === "number" && rW >= 320) {
                            dLong = Math.round(rW);
                        } else if (typeof rH === "number" && rH >= 320) {
                            dLong = Math.round(isLandscape ? (rH * aspect) : rH);
                        }
                        const tLong = Math.max(720, Math.min(hCap, dLong));
                        const capFps = remoteVideoActiveNow ? 15 : (repFps >= 45 ? 30 : (repFps >= 24 ? 24 : 15));
                        return { tLong, hCap, repFps, capFps };
                    };
                    const initialTargets = computeGoLiveTargets(vCfg);
                    const hardCap = initialTargets.hCap;
                    const targetLong = initialTargets.tLong;
                    let width = isLandscape ? targetLong : Math.max(320, Math.round(targetLong * aspect));
                    let height = isLandscape ? Math.max(240, Math.round(targetLong / aspect)) : targetLong;
                    width = Math.max(320, Math.min(hardCap, width - (width % 2)));
                    height = Math.max(240, Math.min(hardCap, height - (height % 2)));

                    const canvas = document.createElement("canvas");
                    canvas.width = width;
                    canvas.height = height;
                    const ctx = canvas.getContext("2d", { alpha: false });
                    if (ctx) {
                        ctx.imageSmoothingEnabled = true;
                        try { ctx.imageSmoothingQuality = "high"; } catch (_) {}
                        ctx.fillStyle = "#1e1f22";
                        ctx.fillRect(0, 0, width, height);
                        ctx.fillStyle = "#2b2d31";
                        ctx.fillRect(0, 0, width, 2);
                    }

                    const fps = initialTargets.capFps;
                    const stream = typeof canvas.captureStream === "function"
                        ? canvas.captureStream(fps)
                        : null;
                    if (!stream) {
                        throw new Error("captureStream is not supported on this WebKit build");
                    }

                    const sessionId = "ss_" + (screenShareSeq++) + "_" + Date.now();
                    const session = {
                        id: sessionId,
                        active: true,
                        maxDim: Math.max(width, height),
                        canvas,
                        ctx,
                        img: new Image(),
                        silentOsc: null,
                        silentGain: null,
                        silentDest: null,
                        lastFrameAt: 0,
                        heartbeatTimer: null
                    };

                    // Keep WebRTC encoder alive with subtle repaint if frame pauses briefly
                    session.heartbeatTimer = setInterval(() => {
                        if (!session.active || !session.ctx) return;
                        if (Date.now() - session.lastFrameAt > 750) {
                            try {
                                session.ctx.fillStyle = "#1e1f22";
                                session.ctx.fillRect(0, 0, 1, 1);
                            } catch (_) {}
                        }
                    }, 800);

                    const videoTrack = stream.getVideoTracks()[0];
                    if (videoTrack) {
                        try { videoTrack.__landerIsScreenShare = true; } catch (_) {}
                        try { videoTrack.contentHint = "detail"; } catch (_) {}
                        try {
                            Object.defineProperty(videoTrack, "label", {
                                configurable: true,
                                get: () => "Pantalla completa · Discord PC"
                            });
                        } catch (_) {}

                        const origGetSettings = typeof videoTrack.getSettings === "function"
                            ? videoTrack.getSettings.bind(videoTrack)
                            : () => ({});
                        session.reportedFps = initialTargets.repFps;
                        videoTrack.getSettings = () => Object.assign({}, origGetSettings(), {
                            width: canvas.width,
                            height: canvas.height,
                            frameRate: session.reportedFps,
                            displaySurface: "monitor",
                            cursor: "never"
                        });
                        videoTrack.getCapabilities = () => ({
                            width: { min: 320, max: 2560 },
                            height: { min: 240, max: 1440 },
                            frameRate: { min: 5, max: 60 },
                            displaySurface: "monitor"
                        });
                        videoTrack.applyConstraints = async function (nextC) {
                            try {
                                const nextTargets = computeGoLiveTargets(nextC);
                                session.maxDim = nextTargets.tLong;
                                session.reportedFps = nextTargets.repFps;
                                let nw = isLandscape ? nextTargets.tLong : Math.max(320, Math.round(nextTargets.tLong * aspect));
                                let nh = isLandscape ? Math.max(240, Math.round(nextTargets.tLong / aspect)) : nextTargets.tLong;
                                nw = Math.max(320, Math.min(nextTargets.hCap, nw - (nw % 2)));
                                nh = Math.max(240, Math.min(nextTargets.hCap, nh - (nh % 2)));
                                if (canvas.width !== nw || canvas.height !== nh) {
                                    canvas.width = nw;
                                    canvas.height = nh;
                                }
                                postNative(NATIVE_HANDLER, {
                                    type: "screenShareUpdate",
                                    sessionId: sessionId,
                                    width: Math.max(nw, nh),
                                    height: Math.min(nw, nh),
                                    fps: nextTargets.capFps
                                });
                                if (window.__landerAllPCs && typeof window.__landerAllPCs.forEach === "function") {
                                    const targetBps = nextTargets.tLong >= 1800 ? 8000000 : (nextTargets.tLong >= 1400 ? 6000000 : 4000000);
                                    for (const pc of Array.from(window.__landerAllPCs)) {
                                        try {
                                            if (!pc || typeof pc.getSenders !== "function") continue;
                                            for (const s of pc.getSenders()) {
                                                if (s && s.track && s.track.__landerIsScreenShare && typeof s.getParameters === "function" && typeof s.setParameters === "function") {
                                                    const pr = s.getParameters();
                                                    if (pr && Array.isArray(pr.encodings) && pr.encodings.length > 0) {
                                                        pr.degradationPreference = "maintain-resolution";
                                                        pr.encodings[0].scaleResolutionDownBy = 1.0;
                                                        pr.encodings[0].maxBitrate = targetBps;
                                                        s.setParameters(pr).catch(() => {});
                                                    }
                                                }
                                            }
                                        } catch (_) {}
                                    }
                                }
                            } catch (_) {}
                        };

                        const origStop = videoTrack.stop.bind(videoTrack);
                        videoTrack.stop = function () {
                            stopScreenSession(sessionId);
                            return origStop();
                        };
                        videoTrack.addEventListener("ended", () => {
                            stopScreenSession(sessionId);
                        }, { once: true });
                    }

                    // Reuse shared AudioContext for silent screen audio track (NEVER spawn a 2nd AudioContext!)
                    if (constraints && constraints.audio) {
                        try {
                            const audioCtx = getOrCreateSharedAudioContext();
                            if (audioCtx && audioCtx.state !== "closed") {
                                const dest = audioCtx.createMediaStreamDestination();
                                dest.__landerIgnoreTxSniff = true;
                                const gain = audioCtx.createGain();
                                gain.gain.value = 0.0;
                                const osc = audioCtx.createOscillator();
                                osc.connect(gain);
                                gain.connect(dest);
                                osc.start();
                                session.silentOsc = osc;
                                session.silentGain = gain;
                                session.silentDest = dest;
                                const audioTrack = dest.stream.getAudioTracks()[0];
                                if (audioTrack) {
                                    stream.addTrack(audioTrack);
                                }
                            }
                        } catch (_) {}
                    }

                    activeScreenSessions.set(sessionId, session);
                    postNative(NATIVE_HANDLER, {
                        type: "screenShareStart",
                        sessionId: sessionId,
                        width: Math.max(width, height),
                        height: Math.min(width, height),
                        fps: fps
                    });

                    return stream;
                };
            } catch (_) {}

            // 5. Desktop Notification API bridge -> UNUserNotificationCenter
            try {
                class LanderNotification extends EventTarget {
                    static permission = "granted";
                    static requestPermission(cb) {
                        const res = Promise.resolve("granted");
                        if (typeof cb === "function") {
                            try { cb("granted"); } catch (_) {}
                        }
                        return res;
                    }

                    constructor(title, options = {}) {
                        super();
                        this.title = String(title || "Discord");
                        this.body = String((options && options.body) || "");
                        this.tag = (options && options.tag != null) ? String(options.tag) : null;
                        this.icon = (options && options.icon) || "";
                        this.silent = Boolean(options && options.silent);
                        this.onclick = null;
                        this.onclose = null;
                        this.onerror = null;
                        this.onshow = null;

                        if (!this.silent) {
                            const payload = {
                                type: "notification",
                                title: this.title,
                                body: this.body
                            };
                            if (this.tag !== null) payload.tag = this.tag;
                            postNative(NATIVE_HANDLER, payload);
                        }

                        queueMicrotask(() => {
                            try {
                                const ev = new Event("show");
                                this.dispatchEvent(ev);
                                if (typeof this.onshow === "function") this.onshow(ev);
                            } catch (_) {}
                        });
                    }

                    close() {
                        try {
                            const ev = new Event("close");
                            this.dispatchEvent(ev);
                            if (typeof this.onclose === "function") this.onclose(ev);
                        } catch (_) {}
                    }
                }

                Object.defineProperty(window, "Notification", {
                    configurable: true,
                    writable: true,
                    value: LanderNotification
                });
            } catch (_) {}

            // 6. Unread badge watcher via document.title ("(3) Discord" / "• Discord")
            let lastBadgeCount = -999;
            function sendBadge(count) {
                const normalized = Number.isFinite(count) ? Math.max(0, Math.floor(count)) : 0;
                if (normalized === lastBadgeCount) return;
                lastBadgeCount = normalized;
                postNative(NATIVE_HANDLER, { type: "badge", count: normalized });
            }

            function parseTitleBadge() {
                const t = document.title || "";
                const numMatch = t.match(/^\((\d+)\)/);
                if (numMatch) {
                    sendBadge(parseInt(numMatch[1], 10));
                } else if (t.startsWith("\u2022") || t.startsWith("•")) {
                    sendBadge(1);
                } else {
                    sendBadge(0);
                }
            }

            function attachTitleObserver() {
                parseTitleBadge();
                const titleEl = document.querySelector("title");
                if (titleEl) {
                    new MutationObserver(parseTitleBadge).observe(titleEl, {
                        childList: true,
                        characterData: true,
                        subtree: true
                    });
                } else if (document.head) {
                    const headObs = new MutationObserver(() => {
                        const found = document.querySelector("title");
                        if (found) {
                            headObs.disconnect();
                            attachTitleObserver();
                        }
                    });
                    headObs.observe(document.head, { childList: true });
                }
            }

            if (document.readyState === "loading") {
                document.addEventListener("DOMContentLoaded", attachTitleObserver, { once: true });
            } else {
                attachTitleObserver();
            }

            // 7. Clipboard writeText fallback -> UIPasteboard
            if (navigator.clipboard && typeof navigator.clipboard.writeText === "function") {
                const origWriteText = navigator.clipboard.writeText.bind(navigator.clipboard);
                navigator.clipboard.writeText = async function (text) {
                    const str = String(text ?? "");
                    try {
                        await origWriteText(str);
                    } catch (_) {
                        postNative(NATIVE_HANDLER, { type: "clipboardCopy", text: str });
                    }
                };
            }

            // 8. Gateway WebSocket Interceptor (op: 2 IDENTIFY + live op: 3 Rich Presence) & X-Super-Properties Enforcer
            function upgradeSuperProps(obj) {
                if (!obj || typeof obj !== "object") return obj;
                obj.os = "Windows";
                obj.browser = "Discord Client";
                obj.device = "";
                obj.os_version = "10.0.22631";
                obj.os_arch = "x64";
                obj.app_arch = "x64";
                obj.client_version = DESKTOP_VERSION;
                obj.release_channel = RELEASE_CHANNEL;
                obj.browser_user_agent = navigator.userAgent;

                if (Object.prototype.hasOwnProperty.call(obj, "$os")) {
                    obj.$os = "Windows";
                }
                if (Object.prototype.hasOwnProperty.call(obj, "$browser")) {
                    obj.$browser = "Discord Client";
                }
                if (Object.prototype.hasOwnProperty.call(obj, "$device")) {
                    obj.$device = "";
                }

                if (typeof obj.browser_version === "string") {
                    if (obj.browser_version !== "37.6.1") {
                        obj.browser_version = "37.6.1";
                    }
                } else if (obj.browser_version === undefined) {
                    obj.browser_version = "37.6.1";
                }
                return obj;
            }

            let cachedSuperPropsIn = "";
            let cachedSuperPropsOut = "";

            function upgradeSuperPropsBase64(b64Value) {
                if (typeof b64Value !== "string" || !b64Value) return b64Value;
                if (b64Value === cachedSuperPropsIn && cachedSuperPropsOut) {
                    return cachedSuperPropsOut;
                }
                try {
                    const decoded = new TextDecoder("utf-8").decode(base64ToBytes(b64Value));
                    const parsed = JSON.parse(decoded);
                    if (!parsed || typeof parsed !== "object") return b64Value;
                    upgradeSuperProps(parsed);
                    const reencoded = bytesToBase64(JSON.stringify(parsed));
                    if (reencoded) {
                        cachedSuperPropsIn = b64Value;
                        cachedSuperPropsOut = reencoded;
                        return reencoded;
                    }
                    return b64Value;
                } catch (_) {
                    return b64Value;
                }
            }

            function normalizePresenceFrame(presenceObjOrNull) {
                const defaultData = {
                    status: "online",
                    since: 0,
                    afk: false,
                    activities: []
                };
                if (!presenceObjOrNull || typeof presenceObjOrNull !== "object") {
                    return { op: 3, d: defaultData };
                }
                if (presenceObjOrNull.op === 3 && presenceObjOrNull.d && typeof presenceObjOrNull.d === "object") {
                    return {
                        op: 3,
                        d: Object.assign({}, defaultData, presenceObjOrNull.d, {
                            activities: Array.isArray(presenceObjOrNull.d.activities) ? presenceObjOrNull.d.activities : []
                        })
                    };
                }
                return {
                    op: 3,
                    d: Object.assign({}, defaultData, presenceObjOrNull, {
                        activities: Array.isArray(presenceObjOrNull.activities) ? presenceObjOrNull.activities : []
                    })
                };
            }

            window.__landerActiveGatewayWS = null;
            let rawOrigWsSend = null;
            let pendingPresenceFrame = null;
            let initialRPCSentSocket = null;
            let initialRPCTimer = null;

            if (INITIAL_RPC && typeof INITIAL_RPC === "object") {
                const candidate = normalizePresenceFrame(INITIAL_RPC);
                if (Array.isArray(candidate.d.activities) && candidate.d.activities.length > 0) {
                    pendingPresenceFrame = candidate;
                }
            }

            function sendPresenceFrameToSocket(ws, frame) {
                if (!ws || ws.readyState !== 1 || !frame) return false;
                try {
                    const serialized = JSON.stringify(frame);
                    if (typeof rawOrigWsSend === "function") {
                        rawOrigWsSend.call(ws, serialized);
                    } else if (typeof ws.send === "function") {
                        ws.send(serialized);
                    } else {
                        return false;
                    }
                    return true;
                } catch (_) {
                    return false;
                }
            }

            function captureGatewaySocket(ws) {
                if (!ws) return;
                window.__landerActiveGatewayWS = ws;
                if (!ws.__landerCloseHooked && typeof ws.addEventListener === "function") {
                    ws.__landerCloseHooked = true;
                    try {
                        ws.addEventListener("close", () => {
                            if (window.__landerActiveGatewayWS === ws) {
                                window.__landerActiveGatewayWS = null;
                            }
                        }, { once: true });
                    } catch (_) {}
                }
            }

            window.__landerPushPresence = function (presenceObjOrNull) {
                const frame = normalizePresenceFrame(presenceObjOrNull);
                pendingPresenceFrame = frame;
                if (initialRPCTimer !== null) {
                    clearTimeout(initialRPCTimer);
                    initialRPCTimer = null;
                }
                const ws = window.__landerActiveGatewayWS;
                if (ws && ws.readyState === 1) {
                    initialRPCSentSocket = ws;
                    return sendPresenceFrameToSocket(ws, frame);
                }
                return false;
            };

            if (typeof WebSocket !== "undefined" && WebSocket.prototype && typeof WebSocket.prototype.send === "function" && !WebSocket.prototype.send.__landerWrapped) {
                const origWsSend = WebSocket.prototype.send;
                rawOrigWsSend = origWsSend;

                const wrappedWsSend = function (data) {
                    let outData = data;
                    let shouldAutoSendInitialRPC = false;
                    try {
                        if (typeof data === "string") {
                            const wsUrl = String((this && this.url) || "").toLowerCase();
                            const isDiscordSocket = wsUrl.indexOf("discord.gg") !== -1 || wsUrl.indexOf("discord.com") !== -1;
                            if (isDiscordSocket) {
                                const maybeIdentify = data.indexOf('"op":2') !== -1 || data.indexOf('"op": 2') !== -1;
                                const maybeResume = data.indexOf('"op":6') !== -1 || data.indexOf('"op": 6') !== -1;
                                if (maybeIdentify || maybeResume) {
                                    const parsed = JSON.parse(data);
                                    if (parsed && parsed.op === 2 && parsed.d && parsed.d.properties && typeof parsed.d.properties === "object") {
                                        captureGatewaySocket(this);
                                        if (ENABLE_FULL_DISCORD_NATIVE) {
                                            upgradeSuperProps(parsed.d.properties);
                                            outData = JSON.stringify(parsed);
                                        }
                                        shouldAutoSendInitialRPC = true;
                                    } else if (parsed && parsed.op === 6 && wsUrl.indexOf("gateway") !== -1) {
                                        captureGatewaySocket(this);
                                        shouldAutoSendInitialRPC = true;
                                    }
                                }
                            }
                        }
                    } catch (_) {
                        outData = data;
                    }

                    const sendResult = origWsSend.call(this, outData);

                    if (shouldAutoSendInitialRPC && pendingPresenceFrame && initialRPCSentSocket !== this) {
                        const targetSocket = this;
                        initialRPCSentSocket = targetSocket;
                        if (initialRPCTimer !== null) {
                            clearTimeout(initialRPCTimer);
                        }
                        initialRPCTimer = setTimeout(() => {
                            initialRPCTimer = null;
                            if (pendingPresenceFrame && window.__landerActiveGatewayWS === targetSocket && targetSocket.readyState === 1) {
                                sendPresenceFrameToSocket(targetSocket, pendingPresenceFrame);
                            }
                        }, 1500);
                    }

                    return sendResult;
                };
                wrappedWsSend.__landerWrapped = true;
                WebSocket.prototype.send = wrappedWsSend;
            }

            if (ENABLE_FULL_DISCORD_NATIVE) {
                if (typeof XMLHttpRequest !== "undefined" && XMLHttpRequest.prototype && typeof XMLHttpRequest.prototype.setRequestHeader === "function" && !XMLHttpRequest.prototype.setRequestHeader.__landerWrapped) {
                    const origSetRequestHeader = XMLHttpRequest.prototype.setRequestHeader;
                    const wrappedSetRequestHeader = function (name, value) {
                        let nextValue = value;
                        try {
                            if (typeof name === "string" && name.toLowerCase() === "x-super-properties" && typeof value === "string") {
                                nextValue = upgradeSuperPropsBase64(value);
                            }
                        } catch (_) {
                            nextValue = value;
                        }
                        return origSetRequestHeader.call(this, name, nextValue);
                    };
                    wrappedSetRequestHeader.__landerWrapped = true;
                    XMLHttpRequest.prototype.setRequestHeader = wrappedSetRequestHeader;
                }

                if (typeof window.fetch === "function" && !window.fetch.__landerWrapped) {
                    // CRITICAL: bind to window so bare `fetch(...)` calls in strict mode never lose Window receiver
                    const origFetch = window.fetch.bind(window);
                    const wrappedFetch = function (input, init) {
                        let nextInput = input;
                        let nextInit = init;
                        try {
                            if (init && init.headers) {
                                const h = init.headers;
                                if (typeof Headers !== "undefined" && h instanceof Headers) {
                                    if (h.has("x-super-properties")) {
                                        const cloned = new Headers(h);
                                        cloned.set("X-Super-Properties", upgradeSuperPropsBase64(cloned.get("x-super-properties")));
                                        nextInit = Object.assign({}, init, { headers: cloned });
                                    }
                                } else if (Array.isArray(h)) {
                                    let changed = false;
                                    const mapped = h.map((pair) => {
                                        if (Array.isArray(pair) && typeof pair[0] === "string" && pair[0].toLowerCase() === "x-super-properties" && typeof pair[1] === "string") {
                                            changed = true;
                                            return [pair[0], upgradeSuperPropsBase64(pair[1])];
                                        }
                                        return pair;
                                    });
                                    if (changed) {
                                        nextInit = Object.assign({}, init, { headers: mapped });
                                    }
                                } else if (typeof h === "object") {
                                    const keys = Object.keys(h);
                                    for (let i = 0; i < keys.length; i++) {
                                        const k = keys[i];
                                        if (k.toLowerCase() === "x-super-properties" && typeof h[k] === "string") {
                                            const clonedObj = Object.assign({}, h);
                                            clonedObj[k] = upgradeSuperPropsBase64(h[k]);
                                            nextInit = Object.assign({}, init, { headers: clonedObj });
                                            break;
                                        }
                                    }
                                }
                            } else if (typeof Request !== "undefined" && input instanceof Request && input.headers && input.headers.has("x-super-properties")) {
                                const cloned = new Headers(input.headers);
                                cloned.set("X-Super-Properties", upgradeSuperPropsBase64(cloned.get("x-super-properties")));
                                nextInit = init ? Object.assign({}, init, { headers: cloned }) : { headers: cloned };
                            }
                        } catch (_) {
                            nextInput = input;
                            nextInit = init;
                        }
                        return nextInit === undefined ? origFetch(nextInput) : origFetch(nextInput, nextInit);
                    };
                    wrappedFetch.__landerWrapped = true;
                    window.fetch = wrappedFetch;
                }
            }

            // 9. Real Equibop / Vesktop Runtime Bridge (WITHOUT window.DiscordNative!)
            // CRITICAL: Just like real desktop Equibop / Vesktop, we intentionally do NOT define window.DiscordNative.
            // Defining window.DiscordNative sets Discord's isWeb() = false, which disables DAVE E2EE on MediaEngineWebRTC
            // (causing voice channels to loop "Autenticando" -> 4017 DAVE_DOWNGRADE_REFUSED) AND shows the red
            // CORRUPT_INSTALLATION banner when Windows C++ discord_voice.node is absent.
            // Without window.DiscordNative, Discord runs 100% real MediaEngineWebRTC + libdave WASM E2EE + Go Live
            // Screen Share, while Equibop/Vesktop provides Desktop PC identity, Equicord (377+ plugins), Rich Presence,
            // notifications, clipboard, file saving, and full-screen keyboard-free capture.
            try {
                localStorage.setItem("BrowserHandoffStore", "false");
            } catch (_) {}

            if (!window.VesktopNative) {
                function wrapSafe(obj) {
                    return new Proxy(obj, {
                        get(target, prop, receiver) {
                            if (prop in target) {
                                return Reflect.get(target, prop, receiver);
                            }
                            if (
                                typeof prop === "symbol" ||
                                prop === "then" ||
                                prop === "toJSON" ||
                                prop === "$$typeof"
                            ) {
                                return undefined;
                            }
                            return () => undefined;
                        }
                    });
                }

                const moduleVersionsReport = () => Object.assign({}, MODULE_VERSIONS, {
                    discord_voice: "Shakaz 510k (1.0.9024)"
                });

                const vesktopBridge = wrapSafe({
                    app: wrapSafe({
                        relaunch: () => postNative(NATIVE_HANDLER, { type: "relaunch" }),
                        getVersion: () => "9.6.0",
                        getGitHash: () => "equibop-ios-v10.24-shakaz",
                        getModuleVersions: moduleVersionsReport,
                        isDevBuild: () => false,
                        setBadgeCount: (count) => sendBadge(Number(count || 0)),
                        supportsWindowsTransparency: () => false,
                        getEnableHardwareAcceleration: () => true,
                        isOutdated: async () => false,
                        getPlatformSpoofInfo: () => ({
                            spoofed: ENABLE_FULL_DISCORD_NATIVE,
                            platform: "win32",
                            arch: "x64"
                        })
                    }),
                    clipboard: wrapSafe({
                        copyImage: async (buffer, filename) => {
                            const b64 = bytesToBase64(buffer);
                            if (b64) {
                                postNative(NATIVE_HANDLER, {
                                    type: "clipboardCopyImage",
                                    base64: b64,
                                    filename: String(filename || "image.png")
                                });
                            }
                        }
                    }),
                    win: wrapSafe({
                        focus: () => {},
                        close: () => {},
                        minimize: () => {},
                        maximize: () => {},
                        setZoomFactor: (factor) => {
                            postNative(NATIVE_HANDLER, { type: "setZoomFactor", factor: Number(factor || 1) });
                        }
                    }),
                    voice: wrapSafe({
                        hasWebRTC: () => true,
                        hasDAVE: () => true,
                        hasVoiceX10: () => Boolean(VOICE_X10_CONFIG && VOICE_X10_CONFIG.enabled),
                        getVoiceX10Config: () => Object.assign({}, VOICE_X10_CONFIG),
                        getModuleVersion: () => "Shakaz 510k (1.0.9024)",
                        engine: "Shakaz Voice Engine 510k (shakaz/discord_voice.node ARM64) + Opus 192k/ch->510k Stereo + DAVE E2EE + VideoToolbox"
                    }),
                    screenShare: wrapSafe({
                        supported: () => true,
                        keyboardHidden: () => true
                    }),
                    arrpc: wrapSafe({
                        enabled: true,
                        endpoint: "ws://127.0.0.1:6463"
                    }),
                    nativeFetch: window.__landerNativeFetch
                });
                window.VesktopNative = vesktopBridge;
                window.EquibopNative = vesktopBridge;
                window.__landerGetModuleVersions = moduleVersionsReport;
                // Keep window.DiscordNative undefined so Discord's isWeb() stays true and libdave WASM E2EE
                // works without 4017 DAVE_DOWNGRADE_REFUSED; if another layer defines it, expose x10b version.
                if (window.DiscordNative && window.DiscordNative.app) {
                    try {
                        window.DiscordNative.app.getModuleVersions = moduleVersionsReport;
                    } catch (_) {}
                }
            }
        })();
        """##
    }

    static func desktopUXScript() -> String {
        let nativeHandler = nativeBridgeHandlerName
        let uxBootHeader = ##"""
        window.__landerUXBootConfig = {
            nativeHandler: "\##(nativeHandler)"
        };
        """##

        if let otaUXJS = LanderOTAUpdater.loadActiveDesktopUXJS() {
            return uxBootHeader + "\n" + otaUXJS
        }

        return uxBootHeader + "\n" + ##"""
        (() => {
            "use strict";

            const host = (window.location && window.location.hostname || "").toLowerCase();
            const isDiscordHost =
                host === "discord.com" ||
                host.endsWith(".discord.com") ||
                host === "discordapp.com" ||
                host.endsWith(".discordapp.com");

            if (!isDiscordHost) {
                return;
            }

            if (window.__landerDesktopUXInstalled) {
                return;
            }
            window.__landerDesktopUXInstalled = true;

            const __UXBC = window.__landerUXBootConfig || {};
            const NATIVE_HANDLER = typeof __UXBC.nativeHandler === "string" ? __UXBC.nativeHandler : "\##(nativeHandler)";

            function postNative(payload) {
                try {
                    const handlers = window.webkit && window.webkit.messageHandlers;
                    if (handlers && handlers[NATIVE_HANDLER] && typeof handlers[NATIVE_HANDLER].postMessage === "function") {
                        handlers[NATIVE_HANDLER].postMessage(payload);
                    }
                } catch (_) {}
            }

            // 1. Force desktop platform-win class on <html>
            let syncingPlatformClass = false;
            function ensureDesktopPlatformClass() {
                if (syncingPlatformClass) return;
                const root = document.documentElement;
                if (!root) return;
                const needsRemove = root.classList.contains("platform-web");
                const needsAdd = !root.classList.contains("platform-win") && !root.classList.contains("platform-osx");
                if (!needsRemove && !needsAdd) return;

                syncingPlatformClass = true;
                try {
                    if (needsRemove) root.classList.remove("platform-web");
                    if (needsAdd) root.classList.add("platform-win");
                    if (window.__landerHookStreamHidden === true && !root.classList.contains("lander-hook-stealth")) {
                        root.classList.add("lander-hook-stealth");
                    }
                    if (window.__landerHookUserVisible === false && !root.classList.contains("lander-hook-hidden")) {
                        root.classList.add("lander-hook-hidden");
                    }
                } finally {
                    syncingPlatformClass = false;
                }
            }

            function installDesktopCSS() {
                if (document.getElementById("lander-desktop-pc-css")) return;
                const style = document.createElement("style");
                style.id = "lander-desktop-pc-css";
                style.textContent = [
                    ":root {",
                    "  --ios-safe-top: 0px;",
                    "  --ios-safe-bottom: 0px;",
                    "  --ios-safe-left: 0px;",
                    "  --ios-safe-right: 0px;",
                    "}",
                    "/* iOS v12.25 Ultra-Fluid 60/120 FPS GPU Diet + Instant Modals/Edit Channel + Dual-DC Background Freeze (100% preserves green speaking rings!) */",
                    "/* ZERO universal '*' or ':has()' selectors so opening Edit Channel / Settings / switching servers is instant! */",
                    "[class*='backdrop_'], [class*='blur_'], [class*='glass_'], [class*='popout_'], [class*='menu_'] { -webkit-backdrop-filter: none !important; backdrop-filter: none !important; -webkit-filter: none !important; filter: none !important; }",
                    "[class*='scroller_'] { -webkit-overflow-scrolling: touch !important; overscroll-behavior: contain !important; scroll-behavior: auto !important; contain: layout style !important; }",
                    "/* v12.13: NO content-visibility on chat messages (it caused cascading ResizeObserver relayouts on every channel switch) */",
                    "[class*='membersWrap_'], [class*='tile_'], [class*='participant_'], [class*='member_'], [class*='voiceUser_'] { contain: layout style !important; }",
                    "[class*='messageListItem_'], [class*='channel_'], [class*='listItem_'], [class*='member_'], [class*='voiceUser_'], [class*='interactive_'], [class*='containerDefault_'] { transition: none !important; box-shadow: none !important; will-change: auto !important; }",
                    "[class*='layer_'], [class*='standardSidebarView_'], [class*='modal_'], [class*='modalRoot_'], [class*='popout_'], [class*='menu_'], [class*='backdrop_'] { transition: none !important; animation: none !important; }",
                    "[class*='avatarDecoration_'], [class*='profileEffects_'], [class*='profileEffect_'], [class*='nameplate_'], [class*='effect_'] { display: none !important; animation: none !important; }",
                    "[class*='shimmer_'], [class*='skeleton_'], [class*='typingDots_'], [class*='sparkles_'], [class*='confetti_'], [class*='lottie_'] { animation: none !important; }",
                    "/* v12.38: Targeted bg pause (ZERO universal '*' recalc storm & ZERO GPU tile eviction on DC1<->DC2 switch!) */",
                    "html.lander-dc1-bg [class*='avatar_'], html.lander-dc1-bg [class*='lottie_'], html.lander-dc1-bg [class*='emoji'], html.lander-dc1-bg [class*='spinner_'], html.lander-dc1-bg [class*='speaking_'], html.lander-dc1-bg svg, html.lander-dc1-bg img { animation-play-state: paused !important; transition: none !important; }",
                    "html.lander-dc1-bg video, html.lander-dc1-bg canvas { visibility: hidden !important; }",
                    "img { decoding: async; }",
                    "html, body, #app-mount {",
                    "  -webkit-text-size-adjust: none !important;",
                    "  text-size-adjust: none !important;",
                    "  touch-action: manipulation !important;",
                    "}",
                    "html, body {",
                    "  width: var(--lander-vw, 100%) !important;",
                    "  height: var(--lander-vh, 100%) !important;",
                    "  margin: 0 !important;",
                    "  overflow: hidden !important;",
                    "  background-color: #1e1f22 !important;",
                    "  overscroll-behavior: none !important;",
                    "  -webkit-tap-highlight-color: transparent !important;",
                    "}",
                    "input, textarea, select, [contenteditable='true'] {",
                    "  font-size: max(16px, 1em) !important;",
                    "  touch-action: manipulation !important;",
                    "}",
                    "#app-mount {",
                    "  width: var(--lander-vw, 100%) !important;",
                    "  height: var(--lander-vh, 100%) !important;",
                    "  box-sizing: border-box !important;",
                    "  padding-top: var(--ios-safe-top, 0px) !important;",
                    "  padding-bottom: var(--ios-safe-bottom, 0px) !important;",
                    "  padding-left: var(--ios-safe-left, 0px) !important;",
                    "  padding-right: var(--ios-safe-right, 0px) !important;",
                    "  background-color: #1e1f22 !important;",
                    "}",
                    "/* v10.35 Authentic Discord PC Windows 2026 Visual Refresh Top Bar & Layout Fix (Zero Top Clipping!) */",
                    ":root, html.platform-win, html.visual-refresh, .visual-refresh {",
                    "  --custom-app-top-bar-height: 36px !important;",
                    "}",
                    "#app-mount [class*='base_'] > [class*='bar_'],",
                    "#app-mount [class*='titleBar_'] {",
                    "  height: 36px !important;",
                    "  min-height: 36px !important;",
                    "  max-height: 36px !important;",
                    "  margin-top: 0 !important;",
                    "  top: 0 !important;",
                    "  padding-top: 0 !important;",
                    "  padding-bottom: 0 !important;",
                    "  padding-left: 8px !important;",
                    "  padding-right: 0 !important;",
                    "  display: flex !important;",
                    "  align-items: center !important;",
                    "  box-sizing: border-box !important;",
                    "  overflow: visible !important;",
                    "  z-index: 120 !important;",
                    "}",
                    "#app-mount [class*='bar_'] > [class*='leading_'],",
                    "#app-mount [class*='bar_'] > [class*='title_'],",
                    "#app-mount [class*='bar_'] > [class*='trailing_'] {",
                    "  height: 36px !important;",
                    "  min-height: 36px !important;",
                    "  display: flex !important;",
                    "  align-items: center !important;",
                    "  margin-top: 0 !important;",
                    "  padding-top: 0 !important;",
                    "  padding-bottom: 0 !important;",
                    "  transform: none !important;",
                    "}",
                    "#app-mount [class*='bar_'] > [class*='title_'] {",
                    "  gap: 6px !important;",
                    "  line-height: 1.2 !important;",
                    "}",
                    "#app-mount [class*='bar_'] > [class*='trailing_'] {",
                    "  gap: 2px !important;",
                    "}",
                    "/* Authentic Windows Desktop thin dark scrollbars */",
                    "::-webkit-scrollbar {",
                    "  width: 8px !important;",
                    "  height: 8px !important;",
                    "}",
                    "::-webkit-scrollbar-track {",
                    "  background: rgba(0, 0, 0, 0.16) !important;",
                    "}",
                    "::-webkit-scrollbar-thumb {",
                    "  background: rgba(255, 255, 255, 0.18) !important;",
                    "  border-radius: 999px !important;",
                    "  border: 2px solid transparent !important;",
                    "  background-clip: padding-box !important;",
                    "}",
                    "/* Hide web-only Download Desktop App banners & nags */",
                    "#app-download-button,",
                    "[data-list-item-id='guildsnav___app-download-button'],",
                    "[class*='downloadApps_'],",
                    "[class*='mobileWebBanner_'] {",
                    "  display: none !important;",
                    "}",
                    "#app-mount [role='listitem'],",
                    "#app-mount [role='treeitem'],",
                    "#app-mount [role='button'],",
                    "#app-mount [role='article'],",
                    "#app-mount nav,",
                    "#app-mount img {",
                    "  -webkit-touch-callout: none !important;",
                    "}",
                    "#app-mount input, #app-mount textarea, #app-mount [contenteditable='true'], #app-mount [role='textbox'] {",
                    "  -webkit-touch-callout: default !important;",
                    "  -webkit-user-select: text !important;",
                    "  user-select: text !important;",
                    "}",
                    ".lander-touch-hovered [class*='buttonContainer_'],",
                    ".lander-touch-hovered [class*='buttons_'] {",
                    "  opacity: 1 !important;",
                    "  pointer-events: auto !important;",
                    "  visibility: visible !important;",
                    "}",
                    "html.lander-hook-stealth #yex-root,",
                    "html.lander-hook-stealth #yex-prio-btn,",
                    "html.lander-hook-stealth #yex-deaf-btn,",
                    "html.lander-hook-stealth #yex-debug-overlay,",
                    "html.lander-hook-stealth #pv-wider,",
                    "html.lander-hook-stealth #quickhaas,",
                    "html.lander-hook-stealth #pnp,",
                    "html.lander-hook-stealth #polarity,",
                    "html.lander-hook-stealth #fpx-bar,",
                    "html.lander-hook-stealth [id^='yex-inc-'],",
                    "html.lander-hook-hidden #yex-root,",
                    "html.lander-hook-hidden #yex-prio-btn,",
                    "html.lander-hook-hidden #yex-deaf-btn,",
                    "html.lander-hook-hidden #yex-debug-overlay,",
                    "html.lander-hook-hidden #pv-wider,",
                    "html.lander-hook-hidden #quickhaas,",
                    "html.lander-hook-hidden #pnp,",
                    "html.lander-hook-hidden #polarity,",
                    "html.lander-hook-hidden #fpx-bar,",
                    "html.lander-hook-hidden [id^='yex-inc-'] {",
                    "  display: none !important;",
                    "  visibility: hidden !important;",
                    "  opacity: 0 !important;",
                    "  pointer-events: none !important;",
                    "}"
                ].join("\n");
                (document.head || document.documentElement).appendChild(style);
            }

            window.__landerSetHookStreamHidden = function (hidden) {
                window.__landerHookStreamHidden = Boolean(hidden);
                if (document.documentElement) {
                    document.documentElement.classList.toggle("lander-hook-stealth", Boolean(hidden));
                }
            };

            window.__landerSetHookUserVisible = function (visible) {
                window.__landerHookUserVisible = Boolean(visible);
                if (document.documentElement) {
                    document.documentElement.classList.toggle("lander-hook-hidden", !visible);
                }
            };

            // 2. Long-press (450ms) -> Desktop Right-Click (contextmenu) + haptic bridge
            let pressTimer = null;
            let pressStartX = 0;
            let pressStartY = 0;
            let suppressNextClick = false;
            let suppressClickTimer = null;

            function isEditableElement(el) {
                if (!el || !(el instanceof Element)) return false;
                if (el.closest("input, textarea, [contenteditable='true'], [role='textbox'], select")) {
                    return true;
                }
                const sel = window.getSelection && window.getSelection();
                if (sel && sel.type === "Range" && String(sel).trim().length > 0) {
                    return true;
                }
                return false;
            }

            function cancelLongPress() {
                if (pressTimer !== null) {
                    clearTimeout(pressTimer);
                    pressTimer = null;
                }
            }

            function armSuppressNextClick() {
                suppressNextClick = true;
                if (suppressClickTimer !== null) clearTimeout(suppressClickTimer);
                suppressClickTimer = setTimeout(() => {
                    suppressNextClick = false;
                    suppressClickTimer = null;
                }, 450);
            }

            document.addEventListener("click", (e) => {
                if (suppressNextClick) {
                    suppressNextClick = false;
                    e.preventDefault();
                    e.stopPropagation();
                }
            }, true);

            document.addEventListener("touchstart", (e) => {
                cancelLongPress();
                if (!e.touches || e.touches.length !== 1) return;
                const touch = e.touches[0];
                const startTarget = e.target;
                if (isEditableElement(startTarget)) return;

                pressStartX = touch.clientX;
                pressStartY = touch.clientY;
                const screenX = touch.screenX;
                const screenY = touch.screenY;

                pressTimer = setTimeout(() => {
                    pressTimer = null;
                    const target = document.elementFromPoint(pressStartX, pressStartY) || startTarget;
                    if (!target || isEditableElement(target)) return;

                    armSuppressNextClick();
                    postNative({ type: "haptic", style: "contextMenu" });

                    const eventInit = {
                        bubbles: true,
                        cancelable: true,
                        view: window,
                        button: 2,
                        buttons: 2,
                        clientX: pressStartX,
                        clientY: pressStartY,
                        screenX: screenX,
                        screenY: screenY
                    };
                    try {
                        target.dispatchEvent(new MouseEvent("mousedown", eventInit));
                        target.dispatchEvent(new MouseEvent("contextmenu", eventInit));
                    } catch (_) {}
                }, 450);
            }, { passive: true, capture: true });

            document.addEventListener("touchmove", (e) => {
                if (pressTimer === null || !e.touches || e.touches.length !== 1) {
                    cancelLongPress();
                    return;
                }
                const dx = e.touches[0].clientX - pressStartX;
                const dy = e.touches[0].clientY - pressStartY;
                if ((dx * dx + dy * dy) > 100) {
                    cancelLongPress();
                }
            }, { passive: true, capture: true });

            document.addEventListener("touchend", cancelLongPress, { passive: true, capture: true });
            document.addEventListener("touchcancel", cancelLongPress, { passive: true, capture: true });

            // 3. Touch hover helper for desktop message action bar
            let lastHoveredMessage = null;

            function clearTouchHover() {
                if (lastHoveredMessage) {
                    lastHoveredMessage.classList.remove("lander-touch-hovered");
                    try {
                        lastHoveredMessage.dispatchEvent(new MouseEvent("mouseleave", { bubbles: false }));
                    } catch (_) {}
                    lastHoveredMessage = null;
                }
            }

            document.addEventListener("touchend", (e) => {
                if (suppressNextClick) return;
                const target = e.target;
                if (!target || !(target instanceof Element)) return;
                // v10.24 TOUCH-TO-OPEN SUBMENU FIX:
                // Discord desktop menus like "Dispositivo de entrada >" & "Perfil de entrada >" open their
                // nested submenu on mouseenter/mouseover. On iOS touch, synthesize hover events on tap!
                const menuItemEl = target.closest("[role='menuitem'], [role='menuitemradio'], [role='menuitemcheckbox']");
                if (menuItemEl && menuItemEl.closest("[role='menu']")) {
                    const hasSubmenu = menuItemEl.getAttribute("aria-haspopup") === "menu"
                        || menuItemEl.hasAttribute("aria-expanded")
                        || Boolean(menuItemEl.querySelector("[class*='caret_'], [class*='submenu'], svg path[d*='10.7'], svg[class*='icon_']"))
                        || /dispositivo de entrada|dispositivo de salida|perfil de entrada|input device|output device|input profile/i.test(menuItemEl.textContent || "");
                    if (hasSubmenu) {
                        const touch = (e.changedTouches && e.changedTouches[0]) || null;
                        const init = {
                            bubbles: true,
                            cancelable: true,
                            view: window,
                            clientX: touch ? touch.clientX : 0,
                            clientY: touch ? touch.clientY : 0
                        };
                        try {
                            menuItemEl.dispatchEvent(new PointerEvent("pointerover", { ...init, pointerType: "mouse" }));
                            menuItemEl.dispatchEvent(new PointerEvent("pointerenter", { ...init, bubbles: false, pointerType: "mouse" }));
                            menuItemEl.dispatchEvent(new MouseEvent("mouseover", init));
                            menuItemEl.dispatchEvent(new MouseEvent("mouseenter", { ...init, bubbles: false }));
                            menuItemEl.dispatchEvent(new MouseEvent("mousemove", init));
                        } catch (_) {}
                    }
                    // Also handle selecting a microphone item inside the opened submenu!
                    const txt = (menuItemEl.textContent || "").trim();
                    if (txt && menuItemEl.getAttribute("role") === "menuitemradio") {
                        const menuEl = menuItemEl.closest("[role='menu']");
                        const menuId = (menuEl && (menuEl.id || menuEl.getAttribute("aria-label") || "")) || "";
                        if (/input|entrada|mic|audio/i.test(menuId) || /yeti|iphone|bluetooth|hfp|airpods|shakaz|micrófono|microphone/i.test(txt)) {
                            try {
                                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.discordNative) {
                                    window.webkit.messageHandlers.discordNative.postMessage({ type: "audioDeviceSelect", inputHint: txt });
                                }
                            } catch (_) {}
                        }
                    }
                    return;
                }
                // v12.3 SAFE POPOUT VIEWPORT CLAMP:
                // ONLY clamp anchored floating popouts/menus (NEVER full-viewport Settings / Profile [role='dialog'] layers,
                // which use inset:0 + flex centering — touching top/bottom on those cropped Settings & Profile modals!).
                // v12.13: skip entirely for channel-list taps (switching channels) and coalesce rapid taps.
                const isChannelListTap = Boolean(target.closest("[data-list-item-id^='channels___'], [data-list-item-id^='private-channels'], [data-list-item-id^='guildsnav']"));
                if (window.__landerPopoutClampTimer) { clearTimeout(window.__landerPopoutClampTimer); window.__landerPopoutClampTimer = 0; }
                if (!isChannelListTap) window.__landerPopoutClampTimer = setTimeout(() => {
                    window.__landerPopoutClampTimer = 0;
                    try {
                        const vh = (window.__landerVirtualHeight > 180) ? window.__landerVirtualHeight : (window.innerHeight || 600);
                        const vw = (window.__landerVirtualWidth > 180) ? window.__landerVirtualWidth : (window.innerWidth || 1000);
                        const layers = document.querySelectorAll("#app-mount [class*='layerContainer_'] > [class*='layer_']");
                        for (const ly of layers) {
                            // Never mutate modal/dialog/settings/backdrop layers!
                            if (ly.querySelector("[role='dialog'], [class*='standardSidebarView_'], [class*='modal_'], [class*='modalRoot_'], [class*='userProfileModalOuter_'], [class*='backdrop_']")) {
                                continue;
                            }
                            const pop = ly.querySelector("[class*='accountProfilePopoutWrapper_'], [class*='userPopoutOuter_'], [role='menu']");
                            if (!pop) continue;
                            const r = ly.getBoundingClientRect();
                            if (!r || r.height < 40 || r.width >= vw * 0.72) continue;
                            if (r.height > vh - 16) {
                                pop.style.maxHeight = Math.max(220, Math.floor(vh - 16)) + "px";
                                pop.style.overflowY = "auto";
                                pop.style.webkitOverflowScrolling = "touch";
                                ly.style.top = "8px";
                                ly.style.bottom = "auto";
                            } else if (r.bottom > vh - 8) {
                                const curTop = parseFloat(getComputedStyle(ly).top);
                                const shift = r.bottom - (vh - 8);
                                if (Number.isFinite(curTop)) {
                                    ly.style.top = Math.max(8, Math.round(curTop - shift)) + "px";
                                    ly.style.bottom = "auto";
                                } else {
                                    ly.style.bottom = "8px";
                                }
                            }
                            if (r.right > vw - 8) {
                                const curLeft = parseFloat(getComputedStyle(ly).left);
                                if (Number.isFinite(curLeft)) {
                                    ly.style.left = Math.max(8, Math.round(curLeft - (r.right - (vw - 8)))) + "px";
                                }
                            }
                        }
                    } catch (_) {}
                }, 120);
                if (target.closest("[class*='buttonContainer_'], [class*='buttons_'], [role='menu'], [role='dialog']")) {
                    return;
                }
                const messageEl = target.closest("[id^='chat-messages-'], [role='article']");
                if (!messageEl) {
                    clearTouchHover();
                    return;
                }
                if (lastHoveredMessage === messageEl) return;

                clearTouchHover();
                lastHoveredMessage = messageEl;
                messageEl.classList.add("lander-touch-hovered");

                const touch = (e.changedTouches && e.changedTouches[0]) || null;
                const init = {
                    bubbles: true,
                    cancelable: true,
                    view: window,
                    clientX: touch ? touch.clientX : 0,
                    clientY: touch ? touch.clientY : 0
                };
                try {
                    messageEl.dispatchEvent(new MouseEvent("mouseenter", { ...init, bubbles: false }));
                    messageEl.dispatchEvent(new MouseEvent("mouseover", init));
                    messageEl.dispatchEvent(new MouseEvent("mousemove", init));
                } catch (_) {}
            }, { passive: true });

            // 4. Single-shot #app-mount MutationObserver for instant splash dismiss
            let appReadySent = false;
            let appReadyObserver = null;

            function checkAndNotifyAppReady() {
                if (appReadySent) return true;
                const mount = document.getElementById("app-mount");
                if (mount && mount.childElementCount > 0) {
                    appReadySent = true;
                    if (appReadyObserver) {
                        try { appReadyObserver.disconnect(); } catch (_) {}
                        appReadyObserver = null;
                    }
                    postNative({ type: "appReady" });
                    return true;
                }
                return false;
            }

            function attachAppReadyDetector() {
                if (checkAndNotifyAppReady()) return;
                const mount = document.getElementById("app-mount");
                const target = mount || document.body || document.documentElement || document;
                if (!target || typeof MutationObserver === "undefined") return;

                if (appReadyObserver) {
                    try { appReadyObserver.disconnect(); } catch (_) {}
                }
                appReadyObserver = new MutationObserver(() => {
                    checkAndNotifyAppReady();
                });
                try {
                    appReadyObserver.observe(target, {
                        childList: true,
                        subtree: target !== mount
                    });
                } catch (_) {}
            }

            // 5. Belt-and-suspenders guard for corrupt-install banners (article 115004307527 / 360045138571)
            function hideCorruptInstallBanner() {
                try {
                    const links = document.querySelectorAll(
                        "a[href*='115004307527'], a[href*='360045138571'], a[href*='corrupt']"
                    );
                    for (const link of links) {
                        let node = link;
                        for (let depth = 0; depth < 6 && node && node.parentElement; depth++) {
                            const cls = typeof node.className === "string" ? node.className.toLowerCase() : "";
                            if (
                                cls.includes("notice") ||
                                cls.includes("banner") ||
                                cls.includes("status") ||
                                node.getAttribute("role") === "alert"
                            ) {
                                node.style.setProperty("display", "none", "important");
                                break;
                            }
                            node = node.parentElement;
                        }
                    }
                } catch (_) {}
            }

            // 6. v12.12 ZERO-CLIP KEYBOARD LOCK: prevent iOS keyboard focus/animation from scrolling or cutting the bottom of the PC monitor viewport
            let keyboardScrollLockTimers = [];
            function lockViewportScrollIfDesktopFit() {
                try {
                    if (window.__landerAllowScroll) return;
                    if (window.scrollX !== 0 || window.scrollY !== 0) {
                        window.scrollTo(0, 0);
                    }
                    const de = document.documentElement;
                    if (de && (de.scrollTop !== 0 || de.scrollLeft !== 0)) {
                        de.scrollTop = 0;
                        de.scrollLeft = 0;
                    }
                    const bd = document.body;
                    if (bd && (bd.scrollTop !== 0 || bd.scrollLeft !== 0)) {
                        bd.scrollTop = 0;
                        bd.scrollLeft = 0;
                    }
                    const mt = document.getElementById("app-mount");
                    if (mt && (mt.scrollTop !== 0 || mt.scrollLeft !== 0)) {
                        mt.scrollTop = 0;
                        mt.scrollLeft = 0;
                    }
                } catch (_) {}
            }
            window.__landerLockViewportScroll = lockViewportScrollIfDesktopFit;

            function scheduleKeyboardScrollLockBurst() {
                lockViewportScrollIfDesktopFit();
                for (let i = 0; i < keyboardScrollLockTimers.length; i++) {
                    clearTimeout(keyboardScrollLockTimers[i]);
                }
                keyboardScrollLockTimers.length = 0;
                keyboardScrollLockTimers.push(setTimeout(lockViewportScrollIfDesktopFit, 60));
                keyboardScrollLockTimers.push(setTimeout(lockViewportScrollIfDesktopFit, 180));
                keyboardScrollLockTimers.push(setTimeout(lockViewportScrollIfDesktopFit, 420));
            }

            let kbRafLockPending = false;
            function lockViewportOnNextFrame() {
                if (kbRafLockPending || window.__landerAllowScroll) return;
                kbRafLockPending = true;
                requestAnimationFrame(() => {
                    kbRafLockPending = false;
                    lockViewportScrollIfDesktopFit();
                });
            }

            document.addEventListener("focusin", scheduleKeyboardScrollLockBurst, true);
            document.addEventListener("focusout", scheduleKeyboardScrollLockBurst, true);
            document.addEventListener("input", lockViewportOnNextFrame, true);
            document.addEventListener("selectionchange", lockViewportOnNextFrame, true);
            if (window.visualViewport && typeof window.visualViewport.addEventListener === "function") {
                const onVisualViewportShift = () => {
                    if (window.__landerAllowScroll) return;
                    lockViewportScrollIfDesktopFit();
                    requestAnimationFrame(lockViewportScrollIfDesktopFit);
                };
                window.visualViewport.addEventListener("scroll", onVisualViewportShift, { passive: true });
                window.visualViewport.addEventListener("resize", onVisualViewportShift, { passive: true });
            }

            // v12.23 Safe tap-outside keyboard dismissal on iOS:
            // NEVER treat [role='combobox'], <select>, checkboxes, radios, or sliders as text keyboards,
            // and NEVER blur before React's click fires on [role='option'] / [role='listbox'] / [role='switch']!
            try {
                let kbTapX = 0, kbTapY = 0;
                const isTextKeyboardNode = (n) => {
                    if (!n || n.nodeType !== 1) return false;
                    if (n.closest && n.closest("textarea, [contenteditable='true'], [role='textbox'], [role='searchbox'], input:not([type='checkbox']):not([type='radio']):not([type='range']):not([type='button']):not([type='submit']):not([type='reset']):not([type='file']):not([type='color']):not([type='hidden'])")) {
                        return true;
                    }
                    return false;
                };
                const isInteractiveControlNode = (n) => {
                    if (!n || n.nodeType !== 1) return false;
                    if (n.closest && n.closest("button, [role='button'], [role='option'], [role='listbox'], [role='menu'], [role='menuitem'], [role='menuitemradio'], [role='menuitemcheckbox'], [role='combobox'], [role='switch'], [role='checkbox'], [role='radio'], [role='slider'], [role='tab'], label, a, [class*='popout'], [class*='select'], [class*='emoji'], [class*='attachButton'], [class*='submitButton']")) {
                        return true;
                    }
                    return false;
                };
                document.addEventListener("touchstart", (e) => {
                    const t = e.touches && e.touches[0];
                    if (t) { kbTapX = t.clientX; kbTapY = t.clientY; }
                }, { capture: true, passive: true });
                document.addEventListener("touchend", (e) => {
                    try {
                        const ae = document.activeElement;
                        if (!ae || !isTextKeyboardNode(ae)) return;
                        const t = e.changedTouches && e.changedTouches[0];
                        if (t && (Math.abs(t.clientX - kbTapX) > 12 || Math.abs(t.clientY - kbTapY) > 12)) return;
                        const target = e.target;
                        if (isTextKeyboardNode(target) || isInteractiveControlNode(target)) return;
                        if (typeof ae.blur === "function") ae.blur();
                    } catch (_) {}
                }, { capture: true, passive: true });
            } catch (_) {}

            // v12.28 ZERO-FREEZE Hybrid-Mode Modal/Popout un-cropper & incremental async CSSStyleSheet vh rewriter!
            // Eliminates the 24s freeze when opening Settings / Channel Status on 4 GB RAM iPhones:
            // - WeakSet tracks scanned stylesheets so opening Settings NEVER re-scans 45,000 existing CSS rules!
            // - Newly loaded stylesheets are processed in 3ms async chunks (zero main-thread jank).
            // - Modal/popout fixer runs at most once per animation frame with ZERO 160-element getComputedStyle storms!
            try {
                const fixHybridModalOrPopout = (rootNode) => {
                    try {
                        const vw = Number(window.__landerVirtualWidth || 0);
                        const vh = Number(window.__landerVirtualHeight || 0);
                        const sc = Number(window.__landerCssScale || 1.0);
                        if (!(vw > 0 && vh > 0 && sc < 0.99)) return;
                        if (!rootNode || rootNode.nodeType !== 1 || !rootNode.isConnected) return;

                        const dialogs = [];
                        if (rootNode.matches && rootNode.matches("[role='dialog'], [class*='modalRoot_']")) dialogs.push(rootNode);
                        if (rootNode.querySelectorAll) {
                            const found = rootNode.querySelectorAll("[role='dialog'], [class*='modalRoot_']");
                            for (let di = 0; di < found.length && di < 4; di++) dialogs.push(found[di]);
                        }
                        for (const dlg of dialogs) {
                            const ch = dlg.clientHeight || 0;
                            const cw = dlg.clientWidth || 0;
                            if (ch <= 80) continue;
                            const hasSettingsNav = Boolean(dlg.querySelector("nav, [role='tablist'], [class*='sidebarRegion'], [class*='sidebar_']"));
                            if (hasSettingsNav && ch < vh * 0.72) {
                                const targetH = Math.round(Math.min(860, vh - 56));
                                const targetW = Math.round(Math.min(1140, vw - 56));
                                dlg.style.setProperty("height", targetH + "px", "important");
                                dlg.style.setProperty("max-height", Math.round(vh - 36) + "px", "important");
                                if (cw < targetW * 0.85) {
                                    dlg.style.setProperty("width", targetW + "px", "important");
                                    dlg.style.setProperty("max-width", Math.round(vw - 36) + "px", "important");
                                }
                            } else if (ch < vh * 0.65 && dlg.scrollHeight > ch + 28) {
                                dlg.style.setProperty("max-height", Math.round(vh - 48) + "px", "important");
                                const sh = dlg.scrollHeight;
                                if (sh > ch + 28) {
                                    dlg.style.setProperty("height", Math.round(Math.min(sh + 24, vh - 56)) + "px", "important");
                                }
                            }
                        }

                        const pops = [];
                        if (rootNode.matches && rootNode.matches("[class*='accountProfilePopoutWrapper_'], [class*='userPopoutOuter_'], [class*='userProfileOuter_']")) pops.push(rootNode);
                        if (rootNode.querySelectorAll) {
                            const foundP = rootNode.querySelectorAll("[class*='accountProfilePopoutWrapper_'], [class*='userPopoutOuter_'], [class*='userProfileOuter_']");
                            for (let pi = 0; pi < foundP.length && pi < 3; pi++) pops.push(foundP[pi]);
                        }
                        for (const pop of pops) {
                            pop.style.setProperty("max-height", Math.round(vh - 24) + "px", "important");
                            const scrollers = pop.querySelectorAll("[class*='scroller'], [class*='body'], [class*='inner']");
                            const limit = Math.min(scrollers.length, 8);
                            for (let ki = 0; ki < limit; ki++) {
                                const kEl = scrollers[ki];
                                const curMax = kEl.style.maxHeight;
                                if (!curMax || curMax.indexOf("px") === -1) {
                                    kEl.style.setProperty("max-height", Math.round(vh - 40) + "px", "important");
                                }
                            }
                        }
                    } catch (_) {}
                };

                let scannedHybridSheets = typeof WeakSet !== "undefined" ? new WeakSet() : null;
                let hybridVhRulesBuffer = [];
                let hybridVhScanQueue = [];
                let hybridVhScanTimer = null;
                let hybridVhActive = false;

                const flushHybridVhSheetQueue = () => {
                    hybridVhScanTimer = null;
                    if (!hybridVhActive || !hybridVhScanQueue.length) return;
                    const vhRx = /([0-9]+(?:\.[0-9]+)?)(?:d|s|l)?vh\b/gi;
                    const replaceVh = (val) => val.replace(vhRx, (_, num) => "calc(var(--lander-vh, 100vh) * " + (parseFloat(num) / 100).toFixed(4) + ")");
                    const props = ["height", "max-height", "min-height"];
                    const t0 = performance.now();
                    let appended = false;

                    while (hybridVhScanQueue.length > 0 && (performance.now() - t0) < 3.5) {
                        const job = hybridVhScanQueue[0];
                        const rules = job.rules;
                        const len = rules.length;
                        let ri = job.idx;
                        const batchEnd = Math.min(len, ri + 450);
                        for (; ri < batchEnd; ri++) {
                            const r = rules[ri];
                            if (!r || r.type !== 1 || !r.style || !r.selectorText) continue;
                            const decls = [];
                            for (let pi = 0; pi < props.length; pi++) {
                                const p = props[pi];
                                const v = r.style.getPropertyValue(p);
                                if (v && v.indexOf("vh") !== -1 && /vh\b/i.test(v)) {
                                    decls.push(p + ":" + replaceVh(v) + " !important");
                                }
                            }
                            if (decls.length > 0) {
                                hybridVhRulesBuffer.push(r.selectorText + "{" + decls.join(";") + "}");
                                appended = true;
                            }
                        }
                        job.idx = ri;
                        if (ri >= len) {
                            hybridVhScanQueue.shift();
                        }
                    }

                    if (appended) {
                        const headOrRoot = document.head || document.documentElement;
                        if (headOrRoot) {
                            let st = document.getElementById("lander-hybrid-vh-fix");
                            if (!st) {
                                st = document.createElement("style");
                                st.id = "lander-hybrid-vh-fix";
                                headOrRoot.appendChild(st);
                            }
                            st.textContent = hybridVhRulesBuffer.join("\n");
                        }
                    }

                    if (hybridVhScanQueue.length > 0) {
                        hybridVhScanTimer = setTimeout(flushHybridVhSheetQueue, 16);
                    }
                };

                window.__landerPatchHybridVhSheets = (enableHybrid) => {
                    try {
                        const headOrRoot = document.head || document.documentElement;
                        if (!headOrRoot) return;
                        let st = document.getElementById("lander-hybrid-vh-fix");
                        if (!enableHybrid) {
                            hybridVhActive = false;
                            hybridVhScanQueue = [];
                            hybridVhRulesBuffer = [];
                            scannedHybridSheets = typeof WeakSet !== "undefined" ? new WeakSet() : null;
                            if (hybridVhScanTimer) { clearTimeout(hybridVhScanTimer); hybridVhScanTimer = null; }
                            if (st) st.textContent = "";
                            return;
                        }
                        hybridVhActive = true;
                        const sheets = document.styleSheets;
                        if (!sheets) return;
                        for (let si = 0; si < sheets.length; si++) {
                            const ss = sheets[si];
                            if (!ss || (ss.ownerNode && (ss.ownerNode.id === "lander-zoom-sheet" || ss.ownerNode.id === "lander-hybrid-vh-fix"))) continue;
                            if (scannedHybridSheets && scannedHybridSheets.has(ss)) continue;
                            let rules = null;
                            try { rules = ss.cssRules; } catch (_) { continue; }
                            if (!rules || !rules.length) continue;
                            if (scannedHybridSheets) scannedHybridSheets.add(ss);
                            hybridVhScanQueue.push({ rules: rules, idx: 0 });
                        }
                        if (hybridVhScanQueue.length > 0 && !hybridVhScanTimer) {
                            hybridVhScanTimer = setTimeout(flushHybridVhSheetQueue, 16);
                        }
                    } catch (_) {}
                };

                window.__landerFixHybridOverlays = () => {
                    try {
                        const sc = Number(window.__landerCssScale || 1.0);
                        window.__landerPatchHybridVhSheets(sc < 0.99);
                        if (sc >= 0.99) return;
                        const containers = document.querySelectorAll("#app-mount [class*='layerContainer_']");
                        containers.forEach((c) => {
                            for (let i = 0; i < c.children.length; i++) {
                                fixHybridModalOrPopout(c.children[i]);
                            }
                        });
                    } catch (_) {}
                };

                const pendingLayerNodes = new Set();
                let layerFixRaf = 0;
                const scheduleLayerFix = (node) => {
                    if (!node || node.nodeType !== 1) return;
                    const sc = Number(window.__landerCssScale || 1.0);
                    if (sc >= 0.99) return;
                    pendingLayerNodes.add(node);
                    if (!layerFixRaf) {
                        layerFixRaf = requestAnimationFrame(() => {
                            layerFixRaf = 0;
                            const batch = Array.from(pendingLayerNodes);
                            pendingLayerNodes.clear();
                            for (let i = 0; i < batch.length; i++) {
                                fixHybridModalOrPopout(batch[i]);
                            }
                            if (hybridVhActive) window.__landerPatchHybridVhSheets(true);
                        });
                    }
                };

                const bindLayerObservers = () => {
                    try {
                        if (document.hidden || window.__landerDualDCBg || Number(window.__landerCssScale || 1.0) >= 0.99) return;
                        const containers = document.querySelectorAll("#app-mount [class*='layerContainer_']");
                        containers.forEach((c) => {
                            if (c.__landerHybridObs) return;
                            c.__landerHybridObs = true;
                            const obs = new MutationObserver((muts) => {
                                for (let mi = 0; mi < muts.length; mi++) {
                                    const added = muts[mi].addedNodes;
                                    if (!added || !added.length) continue;
                                    for (let ai = 0; ai < added.length; ai++) {
                                        scheduleLayerFix(added[ai]);
                                    }
                                }
                            });
                            obs.observe(c, { childList: true });
                        });
                    } catch (_) {}
                };
                setTimeout(bindLayerObservers, 1400);
                setInterval(bindLayerObservers, 8000);
            } catch (_) {}

            // Prevent Element.scrollIntoView from pushing html/body upward when focusing channel/message inputs
            try {
                const origScrollIntoView = Element.prototype.scrollIntoView;
                if (typeof origScrollIntoView === "function") {
                    Element.prototype.scrollIntoView = function () {
                        const res = origScrollIntoView.apply(this, arguments);
                        lockViewportScrollIfDesktopFit();
                        return res;
                    };
                }
            } catch (_) {}

            window.addEventListener("scroll", lockViewportScrollIfDesktopFit, { passive: true });
            if (window.visualViewport) {
                window.visualViewport.addEventListener("resize", scheduleKeyboardScrollLockBurst);
                window.visualViewport.addEventListener("scroll", lockViewportScrollIfDesktopFit);
            }

            function enforceNoZoomViewport() {
                try {
                    const head = document.head || document.documentElement;
                    if (!head) return;
                    let meta = document.querySelector('meta[name="viewport"]');
                    if (!meta) {
                        meta = document.createElement("meta");
                        meta.setAttribute("name", "viewport");
                        head.appendChild(meta);
                    }
                    const desired = "width=device-width, initial-scale=1.0, maximum-scale=1.0, minimum-scale=1.0, user-scalable=no, viewport-fit=cover";
                    if (meta.getAttribute("content") !== desired) {
                        meta.setAttribute("content", desired);
                    }
                } catch (_) {}
            }

            try {
                document.addEventListener("gesturestart", (e) => { e.preventDefault(); }, { passive: false });
                document.addEventListener("gesturechange", (e) => { e.preventDefault(); }, { passive: false });
                document.addEventListener("gestureend", (e) => { e.preventDefault(); }, { passive: false });
            } catch (_) {}

            // Virtual Desktop Viewport Shim (v10.12 Hybrid Zero-Crash 1080p/2K/3K/4K/5K!)
            // Keeps physical WKWebView bounds <= 1.15M pt² (~40 MB VRAM) while scaling <html> cleanly
            // AND inversely compensating getBoundingClientRect() + clientX/clientY + root clientWidth/Height
            // so popups, profiles, dropdowns, sliders, Settings & Voice Stage align 100% pixel-exact!
            try {
                if (!window.__landerVirtualViewportPatched) {
                    window.__landerVirtualViewportPatched = true;
                    window.__landerCssScale = window.__landerCssScale || 1.0;
                    window.__landerCssScaleX = window.__landerCssScaleX || window.__landerCssScale;
                    window.__landerCssScaleY = window.__landerCssScaleY || window.__landerCssScale;
                    const origInnerW = Object.getOwnPropertyDescriptor(window, "innerWidth");
                    const origInnerH = Object.getOwnPropertyDescriptor(window, "innerHeight");
                    const origOuterW = Object.getOwnPropertyDescriptor(window, "outerWidth");
                    const origOuterH = Object.getOwnPropertyDescriptor(window, "outerHeight");
                    const getPhysicalW = () => (origInnerW && origInnerW.get ? origInnerW.get.call(window) : 1280);
                    const getPhysicalH = () => (origInnerH && origInnerH.get ? origInnerH.get.call(window) : 720);
                    Object.defineProperty(window, "innerWidth", {
                        configurable: true,
                        get() { return window.__landerVirtualWidth || getPhysicalW(); }
                    });
                    Object.defineProperty(window, "innerHeight", {
                        configurable: true,
                        get() { return window.__landerVirtualHeight || getPhysicalH(); }
                    });
                    Object.defineProperty(window, "outerWidth", {
                        configurable: true,
                        get() { return window.__landerVirtualWidth || (origOuterW && origOuterW.get ? origOuterW.get.call(window) : getPhysicalW()); }
                    });
                    Object.defineProperty(window, "outerHeight", {
                        configurable: true,
                        get() { return window.__landerVirtualHeight || (origOuterH && origOuterH.get ? origOuterH.get.call(window) : getPhysicalH()); }
                    });

                    // Match document.documentElement.clientWidth / clientHeight to virtual resolution
                    // so Floating-UI / Popper NEVER clamps right-side popups to physical bounds at 3K/4K/5K!
                    try {
                        const origCW = Object.getOwnPropertyDescriptor(Element.prototype, "clientWidth");
                        const origCH = Object.getOwnPropertyDescriptor(Element.prototype, "clientHeight");
                        if (origCW && origCW.get) {
                            Object.defineProperty(document.documentElement, "clientWidth", {
                                configurable: true,
                                get() {
                                    if (window.__landerVirtualWidth > 0) {
                                        return Math.round(window.__landerVirtualWidth);
                                    }
                                    return origCW.get.call(this);
                                }
                            });
                        }
                        if (origCH && origCH.get) {
                            Object.defineProperty(document.documentElement, "clientHeight", {
                                configurable: true,
                                get() {
                                    if (window.__landerVirtualHeight > 0) {
                                        return Math.round(window.__landerVirtualHeight);
                                    }
                                    return origCH.get.call(this);
                                }
                            });
                        }
                    } catch (_) {}

                    // v12.3 ZERO-CLOSURE ScaledRect with independent X/Y unscaling (pixel-exact even with non-uniform zoom!)
                    function ScaledRect(x, y, w, h) {
                        this.x = x;
                        this.y = y;
                        this.width = w;
                        this.height = h;
                        this.top = y;
                        this.left = x;
                        this.right = x + w;
                        this.bottom = y + h;
                    }
                    ScaledRect.prototype.toJSON = function () {
                        return { x: this.x, y: this.y, width: this.width, height: this.height, top: this.top, left: this.left, right: this.right, bottom: this.bottom };
                    };
                    const getSX = () => {
                        const sx = window.__landerCssScaleX;
                        return (typeof sx === "number" && sx > 0.05 && sx < 0.999) ? sx : ((typeof window.__landerCssScale === "number" && window.__landerCssScale > 0.05 && window.__landerCssScale < 0.999) ? window.__landerCssScale : 1.0);
                    };
                    const getSY = () => {
                        const sy = window.__landerCssScaleY;
                        return (typeof sy === "number" && sy > 0.05 && sy < 0.999) ? sy : ((typeof window.__landerCssScale === "number" && window.__landerCssScale > 0.05 && window.__landerCssScale < 0.999) ? window.__landerCssScale : 1.0);
                    };
                    const scaleRect = (r, sx, sy) => {
                        const invX = 1.0 / sx;
                        const invY = 1.0 / sy;
                        return new ScaledRect((r.left || 0) * invX, (r.top || 0) * invY, (r.width || 0) * invX, (r.height || 0) * invY);
                    };
                    try {
                        const origElBCR = Element.prototype.getBoundingClientRect;
                        if (typeof origElBCR === "function") {
                            Element.prototype.getBoundingClientRect = function () {
                                const r = origElBCR.call(this);
                                if (!window.__landerNeedsRectScale || !r) return r;
                                const sx = getSX();
                                const sy = getSY();
                                if (sx < 0.999 || sy < 0.999) {
                                    return scaleRect(r, sx, sy);
                                }
                                return r;
                            };
                        }
                        if (typeof Range !== "undefined" && Range.prototype && typeof Range.prototype.getBoundingClientRect === "function") {
                            const origRangeBCR = Range.prototype.getBoundingClientRect;
                            Range.prototype.getBoundingClientRect = function () {
                                const r = origRangeBCR.call(this);
                                if (!window.__landerNeedsRectScale || !r) return r;
                                const sx = getSX();
                                const sy = getSY();
                                if (sx < 0.999 || sy < 0.999) {
                                    return scaleRect(r, sx, sy);
                                }
                                return r;
                            };
                        }
                    } catch (_) {}

                    // Map virtual coordinates back to physical WKWebView coordinates for hit-testing
                    try {
                        if (typeof Document !== "undefined" && Document.prototype) {
                            const origElFromPt = Document.prototype.elementFromPoint;
                            if (typeof origElFromPt === "function") {
                                Document.prototype.elementFromPoint = function (x, y) {
                                    const sx = getSX();
                                    const sy = getSY();
                                    if ((sx < 0.999 || sy < 0.999) && typeof x === "number" && typeof y === "number") {
                                        return origElFromPt.call(this, x * sx, y * sy);
                                    }
                                    return origElFromPt.call(this, x, y);
                                };
                            }
                            const origElsFromPt = Document.prototype.elementsFromPoint;
                            if (typeof origElsFromPt === "function") {
                                Document.prototype.elementsFromPoint = function (x, y) {
                                    const sx = getSX();
                                    const sy = getSY();
                                    if ((sx < 0.999 || sy < 0.999) && typeof x === "number" && typeof y === "number") {
                                        return origElsFromPt.call(this, x * sx, y * sy);
                                    }
                                    return origElsFromPt.call(this, x, y);
                                };
                            }
                        }
                    } catch (_) {}

                    // Match visualViewport.width/height to virtual desktop dimensions so tooltips & popouts never clamp to 55%
                    try {
                        if (typeof VisualViewport !== "undefined" && VisualViewport.prototype) {
                            const origVVW = Object.getOwnPropertyDescriptor(VisualViewport.prototype, "width");
                            const origVVH = Object.getOwnPropertyDescriptor(VisualViewport.prototype, "height");
                            if (origVVW && origVVW.get && origVVW.configurable !== false) {
                                Object.defineProperty(VisualViewport.prototype, "width", {
                                    configurable: true,
                                    get() {
                                        if (window.__landerVirtualWidth > 180) return window.__landerVirtualWidth;
                                        return origVVW.get.call(this);
                                    }
                                });
                            }
                            if (origVVH && origVVH.get && origVVH.configurable !== false) {
                                Object.defineProperty(VisualViewport.prototype, "height", {
                                    configurable: true,
                                    get() {
                                        if (window.__landerVirtualHeight > 180) return window.__landerVirtualHeight;
                                        return origVVH.get.call(this);
                                    }
                                });
                            }
                        }
                    } catch (_) {}

                    // Inverse scale MouseEvent/PointerEvent & Touch clientX/clientY/pageX/pageY so sliders & context menus track finger 1:1
                    try {
                        const wrapCoordProp = (proto, prop, isY) => {
                            if (!proto) return;
                            const desc = Object.getOwnPropertyDescriptor(proto, prop);
                            if (!desc || !desc.get || desc.configurable === false) return;
                            Object.defineProperty(proto, prop, {
                                configurable: true,
                                get() {
                                    const v = desc.get.call(this);
                                    const s = isY ? getSY() : getSX();
                                    if (s < 0.999 && typeof v === "number") {
                                        return v / s;
                                    }
                                    return v;
                                }
                            });
                        };
                        wrapCoordProp(MouseEvent.prototype, "clientX", false);
                        wrapCoordProp(MouseEvent.prototype, "clientY", true);
                        wrapCoordProp(MouseEvent.prototype, "pageX", false);
                        wrapCoordProp(MouseEvent.prototype, "pageY", true);
                        if (typeof Touch !== "undefined" && Touch.prototype) {
                            wrapCoordProp(Touch.prototype, "clientX", false);
                            wrapCoordProp(Touch.prototype, "clientY", true);
                            wrapCoordProp(Touch.prototype, "pageX", false);
                            wrapCoordProp(Touch.prototype, "pageY", true);
                        }
                    } catch (_) {}

                    // v10.18 WEBKIT-SAFE window.matchMedia PATCH (ZERO React "Vaya, qué incómodo" crash!):
                    // NEVER use Object.create(mql) — Safari/WebKit throws TypeError on MediaQueryList.addEventListener!
                    // Instead return a pure JS MediaQueryList-compatible wrapper with live change notifications.
                    try {
                        const origMatchMedia = window.matchMedia && window.matchMedia.bind(window);
                        if (typeof origMatchMedia === "function" && !window.__landerMatchMediaPatched) {
                            window.__landerMatchMediaPatched = true;
                            const trackedMqlEntries = new Set();
                            window.__landerNotifyMatchMediaChange = function () {
                                for (const entry of Array.from(trackedMqlEntries)) {
                                    try {
                                        if (entry.listeners.size === 0 && typeof entry.wrapper.onchange !== "function") {
                                            trackedMqlEntries.delete(entry);
                                            continue;
                                        }
                                        const nextMatches = entry.evaluate();
                                        if (nextMatches !== entry.lastMatches) {
                                            entry.lastMatches = nextMatches;
                                            const ev = { type: "change", matches: nextMatches, media: entry.media, target: entry.wrapper, currentTarget: entry.wrapper };
                                            if (typeof entry.wrapper.onchange === "function") {
                                                try { entry.wrapper.onchange.call(entry.wrapper, ev); } catch (_) {}
                                            }
                                            entry.listeners.forEach((fn) => {
                                                try {
                                                    if (typeof fn === "function") fn.call(entry.wrapper, ev);
                                                    else if (fn && typeof fn.handleEvent === "function") fn.handleEvent(ev);
                                                } catch (_) {}
                                            });
                                        }
                                    } catch (_) {}
                                }
                            };
                            window.matchMedia = function (query) {
                                const mql = origMatchMedia(query);
                                try {
                                    if (typeof query === "string") {
                                        const mDim = query.match(/^\s*\(\s*(min|max)-(width|height)\s*:\s*([0-9.]+)px\s*\)\s*$/i);
                                        if (mDim) {
                                            const bound = mDim[1].toLowerCase();
                                            const axis = mDim[2].toLowerCase();
                                            const px = parseFloat(mDim[3]);
                                            if (Number.isFinite(px)) {
                                                const evaluate = () => {
                                                    const v = axis === "width"
                                                        ? (window.__landerVirtualWidth > 180 ? window.__landerVirtualWidth : window.innerWidth)
                                                        : (window.__landerVirtualHeight > 180 ? window.__landerVirtualHeight : window.innerHeight);
                                                    if (typeof v === "number" && v > 0) {
                                                        return bound === "max" ? (v <= px) : (v >= px);
                                                    }
                                                    return Boolean(mql && mql.matches);
                                                };
                                                const listeners = new Set();
                                                const entry = {
                                                    media: query,
                                                    evaluate,
                                                    lastMatches: evaluate(),
                                                    listeners,
                                                    wrapper: null
                                                };
                                                const syncTracking = () => {
                                                    if (listeners.size > 0 || typeof wrapper.onchange === "function") {
                                                        if (!trackedMqlEntries.has(entry)) {
                                                            entry.lastMatches = evaluate();
                                                            if (trackedMqlEntries.size > 240) {
                                                                const first = trackedMqlEntries.values().next().value;
                                                                if (first) trackedMqlEntries.delete(first);
                                                            }
                                                            trackedMqlEntries.add(entry);
                                                        }
                                                    } else {
                                                        trackedMqlEntries.delete(entry);
                                                    }
                                                };
                                                const wrapper = {
                                                    get matches() { return evaluate(); },
                                                    get media() { return query; },
                                                    _onchange: null,
                                                    get onchange() { return this._onchange; },
                                                    set onchange(fn) {
                                                        this._onchange = typeof fn === "function" ? fn : null;
                                                        syncTracking();
                                                    },
                                                    addEventListener(type, fn) {
                                                        if (type === "change" && (typeof fn === "function" || (fn && typeof fn.handleEvent === "function"))) {
                                                            listeners.add(fn);
                                                            syncTracking();
                                                        }
                                                    },
                                                    removeEventListener(type, fn) {
                                                        if (type === "change") {
                                                            listeners.delete(fn);
                                                            syncTracking();
                                                        }
                                                    },
                                                    addListener(fn) {
                                                        if (typeof fn === "function") {
                                                            listeners.add(fn);
                                                            syncTracking();
                                                        }
                                                    },
                                                    removeListener(fn) {
                                                        listeners.delete(fn);
                                                        syncTracking();
                                                    },
                                                    dispatchEvent(ev) {
                                                        try {
                                                            if (typeof wrapper._onchange === "function") wrapper._onchange.call(wrapper, ev);
                                                            listeners.forEach((fn) => {
                                                                try {
                                                                    if (typeof fn === "function") fn.call(wrapper, ev);
                                                                    else if (fn && typeof fn.handleEvent === "function") fn.handleEvent(ev);
                                                                } catch (_) {}
                                                            });
                                                        } catch (_) {}
                                                        return true;
                                                    }
                                                };
                                                entry.wrapper = wrapper;
                                                return wrapper;
                                            }
                                        }
                                    }
                                } catch (_) {}
                                return mql;
                            };
                        }
                    } catch (_) {}

                    // v10.20 60 FPS IMAGE PIPELINE: O(1) LRU URL cache (500 entries) + zero DOM classList reads + lazy offscreen decode!
                    // Makes switching between big servers instant with ZERO decode stutter & saves 60-140 MB RAM (never touches /attachments/).
                    const imgUrlCache = new Map();
                    const RE_BANNER_SZ = /([?&]size=)(?:320|480|512|600|640|1024|2048|4096)\b/i;
                    const RE_AVATAR_SZ = /([?&]size=)(?:80|96|128|160|240|256|300|320|480|512|600|640|1024|2048|4096)\b/i;
                    const RE_GIF = /\.gif(\?|$)/i;
                    const RE_ANIM = /([?&]animated=)true\b/i;
                    const RE_PASS = /([?&]passthrough=)true\b/i;

                    const RE_WIDTH_Q = /([?&]width=)(\d+)\b/i;
                    const RE_HEIGHT_Q = /([?&]height=)(\d+)\b/i;
                    const RE_IMG_EXT = /\.(?:png|jpe?g|webp|gif)(?:\?|$)/i;

                    const clampMediaDims = (u, maxDim) => {
                        let out = u;
                        const wm = out.match(RE_WIDTH_Q);
                        const hm = out.match(RE_HEIGHT_Q);
                        if (wm || hm) {
                            const w = wm ? parseInt(wm[2], 10) : 0;
                            const h = hm ? parseInt(hm[2], 10) : 0;
                            const big = Math.max(w, h);
                            if (big > maxDim) {
                                const ratio = maxDim / big;
                                if (wm && w > 0) out = out.replace(RE_WIDTH_Q, "$1" + Math.max(64, Math.round(w * ratio)));
                                if (hm && h > 0) out = out.replace(RE_HEIGHT_Q, "$1" + Math.max(64, Math.round(h * ratio)));
                            }
                        } else if (out.indexOf("media.discordapp.net/attachments/") !== -1 && RE_IMG_EXT.test(out)) {
                            const sep = out.indexOf("?") !== -1 ? "&" : "?";
                            out = out + sep + "width=" + maxDim + "&format=webp";
                        }
                        return out;
                    };

                    const rewriteHiResAvatarUrl = (url) => {
                        if (typeof url !== "string" || url.length < 24) return url;
                        const isCdn = url.indexOf("cdn.discordapp.com/") !== -1;
                        const isMedia = url.indexOf("media.discordapp.net/") !== -1;
                        const isExt = url.indexOf("discordapp.net/external/") !== -1;
                        if (!isCdn && !isMedia && !isExt) return url;
                        const lowMem = Boolean(window.__landerInVCFlag || window.__landerLowMemFlag);
                        if (url.indexOf("/attachments/") !== -1 || isExt) {
                            if (!lowMem || isCdn) return url;
                            const cacheKeyA = "A1" + url;
                            const cachedA = imgUrlCache.get(cacheKeyA);
                            if (cachedA !== undefined) return cachedA;
                            let outA = clampMediaDims(url, 640);
                            outA = outA.replace(RE_ANIM, "$1false");
                            if (imgUrlCache.size >= 500) {
                                const fk = imgUrlCache.keys().next().value;
                                if (fk !== undefined) imgUrlCache.delete(fk);
                            }
                            imgUrlCache.set(cacheKeyA, outA);
                            return outA;
                        }
                        const cacheKey = (lowMem ? "1" : "0") + url;
                        const cached = imgUrlCache.get(cacheKey);
                        if (cached !== undefined) return cached;

                        let out = url;
                        if (url.indexOf("/banners/") !== -1 || url.indexOf("/guild-events/") !== -1) {
                            out = url.replace(RE_BANNER_SZ, "$1" + (lowMem ? "160" : "256"));
                            if (lowMem) {
                                out = out.replace(RE_GIF, ".webp$1").replace(RE_ANIM, "$1false");
                            }
                        } else if (
                            url.indexOf("/avatars/") !== -1 ||
                            url.indexOf("/icons/") !== -1 ||
                            url.indexOf("/emojis/") !== -1 ||
                            url.indexOf("/avatar-decoration") !== -1 ||
                            url.indexOf("/role-icons/") !== -1 ||
                            url.indexOf("/clan-badges/") !== -1 ||
                            url.indexOf("/guild-tag-badges/") !== -1 ||
                            url.indexOf("/stickers/") !== -1
                        ) {
                            const cap = lowMem ? "48" : "64";
                            out = url.replace(RE_AVATAR_SZ, "$1" + cap);
                            if (lowMem) {
                                out = out.replace(RE_GIF, ".webp$1").replace(RE_ANIM, "$1false").replace(RE_PASS, "$1false");
                            }
                        }

                        if (imgUrlCache.size >= 500) {
                            const firstKey = imgUrlCache.keys().next().value;
                            if (firstKey !== undefined) imgUrlCache.delete(firstKey);
                        }
                        imgUrlCache.set(cacheKey, out);
                        return out;
                    };
                    const rewriteSrcset = (val) => {
                        if (typeof val !== "string" || val.indexOf("discordapp.") === -1) return val;
                        return val.split(",").map((part) => {
                            const trimmed = part.trim();
                            if (!trimmed) return part;
                            const sp = trimmed.search(/\s/);
                            if (sp === -1) return rewriteHiResAvatarUrl(trimmed);
                            return rewriteHiResAvatarUrl(trimmed.slice(0, sp)) + trimmed.slice(sp);
                        }).join(", ");
                    };
                    const configureFastImg = (img) => {
                        try {
                            if (img && img.decoding !== "async" && img.decoding !== "sync") {
                                img.decoding = "async";
                            }
                            if (img && !img.getAttribute("loading")) {
                                img.loading = "lazy";
                            }
                        } catch (_) {}
                    };
                    const imgSrcDesc = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, "src");
                    if (imgSrcDesc && imgSrcDesc.set && imgSrcDesc.get) {
                        Object.defineProperty(HTMLImageElement.prototype, "src", {
                            configurable: true,
                            get() { return imgSrcDesc.get.call(this); },
                            set(val) {
                                configureFastImg(this, val);
                                imgSrcDesc.set.call(this, rewriteHiResAvatarUrl(val));
                            }
                        });
                    }
                    const imgSrcsetDesc = Object.getOwnPropertyDescriptor(HTMLImageElement.prototype, "srcset");
                    if (imgSrcsetDesc && imgSrcsetDesc.set && imgSrcsetDesc.get) {
                        Object.defineProperty(HTMLImageElement.prototype, "srcset", {
                            configurable: true,
                            get() { return imgSrcsetDesc.get.call(this); },
                            set(val) {
                                imgSrcsetDesc.set.call(this, rewriteSrcset(val));
                            }
                        });
                    }
                    try {
                        const origImgSetAttr = HTMLImageElement.prototype.setAttribute;
                        if (typeof origImgSetAttr === "function" && !HTMLImageElement.prototype.__landerSetAttrWrapped) {
                            HTMLImageElement.prototype.__landerSetAttrWrapped = true;
                            HTMLImageElement.prototype.setAttribute = function (name, value) {
                                if (typeof name === "string") {
                                    const lower = name.toLowerCase();
                                    if (lower === "src") {
                                        configureFastImg(this, value);
                                        return origImgSetAttr.call(this, name, rewriteHiResAvatarUrl(value));
                                    }
                                    if (lower === "srcset") {
                                        return origImgSetAttr.call(this, name, rewriteSrcset(value));
                                    }
                                }
                                return origImgSetAttr.call(this, name, value);
                            };
                        }
                    } catch (_) {}

                    // v10.31 IN-VC CHAT VIDEO/GIF DECODER CAP:
                    // Opening a GIF-heavy chat while in VC can spawn 6-10 hardware VideoToolbox decoders (40-80MB each)
                    // and trigger an immediate iOS Jetsam crash. Cap silent autoplaying chat GIF <video> loops to 1 at a time in VC
                    // while NEVER touching WebRTC (srcObject), <audio>, or user-controlled videos!
                    try {
                        if (!HTMLMediaElement.prototype.__landerVcVideoCapWrapped && typeof HTMLMediaElement.prototype.play === "function") {
                            HTMLMediaElement.prototype.__landerVcVideoCapWrapped = true;
                            const origMediaPlay = HTMLMediaElement.prototype.play;
                            const activeChatGifSet = new Set();
                            HTMLMediaElement.prototype.play = function () {
                                try {
                                    const inVc = Boolean(window.__landerInVCFlag || window.__landerLowMemFlag);
                                    if (
                                        inVc &&
                                        this &&
                                        this.tagName === "VIDEO" &&
                                        !this.srcObject &&
                                        this.muted &&
                                        !this.controls &&
                                        (this.autoplay || this.loop)
                                    ) {
                                        for (const prev of Array.from(activeChatGifSet)) {
                                            if (!prev || !prev.isConnected || prev.paused || prev.ended) {
                                                activeChatGifSet.delete(prev);
                                            }
                                        }
                                        if (activeChatGifSet.size >= 1 && !activeChatGifSet.has(this)) {
                                            try { this.preload = "none"; } catch (_) {}
                                            return Promise.resolve();
                                        }
                                        activeChatGifSet.add(this);
                                    }
                                } catch (_) {}
                                return origMediaPlay.apply(this, arguments);
                            };
                        }
                    } catch (_) {}

                    // v10.31 FAST CHANNEL-SWITCH MEMORY TRIMMER (350ms + 1800ms in VC):
                    // Frees detached videos, stale blobs, and notifies Swift to trim host caches BEFORE iOS Jetsam strikes!
                    try {
                        if (!window.__landerNavTrimHooked && window.history) {
                            window.__landerNavTrimHooked = true;
                            let navFastTimer = null;
                            let navTrimTimer = null;
                            let lastSwiftNavTrimAt = 0;
                            const scheduleNavTrim = () => {
                                if (navFastTimer !== null) clearTimeout(navFastTimer);
                                if (navTrimTimer !== null) clearTimeout(navTrimTimer);
                                const inVc = Boolean(window.__landerInVCFlag || window.__landerLowMemFlag);
                                if (inVc) {
                                    navFastTimer = setTimeout(() => {
                                        navFastTimer = null;
                                        if (!document.hidden && typeof window.__landerTrimWebMemory === "function") {
                                            try { window.__landerTrimWebMemory(); } catch (_) {}
                                        }
                                        const now = Date.now();
                                        if (now - lastSwiftNavTrimAt > 4000) {
                                            lastSwiftNavTrimAt = now;
                                            try {
                                                const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.landerAudioBridge;
                                                if (h) h.postMessage({ event: "chatNavInVC" });
                                            } catch (_) {}
                                        }
                                    }, 350);
                                }
                                navTrimTimer = setTimeout(() => {
                                    navTrimTimer = null;
                                    if (!document.hidden && typeof window.__landerTrimWebMemory === "function") {
                                        try { window.__landerTrimWebMemory(); } catch (_) {}
                                    }
                                }, 1800);
                            };
                            const origPushState = history.pushState;
                            if (typeof origPushState === "function") {
                                history.pushState = function (...args) {
                                    const res = origPushState.apply(this, args);
                                    scheduleNavTrim();
                                    return res;
                                };
                            }
                            window.addEventListener("popstate", scheduleNavTrim, { passive: true });
                        }
                    } catch (_) {}
                }
            } catch (_) {}

            function bootUX() {
                enforceNoZoomViewport();
                ensureDesktopPlatformClass();
                installDesktopCSS();
                attachAppReadyDetector();
                hideCorruptInstallBanner();
                lockViewportScrollIfDesktopFit();

                if (document.documentElement) {
                    new MutationObserver(ensureDesktopPlatformClass).observe(document.documentElement, {
                        attributes: true,
                        attributeFilter: ["class"]
                    });
                }

                // Low-CPU startup-window banner guard: disconnects automatically after 12s
                // instead of observing every Discord chat DOM mutation forever.
                const mountTarget = document.getElementById("app-mount") || document.body || document.documentElement;
                if (mountTarget && typeof MutationObserver !== "undefined") {
                    let bannerTimer = null;
                    const bannerObserver = new MutationObserver(() => {
                        if (bannerTimer !== null) return;
                        bannerTimer = setTimeout(() => {
                            bannerTimer = null;
                            hideCorruptInstallBanner();
                        }, 300);
                    });
                    bannerObserver.observe(mountTarget, { childList: true, subtree: true });
                    setTimeout(() => {
                        try { bannerObserver.disconnect(); } catch (_) {}
                        if (bannerTimer !== null) {
                            clearTimeout(bannerTimer);
                            bannerTimer = null;
                        }
                        hideCorruptInstallBanner();
                    }, 12000);
                }

                // v10.35 Authentic Windows Discord PC 2026 Visual Refresh Titlebar:
                // 1) Top-left Back (←) & Forward (→) history arrows (March 2026 Discord Desktop update)
                // 2) Full-height 36px Windows 11 caption controls (— □ ×) with real tap actions
                let showWinControls = true;
                let winControlsStyleMounted = false;
                function ensureWinControlsStyle() {
                    if (winControlsStyleMounted && document.getElementById("lander-win-controls-css")) return;
                    const st = document.createElement("style");
                    st.id = "lander-win-controls-css";
                    st.textContent = [
                        "#lander-win-nav {",
                        "  display: inline-flex !important;",
                        "  align-items: center !important;",
                        "  gap: 2px !important;",
                        "  height: 36px !important;",
                        "  margin-right: 6px !important;",
                        "  flex-shrink: 0 !important;",
                        "  -webkit-app-region: no-drag !important;",
                        "}",
                        "#lander-win-nav.lander-hidden {",
                        "  display: none !important;",
                        "}",
                        "#lander-win-nav .lander-nav-btn {",
                        "  appearance: none;",
                        "  border: 0;",
                        "  background: transparent;",
                        "  color: var(--interactive-normal, #b5bac1);",
                        "  width: 28px;",
                        "  height: 26px;",
                        "  padding: 0;",
                        "  margin: 0;",
                        "  display: inline-flex;",
                        "  align-items: center;",
                        "  justify-content: center;",
                        "  border-radius: 6px;",
                        "  cursor: pointer;",
                        "  transition: background-color 0.12s ease, color 0.12s ease;",
                        "}",
                        "#lander-win-nav .lander-nav-btn:hover,",
                        "#lander-win-nav .lander-nav-btn:active {",
                        "  background: rgba(255, 255, 255, 0.10);",
                        "  color: #ffffff;",
                        "}",
                        "#lander-win-controls {",
                        "  display: inline-flex !important;",
                        "  align-items: center !important;",
                        "  height: 36px !important;",
                        "  margin-left: 4px !important;",
                        "  flex-shrink: 0 !important;",
                        "  -webkit-app-region: no-drag !important;",
                        "}",
                        "#lander-win-controls.lander-hidden {",
                        "  display: none !important;",
                        "}",
                        "#lander-win-controls .lander-win-sep {",
                        "  width: 1px;",
                        "  height: 16px;",
                        "  background: rgba(255, 255, 255, 0.10);",
                        "  margin: 0 4px 0 2px;",
                        "  flex-shrink: 0;",
                        "}",
                        "#lander-win-controls .lander-win-btn {",
                        "  appearance: none;",
                        "  border: 0;",
                        "  background: transparent;",
                        "  color: var(--interactive-normal, #b5bac1);",
                        "  width: 40px;",
                        "  height: 36px;",
                        "  padding: 0;",
                        "  margin: 0;",
                        "  display: inline-flex;",
                        "  align-items: center;",
                        "  justify-content: center;",
                        "  cursor: pointer;",
                        "  border-radius: 0;",
                        "  transition: background-color 0.1s ease, color 0.1s ease;",
                        "}",
                        "#lander-win-controls .lander-win-btn:hover,",
                        "#lander-win-controls .lander-win-btn:active {",
                        "  background: rgba(255, 255, 255, 0.10);",
                        "  color: #ffffff;",
                        "}",
                        "#lander-win-controls .lander-win-btn.lander-win-close:hover,",
                        "#lander-win-controls .lander-win-btn.lander-win-close:active {",
                        "  background: #da373c;",
                        "  color: #ffffff;",
                        "}"
                    ].join("\n");
                    (document.head || document.documentElement).appendChild(st);
                    winControlsStyleMounted = true;
                }

                function findDiscordTopBar() {
                    const bars = document.querySelectorAll("[class*='base_'] > [class*='bar_'], [class*='titleBar_']");
                    for (const bar of bars) {
                        if (!bar) continue;
                        const rect = bar.getBoundingClientRect();
                        if (rect.top >= -24 && rect.top <= 64 && (bar.offsetWidth || rect.width) > 120) {
                            return bar;
                        }
                    }
                    return null;
                }

                function findDiscordTopBarTrailing() {
                    const bar = findDiscordTopBar();
                    if (bar) {
                        const t = bar.querySelector(":scope > [class*='trailing_']");
                        if (t && t.id !== "lander-win-controls") return t;
                    }
                    const candidates = document.querySelectorAll("[class*='bar_'] > [class*='trailing_'], [class*='titleBar_'] > [class*='trailing_']");
                    for (const el of candidates) {
                        if (!el || el.id === "lander-win-controls") continue;
                        const oh = el.offsetHeight || 0;
                        const rect = el.getBoundingClientRect();
                        if (oh >= 16 && oh <= 64 && rect.top >= -24 && rect.top <= 64 && (el.offsetWidth || rect.width) > 4) {
                            return el;
                        }
                    }
                    return null;
                }

                function mountWinControlsIfNeeded() {
                    try {
                        ensureWinControlsStyle();
                        const bar = findDiscordTopBar();
                        // 1) Authentic 2026 Discord PC Back / Forward arrows on top-left (only if not natively present)
                        if (bar) {
                            const leading = bar.querySelector(":scope > [class*='leading_']") || bar;
                            const hasNativeNav = Boolean(leading.querySelector("button[aria-label*='Atrás' i], button[aria-label*='Back' i], [class*='backForwardButtons_']"));
                            let navBox = document.getElementById("lander-win-nav");
                            if (!hasNativeNav) {
                                if (!navBox) {
                                    navBox = document.createElement("div");
                                    navBox.id = "lander-win-nav";
                                    navBox.setAttribute("aria-label", "Desktop Navigation");
                                    navBox.innerHTML =
                                        '<button type="button" class="lander-nav-btn" data-nav-act="back" aria-label="Atrás">' +
                                          '<svg width="16" height="16" viewBox="0 0 24 24" fill="none"><path d="M15 6L9 12L15 18" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>' +
                                        '</button>' +
                                        '<button type="button" class="lander-nav-btn" data-nav-act="forward" aria-label="Adelante">' +
                                          '<svg width="16" height="16" viewBox="0 0 24 24" fill="none"><path d="M9 6L15 12L9 18" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>' +
                                        '</button>';
                                    navBox.addEventListener("click", (ev) => {
                                        const btn = ev.target && ev.target.closest ? ev.target.closest("[data-nav-act]") : null;
                                        if (!btn) return;
                                        ev.preventDefault();
                                        ev.stopPropagation();
                                        const act = btn.getAttribute("data-nav-act");
                                        if (act === "back") { try { window.history.back(); } catch (_) {} }
                                        else if (act === "forward") { try { window.history.forward(); } catch (_) {} }
                                    });
                                }
                                navBox.classList.toggle("lander-hidden", !showWinControls);
                                if (navBox.parentElement !== leading) {
                                    leading.insertBefore(navBox, leading.firstChild);
                                }
                            } else if (navBox) {
                                navBox.remove();
                            }
                        }

                        // 2) Authentic Windows 11 Discord PC caption controls (— □ ×) on top-right
                        let box = document.getElementById("lander-win-controls");
                        const trailing = findDiscordTopBarTrailing();
                        if (!trailing) return;
                        if (!box) {
                            box = document.createElement("div");
                            box.id = "lander-win-controls";
                            box.setAttribute("aria-label", "Window Controls");
                            box.innerHTML =
                                '<span class="lander-win-sep" aria-hidden="true"></span>' +
                                '<button type="button" class="lander-win-btn" data-win-act="min" aria-label="Minimize">' +
                                  '<svg width="11" height="11" viewBox="0 0 10 10" fill="none"><path d="M1 5.5H9" stroke="currentColor" stroke-width="1.15" stroke-linecap="square"/></svg>' +
                                '</button>' +
                                '<button type="button" class="lander-win-btn" data-win-act="max" aria-label="Maximize">' +
                                  '<svg width="11" height="11" viewBox="0 0 10 10" fill="none"><rect x="1.5" y="1.5" width="7" height="7" stroke="currentColor" stroke-width="1.1"/></svg>' +
                                '</button>' +
                                '<button type="button" class="lander-win-btn lander-win-close" data-win-act="close" aria-label="Close">' +
                                  '<svg width="11" height="11" viewBox="0 0 10 10" fill="none"><path d="M1.5 1.5L8.5 8.5M8.5 1.5L1.5 8.5" stroke="currentColor" stroke-width="1.15" stroke-linecap="square"/></svg>' +
                                '</button>';
                            box.addEventListener("click", (ev) => {
                                const btn = ev.target && ev.target.closest ? ev.target.closest("[data-win-act]") : null;
                                if (!btn) return;
                                ev.preventDefault();
                                ev.stopPropagation();
                                const act = btn.getAttribute("data-win-act");
                                if (act === "min") {
                                    postNative({ type: "toggleZoomPill" });
                                } else if (act === "max" || act === "close") {
                                    postNative({ type: "openControls" });
                                }
                            });
                        }
                        box.classList.toggle("lander-hidden", !showWinControls);
                        if (box.parentElement !== trailing || trailing.lastElementChild !== box) {
                            trailing.appendChild(box);
                        }
                    } catch (_) {}
                }

                window.__landerSetShowWinControls = function (visible) {
                    showWinControls = Boolean(visible);
                    const box = document.getElementById("lander-win-controls");
                    if (box) {
                        box.classList.toggle("lander-hidden", !showWinControls);
                    }
                    const nav = document.getElementById("lander-win-nav");
                    if (nav) {
                        nav.classList.toggle("lander-hidden", !showWinControls);
                    }
                    if (showWinControls) {
                        mountWinControlsIfNeeded();
                    }
                };

                mountWinControlsIfNeeded();
                let winCtrlTimer = null;
                let winCtrlObserver = null;
                const winCtrlTarget = document.getElementById("app-mount") || document.body || document.documentElement;
                if (winCtrlTarget && !document.getElementById("lander-win-controls")) {
                    winCtrlObserver = new MutationObserver(() => {
                        if (winCtrlTimer !== null) return;
                        winCtrlTimer = setTimeout(() => {
                            winCtrlTimer = null;
                            mountWinControlsIfNeeded();
                            if (document.getElementById("lander-win-controls") && winCtrlObserver) {
                                try { winCtrlObserver.disconnect(); } catch (_) {}
                                winCtrlObserver = null;
                            }
                        }, 400);
                    });
                    winCtrlObserver.observe(winCtrlTarget, { childList: true, subtree: true });
                    // Hard cutoff after 15s so we NEVER observe Discord chat/VC mutations forever (massive 60 FPS win!)
                    setTimeout(() => {
                        if (winCtrlObserver) {
                            try { winCtrlObserver.disconnect(); } catch (_) {}
                            winCtrlObserver = null;
                        }
                    }, 15000);
                }
                setInterval(() => {
                    if (!document.hidden && !window.__landerDualDCBg && !document.getElementById("lander-win-controls")) {
                        mountWinControlsIfNeeded();
                    }
                }, 10000);

                // Safety disconnect for appReadyObserver in case page stays minimal
                setTimeout(() => {
                    if (appReadyObserver) {
                        try { appReadyObserver.disconnect(); } catch (_) {}
                        appReadyObserver = null;
                    }
                }, 15000);
            }

            // =========================================================================
            // 10. FULL PC DISCORD FEATURES SUITE (v12.35):
            //  - Real Custom Keybinds Engine (Sistema -> Atajos de teclado personalizados)
            //    with live keydown/keyup execution + optional on-screen Touch PTT button!
            //  - Real PC Game Activity / Rich Presence panel inside Settings (Gateway OP:3)
            //  - Real PC Clips / Recorder panel inside Settings (Hook REC MIC)
            //  - Clean removal of "(limitado)" & "Descarga la aplicación de escritorio" nags
            // =========================================================================
            (() => {
                const KB_STORAGE_KEY = "lander_pc_keybinds_v1";
                const PTT_UI_KEY = "lander_pc_touch_ptt_v1";

                const KB_ACTIONS = [
                    { id: "TOGGLE_MUTE", label: "Silenciar / activar micrófono" },
                    { id: "TOGGLE_DEAFEN", label: "Ensordecer / activar audio" },
                    { id: "PUSH_TO_TALK", label: "Pulsar para hablar (PTT)" },
                    { id: "PUSH_TO_MUTE", label: "Pulsar para silenciar (PTM)" },
                    { id: "TOGGLE_VAD", label: "Alternar Actividad de voz / PTT" },
                    { id: "TOGGLE_STREAMER_MODE", label: "Alternar Modo Streamer" },
                    { id: "DISCONNECT_VOICE", label: "Desconectar del canal de voz" },
                    { id: "MIC_VOL_UP", label: "Subir volumen de entrada (+10%)" },
                    { id: "MIC_VOL_DOWN", label: "Bajar volumen de entrada (-10%)" },
                    { id: "NAV_BACK", label: "Navegar atrás" },
                    { id: "NAV_FWD", label: "Navegar adelante" },
                    { id: "TOGGLE_HOOK", label: "Abrir / cerrar Hook DSP" },
                    { id: "CLIP_TOGGLE", label: "Grabar / Guardar Clip (PC)" },
                    { id: "TOGGLE_MP3", label: "Play / Pausa MP3 (Hook)" },
                    { id: "TOGGLE_SHAKAZ", label: "Alternar Shakaz UDP / Safari WebRTC" }
                ];

                function loadKeybinds() {
                    try {
                        const raw = localStorage.getItem(KB_STORAGE_KEY);
                        if (raw) {
                            const arr = JSON.parse(raw);
                            if (Array.isArray(arr)) return arr;
                        }
                    } catch (_) {}
                    return [
                        { id: "kb_default_mute", action: "TOGGLE_MUTE", combo: "Ctrl+Shift+M", enabled: true },
                        { id: "kb_default_deaf", action: "TOGGLE_DEAFEN", combo: "Ctrl+Shift+D", enabled: true }
                    ];
                }

                function saveKeybinds(list) {
                    try { localStorage.setItem(KB_STORAGE_KEY, JSON.stringify(list)); } catch (_) {}
                }

                let keybinds = loadKeybinds();
                let touchPttEnabled = false;
                try { touchPttEnabled = localStorage.getItem(PTT_UI_KEY) === "1"; } catch (_) {}
                let recordingKbId = null;
                let pttHeld = false;
                let ptmHeld = false;

                function formatKeyEventCombo(e) {
                    const parts = [];
                    if (e.ctrlKey) parts.push("Ctrl");
                    if (e.altKey) parts.push("Alt");
                    if (e.shiftKey) parts.push("Shift");
                    if (e.metaKey) parts.push("Meta");
                    let k = e.key || "";
                    if (k === " ") k = "Space";
                    else if (k.length === 1) k = k.toUpperCase();
                    if (["Control", "Alt", "Shift", "Meta"].indexOf(k) === -1 && k) {
                        parts.push(k);
                    }
                    return parts.join("+");
                }

                function setDiscordMuteState(wantMuted) {
                    const curMuted = Boolean(window.__landerDiscordSelfMuted || window.__yexSelfMuted || window.__landerVoiceSelfMute);
                    if (curMuted === wantMuted) return;
                    triggerDiscordMuteToggle();
                }

                function triggerDiscordMuteToggle() {
                    try {
                        const btn = document.querySelector("button[aria-label*='Silenciar' i], button[aria-label*='Mute' i], button[aria-label*='Activar micrófono' i], button[aria-label*='Unmute' i]");
                        if (btn) { btn.click(); return; }
                    } catch (_) {}
                    try {
                        const d = window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher;
                        if (d && typeof d.dispatch === "function") {
                            d.dispatch({ type: "AUDIO_TOGGLE_SELF_MUTE", context: "default", playSoundEffect: true });
                        }
                    } catch (_) {}
                }

                function triggerDiscordDeafenToggle() {
                    try {
                        const btn = document.querySelector("button[aria-label*='Ensordecer' i], button[aria-label*='Deafen' i], button[aria-label*='Activar audio' i], button[aria-label*='Undeafen' i]");
                        if (btn) { btn.click(); return; }
                    } catch (_) {}
                    try {
                        const d = window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher;
                        if (d && typeof d.dispatch === "function") {
                            d.dispatch({ type: "AUDIO_TOGGLE_SELF_DEAFEN", context: "default", playSoundEffect: true });
                        }
                    } catch (_) {}
                }

                function executeKeybindAction(action, isDown) {
                    try {
                        if (action === "PUSH_TO_TALK") {
                            if (isDown && !pttHeld) {
                                pttHeld = true;
                                setDiscordMuteState(false);
                            } else if (!isDown && pttHeld) {
                                pttHeld = false;
                                setDiscordMuteState(true);
                            }
                            return;
                        }
                        if (action === "PUSH_TO_MUTE") {
                            if (isDown && !ptmHeld) {
                                ptmHeld = true;
                                setDiscordMuteState(true);
                            } else if (!isDown && ptmHeld) {
                                ptmHeld = false;
                                setDiscordMuteState(false);
                            }
                            return;
                        }
                        if (!isDown) return;
                        switch (action) {
                            case "TOGGLE_MUTE":
                                triggerDiscordMuteToggle();
                                break;
                            case "TOGGLE_DEAFEN":
                                triggerDiscordDeafenToggle();
                                break;
                            case "TOGGLE_VAD": {
                                const d = window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher;
                                const mes = window.__landerMediaEngineStore;
                                if (d && typeof d.dispatch === "function") {
                                    const curMode = mes && typeof mes.getMode === "function" ? mes.getMode() : "VOICE_ACTIVITY";
                                    d.dispatch({
                                        type: "AUDIO_SET_MODE",
                                        context: "default",
                                        mode: curMode === "PUSH_TO_TALK" ? "VOICE_ACTIVITY" : "PUSH_TO_TALK",
                                        options: {}
                                    });
                                }
                                break;
                            }
                            case "TOGGLE_STREAMER_MODE": {
                                const d = window.Vencord && window.Vencord.Webpack && window.Vencord.Webpack.Common && window.Vencord.Webpack.Common.FluxDispatcher;
                                if (d && typeof d.dispatch === "function") {
                                    window.__landerStreamerModeOn = !window.__landerStreamerModeOn;
                                    d.dispatch({ type: "STREAMER_MODE_UPDATE", key: "enabled", value: window.__landerStreamerModeOn });
                                }
                                break;
                            }
                            case "DISCONNECT_VOICE": {
                                if (typeof window.__landerFindVoiceReconnectTools === "function") window.__landerFindVoiceReconnectTools();
                                if (window.__landerChannelActions && typeof window.__landerChannelActions.selectVoiceChannel === "function") {
                                    window.__landerChannelActions.selectVoiceChannel(null);
                                } else {
                                    const disc = document.querySelector("button[aria-label*='Desconectar' i], button[aria-label*='Disconnect' i]");
                                    if (disc) disc.click();
                                }
                                break;
                            }
                            case "MIC_VOL_UP":
                            case "MIC_VOL_DOWN": {
                                const cur = typeof window.__landerDiscordInputVol === "number" ? window.__landerDiscordInputVol : 1.0;
                                const next = Math.max(0.0, Math.min(2.0, cur + (action === "MIC_VOL_UP" ? 0.1 : -0.1)));
                                if (typeof window.__landerSetDiscordInputVol === "function") window.__landerSetDiscordInputVol(next);
                                break;
                            }
                            case "NAV_BACK":
                                window.history.back();
                                break;
                            case "NAV_FWD":
                                window.history.forward();
                                break;
                            case "TOGGLE_HOOK":
                                postNative({ type: "toggleHook" });
                                break;
                            case "CLIP_TOGGLE":
                                postNative({ type: "clipToggle" });
                                break;
                            case "TOGGLE_MP3":
                                if (window.__landerHookBridge && typeof window.__landerHookBridge.playMp3 === "function") {
                                    window.__landerHookBridge.playMp3();
                                }
                                break;
                            case "TOGGLE_SHAKAZ":
                                if (typeof window.__landerSetNativeVoiceEnabled === "function") {
                                    window.__landerSetNativeVoiceEnabled(!window.__landerNativeVoiceEnabled, true);
                                }
                                break;
                        }
                    } catch (_) {}
                }

                window.addEventListener("keydown", (e) => {
                    if (recordingKbId) {
                        e.preventDefault();
                        e.stopPropagation();
                        if (e.key === "Escape") {
                            recordingKbId = null;
                            renderKeybindsUI();
                            return;
                        }
                        const combo = formatKeyEventCombo(e);
                        if (combo && !["Ctrl", "Alt", "Shift", "Meta"].includes(combo)) {
                            keybinds = keybinds.map((k) => k.id === recordingKbId ? Object.assign({}, k, { combo }) : k);
                            saveKeybinds(keybinds);
                            recordingKbId = null;
                            renderKeybindsUI();
                        }
                        return;
                    }
                    const tgt = e.target;
                    const isTyping = tgt && (tgt.tagName === "INPUT" || tgt.tagName === "TEXTAREA" || tgt.isContentEditable || (tgt.getAttribute && tgt.getAttribute("role") === "textbox"));
                    const combo = formatKeyEventCombo(e);
                    if (!combo) return;
                    const hasModOrFn = e.ctrlKey || e.altKey || e.metaKey || /^F\d{1,2}$/.test(e.key || "");
                    if (isTyping && !hasModOrFn) return;
                    for (let i = 0; i < keybinds.length; i++) {
                        const kb = keybinds[i];
                        if (!kb.enabled || !kb.combo) continue;
                        if (kb.combo.toLowerCase() === combo.toLowerCase()) {
                            if (e.repeat && kb.action !== "MIC_VOL_UP" && kb.action !== "MIC_VOL_DOWN") return;
                            e.preventDefault();
                            executeKeybindAction(kb.action, true);
                            return;
                        }
                    }
                }, true);

                window.addEventListener("keyup", (e) => {
                    if (!pttHeld && !ptmHeld) return;
                    const k = (e.key === " " ? "Space" : (e.key || "")).toLowerCase();
                    for (let i = 0; i < keybinds.length; i++) {
                        const kb = keybinds[i];
                        if (!kb.enabled || !kb.combo) continue;
                        const lastPart = kb.combo.split("+").pop().toLowerCase();
                        if (lastPart === k) {
                            if (kb.action === "PUSH_TO_TALK" && pttHeld) executeKeybindAction("PUSH_TO_TALK", false);
                            if (kb.action === "PUSH_TO_MUTE" && ptmHeld) executeKeybindAction("PUSH_TO_MUTE", false);
                        }
                    }
                }, true);

                // Floating Touch PTT Button (so iPhone users without physical keyboard can use real PC Push-To-Talk!)
                function syncTouchPttButton() {
                    let btn = document.getElementById("lander-touch-ptt-btn");
                    if (!touchPttEnabled) {
                        if (btn) btn.remove();
                        return;
                    }
                    if (!btn) {
                        btn = document.createElement("button");
                        btn.id = "lander-touch-ptt-btn";
                        btn.type = "button";
                        btn.textContent = "PTT";
                        btn.style.cssText = "position:fixed;right:18px;bottom:86px;z-index:2147483000;width:54px;height:54px;border-radius:27px;border:2px solid rgba(255,255,255,0.22);background:rgba(30,31,34,0.86);color:#dbdee1;font:700 12px/1 gg sans,system-ui,sans-serif;box-shadow:0 6px 20px rgba(0,0,0,0.45);touch-action:none;user-select:none;-webkit-user-select:none;";
                        const down = (ev) => {
                            ev.preventDefault();
                            btn.style.background = "#23a55a";
                            btn.style.borderColor = "#4ade80";
                            btn.style.color = "#fff";
                            executeKeybindAction("PUSH_TO_TALK", true);
                        };
                        const up = (ev) => {
                            ev.preventDefault();
                            btn.style.background = "rgba(30,31,34,0.86)";
                            btn.style.borderColor = "rgba(255,255,255,0.22)";
                            btn.style.color = "#dbdee1";
                            executeKeybindAction("PUSH_TO_TALK", false);
                        };
                        btn.addEventListener("pointerdown", down);
                        btn.addEventListener("pointerup", up);
                        btn.addEventListener("pointercancel", up);
                        btn.addEventListener("pointerleave", up);
                        (document.body || document.documentElement).appendChild(btn);
                    }
                }
                syncTouchPttButton();

                function ensurePcPanelCSS() {
                    if (document.getElementById("lander-pc-features-css")) return;
                    const s = document.createElement("style");
                    s.id = "lander-pc-features-css";
                    s.textContent = [
                        ".lpc-card{background:var(--background-secondary,#2b2d31);border:1px solid var(--background-modifier-accent,rgba(255,255,255,0.08));border-radius:10px;padding:16px;margin:12px 0 20px;color:var(--text-normal,#dbdee1);font-family:var(--font-primary,'gg sans',system-ui,sans-serif);}",
                        ".lpc-head{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:14px;flex-wrap:wrap;}",
                        ".lpc-title{font-size:15px;font-weight:700;color:var(--header-primary,#f2f3f5);}",
                        ".lpc-sub{font-size:12px;color:var(--text-muted,#949ba4);margin-top:2px;}",
                        ".lpc-btn{background:var(--brand-experiment,#5865f2);color:#fff;border:none;border-radius:4px;padding:8px 14px;font-size:13px;font-weight:600;cursor:pointer;}",
                        ".lpc-btn:hover{filter:brightness(1.08);}",
                        ".lpc-btn-sec{background:var(--background-tertiary,#1e1f22);color:var(--text-normal,#dbdee1);border:1px solid rgba(255,255,255,0.12);border-radius:4px;padding:7px 12px;font-size:12px;font-weight:600;cursor:pointer;}",
                        ".lpc-btn-rec{background:#da373c;color:#fff;border:none;border-radius:4px;padding:7px 12px;font-size:12px;font-weight:700;cursor:pointer;}",
                        ".lpc-row{display:grid;grid-template-columns:1fr auto auto auto;gap:10px;align-items:center;padding:10px 0;border-top:1px solid rgba(255,255,255,0.06);}",
                        ".lpc-sel,.lpc-inp{background:var(--input-background,#1e1f22);color:var(--text-normal,#dbdee1);border:1px solid rgba(255,255,255,0.12);border-radius:4px;padding:8px 10px;font-size:13px;outline:none;width:100%;box-sizing:border-box;}",
                        ".lpc-toggle{display:inline-flex;align-items:center;gap:8px;font-size:13px;cursor:pointer;user-select:none;}",
                        ".lpc-del{background:transparent;color:#f23f43;border:1px solid rgba(242,63,67,0.35);border-radius:4px;padding:6px 9px;font-size:12px;font-weight:700;cursor:pointer;}",
                        ".lpc-grid2{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-bottom:10px;}",
                        ".lpc-foot{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-top:12px;padding-top:10px;border-top:1px solid rgba(255,255,255,0.08);flex-wrap:wrap;}"
                    ].join("\n");
                    (document.head || document.documentElement).appendChild(s);
                }

                function renderKeybindsUI() {
                    const host = document.getElementById("lander-pc-keybinds-panel");
                    if (!host) return;
                    ensurePcPanelCSS();
                    let rowsHtml = "";
                    for (let i = 0; i < keybinds.length; i++) {
                        const kb = keybinds[i];
                        let opts = "";
                        for (let j = 0; j < KB_ACTIONS.length; j++) {
                            const a = KB_ACTIONS[j];
                            opts += '<option value="' + a.id + '"' + (kb.action === a.id ? ' selected' : '') + '>' + a.label + '</option>';
                        }
                        const isRec = recordingKbId === kb.id;
                        rowsHtml +=
                            '<div class="lpc-row" data-kbid="' + kb.id + '">' +
                              '<select class="lpc-sel lpc-act-sel">' + opts + '</select>' +
                              '<button type="button" class="' + (isRec ? 'lpc-btn-rec' : 'lpc-btn-sec') + ' lpc-rec-btn">' + (isRec ? 'Pulsa una tecla... (ESC)' : (kb.combo || 'Grabar atajo')) + '</button>' +
                              '<label class="lpc-toggle"><input type="checkbox" class="lpc-en-chk"' + (kb.enabled ? ' checked' : '') + '><span>Activo</span></label>' +
                              '<button type="button" class="lpc-del lpc-del-btn" title="Eliminar">✕</button>' +
                            '</div>';
                    }
                    host.innerHTML =
                        '<div class="lpc-head">' +
                          '<div>' +
                            '<div class="lpc-title">Atajos de teclado personalizados (Discord PC)</div>' +
                            '<div class="lpc-sub">Funciona en vivo con teclado físico Bluetooth/USB y Pulsar para hablar táctil.</div>' +
                          '</div>' +
                          '<button type="button" class="lpc-btn" id="lpc-add-kb">+ Añadir un atajo de teclado</button>' +
                        '</div>' +
                        (rowsHtml || '<div class="lpc-sub" style="padding:8px 0;">Sin atajos todavía. Pulsa «Añadir un atajo de teclado».</div>') +
                        '<div class="lpc-foot">' +
                          '<label class="lpc-toggle"><input type="checkbox" id="lpc-touch-ptt"' + (touchPttEnabled ? ' checked' : '') + '><span>Botón flotante táctil de Pulsar para hablar (PTT)</span></label>' +
                          '<span class="lpc-sub">Discord PC · Motor nativo activo</span>' +
                        '</div>';

                    const addBtn = host.querySelector("#lpc-add-kb");
                    if (addBtn) {
                        addBtn.onclick = () => {
                            keybinds.push({ id: "kb_" + Date.now(), action: "TOGGLE_MUTE", combo: "", enabled: true });
                            saveKeybinds(keybinds);
                            renderKeybindsUI();
                        };
                    }
                    const pttChk = host.querySelector("#lpc-touch-ptt");
                    if (pttChk) {
                        pttChk.onchange = () => {
                            touchPttEnabled = Boolean(pttChk.checked);
                            try { localStorage.setItem(PTT_UI_KEY, touchPttEnabled ? "1" : "0"); } catch (_) {}
                            syncTouchPttButton();
                        };
                    }
                    host.querySelectorAll(".lpc-row").forEach((row) => {
                        const id = row.getAttribute("data-kbid");
                        const sel = row.querySelector(".lpc-act-sel");
                        const rec = row.querySelector(".lpc-rec-btn");
                        const chk = row.querySelector(".lpc-en-chk");
                        const del = row.querySelector(".lpc-del-btn");
                        if (sel) sel.onchange = () => {
                            keybinds = keybinds.map((k) => k.id === id ? Object.assign({}, k, { action: sel.value }) : k);
                            saveKeybinds(keybinds);
                        };
                        if (rec) rec.onclick = () => {
                            recordingKbId = (recordingKbId === id) ? null : id;
                            renderKeybindsUI();
                        };
                        if (chk) chk.onchange = () => {
                            keybinds = keybinds.map((k) => k.id === id ? Object.assign({}, k, { enabled: Boolean(chk.checked) }) : k);
                            saveKeybinds(keybinds);
                        };
                        if (del) del.onclick = () => {
                            keybinds = keybinds.filter((k) => k.id !== id);
                            if (recordingKbId === id) recordingKbId = null;
                            saveKeybinds(keybinds);
                            renderKeybindsUI();
                        };
                    });
                }

                function buildGameActivityPanel() {
                    ensurePcPanelCSS();
                    const box = document.createElement("div");
                    box.id = "lander-pc-rpc-panel";
                    box.className = "lpc-card";
                    let saved = { enabled: true, type: 0, name: "Valorant", details: "Competitivo", state: "En partida" };
                    try {
                        const raw = localStorage.getItem("lander_pc_rpc_ui_v1");
                        if (raw) saved = Object.assign(saved, JSON.parse(raw));
                    } catch (_) {}
                    box.innerHTML =
                        '<div class="lpc-head">' +
                          '<div>' +
                            '<div class="lpc-title">Actividad de juego · Rich Presence (PC)</div>' +
                            '<div class="lpc-sub">Publica tu estado de juego/actividad real en tu perfil de Discord (Gateway OP:3).</div>' +
                          '</div>' +
                          '<button type="button" class="lpc-btn" id="lpc-rpc-apply">Aplicar estado</button>' +
                        '</div>' +
                        '<div class="lpc-grid2">' +
                          '<select class="lpc-sel" id="lpc-rpc-type">' +
                            '<option value="0"' + (saved.type == 0 ? ' selected' : '') + '>Jugando a</option>' +
                            '<option value="1"' + (saved.type == 1 ? ' selected' : '') + '>Transmitiendo</option>' +
                            '<option value="2"' + (saved.type == 2 ? ' selected' : '') + '>Escuchando</option>' +
                            '<option value="3"' + (saved.type == 3 ? ' selected' : '') + '>Viendo</option>' +
                            '<option value="5"' + (saved.type == 5 ? ' selected' : '') + '>Compitiendo en</option>' +
                          '</select>' +
                          '<input class="lpc-inp" id="lpc-rpc-name" placeholder="Nombre del juego / app" value="' + String(saved.name || "").replace(/"/g, "&quot;") + '" />' +
                        '</div>' +
                        '<div class="lpc-grid2">' +
                          '<input class="lpc-inp" id="lpc-rpc-det" placeholder="Detalles (opcional)" value="' + String(saved.details || "").replace(/"/g, "&quot;") + '" />' +
                          '<input class="lpc-inp" id="lpc-rpc-st" placeholder="Estado (opcional)" value="' + String(saved.state || "").replace(/"/g, "&quot;") + '" />' +
                        '</div>' +
                        '<div class="lpc-foot">' +
                          '<label class="lpc-toggle"><input type="checkbox" id="lpc-rpc-en"' + (saved.enabled ? ' checked' : '') + '><span>Mostrar actividad en mi perfil</span></label>' +
                          '<span class="lpc-sub" id="lpc-rpc-msg">Listo</span>' +
                        '</div>';
                    const apply = box.querySelector("#lpc-rpc-apply");
                    if (apply) {
                        apply.onclick = () => {
                            const next = {
                                enabled: Boolean(box.querySelector("#lpc-rpc-en").checked),
                                type: Number(box.querySelector("#lpc-rpc-type").value) || 0,
                                name: String(box.querySelector("#lpc-rpc-name").value || "Discord PC").trim(),
                                details: String(box.querySelector("#lpc-rpc-det").value || "").trim(),
                                state: String(box.querySelector("#lpc-rpc-st").value || "").trim()
                            };
                            try { localStorage.setItem("lander_pc_rpc_ui_v1", JSON.stringify(next)); } catch (_) {}
                            if (typeof window.__landerUpdateRPC === "function") {
                                window.__landerUpdateRPC(next.enabled ? {
                                    name: next.name,
                                    type: next.type,
                                    details: next.details || undefined,
                                    state: next.state || undefined
                                } : null);
                            }
                            const msg = box.querySelector("#lpc-rpc-msg");
                            if (msg) msg.textContent = next.enabled ? ("Activo: " + next.name) : "Actividad oculta";
                        };
                    }
                    return box;
                }

                let lastSettingsPatchSig = "";
                function patchDesktopSettingsUI(forceRun) {
                    try {
                        const settingsRoot = document.querySelector("[class*='standardSidebarView_'], [class*='contentRegion_']");
                        if (!settingsRoot) {
                            lastSettingsPatchSig = "";
                            return;
                        }
                        const contentPane = settingsRoot.querySelector("[class*='contentColumn_'], [class*='contentRegionScroller_']") || settingsRoot;
                        const sig = (contentPane.childElementCount || 0) + ":" + ((contentPane.firstElementChild && contentPane.firstElementChild.textContent) || "").slice(0, 32);
                        if (!forceRun && sig === lastSettingsPatchSig) return;
                        lastSettingsPatchSig = sig;

                        // 1) Strip "(limitado)" / "(limited)" web suffix on Push to Talk label (targeted — ZERO 'span, div' full scan!)
                        const labels = contentPane.querySelectorAll("label, [class*='title_'], [class*='label_'], [class*='radioItem_']");
                        for (let i = 0; i < labels.length; i++) {
                            const el = labels[i];
                            if (!el || el.children.length > 0) continue;
                            const t = el.textContent || "";
                            if (t.length > 8 && t.length < 48 && /\((limitado|limited)\)/i.test(t) && /hablar|talk/i.test(t)) {
                                el.textContent = t.replace(/\s*\((limitado|limited)\)\s*/i, "").trim();
                            }
                        }

                        // 2) Replace "browser not supported / download desktop app" callouts with REAL working PC UI!
                        const candidates = contentPane.querySelectorAll("[class*='card_'], [class*='notice_'], [class*='warning_'], [class*='info_'], [class*='emptyState_'], [role='note'], [role='status']");
                        for (let i = 0; i < candidates.length; i++) {
                            const el = candidates[i];
                            if (!el || el.dataset.landerPcPatched === "1") continue;
                            if (el.id === "lander-pc-keybinds-panel" || el.id === "lander-pc-rpc-panel") continue;
                            const txt = (el.textContent || "").trim();
                            if (!txt || txt.length > 420) continue;

                            const isKeybindNag = /atajos de teclado personalizados no son compatibles|custom keybinds are not currently supported|atalhos de teclado personalizados não são compatíveis/i.test(txt);
                            if (isKeybindNag) {
                                el.dataset.landerPcPatched = "1";
                                if (!document.getElementById("lander-pc-keybinds-panel")) {
                                    const panel = document.createElement("div");
                                    panel.id = "lander-pc-keybinds-panel";
                                    panel.className = "lpc-card";
                                    el.style.display = "none";
                                    el.parentElement.insertBefore(panel, el.nextSibling);
                                    renderKeybindsUI();
                                } else {
                                    el.style.display = "none";
                                }
                                continue;
                            }

                            const isGameNag = /(juegos registrados|registered games|actividad de juego|game activity|superposición|overlay).*(escritorio|desktop|navegador|browser)|(escritorio|desktop|navegador|browser).*(juegos registrados|registered games|actividad de juego|game activity)/i.test(txt);
                            if (isGameNag) {
                                el.dataset.landerPcPatched = "1";
                                if (!document.getElementById("lander-pc-rpc-panel")) {
                                    el.style.display = "none";
                                    el.parentElement.insertBefore(buildGameActivityPanel(), el.nextSibling);
                                } else {
                                    el.style.display = "none";
                                }
                                continue;
                            }
                        }
                    } catch (_) {}
                }

                // v12.38: Event-driven on tap inside Settings + low-frequency 2500ms guard (skips completely in Dual-DC bg!)
                let settingsTapTimer = 0;
                const scheduleSettingsPatch = () => {
                    if (settingsTapTimer || document.hidden || window.__landerDualDCBg) return;
                    settingsTapTimer = setTimeout(() => {
                        settingsTapTimer = 0;
                        patchDesktopSettingsUI(false);
                    }, 180);
                };
                document.addEventListener("click", (e) => {
                    const t = e && e.target;
                    if (t && t.closest && t.closest("[class*='standardSidebarView_'], [class*='panels_'], [aria-label*='Ajustes'], [aria-label*='Settings']")) {
                        scheduleSettingsPatch();
                    }
                }, { capture: true, passive: true });
                setInterval(() => {
                    if (document.hidden || window.__landerDualDCBg) return;
                    patchDesktopSettingsUI(false);
                }, 2500);
            })();

            attachAppReadyDetector();

            if (document.readyState === "loading") {
                document.addEventListener("DOMContentLoaded", bootUX, { once: true });
            } else {
                bootUX();
            }
        })();
        """##
    }

    static func updateSafeAreaJS(top: CGFloat, bottom: CGFloat, left: CGFloat, right: CGFloat) -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        let t = String(format: "%.2f", locale: posix, Double(max(0, top)))
        let b = String(format: "%.2f", locale: posix, Double(max(0, bottom)))
        let l = String(format: "%.2f", locale: posix, Double(max(0, left)))
        let r = String(format: "%.2f", locale: posix, Double(max(0, right)))

        return """
        (() => {
            "use strict";
            const root = document.documentElement;
            if (!root) return;
            root.style.setProperty("--ios-safe-top", "\(t)px");
            root.style.setProperty("--ios-safe-bottom", "\(b)px");
            root.style.setProperty("--ios-safe-left", "\(l)px");
            root.style.setProperty("--ios-safe-right", "\(r)px");
        })();
        """
    }

    static func applyZoomCSSJS(
        cssZoom: Double,
        cssZoomY: Double? = nil,
        virtualWidth: Double,
        virtualHeight: Double,
        allowScroll: Bool
    ) -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        let rawY = cssZoomY ?? cssZoom
        let useHybrid = (cssZoom < 0.995 || rawY < 0.995) && virtualWidth > 180.0 && virtualHeight > 180.0
        let safeScaleX = useHybrid ? max(0.10, min(1.0, cssZoom)) : 1.0
        let safeScaleY = useHybrid ? max(0.10, min(1.0, rawY)) : 1.0
        let safeScale = min(safeScaleX, safeScaleY)
        let isHiRes = useHybrid && (virtualWidth >= 1800.0 || virtualHeight >= 1050.0)
        let isUltraHiRes = useHybrid && (virtualWidth >= 2300.0 || virtualHeight >= 1350.0)
        let hiResJS = isHiRes ? "true" : "false"
        let ultraHiResJS = isUltraHiRes ? "true" : "false"
        let scaleStr = String(format: "%.6f", locale: posix, safeScale)
        let scaleXStr = String(format: "%.6f", locale: posix, safeScaleX)
        let scaleYStr = String(format: "%.6f", locale: posix, safeScaleY)
        let transformExpr = abs(safeScaleX - safeScaleY) > 0.002 ? "scale(\(scaleXStr), \(scaleYStr))" : "scale(\(scaleXStr))"
        let vwStr = String(format: "%.2f", locale: posix, max(180.0, virtualWidth))
        let vhStr = String(format: "%.2f", locale: posix, max(180.0, virtualHeight))
        let scrollMode = allowScroll ? "auto" : "hidden"
        let htmlPos = allowScroll ? "static" : "fixed"
        let allowScrollJS = allowScroll ? "true" : "false"
        let useHybridJS = useHybrid ? "true" : "false"

        return """
        (() => {
            "use strict";
            const prevVW = Number(window.__landerVirtualWidth || 0);
            const prevVH = Number(window.__landerVirtualHeight || 0);
            const prevScale = Number(window.__landerCssScale || 1.0);
            const prevScaleX = Number(window.__landerCssScaleX || prevScale);
            const prevScaleY = Number(window.__landerCssScaleY || prevScale);
            window.__landerAllowScroll = \(allowScrollJS);
            const useHybrid = \(useHybridJS);
            const nextScale = useHybrid ? \(scaleStr) : 1.0;
            const nextScaleX = useHybrid ? \(scaleXStr) : 1.0;
            const nextScaleY = useHybrid ? \(scaleYStr) : 1.0;
            const nextVW = useHybrid ? \(vwStr) : 0;
            const nextVH = useHybrid ? \(vhStr) : 0;
            // Free transient decoder/blob memory before expanding virtual layout
            if (useHybrid && (nextVW * nextVH) > (prevVW * prevVH) + 100000 && typeof window.__landerTrimWebMemory === "function") {
                try { window.__landerTrimWebMemory(); } catch (_) {}
            }
            window.__landerCssScale = nextScale;
            window.__landerCssScaleX = nextScaleX;
            window.__landerCssScaleY = nextScaleY;
            window.__landerVirtualWidth = nextVW;
            window.__landerVirtualHeight = nextVH;
            const root = document.documentElement;
            const body = document.body;
            const mount = document.getElementById("app-mount");
            if (!root) return;
            const existingStyle = document.getElementById("lander-css-zoom-override");
            if (existingStyle) {
                existingStyle.remove();
            }
            // v12.3 ZERO-CROPPING SETTINGS & PROFILE + EDGE-TO-EDGE HYBRID TRANSFORM:
            // 1) Keep #lander-zoom-sheet at the VERY END of <head> so it ALWAYS wins over installDesktopCSS & Discord CSS.
            // 2) Override Discord's 100vw/100vh/100dvh root shells, backdrops, and centered modal layers to virtualW × virtualH
            //    so Settings (classic standardSidebarView_ AND 2026 modal Settings) and Profile Modals/Popouts NEVER crop!
            // 3) Notify WebKit-safe matchMedia listeners on resolution change.
            const headOrRoot = document.head || root;
            let sheet = document.getElementById("lander-zoom-sheet");
            if (!sheet) {
                sheet = document.createElement("style");
                sheet.id = "lander-zoom-sheet";
            }
            if (headOrRoot && sheet.parentNode !== headOrRoot || (headOrRoot && headOrRoot.lastElementChild !== sheet)) {
                headOrRoot.appendChild(sheet);
            }
            root.classList.toggle("lander-hi-res", \(hiResJS));
            root.classList.toggle("lander-ultra-hi-res", \(ultraHiResJS));
            if (useHybrid) {
                root.style.setProperty("--lander-vw", "\(vwStr)px");
                root.style.setProperty("--lander-vh", "\(vhStr)px");
                sheet.textContent = [
                    ":root {",
                    "  --lander-vw: \(vwStr)px;",
                    "  --lander-vh: \(vhStr)px;",
                    "}",
                    "html {",
                    "  position: fixed !important;",
                    "  top: 0 !important;",
                    "  left: 0 !important;",
                    "  width: \(vwStr)px !important;",
                    "  height: \(vhStr)px !important;",
                    "  min-width: \(vwStr)px !important;",
                    "  min-height: \(vhStr)px !important;",
                    "  max-width: none !important;",
                    "  max-height: none !important;",
                    "  transform: \(transformExpr) !important;",
                    "  transform-origin: 0 0 !important;",
                    "  zoom: normal !important;",
                    "  overflow: \(scrollMode) !important;",
                    "}",
                    "body, #app-mount {",
                    "  width: \(vwStr)px !important;",
                    "  height: \(vhStr)px !important;",
                    "  min-width: \(vwStr)px !important;",
                    "  min-height: \(vhStr)px !important;",
                    "  max-width: none !important;",
                    "  max-height: none !important;",
                    "  transform: none !important;",
                    "  zoom: normal !important;",
                    "}",
                    "#app-mount > div,",
                    "#app-mount [class*='appAsidePanelWrapper_'],",
                    "#app-mount [class*='notAppAsidePanel_'],",
                    "#app-mount [class*='notAppAsidePanel_'] > [class*='app_'],",
                    "#app-mount [class*='layers_'],",
                    "#app-mount [class*='layers_'] > [class*='layer_'],",
                    "#app-mount [class*='bg_'],",
                    "#app-mount [class*='errorPage_'],",
                    "#app-mount [class*='splashBackground_'],",
                    "#app-mount [class*='standardSidebarView_'],",
                    "#app-mount [class*='layerContainer_'],",
                    "#app-mount [class*='backdrop_'] {",
                    "  width: 100% !important;",
                    "  height: 100% !important;",
                    "  min-width: 100% !important;",
                    "  min-height: 100% !important;",
                    "  max-width: none !important;",
                    "  max-height: none !important;",
                    "}",
                    "/* v12.12 ZERO-:has() Direct Modal & Settings sizing (eliminates WebKit O(N^2) style recalc lag on Edit Channel / Settings!) */",
                    "#app-mount [class*='layerContainer_'] [role='dialog'],",
                    "#app-mount [class*='layerContainer_'] [class*='modalRoot_'],",
                    "#app-mount [class*='userProfileModalOuter_'] {",
                    "  max-width: calc(var(--lander-vw, 100%) - 24px) !important;",
                    "  max-height: calc(var(--lander-vh, 100%) - 24px) !important;",
                    "}",
                    "/* v12.16 Floating Profile Popout & Menu scroll protection (defeats physical 100vh child clipping!) */",
                    "#app-mount [class*='accountProfilePopoutWrapper_'],",
                    "#app-mount [class*='userPopoutOuter_'],",
                    "#app-mount [class*='userProfileOuter_'],",
                    "#app-mount [class*='layerContainer_'] [role='menu'] {",
                    "  max-width: calc(var(--lander-vw, 100%) - 16px) !important;",
                    "  max-height: calc(var(--lander-vh, 100%) - 24px) !important;",
                    "  overflow-y: auto !important;",
                    "  -webkit-overflow-scrolling: touch !important;",
                    "}",
                    "#app-mount [class*='accountProfilePopoutWrapper_'] [class*='outer_'],",
                    "#app-mount [class*='accountProfilePopoutWrapper_'] [class*='inner_'],",
                    "#app-mount [class*='accountProfilePopoutWrapper_'] [class*='body_'],",
                    "#app-mount [class*='accountProfilePopoutWrapper_'] [class*='scroller_'],",
                    "#app-mount [class*='userPopoutOuter_'] [class*='inner_'],",
                    "#app-mount [class*='userPopoutOuter_'] [class*='body_'],",
                    "#app-mount [class*='userPopoutOuter_'] [class*='scroller_'],",
                    "#app-mount [class*='userProfileOuter_'] [class*='inner_'],",
                    "#app-mount [class*='userProfileOuter_'] [class*='scroller_'] {",
                    "  max-height: calc(var(--lander-vh, 100%) - 40px) !important;",
                    "}",
                    "#app-mount [class*='standardSidebarView_'] [class*='sidebarRegionScroller_'],",
                    "#app-mount [class*='standardSidebarView_'] [class*='contentRegionScroller_'] {",
                    "  max-height: var(--lander-vh, 100%) !important;",
                    "  overflow-y: auto !important;",
                    "  -webkit-overflow-scrolling: touch !important;",
                    "}",
                    "html.lander-hi-res #app-mount [class*='layers_'],",
                    "html.lander-hi-res #app-mount [class*='layer_'],",
                    "html.lander-hi-res #app-mount [class*='app_'],",
                    "html.lander-hi-res #app-mount [class*='chat_'],",
                    "html.lander-hi-res #app-mount [class*='scroller_'],",
                    "html.lander-hi-res #app-mount [class*='membersWrap_'],",
                    "html.lander-hi-res #app-mount [class*='sidebar_'],",
                    "html.lander-hi-res #app-mount [class*='content_'] {",
                    "  will-change: auto !important;",
                    "  -webkit-backdrop-filter: none !important;",
                    "  backdrop-filter: none !important;",
                    "}",
                    "html.lander-hi-res #app-mount [class*='modal_'],",
                    "html.lander-hi-res #app-mount [class*='popout_'],",
                    "html.lander-hi-res #app-mount [class*='menu_'] {",
                    "  box-shadow: none !important;",
                    "  -webkit-backdrop-filter: none !important;",
                    "  backdrop-filter: none !important;",
                    "}",
                    "html.lander-ultra-hi-res [class*='avatarDecoration_'],",
                    "html.lander-ultra-hi-res [class*='profileEffects_'],",
                    "html.lander-ultra-hi-res [class*='nameplate_'] {",
                    "  display: none !important;",
                    "}"
                ].join("\\n");
            } else {
                root.style.setProperty("--lander-vw", "\(vwStr)px");
                root.style.setProperty("--lander-vh", "\(vhStr)px");
                sheet.textContent = [
                    ":root {",
                    "  --lander-vw: \(vwStr)px;",
                    "  --lander-vh: \(vhStr)px;",
                    "}",
                    "html {",
                    "  position: \(htmlPos) !important;",
                    "  top: 0 !important;",
                    "  left: 0 !important;",
                    "  width: \(vwStr)px !important;",
                    "  height: \(vhStr)px !important;",
                    "  min-width: \(vwStr)px !important;",
                    "  min-height: \(vhStr)px !important;",
                    "  transform: none !important;",
                    "  zoom: normal !important;",
                    "  overflow: \(scrollMode) !important;",
                    "}",
                    "body, #app-mount {",
                    "  width: \(vwStr)px !important;",
                    "  height: \(vhStr)px !important;",
                    "  min-width: \(vwStr)px !important;",
                    "  min-height: \(vhStr)px !important;",
                    "}",
                    "/* v12.16 Lock Discord root shells to pixel --lander-vh so iOS 100dvh NEVER shrinks when keyboard opens! */",
                    "#app-mount > div,",
                    "#app-mount [class*='appAsidePanelWrapper_'],",
                    "#app-mount [class*='notAppAsidePanel_'],",
                    "#app-mount [class*='notAppAsidePanel_'] > [class*='app_'],",
                    "#app-mount [class*='layers_'],",
                    "#app-mount [class*='layers_'] > [class*='layer_'],",
                    "#app-mount [class*='bg_'],",
                    "#app-mount [class*='standardSidebarView_'],",
                    "#app-mount [class*='layerContainer_'],",
                    "#app-mount [class*='backdrop_'] {",
                    "  width: \(vwStr)px !important;",
                    "  height: \(vhStr)px !important;",
                    "  min-height: \(vhStr)px !important;",
                    "  max-height: \(vhStr)px !important;",
                    "}",
                    "/* v12.12 Pure-Native Settings & Profile Popout fit/scroll safety (pixel-locked against iOS keyboard 100dvh shrink!) */",
                    "#app-mount [class*='accountProfilePopoutWrapper_'],",
                    "#app-mount [class*='userPopoutOuter_'],",
                    "#app-mount [class*='layerContainer_'] [role='menu'] {",
                    "  max-height: calc(var(--lander-vh, 100%) - 16px) !important;",
                    "  overflow-y: auto !important;",
                    "  -webkit-overflow-scrolling: touch !important;",
                    "}",
                    "#app-mount [class*='layerContainer_'] [role='dialog'],",
                    "#app-mount [class*='layerContainer_'] [class*='modalRoot_'],",
                    "#app-mount [class*='userProfileModalOuter_'] {",
                    "  max-width: calc(var(--lander-vw, 100%) - 16px) !important;",
                    "  max-height: calc(var(--lander-vh, 100%) - 16px) !important;",
                    "}",
                    "#app-mount [class*='standardSidebarView_'] [class*='sidebarRegionScroller_'],",
                    "#app-mount [class*='standardSidebarView_'] [class*='contentRegionScroller_'] {",
                    "  max-height: var(--lander-vh, 100%) !important;",
                    "  overflow-y: auto !important;",
                    "  -webkit-overflow-scrolling: touch !important;",
                    "}"
                ].join("\\n");
            }
            window.__landerNeedsRectScale = Boolean(useHybrid && (nextScaleX < 0.999 || nextScaleY < 0.999));
            if (typeof window.__landerPatchHybridVhSheets === "function") {
                setTimeout(() => { try { window.__landerPatchHybridVhSheets(Boolean(useHybrid)); } catch (_) {} }, 60);
            }
            if (useHybrid && typeof window.__landerFixHybridOverlays === "function") {
                setTimeout(() => { try { window.__landerFixHybridOverlays(); } catch (_) {} }, 80);
            }
            root.style.removeProperty("zoom");
            root.style.setProperty("-webkit-text-size-adjust", "none", "important");
            root.style.setProperty("overflow", "\(scrollMode)", "important");
            if (useHybrid) {
                root.style.setProperty("position", "fixed", "important");
                root.style.setProperty("top", "0", "important");
                root.style.setProperty("left", "0", "important");
                root.style.setProperty("width", "\(vwStr)px", "important");
                root.style.setProperty("height", "\(vhStr)px", "important");
                root.style.setProperty("transform", "\(transformExpr)", "important");
                root.style.setProperty("transform-origin", "0 0", "important");
            } else {
                if (!\(allowScrollJS)) {
                    root.style.setProperty("position", "fixed", "important");
                    root.style.setProperty("top", "0", "important");
                    root.style.setProperty("left", "0", "important");
                } else {
                    root.style.removeProperty("position");
                    root.style.removeProperty("top");
                    root.style.removeProperty("left");
                }
                root.style.setProperty("width", "\(vwStr)px", "important");
                root.style.setProperty("height", "\(vhStr)px", "important");
                root.style.removeProperty("transform");
                root.style.removeProperty("transform-origin");
            }
            if (body) {
                body.style.removeProperty("zoom");
                body.style.removeProperty("transform");
                body.style.removeProperty("transform-origin");
                body.style.setProperty("width", "\(vwStr)px", "important");
                body.style.setProperty("height", "\(vhStr)px", "important");
                body.style.setProperty("overflow", "\(scrollMode)", "important");
            }
            if (mount) {
                mount.style.removeProperty("zoom");
                mount.style.removeProperty("position");
                mount.style.removeProperty("top");
                mount.style.removeProperty("left");
                mount.style.removeProperty("transform");
                mount.style.removeProperty("transform-origin");
                mount.style.setProperty("width", "\(vwStr)px", "important");
                mount.style.setProperty("height", "\(vhStr)px", "important");
            }
            if (!\(allowScrollJS)) {
                try { window.scrollTo(0, 0); } catch (_) {}
            }
            const dimsChanged = Math.abs(prevVW - nextVW) > 1 || Math.abs(prevVH - nextVH) > 1 || Math.abs(prevScale - nextScale) > 0.002 || Math.abs(prevScaleX - nextScaleX) > 0.002 || Math.abs(prevScaleY - nextScaleY) > 0.002;
            if (dimsChanged && typeof window.__landerNotifyMatchMediaChange === "function") {
                try { window.__landerNotifyMatchMediaChange(); } catch (_) {}
            }
            if (dimsChanged) {
                if (window.__landerResizeDebounceTimer) {
                    clearTimeout(window.__landerResizeDebounceTimer);
                }
                window.__landerResizeDebounceTimer = setTimeout(() => {
                    window.__landerResizeDebounceTimer = null;
                    try { window.dispatchEvent(new Event("resize")); } catch (_) {}
                }, 75);
            }
        })();
        """
    }

    static func updateVoiceX10JS(configJSON: String) -> String {
        let safeJSON = sanitizedJSONLiteral(
            configJSON,
            requireObject: true,
            fallback: "{\"enabled\":true,\"nativeUdpEnabled\":false,\"gain\":1,\"stereo\":true,\"bypassProcessing\":false,\"overdrive\":false,\"bitrateKbps\":510}"
        )
        return """
        (() => {
            "use strict";
            if (typeof window.__landerUpdateVoiceX10 === "function") {
                window.__landerUpdateVoiceX10(\(safeJSON));
            }
        })();
        """
    }

    static func setHookStreamHiddenJS(hidden: Bool) -> String {
        let flag = hidden ? "true" : "false"
        return """
        (() => {
            "use strict";
            window.__landerHookStreamHidden = \(flag);
            if (typeof window.__landerSetHookStreamHidden === "function") {
                window.__landerSetHookStreamHidden(\(flag));
            } else if (document.documentElement) {
                document.documentElement.classList.toggle("lander-hook-stealth", \(flag));
            }
        })();
        """
    }

    static func setHookUserVisibleJS(visible: Bool) -> String {
        let flag = visible ? "true" : "false"
        return """
        (() => {
            "use strict";
            window.__landerHookUserVisible = \(flag);
            if (typeof window.__landerSetHookUserVisible === "function") {
                window.__landerSetHookUserVisible(\(flag));
            } else if (document.documentElement) {
                document.documentElement.classList.toggle("lander-hook-hidden", !\(flag));
            }
        })();
        """
    }

    static func dispatchShortcutJS(key: String, ctrl: Bool, shift: Bool, alt: Bool) -> String {
        let escapedKey = jsonEncodedString(key)
        let codeValue: String
        let keyCodeValue: Int

        switch key.lowercased() {
        case "escape", "esc":
            codeValue = "Escape"
            keyCodeValue = 27
        case "enter", "return":
            codeValue = "Enter"
            keyCodeValue = 13
        case "tab":
            codeValue = "Tab"
            keyCodeValue = 9
        case "arrowup":
            codeValue = "ArrowUp"
            keyCodeValue = 38
        case "arrowdown":
            codeValue = "ArrowDown"
            keyCodeValue = 40
        case "arrowleft":
            codeValue = "ArrowLeft"
            keyCodeValue = 37
        case "arrowright":
            codeValue = "ArrowRight"
            keyCodeValue = 39
        case "=":
            codeValue = "Equal"
            keyCodeValue = 187
        case "-":
            codeValue = "Minus"
            keyCodeValue = 189
        default:
            if key.count == 1, let scalar = key.uppercased().unicodeScalars.first {
                let value = Int(scalar.value)
                if (65...90).contains(value) {
                    codeValue = "Key\(key.uppercased())"
                    keyCodeValue = value
                } else if (48...57).contains(value) {
                    codeValue = "Digit\(key)"
                    keyCodeValue = value
                } else {
                    codeValue = key
                    keyCodeValue = value
                }
            } else {
                codeValue = key
                keyCodeValue = 0
            }
        }

        let escapedCode = jsonEncodedString(codeValue)
        let ctrlJS = ctrl ? "true" : "false"
        let shiftJS = shift ? "true" : "false"
        let altJS = alt ? "true" : "false"

        return """
        (() => {
            "use strict";
            const target = document.activeElement || document.body || window;
            const init = {
                key: \(escapedKey),
                code: \(escapedCode),
                keyCode: \(keyCodeValue),
                which: \(keyCodeValue),
                ctrlKey: \(ctrlJS),
                metaKey: false,
                shiftKey: \(shiftJS),
                altKey: \(altJS),
                bubbles: true,
                cancelable: true,
                composed: true
            };
            try {
                target.dispatchEvent(new KeyboardEvent("keydown", init));
                target.dispatchEvent(new KeyboardEvent("keyup", init));
            } catch (_) {}
        })();
        """
    }

    static func relieveMemoryJS(lowMem: Bool = false) -> String {
        let lowMemFlag = lowMem ? "true" : "false"
        return """
        (() => {
            try {
                if (\(lowMemFlag)) {
                    window.__landerLowMemFlag = true;
                    if (document.documentElement) {
                        document.documentElement.classList.add("lander-low-mem");
                    }
                }
                if (typeof window.__landerTrimWebMemory === "function") {
                    window.__landerTrimWebMemory();
                } else if (typeof window.__landerRelieveMemory === "function") {
                    window.__landerRelieveMemory();
                }
            } catch (_) {}
        })();
        """
    }

    static func updateAudioRouteJS(
        inputRoute: String,
        outputRoute: String,
        bluetoothConnected: Bool,
        switchLiveMic: Bool = true
    ) -> String {
        let inLit = jsonEncodedString(inputRoute)
        let outLit = jsonEncodedString(outputRoute)
        let btFlag = bluetoothConnected ? "true" : "false"
        let swFlag = switchLiveMic ? "true" : "false"
        return """
        (() => {
            try {
                const cfg = {
                    inputRoute: \(inLit),
                    outputRoute: \(outLit),
                    bluetoothConnected: \(btFlag)
                };
                window.__landerAudioRouteConfig = cfg;
                const wantsA2DPSplit = cfg.bluetoothConnected === true
                    && cfg.inputRoute !== "bluetoothHFP"
                    && cfg.outputRoute !== "speaker"
                    && cfg.outputRoute !== "receiver";
                if (typeof window.__landerEnforceA2DPPlaybackSession === "function") {
                    window.__landerEnforceA2DPPlaybackSession(wantsA2DPSplit);
                }
                if (\(swFlag) && typeof window.__landerSwitchLiveMicRoute === "function") {
                    window.__landerSwitchLiveMicRoute();
                }
            } catch (_) {}
        })();
        """
    }

    static func updateRemoteVoiceBoostJS(percent: Double) -> String {
        let clamped = min(max(percent, 50.0), 300.0)
        let formatted = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), clamped)
        return """
        (() => {
            try {
                window.__landerRemoteVoiceBoostPct = \(formatted);
                if (typeof window.__landerSetRemoteVoiceBoost === "function") {
                    window.__landerSetRemoteVoiceBoost(\(formatted));
                }
                if (typeof window.__landerSyncNativeAudioState === "function") {
                    window.__landerSyncNativeAudioState();
                }
            } catch (_) {}
        })();
        """
    }

    static func updateDiscordThemeJS(
        enabled: Bool,
        isBannerMode: Bool,
        bannerHeight: Double,
        panelOpacity: Double,
        cardOpacity: Double,
        baseHex: String,
        accentHex: String,
        borderHex: String,
        glassBorderOpacity: Double
    ) -> String {
        let onJS = enabled ? "true" : "false"
        let bannerJS = isBannerMode ? "true" : "false"
        let fmt: (Double) -> String = { String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), $0) }
        let pOp = fmt(min(max(panelOpacity, 0.08), 0.96))
        let cOp = fmt(min(max(cardOpacity, 0.06), 0.92))
        let bOp = fmt(min(max(glassBorderOpacity, 0.0), 0.5))
        let bh = fmt(min(max(bannerHeight, 100.0), 460.0))
        let baseLit = jsonEncodedString(baseHex)
        let accLit = jsonEncodedString(accentHex)
        let bdrLit = jsonEncodedString(borderHex)
        return """
        (() => {
            try {
                const cfg = {
                    enabled: \(onJS),
                    bannerMode: \(bannerJS),
                    bannerHeight: \(bh),
                    panelOpacity: \(pOp),
                    cardOpacity: \(cOp),
                    baseHex: \(baseLit),
                    accentHex: \(accLit),
                    borderHex: \(bdrLit),
                    borderOpacity: \(bOp)
                };
                window.__landerDiscordThemeCfg = cfg;
                const hexToRgb = (hex, fb) => {
                    const m = /^#?([0-9a-f]{6})$/i.exec(String(hex || "").trim());
                    if (!m) return fb;
                    const n = parseInt(m[1], 16);
                    return ((n >> 16) & 255) + "," + ((n >> 8) & 255) + "," + (n & 255);
                };
                const id = "lander-discord-theme-sheet";
                let st = document.getElementById(id);
                if (!cfg.enabled) {
                    if (st) st.remove();
                    if (document.documentElement) document.documentElement.classList.remove("lander-has-bg");
                    return;
                }
                if (!st) {
                    st = document.createElement("style");
                    st.id = id;
                    (document.head || document.documentElement).appendChild(st);
                }
                if (document.documentElement) document.documentElement.classList.add("lander-has-bg");
                const baseRgb = hexToRgb(cfg.baseHex, "15,17,24");
                const accRgb = hexToRgb(cfg.accentHex, "88,101,242");
                const bdrRgb = hexToRgb(cfg.borderHex, "255,255,255");
                const p0 = cfg.panelOpacity;
                const p1 = Math.max(0.05, +(p0 * 0.78).toFixed(3));
                const p2 = Math.max(0.04, +(p0 * 0.62).toFixed(3));
                const pBar = Math.min(0.92, +(p0 * 0.92).toFixed(3));
                const cOp = cfg.cardOpacity;
                st.textContent = [
                    "html.lander-has-bg, html.lander-has-bg body, html.lander-has-bg #app-mount { background: transparent !important; }",
                    "html.lander-has-bg #app-mount > div,",
                    "html.lander-has-bg [class*='appAsidePanelWrapper_'],",
                    "html.lander-has-bg [class*='notAppAsidePanel_'],",
                    "html.lander-has-bg [class*='layers_'],",
                    "html.lander-has-bg [class*='layer_'],",
                    "html.lander-has-bg [class*='bg_'] { background: transparent !important; background-color: transparent !important; }",
                    "html.lander-has-bg [class*='guilds_'],",
                    "html.lander-has-bg [class*='wrapper_'][aria-label] { background-color: rgba(" + baseRgb + "," + p2 + ") !important; }",
                    "html.lander-has-bg [class*='sidebar_'],",
                    "html.lander-has-bg [class*='container_'][class*='panels_'],",
                    "html.lander-has-bg [class*='members_'],",
                    "html.lander-has-bg [class*='privateChannels_'] { background-color: rgba(" + baseRgb + "," + p1 + ") !important; }",
                    "html.lander-has-bg [class*='chat_'],",
                    "html.lander-has-bg [class*='chatContent_'],",
                    "html.lander-has-bg [class*='callContainer_'],",
                    "html.lander-has-bg [class*='page_'],",
                    "html.lander-has-bg [class*='standardSidebarView_'] { background-color: rgba(" + baseRgb + "," + p0 + ") !important; }",
                    "html.lander-has-bg [class*='title_'][class*='container_'],",
                    "html.lander-has-bg [class*='channelTextArea_'],",
                    "html.lander-has-bg [class*='scrollableContainer_'] { background-color: rgba(" + baseRgb + "," + pBar + ") !important; border-color: rgba(" + bdrRgb + "," + cfg.borderOpacity + ") !important; }",
                    "html.lander-has-bg [class*='scroller_'],",
                    "html.lander-has-bg [class*='content_'] { background-color: transparent !important; }",
                    "html.lander-has-bg [class*='message_']:hover,",
                    "html.lander-has-bg [class*='card_'] { background-color: rgba(" + baseRgb + "," + cOp + ") !important; border-color: rgba(" + bdrRgb + "," + cfg.borderOpacity + ") !important; }",
                    "html.lander-has-bg [class*='selected_'][class*='link_'],",
                    "html.lander-has-bg [class*='modeSelected_'] [class*='link_'] { background-color: rgba(" + accRgb + ",0.28) !important; box-shadow: inset 2px 0 0 rgba(" + accRgb + ",0.95) !important; }",
                    "html.lander-has-bg { --brand-experiment: rgb(" + accRgb + ") !important; --brand-500: rgb(" + accRgb + ") !important; }"
                ].join("\\n");
            } catch (_) {}
        })();
        """
    }

    private static func jsonEncodedString(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let raw = String(data: data, encoding: .utf8),
              raw.count >= 2 else {
            return "\"\""
        }
        return String(raw.dropFirst().dropLast())
    }

    private static func sanitizedJSONLiteral(_ raw: String, requireObject: Bool, fallback: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return fallback
        }
        guard let parsed = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return fallback
        }
        if requireObject && !(parsed is [String: Any]) {
            return fallback
        }
        return trimmed
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
    }
}
