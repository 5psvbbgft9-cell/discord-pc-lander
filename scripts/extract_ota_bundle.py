#!/usr/bin/env python3
"""
Extracts OTA Pro v2 JS modules (`identity_bootstrap.js`, `desktop_ux.js`,
`clean_multi_bootstrap.js`, `stealth_meter.js`) directly from the Swift sources,
normalizes Swift boot fallbacks to pure `window.__landerBootConfig` reads,
syntax-checks EVERY module with `node --check`, and emits a SHA-256 verified
Schema 2 `manifest.json` ready to push to `discord-pc-lander-ota`.
"""
import argparse, datetime, hashlib, json, re, subprocess, sys
from pathlib import Path

def extract_block(text: str, marker: str, open_delim: str, close_delim: str) -> str:
    idx = text.find(marker)
    if idx < 0:
        raise RuntimeError(f"Marker not found: {marker}")
    start = text.find(open_delim, idx)
    if start < 0:
        raise RuntimeError(f"Open delimiter {open_delim} not found after {marker}")
    start += len(open_delim)
    if text[start] == "\n":
        start += 1
    end = text.find(close_delim, start)
    if end < 0:
        raise RuntimeError(f"Close delimiter {close_delim} not found after {marker}")
    return text[start:end].rstrip() + "\n"

def normalize_identity_js(js: str) -> str:
    # Replace Swift fallback interpolations with pure runtime bootConfig defaults
    repls = {
        r': "\##(safeChannel)";': ': "stable";',
        r': "\##(versionLiteral)";': ': "1.0.9256";',
        r': \##(nativeFlag);': ': true;',
        r': "\##(nativeHandler)";': ': "discordNative";',
        r': "\##(audioHandler)";': ': "audioState";',
        r': "\##(fetchHandler)";': ': "nativeFetch";',
        r': \##(safeModuleVersions);': ': {};',
        r': \##(safePersistedSettings);': ': {};',
        r': \##(safeInitialRPC);': ': null;',
        r': \##(safeVoiceX10));': ': {});',
    }
    for old, new in repls.items():
        if old not in js:
            raise RuntimeError(f"Expected interpolation fallback not found in identity JS: {old}")
        js = js.replace(old, new)
    if r"\##(" in js:
        raise RuntimeError("Unresolved Swift interpolation left in identity_bootstrap.js!")
    return js

def normalize_ux_js(js: str) -> str:
    old = r': "\##(nativeHandler)";'
    if old not in js:
        raise RuntimeError("Expected interpolation fallback not found in desktop_ux.js")
    js = js.replace(old, ': "discordNative";')
    if r"\##(" in js:
        raise RuntimeError("Unresolved Swift interpolation left in desktop_ux.js!")
    return js

def check_node_syntax(path: Path):
    res = subprocess.run(["node", "--check", str(path)], capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"JS syntax error in {path.name}:\n{res.stderr}")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repo", default=".", help="Path to discord-pc-lander root")
    ap.add_argument("--out", required=True, help="Output directory for OTA files + manifest.json")
    ap.add_argument("--ota-version", required=True, help="OTA semver, e.g. 12.34.1")
    ap.add_argument("--min-native", default="12.34.0")
    ap.add_argument("--latest-native", default="12.34.0")
    ap.add_argument("--changelog", default="OTA Pro v2 hot-update")
    ap.add_argument("--base-raw-url", default="https://raw.githubusercontent.com/5psvbbgft9-cell/discord-pc-lander-ota/main")
    ap.add_argument("--modules", default="identity,ux,clean_multi,stealth_meter", help="Comma-separated modules to include")
    args = ap.parse_args()

    repo = Path(args.repo)
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    wanted = {m.strip() for m in args.modules.split(",") if m.strip()}

    dis_txt = (repo / "DiscordPC/Engine/DesktopIdentityScripts.swift").read_text(encoding="utf-8")
    dc2_txt = (repo / "DiscordPC/Engine/CleanMultiWebView.swift").read_text(encoding="utf-8")
    sh_txt = (repo / "DiscordPC/UI/StealthHookWebView.swift").read_text(encoding="utf-8")

    files_map = {}

    def emit(key: str, fname: str, content: str, min_bytes: int):
        p = out / fname
        p.write_text(content, encoding="utf-8")
        if fname.endswith(".js"):
            check_node_syntax(p)
        data = p.read_bytes()
        sha = hashlib.sha256(data).hexdigest()
        files_map[key] = {
            "url": f"{args.base_raw_url}/{fname}",
            "sha256": sha,
            "minBytes": min_bytes,
            "optional": False
        }
        print(f"OK: {fname} ({len(data)} bytes, sha256={sha[:12]})")

    if "identity" in wanted:
        raw = extract_block(dis_txt, 'return bootConfigHeader +', '##"""', '"""##')
        emit("identityJs", "identity_bootstrap.js", normalize_identity_js(raw), 5000)

    if "ux" in wanted:
        raw = extract_block(dis_txt, 'return uxBootHeader +', '##"""', '"""##')
        emit("uxJs", "desktop_ux.js", normalize_ux_js(raw), 1000)

    if "clean_multi" in wanted:
        raw = extract_block(dc2_txt, "private static func cleanMultiBootstrapScript()", '##"""', '"""##')
        emit("cleanMultiJs", "clean_multi_bootstrap.js", raw, 500)

    if "stealth_meter" in wanted:
        raw = extract_block(sh_txt, "private static func realMeterInstallerJS()", '#"""', '"""#')
        emit("stealthMeterJs", "stealth_meter.js", raw, 500)

    manifest = {
        "schema": 2,
        "otaVersion": args.ota_version,
        "minNativeVersion": args.min_native,
        "latestNativeVersion": args.latest_native,
        "ipaDownloadUrl": "https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/download/latest/DiscordPC-Lander.ipa",
        "ipaSourceUrl": "https://github.com/5psvbbgft9-cell/discord-pc-lander/releases/download/latest/source.json",
        "changelog": args.changelog,
        "updatedAt": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "files": files_map
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: manifest.json (schema 2, otaVersion={args.ota_version})")

if __name__ == "__main__":
    main()
