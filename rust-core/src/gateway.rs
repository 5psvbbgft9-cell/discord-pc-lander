use base64::engine::general_purpose::STANDARD as BASE64;
use base64::Engine;
use flate2::read::ZlibDecoder;
use serde::Serialize;
use serde_json::{Map, Value};
use sha2::{Digest, Sha256};
use std::io::Read;
use std::sync::atomic::{AtomicU64, Ordering};

static GATEWAY_EVENTS_PARSED: AtomicU64 = AtomicU64::new(0);

pub fn events_parsed() -> u64 {
    GATEWAY_EVENTS_PARSED.load(Ordering::Relaxed)
}

const MAX_DECOMPRESSED_BYTES: usize = 8 * 1024 * 1024;

pub fn decompress_zlib(data: &[u8]) -> Result<String, String> {
    if data.is_empty() {
        return Err("empty zlib payload".to_string());
    }
    let decoder = ZlibDecoder::new(data);
    let mut limited = decoder.take((MAX_DECOMPRESSED_BYTES + 1) as u64);
    let mut bytes = Vec::with_capacity(data.len().min(65536));
    limited
        .read_to_end(&mut bytes)
        .map_err(|e| format!("zlib error: {}", e))?;
    if bytes.len() > MAX_DECOMPRESSED_BYTES {
        return Err("zlib payload exceeded 8MB safety limit".to_string());
    }
    String::from_utf8(bytes).map_err(|e| format!("utf8 error: {}", e))
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct GatewaySummary {
    pub ok: bool,
    pub op: i64,
    pub event_name: Option<String>,
    pub seq: Option<i64>,
    pub heartbeat_interval: Option<u64>,
    pub session_id: Option<String>,
    pub user_id: Option<String>,
    pub username: Option<String>,
    pub guild_count: usize,
    pub channel_id: Option<String>,
    pub message_id: Option<String>,
    pub author_name: Option<String>,
    pub content: Option<String>,
}

pub fn parse_gateway_event(raw_json: &str) -> GatewaySummary {
    GATEWAY_EVENTS_PARSED.fetch_add(1, Ordering::Relaxed);

    let parsed: Value = match serde_json::from_str(raw_json) {
        Ok(v) => v,
        Err(_) => {
            return GatewaySummary {
                ok: false,
                op: -1,
                event_name: None,
                seq: None,
                heartbeat_interval: None,
                session_id: None,
                user_id: None,
                username: None,
                guild_count: 0,
                channel_id: None,
                message_id: None,
                author_name: None,
                content: None,
            }
        }
    };

    let op = parsed.get("op").and_then(|v| v.as_i64()).unwrap_or(-1);
    let event_name = parsed.get("t").and_then(|v| v.as_str()).map(|s| s.to_string());
    let seq = parsed.get("s").and_then(|v| v.as_i64());
    let d = parsed.get("d");

    let heartbeat_interval = d
        .and_then(|x| x.get("heartbeat_interval"))
        .and_then(|v| v.as_u64());
    let session_id = d
        .and_then(|x| x.get("session_id"))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let user_id = d
        .and_then(|x| x.get("user"))
        .and_then(|u| u.get("id"))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let username = d
        .and_then(|x| x.get("user"))
        .and_then(|u| u.get("global_name").or_else(|| u.get("username")))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let guild_count = d
        .and_then(|x| x.get("guilds"))
        .and_then(|g| g.as_array())
        .map(|a| a.len())
        .unwrap_or(0);

    let channel_id = d
        .and_then(|x| x.get("channel_id"))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let message_id = d
        .and_then(|x| x.get("id"))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let author_name = d
        .and_then(|x| x.get("author"))
        .and_then(|a| a.get("global_name").or_else(|| a.get("username")))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());
    let content = d
        .and_then(|x| x.get("content"))
        .and_then(|v| v.as_str())
        .map(|s| s.to_string());

    GatewaySummary {
        ok: true,
        op,
        event_name,
        seq,
        heartbeat_interval,
        session_id,
        user_id,
        username,
        guild_count,
        channel_id,
        message_id,
        author_name,
        content,
    }
}

pub fn upgrade_super_properties(b64_input: &str, channel: &str) -> String {
    let raw_bytes = match BASE64.decode(b64_input.trim()) {
        Ok(b) => b,
        Err(_) => return b64_input.to_string(),
    };
    let mut obj: Map<String, Value> = match serde_json::from_slice(&raw_bytes) {
        Ok(Value::Object(m)) => m,
        _ => return b64_input.to_string(),
    };

    let safe_channel = match channel.to_lowercase().as_str() {
        "canary" => "canary",
        "ptb" => "ptb",
        _ => "stable",
    };

    obj.insert("os".into(), Value::String("Windows".into()));
    obj.insert("browser".into(), Value::String("Discord Client".into()));
    obj.insert("device".into(), Value::String(String::new()));
    obj.insert("os_version".into(), Value::String("10.0.22631".into()));
    obj.insert("os_arch".into(), Value::String("x64".into()));
    obj.insert("app_arch".into(), Value::String("x64".into()));
    obj.insert("release_channel".into(), Value::String(safe_channel.into()));
    obj.insert("client_version".into(), Value::String("1.0.9256".into()));
    obj.insert("browser_version".into(), Value::String("37.6.1".into()));

    match serde_json::to_vec(&Value::Object(obj)) {
        Ok(encoded) => BASE64.encode(encoded),
        Err(_) => b64_input.to_string(),
    }
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct EquicordVerification {
    pub valid: bool,
    pub js_bytes: usize,
    pub css_bytes: usize,
    pub sha256_short: String,
    pub commit_hint: String,
}

pub fn verify_equicord_bundle(js_data: &[u8], css_data: &[u8]) -> EquicordVerification {
    let mut hasher = Sha256::new();
    hasher.update(js_data);
    hasher.update(css_data);
    let digest = hasher.finalize();
    let sha256_short = digest
        .iter()
        .take(6)
        .map(|b| format!("{:02x}", b))
        .collect::<String>();

    let header_len = js_data.len().min(512);
    let header_str = String::from_utf8_lossy(&js_data[..header_len]);
    let has_signature = header_str.contains("Equicord") || header_str.contains("Vencord");
    let valid = js_data.len() > 100_000 && has_signature;

    let mut commit_hint = "oficial".to_string();
    if let Some(idx) = header_str.find("// Equicord ") {
        let rest = &header_str[idx + 12..];
        let hex: String = rest
            .chars()
            .take_while(|c| c.is_ascii_hexdigit())
            .take(10)
            .collect();
        if !hex.is_empty() {
            commit_hint = hex;
        }
    }

    EquicordVerification {
        valid,
        js_bytes: js_data.len(),
        css_bytes: css_data.len(),
        sha256_short,
        commit_hint,
    }
}
