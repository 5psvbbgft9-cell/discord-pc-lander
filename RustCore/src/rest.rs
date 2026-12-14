use std::time::Duration;

use once_cell::sync::Lazy;
use reqwest::header::{
    HeaderMap, HeaderValue, ACCEPT, ACCEPT_LANGUAGE, AUTHORIZATION, CONTENT_TYPE, ORIGIN, REFERER,
    USER_AGENT as HDR_USER_AGENT,
};
use serde_json::{json, Value};

use crate::config::{
    encode_query_component, encode_reaction_emoji, super_properties_base64, DISCORD_API_BASE,
    DISCORD_LOCALE, DISCORD_TIMEZONE, USER_AGENT,
};
use crate::events::{emit_error, emit_event, OutboundEvent};
use crate::models::{parse_channels_array, parse_message, LoginResultDto, MessageDto};
use crate::state::ENGINE_STATE;

static ASYNC_HTTP: Lazy<reqwest::Client> = Lazy::new(|| {
    reqwest::Client::builder()
        .timeout(Duration::from_secs(20))
        .gzip(true)
        .build()
        .expect("Failed to initialize async reqwest client")
});

static BLOCKING_HTTP: Lazy<reqwest::blocking::Client> = Lazy::new(|| {
    reqwest::blocking::Client::builder()
        .timeout(Duration::from_secs(20))
        .gzip(true)
        .build()
        .expect("Failed to initialize blocking reqwest client")
});

fn build_discord_headers(token: Option<&str>, release_channel: &str) -> HeaderMap {
    let mut headers = HeaderMap::new();
    headers.insert(HDR_USER_AGENT, HeaderValue::from_static(USER_AGENT));
    headers.insert(ACCEPT, HeaderValue::from_static("*/*"));
    headers.insert(
        ACCEPT_LANGUAGE,
        HeaderValue::from_static("es-ES,es;q=0.9,en-US;q=0.8,en;q=0.7"),
    );
    headers.insert(ORIGIN, HeaderValue::from_static("https://discord.com"));
    headers.insert(
        REFERER,
        HeaderValue::from_static("https://discord.com/channels/@me"),
    );
    headers.insert("x-discord-locale", HeaderValue::from_static(DISCORD_LOCALE));
    headers.insert(
        "x-discord-timezone",
        HeaderValue::from_static(DISCORD_TIMEZONE),
    );

    let super_props = super_properties_base64(release_channel);
    if let Ok(val) = HeaderValue::from_str(&super_props) {
        headers.insert("x-super-properties", val);
    }

    if let Some(tok) = token {
        if let Ok(val) = HeaderValue::from_str(tok) {
            headers.insert(AUTHORIZATION, val);
        }
    }

    headers
}

fn extract_discord_error(body: &Value, fallback: &str) -> String {
    if let Some(errors) = body.get("errors") {
        if let Some(msg) = find_first_error_message(errors) {
            return msg;
        }
    }
    if let Some(msg) = body.get("message").and_then(|m| m.as_str()) {
        if !msg.trim().is_empty() {
            return msg.to_string();
        }
    }
    fallback.to_string()
}

fn find_first_error_message(val: &Value) -> Option<String> {
    match val {
        Value::Object(map) => {
            if let Some(errs) = map.get("_errors").and_then(|e| e.as_array()) {
                for item in errs {
                    if let Some(msg) = item.get("message").and_then(|m| m.as_str()) {
                        return Some(msg.to_string());
                    }
                }
            }
            for v in map.values() {
                if let Some(found) = find_first_error_message(v) {
                    return Some(found);
                }
            }
            None
        }
        Value::Array(arr) => arr.iter().find_map(find_first_error_message),
        _ => None,
    }
}

pub fn parse_login_response_body(status_code: u16, body: &Value) -> LoginResultDto {
    if let Some(token) = body
        .get("token")
        .and_then(|t| t.as_str())
        .filter(|s| !s.is_empty())
    {
        return LoginResultDto {
            ok: true,
            token: Some(token.to_string()),
            mfa_required: false,
            ticket: None,
            captcha_required: false,
            error: None,
        };
    }

    let mfa = body.get("mfa").and_then(|v| v.as_bool()).unwrap_or(false);
    let ticket = body
        .get("ticket")
        .and_then(|v| v.as_str())
        .map(str::to_string);
    if mfa && ticket.is_some() {
        return LoginResultDto {
            ok: false,
            token: None,
            mfa_required: true,
            ticket,
            captcha_required: false,
            error: None,
        };
    }

    if body.get("captcha_key").is_some() || body.get("captcha_sitekey").is_some() {
        return LoginResultDto {
            ok: false,
            token: None,
            mfa_required: false,
            ticket: None,
            captcha_required: true,
            error: Some(
                "Discord requested captcha verification. Use Token Login or try again.".to_string(),
            ),
        };
    }

    let fallback = format!("Discord authentication failed (HTTP {})", status_code);
    LoginResultDto {
        ok: false,
        token: None,
        mfa_required: false,
        ticket: None,
        captcha_required: false,
        error: Some(extract_discord_error(body, &fallback)),
    }
}

pub fn login_credentials_sync(login: &str, password: &str) -> LoginResultDto {
    if login.trim().is_empty() || password.is_empty() {
        return LoginResultDto {
            ok: false,
            token: None,
            mfa_required: false,
            ticket: None,
            captcha_required: false,
            error: Some("Email/phone and password are required.".to_string()),
        };
    }

    let (_, channel) = ENGINE_STATE.get_token_and_channel();
    let mut headers = build_discord_headers(None, &channel);
    headers.insert(CONTENT_TYPE, HeaderValue::from_static("application/json"));

    let url = format!("{}/auth/login", DISCORD_API_BASE);
    let payload = json!({
        "login": login.trim(),
        "password": password,
        "undelete": false,
        "login_source": Value::Null,
        "gift_code_sku_id": Value::Null,
    });

    match BLOCKING_HTTP
        .post(&url)
        .headers(headers)
        .json(&payload)
        .send()
    {
        Ok(resp) => {
            let status = resp.status().as_u16();
            match resp.json::<Value>() {
                Ok(body) => parse_login_response_body(status, &body),
                Err(err) => LoginResultDto {
                    ok: false,
                    token: None,
                    mfa_required: false,
                    ticket: None,
                    captcha_required: false,
                    error: Some(format!(
                        "Invalid response from Discord (HTTP {}): {}",
                        status, err
                    )),
                },
            }
        }
        Err(err) => LoginResultDto {
            ok: false,
            token: None,
            mfa_required: false,
            ticket: None,
            captcha_required: false,
            error: Some(format!("Network error during login: {}", err)),
        },
    }
}

pub fn submit_mfa_totp_sync(ticket: &str, code: &str) -> LoginResultDto {
    if ticket.trim().is_empty() || code.trim().is_empty() {
        return LoginResultDto {
            ok: false,
            token: None,
            mfa_required: false,
            ticket: None,
            captcha_required: false,
            error: Some("MFA ticket and 6-digit code are required.".to_string()),
        };
    }

    let (_, channel) = ENGINE_STATE.get_token_and_channel();
    let mut headers = build_discord_headers(None, &channel);
    headers.insert(CONTENT_TYPE, HeaderValue::from_static("application/json"));

    let url = format!("{}/auth/mfa/totp", DISCORD_API_BASE);
    let payload = json!({
        "code": code.trim(),
        "ticket": ticket.trim(),
        "login_source": Value::Null,
        "gift_code_sku_id": Value::Null,
    });

    match BLOCKING_HTTP
        .post(&url)
        .headers(headers)
        .json(&payload)
        .send()
    {
        Ok(resp) => {
            let status = resp.status().as_u16();
            match resp.json::<Value>() {
                Ok(body) => {
                    let mut parsed = parse_login_response_body(status, &body);
                    // Per contract #51: MFA submission returns mfa_required: false, ticket: null, captcha_required: false
                    parsed.mfa_required = false;
                    parsed.ticket = None;
                    parsed.captcha_required = false;
                    parsed
                }
                Err(err) => LoginResultDto {
                    ok: false,
                    token: None,
                    mfa_required: false,
                    ticket: None,
                    captcha_required: false,
                    error: Some(format!("Invalid MFA response (HTTP {}): {}", status, err)),
                },
            }
        }
        Err(err) => LoginResultDto {
            ok: false,
            token: None,
            mfa_required: false,
            ticket: None,
            captcha_required: false,
            error: Some(format!("Network error during MFA verification: {}", err)),
        },
    }
}

pub async fn request_guild_channels(guild_id: String) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        emit_error("Not authenticated: cannot fetch guild channels");
        return;
    };

    let url = format!(
        "{}/guilds/{}/channels",
        DISCORD_API_BASE,
        encode_query_component(&guild_id)
    );
    let headers = build_discord_headers(Some(&token), &release_channel);

    match ASYNC_HTTP.get(&url).headers(headers).send().await {
        Ok(resp) => {
            let status = resp.status();
            if !status.is_success() {
                let detail = resp.text().await.unwrap_or_default();
                emit_error(format!(
                    "Failed to fetch channels for guild {} (HTTP {}): {}",
                    guild_id,
                    status.as_u16(),
                    detail
                ));
                return;
            }
            match resp.json::<Value>().await {
                Ok(val) => {
                    let channels = parse_channels_array(&val, Some(&guild_id));
                    if let Ok(mut map) = ENGINE_STATE.channels_by_guild.write() {
                        map.insert(guild_id.clone(), channels.clone());
                    }
                    emit_event(&OutboundEvent::GuildChannels { guild_id, channels });
                }
                Err(err) => emit_error(format!("Failed to parse guild channels JSON: {}", err)),
            }
        }
        Err(err) => emit_error(format!("Network error fetching guild channels: {}", err)),
    }
}

pub async fn load_messages(channel_id: String, before_message_id: Option<String>) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        emit_error("Not authenticated: cannot load messages");
        return;
    };

    let prepend = before_message_id
        .as_deref()
        .map(|s| !s.trim().is_empty())
        .unwrap_or(false);

    let url = if let Some(before) = before_message_id
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        format!(
            "{}/channels/{}/messages?limit=50&before={}",
            DISCORD_API_BASE,
            encode_query_component(&channel_id),
            encode_query_component(before)
        )
    } else {
        format!(
            "{}/channels/{}/messages?limit=50",
            DISCORD_API_BASE,
            encode_query_component(&channel_id)
        )
    };

    let headers = build_discord_headers(Some(&token), &release_channel);
    match ASYNC_HTTP.get(&url).headers(headers).send().await {
        Ok(resp) => {
            let status = resp.status();
            if !status.is_success() {
                let body = resp.json::<Value>().await.unwrap_or(Value::Null);
                let msg = extract_discord_error(
                    &body,
                    &format!("HTTP {} loading messages", status.as_u16()),
                );
                emit_error(msg);
                return;
            }
            match resp.json::<Value>().await {
                Ok(val) => {
                    // Discord returns newest-to-oldest; contract #50 requires oldest-to-newest.
                    let mut messages: Vec<MessageDto> = val
                        .as_array()
                        .map(|arr| arr.iter().filter_map(parse_message).collect())
                        .unwrap_or_default();
                    messages.reverse();
                    emit_event(&OutboundEvent::MessagesLoaded {
                        channel_id,
                        prepend,
                        messages,
                    });
                }
                Err(err) => emit_error(format!("Failed to parse messages JSON: {}", err)),
            }
        }
        Err(err) => emit_error(format!("Network error loading messages: {}", err)),
    }
}

pub async fn send_message(channel_id: String, content: String, reply_to_id: Option<String>) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        emit_error("Not authenticated: cannot send message");
        return;
    };

    let url = format!(
        "{}/channels/{}/messages",
        DISCORD_API_BASE,
        encode_query_component(&channel_id)
    );
    let mut headers = build_discord_headers(Some(&token), &release_channel);
    headers.insert(CONTENT_TYPE, HeaderValue::from_static("application/json"));

    let mut payload = json!({
        "content": content,
        "tts": false,
        "flags": 0,
    });

    if let Some(reply_id) = reply_to_id
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
    {
        payload["message_reference"] = json!({
            "channel_id": channel_id,
            "message_id": reply_id,
        });
    }

    match ASYNC_HTTP
        .post(&url)
        .headers(headers)
        .json(&payload)
        .send()
        .await
    {
        Ok(resp) => {
            let status = resp.status();
            if !status.is_success() {
                let body = resp.json::<Value>().await.unwrap_or(Value::Null);
                let msg = extract_discord_error(
                    &body,
                    &format!("Failed to send message (HTTP {})", status.as_u16()),
                );
                emit_error(msg);
            }
        }
        Err(err) => emit_error(format!("Network error sending message: {}", err)),
    }
}

pub async fn trigger_typing(channel_id: String) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        return;
    };

    let url = format!(
        "{}/channels/{}/typing",
        DISCORD_API_BASE,
        encode_query_component(&channel_id)
    );
    let headers = build_discord_headers(Some(&token), &release_channel);
    let _ = ASYNC_HTTP.post(&url).headers(headers).send().await;
}

pub async fn add_reaction(channel_id: String, message_id: String, emoji: String) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        emit_error("Not authenticated: cannot add reaction");
        return;
    };

    let encoded_emoji = encode_reaction_emoji(&emoji);
    let url = format!(
        "{}/channels/{}/messages/{}/reactions/{}/@me",
        DISCORD_API_BASE,
        encode_query_component(&channel_id),
        encode_query_component(&message_id),
        encoded_emoji
    );
    let headers = build_discord_headers(Some(&token), &release_channel);

    match ASYNC_HTTP.put(&url).headers(headers).send().await {
        Ok(resp) => {
            if !resp.status().is_success() {
                let status = resp.status().as_u16();
                let body = resp.json::<Value>().await.unwrap_or(Value::Null);
                let msg = extract_discord_error(
                    &body,
                    &format!("Failed to add reaction (HTTP {})", status),
                );
                emit_error(msg);
            }
        }
        Err(err) => emit_error(format!("Network error adding reaction: {}", err)),
    }
}

pub async fn delete_message(channel_id: String, message_id: String) {
    let (Some(token), release_channel) = ENGINE_STATE.get_token_and_channel() else {
        emit_error("Not authenticated: cannot delete message");
        return;
    };

    let url = format!(
        "{}/channels/{}/messages/{}",
        DISCORD_API_BASE,
        encode_query_component(&channel_id),
        encode_query_component(&message_id)
    );
    let headers = build_discord_headers(Some(&token), &release_channel);

    match ASYNC_HTTP.delete(&url).headers(headers).send().await {
        Ok(resp) => {
            if !resp.status().is_success() {
                let status = resp.status().as_u16();
                let body = resp.json::<Value>().await.unwrap_or(Value::Null);
                let msg = extract_discord_error(
                    &body,
                    &format!("Failed to delete message (HTTP {})", status),
                );
                emit_error(msg);
            }
        }
        Err(err) => emit_error(format!("Network error deleting message: {}", err)),
    }
}
