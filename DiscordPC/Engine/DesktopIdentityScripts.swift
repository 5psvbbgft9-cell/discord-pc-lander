import CoreGraphics
import Foundation

enum DesktopIdentityScripts {
    static let desktopUserAgent: String =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) discord/1.0.9256 Chrome/138.0.7204.243 Electron/37.6.1 Safari/537.36"

    static let oauthUserAgent: String =
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36"

    static let discordDesktopVersion: String = "1.0.9256"

    static let nativeBridgeHandlerName: String = "discordNative"
    static let audioStateHandlerName: String = "audioState"
    static let nativeFetchHandlerName: String = "nativeFetch"

    static func identityBootstrapScript(
        releaseChannel: String,
        enableFullDiscordNative: Bool,
        moduleVersionsJSON: String,
        persistedSettingsJSON: String,
        initialRPCJSON: String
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

        return ##"""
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

            const RELEASE_CHANNEL = "\##(safeChannel)";
            const DESKTOP_VERSION = "\##(versionLiteral)";
            const ENABLE_FULL_DISCORD_NATIVE = \##(nativeFlag);
            const NATIVE_HANDLER = "\##(nativeHandler)";
            const AUDIO_HANDLER = "\##(audioHandler)";
            const FETCH_HANDLER = "\##(fetchHandler)";
            const MODULE_VERSIONS = \##(safeModuleVersions);
            const PERSISTED_SETTINGS = \##(safePersistedSettings);
            const INITIAL_RPC = \##(safeInitialRPC);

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

            // 4. WebRTC getUserMedia + iOS WebKit navigator.audioSession hook + voiceSFX notifications
            const activeAudioTracks = new Set();
            let callNotifiedActive = false;

            function syncAudioSessionState() {
                const nowActive = activeAudioTracks.size > 0;
                if (nowActive && !callNotifiedActive) {
                    callNotifiedActive = true;
                    postNative(AUDIO_HANDLER, { event: "callStarted" });
                } else if (!nowActive && callNotifiedActive) {
                    callNotifiedActive = false;
                    postNative(AUDIO_HANDLER, { event: "callEnded" });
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
                                onTrackDone();
                            }
                        };
                    }
                }
                syncAudioSessionState();
            }

            if (navigator.mediaDevices && typeof navigator.mediaDevices.getUserMedia === "function") {
                const origGetUserMedia = navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
                navigator.mediaDevices.getUserMedia = async function (constraints) {
                    const stream = await origGetUserMedia(constraints);
                    try {
                        if (constraints && constraints.audio) {
                            trackAudioStream(stream);
                        }
                    } catch (_) {}
                    return stream;
                };
            }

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

            function upgradeSuperPropsBase64(b64Value) {
                if (typeof b64Value !== "string" || !b64Value) return b64Value;
                try {
                    const decoded = new TextDecoder("utf-8").decode(base64ToBytes(b64Value));
                    const parsed = JSON.parse(decoded);
                    if (!parsed || typeof parsed !== "object") return b64Value;
                    upgradeSuperProps(parsed);
                    const reencoded = bytesToBase64(JSON.stringify(parsed));
                    return reencoded || b64Value;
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

            // 9. Complete Crash-Proof Proxy-Wrapped window.DiscordNative Shim
            if (ENABLE_FULL_DISCORD_NATIVE) {
                // Prevent Windows Desktop Stable from stalling on /login waiting for a Chrome BrowserHandoff RPC server
                try {
                    localStorage.setItem("BrowserHandoffStore", "false");
                } catch (_) {}
            }
            if (ENABLE_FULL_DISCORD_NATIVE && !window.DiscordNative) {
                const ipcListeners = new Map();
                const settingPrefix = "lander_dn_setting_";
                const settingsCache = Object.assign({}, PERSISTED_SETTINGS && typeof PERSISTED_SETTINGS === "object" ? PERSISTED_SETTINGS : {});
                const learnedWordsSent = new Set();
                let nextPowerBlockerId = 1;

                function wrapSafe(obj, allowNullKeys = []) {
                    const allowSet = new Set(allowNullKeys);
                    return new Proxy(obj, {
                        get(target, prop, receiver) {
                            if (prop in target) {
                                return Reflect.get(target, prop, receiver);
                            }
                            if (
                                typeof prop === "symbol" ||
                                prop === "then" ||
                                prop === "toJSON" ||
                                prop === "$$typeof" ||
                                allowSet.has(prop)
                            ) {
                                return undefined;
                            }
                            return () => undefined;
                        }
                    });
                }

                const discordUtilsStub = wrapSafe(
                    {
                        isSystemDarkMode: () => true,
                        shouldDisplayNotifications: () => true,
                        getDiscordIsElevated: () => false,
                        getGPUDriverVersions: async () => ({}),
                        isWaylandGlobalShortcutsAvailable: () => false,
                        canOpenWaylandPortalShortcutSettings: () => false,
                        createDateFormatter: undefined,
                        getPidFromWindowHandle: () => null,
                        getWindowHandleFromPid: () => null,
                        getExecutableFingerprintForProcess: (_pid, cb) => {
                            if (typeof cb === "function") cb(null);
                        },
                        inputSetFocused: () => {},
                        inputWatchAll: () => {},
                        inputEventRegister: () => {},
                        inputEventUnregister: () => {},
                        setProcessPriority: () => {},
                        nativePermssionHasAuthorization: (_type, cb) => {
                            if (typeof cb === "function") cb(true);
                        },
                        isSystemServiceInstalled: async () => false,
                        canSystemServiceBeInstalled: async () => false,
                        initializeExitHook: () => {},
                        initializeWERHandler: () => {},
                        setGameCandidateOverrides: () => {}
                    },
                    ["createDateFormatter"]
                );

                function emitIpc(channel, ...args) {
                    const set = ipcListeners.get(channel);
                    if (!set) return;
                    for (const fn of Array.from(set)) {
                        try { fn({}, ...args); } catch (_) {}
                    }
                }

                const dockBridge = wrapSafe({
                    setBadge: (str) => {
                        const parsed = parseInt(String(str || ""), 10);
                        sendBadge(Number.isNaN(parsed) ? (str ? 1 : 0) : parsed);
                    },
                    bounce: async () => 0,
                    cancelBounce: () => {}
                });

                const safeExposedModuleVersions = {
                    discord_desktop_core: (MODULE_VERSIONS && MODULE_VERSIONS.discord_desktop_core) || DESKTOP_VERSION,
                    discord_utils: (MODULE_VERSIONS && MODULE_VERSIONS.discord_utils) || DESKTOP_VERSION
                };

                const appBridge = wrapSafe({
                    getVersion: () => DESKTOP_VERSION,
                    getReleaseChannel: () => RELEASE_CHANNEL,
                    getBuildNumber: () => 694427,
                    // Do NOT advertise C++ discord_voice / discord_krisp .node modules so Discord immediately uses native iOS WebRTC
                    getModuleVersions: () => Object.assign({}, safeExposedModuleVersions),
                    getPath: () => "",
                    getDefaultDoubleClickAction: async () => "Maximize",
                    getOpenOnStart: async () => false,
                    // CRITICAL: Discord 2026 calls .getPreferredSystemLanguages().then(...) at module boot
                    getPreferredSystemLanguages: async () => Array.from(navigator.languages || ["en-US"]),
                    getSystemUIDirection: () => "ltr",
                    setBadgeCount: (count) => sendBadge(Number(count || 0)),
                    dock: dockBridge,
                    relaunch: () => postNative(NATIVE_HANDLER, { type: "relaunch" }),
                    pauseFrameEvictor: () => {},
                    unpauseFrameEvictor: () => {},
                    registerUserInteractionHandler: () => () => {},
                    isPhoenixInstalled: async () => false,
                    canInstallPhoenix: async () => false,
                    updatePhoenix: async () => undefined
                });

                const powerMonitorBridge = wrapSafe({
                    on: () => {},
                    off: () => {},
                    removeAllListeners: () => {},
                    getSystemIdleTimeMs: async () => 0
                });

                function readSettingSync(key, defaultValue) {
                    const k = String(key);
                    if (Object.prototype.hasOwnProperty.call(settingsCache, k)) {
                        return settingsCache[k];
                    }
                    try {
                        const raw = localStorage.getItem(settingPrefix + k);
                        if (raw !== null) {
                            const parsed = JSON.parse(raw);
                            settingsCache[k] = parsed;
                            return parsed;
                        }
                    } catch (_) {}
                    return defaultValue;
                }

                window.DiscordNative = {
                    isRenderer: true,
                    process: {
                        platform: "win32",
                        arch: "x64",
                        env: {}
                    },
                    os: {
                        release: "10.0.22631",
                        arch: "x64",
                        appArch: "x64",
                        systemVersion: "10.0.22631",
                        buildRevision: 0
                    },
                    app: appBridge,
                    remoteApp: appBridge,
                    // CRITICAL: keep encryption unavailable so Discord stores tokens in normal localStorage
                    safeStorage: {
                        isEncryptionAvailable: () => false,
                        encryptString: (s) => String(s),
                        decryptString: (s) => String(s)
                    },
                    nativeModules: {
                        canBootstrapNewUpdater: false,
                        hasUpdater: false,
                        requireModule: (name) => {
                            if (name === "discord_utils") {
                                return discordUtilsStub;
                            }
                            // CRITICAL: Error message MUST contain "Cannot find" (Node.js convention) because
                            // Discord's gateway/zstd loader checks `e.message.includes("Cannot find")` before falling back.
                            throw new Error("Cannot find module '" + String(name) + "'");
                        },
                        ensureModule: (name) => {
                            if (name === "discord_utils") {
                                return Promise.resolve();
                            }
                            return Promise.reject(new Error("Cannot find module '" + String(name) + "'"));
                        }
                    },
                    features: wrapSafe({
                        declareSupported: () => {},
                        supports: (flag) => flag === "notifications"
                    }),
                    settings: wrapSafe({
                        get: async (key, defaultValue) => readSettingSync(key, defaultValue),
                        getSync: (key, defaultValue) => readSettingSync(key, defaultValue),
                        set: async (key, value) => {
                            const k = String(key);
                            settingsCache[k] = value;
                            try {
                                localStorage.setItem(settingPrefix + k, JSON.stringify(value));
                            } catch (_) {}
                            postNative(NATIVE_HANDLER, {
                                type: "settingSet",
                                key: k,
                                value: value === undefined ? null : value
                            });
                        }
                    }),
                    clipboard: wrapSafe({
                        copy: async (text) => {
                            postNative(NATIVE_HANDLER, { type: "clipboardCopy", text: String(text ?? "") });
                        },
                        copyImage: async (buffer, _filename) => {
                            const b64 = bytesToBase64(buffer);
                            if (b64) {
                                postNative(NATIVE_HANDLER, { type: "clipboardCopyImage", base64: b64 });
                            }
                        },
                        read: () => "",
                        cut: () => {
                            try { document.execCommand("cut"); } catch (_) {}
                        },
                        paste: () => {
                            try { document.execCommand("paste"); } catch (_) {}
                        },
                        hasMixedContent: () => false
                    }),
                    fileManager: wrapSafe(
                        {
                            saveWithDialog: async (buffer, filename) => {
                                const b64 = bytesToBase64(buffer);
                                if (!b64) return null;
                                postNative(NATIVE_HANDLER, {
                                    type: "saveFile",
                                    filename: String(filename || "download.bin"),
                                    base64: b64
                                });
                                return "/Downloads";
                            },
                            saveWithDialog2: async (buffer, filename) => {
                                const b64 = bytesToBase64(buffer);
                                if (!b64) return { directory: "", canceledByUser: true };
                                postNative(NATIVE_HANDLER, {
                                    type: "saveFile",
                                    filename: String(filename || "download.bin"),
                                    base64: b64
                                });
                                return { directory: "/Downloads", canceledByUser: false };
                            },
                            showOpenDialog: async () => [],
                            getModulePath: () => "",
                            checkMLModelFilesExist: async () => false,
                            cleanupUnusedMLModelFiles: async () => {},
                            maybeDownloadMLModelFile: async () => false,
                            stopMLModelDownloads: () => {},
                            checkClipsFilesExist: async () => false,
                            cleanupUnusedClipsFiles: async () => {},
                            maybeDownloadClipsFile: async () => false,
                            getClipsDataDirSync: () => "",
                            getClipsSentryDirSync: () => "",
                            maybeDownloadOpenH264: async () => false,
                            cleanupUnusedOpenH264Files: async () => {},
                            getOpenH264LibraryPathSync: () => null,
                            readVoiceMessageRecording: null
                        },
                        ["readVoiceMessageRecording"]
                    ),
                    ipc: wrapSafe({
                        on: (channel, listener) => {
                            if (typeof listener !== "function") return;
                            if (!ipcListeners.has(channel)) ipcListeners.set(channel, new Set());
                            ipcListeners.get(channel).add(listener);
                        },
                        off: (channel, listener) => {
                            ipcListeners.get(channel)?.delete(listener);
                        },
                        removeListener: (channel, listener) => {
                            ipcListeners.get(channel)?.delete(listener);
                        },
                        once: (channel, listener) => {
                            if (typeof listener !== "function") return;
                            const wrapper = (...args) => {
                                ipcListeners.get(channel)?.delete(wrapper);
                                listener(...args);
                            };
                            if (!ipcListeners.has(channel)) ipcListeners.set(channel, new Set());
                            ipcListeners.get(channel).add(wrapper);
                        },
                        send: (channel, ...args) => {
                            if (channel === "APP_BADGE_SET" || channel === "DISCORD_APP_BADGE_SET") {
                                const raw = Number(args[0] ?? 0);
                                sendBadge(raw === -1 ? 1 : Math.max(0, raw));
                            }
                            emitIpc(channel, ...args);
                        },
                        invoke: async (_channel, ..._args) => undefined
                    }),
                    window: wrapSafe({
                        USE_OSX_NATIVE_TRAFFIC_LIGHTS: false,
                        setZoomFactor: (factor) => {
                            const f = Number(factor);
                            if (Number.isFinite(f) && f > 0) {
                                postNative(NATIVE_HANDLER, { type: "setZoomFactor", factor: f });
                            }
                        },
                        focus: () => {},
                        blur: () => {},
                        minimize: () => {},
                        maximize: () => {},
                        restore: () => {},
                        fullscreen: () => {},
                        close: () => {},
                        isMinimized: async () => false,
                        isMaximized: async () => true,
                        setProgressBar: () => {},
                        supportsPinToTaskbar: () => false,
                        flashFrame: () => {},
                        setAlwaysOnTop: () => {},
                        isAlwaysOnTop: async () => false,
                        showInactive: () => {},
                        setMinimumSize: () => {},
                        setBackgroundThrottling: () => {},
                        setFocusable: () => {},
                        setDevtoolsCallbacks: () => {},
                        webContents: wrapSafe({
                            setBackgroundThrottling: () => {}
                        })
                    }),
                    powerSaveBlocker: wrapSafe({
                        blockDisplaySleep: () => {
                            postNative(NATIVE_HANDLER, { type: "powerSaveBlocker", enabled: true });
                            return nextPowerBlockerId++;
                        },
                        unblockDisplaySleep: () => {
                            postNative(NATIVE_HANDLER, { type: "powerSaveBlocker", enabled: false });
                        },
                        cleanupDisplaySleep: () => {
                            postNative(NATIVE_HANDLER, { type: "powerSaveBlocker", enabled: false });
                        }
                    }),
                    powerMonitor: powerMonitorBridge,
                    remotePowerMonitor: powerMonitorBridge,
                    processUtils: wrapSafe({
                        purgeMemory: () => {},
                        flushCookies: async () => {},
                        flushDNSCache: () => {},
                        flushStorageData: async () => {},
                        setCrashInformation: () => {},
                        getCurrentCPUUsagePercent: () => 0,
                        getCurrentMemoryUsageKB: () => 256000,
                        getSystemInfo: async () => ({ electronGPUInfo: { gpuDevice: [] } }),
                        getMainArgvSync: () => [],
                        getLastCrash: async () => null,
                        getCPUCoreCount: () => 6,
                        getDiscordMemoryUsage: async () => ({}),
                        getProcessUptime: () => Math.floor((typeof performance !== "undefined" && performance.now ? performance.now() : 0) / 1000)
                    }),
                    crashReporter: wrapSafe({
                        updateCrashReporter: () => {},
                        triggerJSException: () => {},
                        getMetadata: () => ({})
                    }),
                    gpuSettings: wrapSafe({
                        getEnableHardwareAcceleration: () => true,
                        setEnableHardwareAcceleration: () => {},
                        setChromiumSwitches: () => {}
                    }),
                    userDataCache: wrapSafe({
                        getCached: async () => null,
                        cacheUserData: () => {},
                        deleteCache: () => {}
                    }),
                    thumbar: wrapSafe({
                        setThumbarButtons: () => {}
                    }),
                    hardware: wrapSafe({
                        getDisplayCount: async () => 1,
                        getDeviceInfo: async () => ({ computerName: "Discord-PC", model: "PC", type: "desktop" })
                    }),
                    http: {
                        makeChunkedRequest: null
                    },
                    spellCheck: wrapSafe({
                        on: () => {},
                        setLocale: async () => true,
                        setLearnedWords: (words) => {
                            try {
                                const list = typeof words === "string"
                                    ? [words]
                                    : (words && typeof words[Symbol.iterator] === "function" ? Array.from(words) : []);
                                for (const item of list) {
                                    const word = String(item || "").trim();
                                    if (!word || learnedWordsSent.has(word)) continue;
                                    learnedWordsSent.add(word);
                                    postNative(NATIVE_HANDLER, { type: "spellcheckLearn", word });
                                }
                            } catch (_) {}
                        },
                        replaceMisspelling: () => {},
                        getAvailableDictionaries: () => Array.from(navigator.languages || ["en-US"])
                    }),
                    accessibility: wrapSafe({
                        isAccessibilitySupportEnabled: () => false
                    }),
                    clips: wrapSafe({
                        loadClipsDirectory: async () => [],
                        deleteClip: async () => {},
                        loadClip: async () => null,
                        toggleRecording: () => {
                            postNative(NATIVE_HANDLER, { type: "clipToggle" });
                        }
                    })
                };

                // 10. Equibop / Vesktop Native Runtime Bridge (Open-Source Desktop Client Port)
                if (!window.VesktopNative) {
                    const vesktopBridge = wrapSafe({
                        app: wrapSafe({
                            relaunch: () => postNative(NATIVE_HANDLER, { type: "relaunch" }),
                            getVersion: () => "9.0.0",
                            getGitHash: () => "equibop-ios-v9",
                            isDevBuild: () => false,
                            setBadgeCount: (count) => sendBadge(Number(count || 0)),
                            supportsWindowsTransparency: () => false,
                            getEnableHardwareAcceleration: () => true,
                            isOutdated: async () => false,
                            getPlatformSpoofInfo: () => ({
                                spoofed: true,
                                platform: "win32",
                                arch: "x64"
                            })
                        }),
                        clipboard: wrapSafe({
                            copyImage: async (buffer, filename) => {
                                const b64 = bytesToBase64(buffer);
                                if (b64) {
                                    postNative(NATIVE_HANDLER, { type: "clipboardCopyImage", base64: b64, filename: String(filename || "image.png") });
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
                            engine: "WebRTC.xcframework M159 + Rust Krisp DSP"
                        }),
                        arrpc: wrapSafe({
                            enabled: true,
                            endpoint: "ws://127.0.0.1:6463"
                        }),
                        nativeFetch: window.__landerNativeFetch
                    });
                    window.VesktopNative = vesktopBridge;
                    window.EquibopNative = vesktopBridge;
                }
            }
        })();
        """##
    }

    static func desktopUXScript() -> String {
        let nativeHandler = nativeBridgeHandlerName

        return ##"""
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

            const NATIVE_HANDLER = "\##(nativeHandler)";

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
                    "html, body {",
                    "  width: 100% !important;",
                    "  height: 100% !important;",
                    "  margin: 0 !important;",
                    "  overflow: hidden !important;",
                    "  background-color: #1e1f22 !important;",
                    "  overscroll-behavior: none !important;",
                    "  -webkit-tap-highlight-color: transparent !important;",
                    "}",
                    "#app-mount {",
                    "  width: 100% !important;",
                    "  height: 100% !important;",
                    "  box-sizing: border-box !important;",
                    "  padding-top: var(--ios-safe-top, 0px) !important;",
                    "  padding-bottom: var(--ios-safe-bottom, 0px) !important;",
                    "  padding-left: var(--ios-safe-left, 0px) !important;",
                    "  padding-right: var(--ios-safe-right, 0px) !important;",
                    "  background-color: #1e1f22 !important;",
                    "}",
                    "#app-download-button,",
                    "[data-list-item-id='guildsnav___app-download-button'] {",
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
                    "}"
                ].join("\n");
                (document.head || document.documentElement).appendChild(style);
            }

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

            // 5. Auto-hide false-positive "Corrupt installation" banner (appears on Desktop when WebRTC replaces Windows C++ discord_voice.node)
            function hideCorruptInstallBanner() {
                try {
                    const notices = document.querySelectorAll("[class*='notice_'], [class*='Notice_'], [role='alert']");
                    for (const el of notices) {
                        if (el.dataset && el.dataset.landerHiddenCorrupt === "1") continue;
                        const txt = (el.textContent || "").toLowerCase();
                        const hasCorruptLink = Boolean(
                            el.querySelector("a[href*='360045138571'], a[href*='corrupt'], a[href*='reinstall']")
                        );
                        const isCorruptText =
                            txt.includes("corrupt") ||
                            txt.includes("corrupta") ||
                            txt.includes("dañada") ||
                            (txt.includes("instalación") && txt.includes("arreglar")) ||
                            (txt.includes("installation") && txt.includes("fix"));
                        if (hasCorruptLink || isCorruptText) {
                            el.style.setProperty("display", "none", "important");
                            if (el.dataset) el.dataset.landerHiddenCorrupt = "1";
                        }
                    }
                } catch (_) {}
            }

            function bootUX() {
                ensureDesktopPlatformClass();
                installDesktopCSS();
                attachAppReadyDetector();
                hideCorruptInstallBanner();

                if (document.documentElement) {
                    new MutationObserver(ensureDesktopPlatformClass).observe(document.documentElement, {
                        attributes: true,
                        attributeFilter: ["class"]
                    });
                }

                const mountTarget = document.getElementById("app-mount") || document.body || document.documentElement;
                if (mountTarget && typeof MutationObserver !== "undefined") {
                    let bannerTimer = null;
                    new MutationObserver(() => {
                        if (bannerTimer !== null) return;
                        bannerTimer = setTimeout(() => {
                            bannerTimer = null;
                            hideCorruptInstallBanner();
                        }, 120);
                    }).observe(mountTarget, { childList: true, subtree: true });
                }
            }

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

    static func applyZoomCSSJS(cssZoom: Double, allowScroll: Bool) -> String {
        let posix = Locale(identifier: "en_US_POSIX")
        let z = String(format: "%.4f", locale: posix, min(max(cssZoom, 0.04), 1.0))
        let scrollMode = allowScroll ? "auto" : "hidden"
        let useCssZoom = cssZoom < 0.999 ? "true" : "false"

        return """
        (() => {
            "use strict";
            const root = document.documentElement;
            const body = document.body;
            if (!root) return;
            if (\(useCssZoom)) {
                root.style.zoom = "\(z)";
            } else {
                root.style.zoom = "";
            }
            root.style.setProperty("overflow", "\(scrollMode)", "important");
            if (body) {
                body.style.setProperty("overflow", "\(scrollMode)", "important");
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
