use base64::engine::general_purpose::STANDARD as BASE64_STANDARD;
use base64::Engine;
use serde::{Deserialize, Serialize};

pub const DISCORD_API_BASE: &str = "https://discord.com/api/v9";
pub const DISCORD_GATEWAY_URL: &str =
    "wss://gateway.discord.gg/?v=9&encoding=json&compress=zlib-stream";
pub const DISCORD_CDN_BASE: &str = "https://cdn.discordapp.com";

pub const USER_AGENT: &str = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) discord/1.0.9256 Chrome/138.0.7204.243 Electron/37.6.1 Safari/537.36";
pub const CLIENT_VERSION: &str = "1.0.9256";
pub const OS_VERSION: &str = "10.0.22631";
pub const BROWSER_VERSION: &str = "37.6.1";
pub const CLIENT_BUILD_NUMBER: u64 = 694427;
pub const NATIVE_BUILD_NUMBER: u64 = 54821;
pub const DISCORD_LOCALE: &str = "es-ES";
pub const DISCORD_TIMEZONE: &str = "America/Caracas";

pub const ENGINE_VERSION: &str = "8.0.0";

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SuperProperties {
    pub os: String,
    pub browser: String,
    pub release_channel: String,
    pub client_version: String,
    pub os_version: String,
    pub os_arch: String,
    pub app_arch: String,
    pub system_locale: String,
    pub browser_user_agent: String,
    pub browser_version: String,
    pub client_build_number: u64,
    pub native_build_number: u64,
    pub client_event_source: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct EngineInfo {
    pub engine: String,
    pub version: String,
    pub target: String,
    pub protocol: String,
    pub identity: String,
}

pub fn normalize_release_channel(channel: &str) -> String {
    match channel.trim().to_ascii_lowercase().as_str() {
        "ptb" => "ptb".to_string(),
        "canary" => "canary".to_string(),
        _ => "stable".to_string(),
    }
}

pub fn build_super_properties(release_channel: &str) -> SuperProperties {
    SuperProperties {
        os: "Windows".to_string(),
        browser: "Discord Client".to_string(),
        release_channel: normalize_release_channel(release_channel),
        client_version: CLIENT_VERSION.to_string(),
        os_version: OS_VERSION.to_string(),
        os_arch: "x64".to_string(),
        app_arch: "x64".to_string(),
        system_locale: DISCORD_LOCALE.to_string(),
        browser_user_agent: USER_AGENT.to_string(),
        browser_version: BROWSER_VERSION.to_string(),
        client_build_number: CLIENT_BUILD_NUMBER,
        native_build_number: NATIVE_BUILD_NUMBER,
        client_event_source: None,
    }
}

pub fn super_properties_base64(release_channel: &str) -> String {
    let props = build_super_properties(release_channel);
    let json = serde_json::to_string(&props).unwrap_or_else(|_| "{}".to_string());
    BASE64_STANDARD.encode(json.as_bytes())
}

pub fn build_engine_info() -> EngineInfo {
    EngineInfo {
        engine: "discord_pc_core (Rust)".to_string(),
        version: ENGINE_VERSION.to_string(),
        target: std::env::consts::ARCH.to_string(),
        protocol: "Discord Gateway v9 (zlib-stream) + REST v9".to_string(),
        identity: format!("Windows 11 · Discord Client {}", CLIENT_VERSION),
    }
}

/// Percent-encodes a Discord reaction emoji path segment (supports Unicode emoji and `name:id`).
pub fn encode_reaction_emoji(raw: &str) -> String {
    let trimmed = raw.trim();
    // Strip Discord custom emoji wrappers like `<:name:12345>` or `<a:name:12345>`
    let normalized = if trimmed.starts_with("<a:") && trimmed.ends_with('>') {
        &trimmed[3..trimmed.len() - 1]
    } else if trimmed.starts_with("<:") && trimmed.ends_with('>') {
        &trimmed[2..trimmed.len() - 1]
    } else {
        trimmed
    };

    let mut out = String::with_capacity(normalized.len() * 3);
    for byte in normalized.as_bytes() {
        let is_unreserved =
            byte.is_ascii_alphanumeric() || matches!(*byte, b'-' | b'_' | b'.' | b'~' | b':');
        if is_unreserved {
            out.push(*byte as char);
        } else {
            const HEX: &[u8; 16] = b"0123456789ABCDEF";
            out.push('%');
            out.push(HEX[(byte >> 4) as usize] as char);
            out.push(HEX[(byte & 0x0F) as usize] as char);
        }
    }
    out
}

/// Percent-encodes a query parameter value according to RFC 3986.
pub fn encode_query_component(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len() * 2);
    for byte in raw.as_bytes() {
        let is_unreserved =
            byte.is_ascii_alphanumeric() || matches!(*byte, b'-' | b'_' | b'.' | b'~');
        if is_unreserved {
            out.push(*byte as char);
        } else {
            const HEX: &[u8; 16] = b"0123456789ABCDEF";
            out.push('%');
            out.push(HEX[(byte >> 4) as usize] as char);
            out.push(HEX[(byte & 0x0F) as usize] as char);
        }
    }
    out
}
