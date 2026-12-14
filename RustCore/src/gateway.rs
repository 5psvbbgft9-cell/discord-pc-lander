use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use futures_util::{SinkExt, StreamExt};
use serde_json::{json, Value};
use tokio::sync::mpsc;
use tokio_tungstenite::tungstenite::client::IntoClientRequest;
use tokio_tungstenite::tungstenite::http::header::{ORIGIN, USER_AGENT as WS_USER_AGENT};
use tokio_tungstenite::tungstenite::http::HeaderValue;
use tokio_tungstenite::tungstenite::Message as WsMessage;

use crate::config::{build_super_properties, DISCORD_GATEWAY_URL, USER_AGENT};
use crate::events::{emit_error, emit_event, emit_gateway_state, OutboundEvent};
use crate::models::{
    apply_guild_member_list_update, extract_merged_presences, normalize_status, parse_channel,
    parse_message, parse_ready_payload,
};
use crate::state::{GatewayCommand, VoiceSessionTracker, ENGINE_STATE, RUNTIME};
use crate::zlib::ZlibStreamInflater;

const GATEWAY_CAPABILITIES: u64 = 16381;

struct SessionResumeState {
    session_id: Option<String>,
    resume_gateway_url: Option<String>,
    last_seq: Option<u64>,
    last_ping_ms: i64,
}

impl Default for SessionResumeState {
    fn default() -> Self {
        Self {
            session_id: None,
            resume_gateway_url: None,
            last_seq: None,
            last_ping_ms: 0,
        }
    }
}

enum LoopExit {
    Stop,
    Reconnect { reset_session: bool, delay_ms: u64 },
}

pub fn build_identify_payload(token: &str, release_channel: &str) -> Value {
    let props = build_super_properties(release_channel);
    json!({
        "op": 2,
        "d": {
            "token": token,
            "capabilities": GATEWAY_CAPABILITIES,
            "properties": props,
            "presence": {
                "status": "online",
                "since": 0,
                "activities": [],
                "afk": false
            },
            "compress": false,
            "client_state": {
                "guild_versions": {},
                "highest_last_message_id": "0",
                "read_state_version": 0,
                "user_guild_settings_version": -1,
                "user_settings_version": -1,
                "private_channels_version": "0",
                "api_code_version": 0
            }
        }
    })
}

pub fn build_resume_payload(token: &str, session_id: &str, seq: Option<u64>) -> Value {
    json!({
        "op": 6,
        "d": {
            "token": token,
            "session_id": session_id,
            "seq": seq
        }
    })
}

pub fn build_lazy_guild_subscribe_payload(guild_id: &str, channel_id: &str) -> Value {
    let mut channels = serde_json::Map::new();
    channels.insert(channel_id.to_string(), json!([[0, 99]]));
    json!({
        "op": 14,
        "d": {
            "guild_id": guild_id,
            "typing": true,
            "threads": true,
            "activities": true,
            "members": [],
            "channels": Value::Object(channels)
        }
    })
}

pub fn build_presence_update_payload(
    status: &str,
    activity_type: i32,
    app_name: &str,
    details: &str,
    state_text: &str,
) -> Value {
    let normalized_status = match status.trim().to_ascii_lowercase().as_str() {
        "idle" => "idle",
        "dnd" => "dnd",
        "invisible" | "offline" => "invisible",
        _ => "online",
    };

    let activities = if !app_name.trim().is_empty() {
        let mut act = serde_json::Map::new();
        act.insert("name".to_string(), json!(app_name.trim()));
        act.insert("type".to_string(), json!(activity_type.clamp(0, 5)));
        if !details.trim().is_empty() {
            act.insert("details".to_string(), json!(details.trim()));
        }
        if !state_text.trim().is_empty() {
            act.insert("state".to_string(), json!(state_text.trim()));
        }
        vec![Value::Object(act)]
    } else {
        Vec::new()
    };

    json!({
        "op": 3,
        "d": {
            "since": 0,
            "activities": activities,
            "status": normalized_status,
            "afk": false
        }
    })
}

pub fn build_voice_state_payload(
    guild_id: Option<&str>,
    channel_id: Option<&str>,
    self_mute: bool,
    self_deaf: bool,
) -> Value {
    json!({
        "op": 4,
        "d": {
            "guild_id": guild_id,
            "channel_id": channel_id,
            "self_mute": self_mute,
            "self_deaf": self_deaf,
            "self_video": false
        }
    })
}

fn pseudo_jitter_factor() -> f64 {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.subsec_nanos())
        .unwrap_or(500_000_000);
    let unit = (nanos % 1000) as f64 / 1000.0;
    0.15 + (unit * 0.70)
}

fn format_gateway_url(base: Option<&str>) -> String {
    match base {
        Some(url) if !url.trim().is_empty() => {
            let trimmed = url.trim().trim_end_matches('/');
            if trimmed.contains('?') {
                trimmed.to_string()
            } else {
                format!("{}/?v=9&encoding=json&compress=zlib-stream", trimmed)
            }
        }
        _ => DISCORD_GATEWAY_URL.to_string(),
    }
}

fn is_fatal_close_code(code: u16) -> bool {
    matches!(code, 4004 | 4010 | 4011 | 4012 | 4013 | 4014)
}

pub fn start_gateway(token: String, release_channel: String) {
    ENGINE_STATE.set_credentials(token.clone(), &release_channel);
    let generation = ENGINE_STATE.next_generation();

    let (tx, rx) = mpsc::unbounded_channel::<GatewayCommand>();
    ENGINE_STATE.set_gateway_tx(Some(tx));

    RUNTIME.spawn(async move {
        run_gateway_supervisor(generation, token, release_channel, rx).await;
    });
}

async fn run_gateway_supervisor(
    generation: u64,
    token: String,
    release_channel: String,
    mut cmd_rx: mpsc::UnboundedReceiver<GatewayCommand>,
) {
    let mut resume = SessionResumeState::default();
    let mut backoff_ms: u64 = 1000;

    loop {
        if ENGINE_STATE.current_generation() != generation {
            break;
        }

        let target_url = if resume.session_id.is_some() {
            format_gateway_url(resume.resume_gateway_url.as_deref())
        } else {
            DISCORD_GATEWAY_URL.to_string()
        };

        let state_label = if resume.session_id.is_some() {
            "reconnecting"
        } else {
            "connecting"
        };
        emit_gateway_state(
            state_label,
            format!("Connecting to Discord Gateway v9 ({})", release_channel),
            resume.last_ping_ms,
        );

        let exit = run_single_session(
            generation,
            &target_url,
            &token,
            &release_channel,
            &mut resume,
            &mut cmd_rx,
        )
        .await;

        if ENGINE_STATE.current_generation() != generation {
            break;
        }

        match exit {
            LoopExit::Stop => {
                break;
            }
            LoopExit::Reconnect {
                reset_session,
                delay_ms,
            } => {
                if reset_session {
                    resume.session_id = None;
                    resume.resume_gateway_url = None;
                    resume.last_seq = None;
                }
                let wait_ms = if delay_ms > 0 { delay_ms } else { backoff_ms };
                backoff_ms = (backoff_ms.saturating_mul(2)).min(15_000);

                emit_gateway_state(
                    "reconnecting",
                    format!("Reconnecting in {}ms...", wait_ms),
                    resume.last_ping_ms,
                );

                // Wait while still listening for Disconnect commands
                let sleep = tokio::time::sleep(Duration::from_millis(wait_ms));
                tokio::pin!(sleep);
                loop {
                    tokio::select! {
                        _ = &mut sleep => break,
                        cmd = cmd_rx.recv() => {
                            match cmd {
                                None | Some(GatewayCommand::Disconnect) => {
                                    emit_gateway_state("disconnected", "Disconnected by user", 0);
                                    return;
                                }
                                Some(GatewayCommand::SendPayload(_)) => {
                                    // Drop queued commands while offline
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

async fn run_single_session(
    generation: u64,
    url: &str,
    token: &str,
    release_channel: &str,
    resume: &mut SessionResumeState,
    cmd_rx: &mut mpsc::UnboundedReceiver<GatewayCommand>,
) -> LoopExit {
    let mut request = match url.into_client_request() {
        Ok(req) => req,
        Err(err) => {
            emit_gateway_state("error", format!("Invalid gateway URL: {}", err), 0);
            return LoopExit::Stop;
        }
    };

    if let Ok(ua) = HeaderValue::from_str(USER_AGENT) {
        request.headers_mut().insert(WS_USER_AGENT, ua);
    }
    request
        .headers_mut()
        .insert(ORIGIN, HeaderValue::from_static("https://discord.com"));

    let ws_stream = match tokio_tungstenite::connect_async(request).await {
        Ok((stream, _resp)) => stream,
        Err(err) => {
            emit_gateway_state(
                "reconnecting",
                format!("Gateway handshake error: {}", err),
                resume.last_ping_ms,
            );
            return LoopExit::Reconnect {
                reset_session: false,
                delay_ms: 0,
            };
        }
    };

    let (mut ws_write, mut ws_read) = ws_stream.split();
    let mut inflater = ZlibStreamInflater::new();

    // Heartbeat state (armed once op 10 HELLO arrives)
    let mut heartbeat_interval_ms: u64 = 41_250;
    let mut heartbeat_armed = false;
    let mut awaiting_ack = false;
    let mut last_heartbeat_sent: Option<Instant> = None;
    let heartbeat_sleep = tokio::time::sleep(Duration::from_secs(3600));
    tokio::pin!(heartbeat_sleep);

    loop {
        if ENGINE_STATE.current_generation() != generation {
            let _ = ws_write.close().await;
            emit_gateway_state("disconnected", "Session superseded", 0);
            return LoopExit::Stop;
        }

        tokio::select! {
            _ = &mut heartbeat_sleep, if heartbeat_armed => {
                if awaiting_ack {
                    emit_gateway_state("reconnecting", "Heartbeat ACK timed out (zombie connection)", resume.last_ping_ms);
                    let _ = ws_write.close().await;
                    return LoopExit::Reconnect { reset_session: false, delay_ms: 1000 };
                }
                let hb = json!({ "op": 1, "d": resume.last_seq });
                if ws_write.send(WsMessage::Text(hb.to_string())).await.is_err() {
                    return LoopExit::Reconnect { reset_session: false, delay_ms: 1000 };
                }
                awaiting_ack = true;
                last_heartbeat_sent = Some(Instant::now());
                heartbeat_sleep.as_mut().reset(tokio::time::Instant::now() + Duration::from_millis(heartbeat_interval_ms));
            }

            cmd = cmd_rx.recv() => {
                match cmd {
                    None | Some(GatewayCommand::Disconnect) => {
                        let _ = ws_write.close().await;
                        emit_gateway_state("disconnected", "Disconnected", 0);
                        return LoopExit::Stop;
                    }
                    Some(GatewayCommand::SendPayload(val)) => {
                        if let Err(err) = ws_write.send(WsMessage::Text(val.to_string())).await {
                            emit_error(format!("Gateway write error: {}", err));
                            return LoopExit::Reconnect { reset_session: false, delay_ms: 1000 };
                        }
                    }
                }
            }

            incoming = ws_read.next() => {
                let frame = match incoming {
                    Some(Ok(msg)) => msg,
                    Some(Err(err)) => {
                        emit_gateway_state("reconnecting", format!("Gateway stream error: {}", err), resume.last_ping_ms);
                        return LoopExit::Reconnect { reset_session: false, delay_ms: 1500 };
                    }
                    None => {
                        return LoopExit::Reconnect { reset_session: false, delay_ms: 1500 };
                    }
                };

                let text_payload = match frame {
                    WsMessage::Binary(bin) => {
                        match inflater.push_frame(&bin) {
                            Ok(Some(text)) => text,
                            Ok(None) => continue,
                            Err(err) => {
                                emit_error(err);
                                return LoopExit::Reconnect { reset_session: false, delay_ms: 1500 };
                            }
                        }
                    }
                    WsMessage::Text(text) => text,
                    WsMessage::Ping(data) => {
                        let _ = ws_write.send(WsMessage::Pong(data)).await;
                        continue;
                    }
                    WsMessage::Pong(_) => continue,
                    WsMessage::Close(close_frame) => {
                        if let Some(cf) = close_frame {
                            let code: u16 = cf.code.into();
                            let reason = cf.reason.to_string();
                            if is_fatal_close_code(code) {
                                let detail = format!("Authentication/Gateway rejected (code {}): {}", code, reason);
                                emit_gateway_state("error", detail.clone(), 0);
                                emit_error(detail);
                                return LoopExit::Stop;
                            }
                            let reset = matches!(code, 4007 | 4009);
                            emit_gateway_state(
                                "reconnecting",
                                format!("Gateway closed (code {}): {}", code, reason),
                                resume.last_ping_ms,
                            );
                            return LoopExit::Reconnect { reset_session: reset, delay_ms: 1500 };
                        }
                        return LoopExit::Reconnect { reset_session: false, delay_ms: 1500 };
                    }
                    WsMessage::Frame(_) => continue,
                };

                let payload: Value = match serde_json::from_str(&text_payload) {
                    Ok(v) => v,
                    Err(err) => {
                        emit_error(format!("Gateway JSON parse error: {}", err));
                        continue;
                    }
                };

                if let Some(seq) = payload.get("s").and_then(|s| s.as_u64()) {
                    resume.last_seq = Some(seq);
                }

                let op = payload.get("op").and_then(|o| o.as_u64()).unwrap_or(999);
                match op {
                    // Dispatch event
                    0 => {
                        let event_name = payload.get("t").and_then(|t| t.as_str()).unwrap_or("");
                        let data = payload.get("d").unwrap_or(&Value::Null);
                        handle_dispatch_event(event_name, data, resume);
                    }
                    // Heartbeat requested by server
                    1 => {
                        let hb = json!({ "op": 1, "d": resume.last_seq });
                        let _ = ws_write.send(WsMessage::Text(hb.to_string())).await;
                        last_heartbeat_sent = Some(Instant::now());
                    }
                    // Reconnect requested
                    7 => {
                        emit_gateway_state("reconnecting", "Server requested reconnect (op 7)", resume.last_ping_ms);
                        let _ = ws_write.close().await;
                        return LoopExit::Reconnect { reset_session: false, delay_ms: 500 };
                    }
                    // Invalid Session
                    9 => {
                        let resumable = payload.get("d").and_then(|d| d.as_bool()).unwrap_or(false);
                        emit_gateway_state(
                            "reconnecting",
                            if resumable {
                                "Session invalidated (resumable)"
                            } else {
                                "Session invalidated (re-identifying)"
                            },
                            resume.last_ping_ms,
                        );
                        let _ = ws_write.close().await;
                        return LoopExit::Reconnect {
                            reset_session: !resumable,
                            delay_ms: if resumable { 1200 } else { 2500 },
                        };
                    }
                    // Hello
                    10 => {
                        heartbeat_interval_ms = payload
                            .get("d")
                            .and_then(|d| d.get("heartbeat_interval"))
                            .and_then(|v| v.as_u64())
                            .unwrap_or(41_250)
                            .max(5_000);
                        let first_delay_ms = ((heartbeat_interval_ms as f64) * pseudo_jitter_factor()) as u64;
                        heartbeat_armed = true;
                        awaiting_ack = false;
                        heartbeat_sleep.as_mut().reset(
                            tokio::time::Instant::now() + Duration::from_millis(first_delay_ms),
                        );

                        let handshake = if let Some(sid) = resume.session_id.as_deref() {
                            build_resume_payload(token, sid, resume.last_seq)
                        } else {
                            build_identify_payload(token, release_channel)
                        };

                        if let Err(err) = ws_write.send(WsMessage::Text(handshake.to_string())).await {
                            emit_error(format!("Failed to send Gateway IDENTIFY/RESUME: {}", err));
                            return LoopExit::Reconnect { reset_session: false, delay_ms: 1500 };
                        }
                    }
                    // Heartbeat ACK
                    11 => {
                        awaiting_ack = false;
                        if let Some(sent_at) = last_heartbeat_sent.take() {
                            resume.last_ping_ms = sent_at.elapsed().as_millis() as i64;
                        }
                        emit_gateway_state("connected", "Connected", resume.last_ping_ms);
                    }
                    _ => {}
                }
            }
        }
    }
}

fn handle_dispatch_event(event_name: &str, data: &Value, resume: &mut SessionResumeState) {
    match event_name {
        "READY" => match parse_ready_payload(data) {
            Ok(parsed) => {
                resume.session_id = Some(parsed.session_id.clone());
                if parsed.resume_gateway_url.is_some() {
                    resume.resume_gateway_url = parsed.resume_gateway_url.clone();
                }

                if let Ok(mut uid) = ENGINE_STATE.current_user_id.write() {
                    *uid = Some(parsed.user.id.clone());
                }
                if let Ok(mut cache) = ENGINE_STATE.users_cache.write() {
                    *cache = parsed.users_cache;
                }
                if let Ok(mut pres) = ENGINE_STATE.presences.write() {
                    *pres = parsed.presences.clone();
                }
                if let Ok(mut roles) = ENGINE_STATE.roles_by_guild.write() {
                    *roles = parsed.roles_by_guild;
                }
                if let Ok(mut ch_map) = ENGINE_STATE.channels_by_guild.write() {
                    ch_map.clear();
                    for g in &parsed.guilds {
                        ch_map.insert(g.id.clone(), g.channels.clone());
                    }
                }
                if let Ok(mut m_map) = ENGINE_STATE.members_by_guild.write() {
                    *m_map = parsed.members_by_guild.clone();
                }

                emit_gateway_state(
                    "connected",
                    "Connected to Discord Gateway v9",
                    resume.last_ping_ms,
                );
                emit_event(&OutboundEvent::Ready {
                    session_id: parsed.session_id,
                    user: parsed.user,
                    guilds: parsed.guilds,
                    dms: parsed.dms,
                    presences: parsed.presences,
                });

                // Emit any initial guild member lists parsed from READY
                for (guild_id, members) in parsed.members_by_guild {
                    if !members.is_empty() {
                        emit_event(&OutboundEvent::MemberList { guild_id, members });
                    }
                }
            }
            Err(err) => {
                emit_error(format!("Failed to parse READY payload: {}", err));
            }
        },

        "RESUMED" => {
            emit_gateway_state("connected", "Session resumed", resume.last_ping_ms);
        }

        "READY_SUPPLEMENTAL" => {
            let extra_presences = extract_merged_presences(data);
            if !extra_presences.is_empty() {
                if let Ok(mut pres) = ENGINE_STATE.presences.write() {
                    for (uid, st) in &extra_presences {
                        pres.insert(uid.clone(), st.clone());
                    }
                }
                for (user_id, status) in extra_presences {
                    emit_event(&OutboundEvent::PresenceUpdate { user_id, status });
                }
            }
        }

        "MESSAGE_CREATE" => {
            if let Some(msg) = parse_message(data) {
                emit_event(&OutboundEvent::MessageCreate {
                    channel_id: msg.channel_id.clone(),
                    message: msg,
                });
            }
        }

        "MESSAGE_UPDATE" => {
            if let Some(msg) = parse_message(data) {
                emit_event(&OutboundEvent::MessageUpdate {
                    channel_id: msg.channel_id.clone(),
                    message: msg,
                });
            }
        }

        "MESSAGE_DELETE" => {
            let channel_id = data
                .get("channel_id")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            let message_id = data
                .get("id")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            if !channel_id.is_empty() && !message_id.is_empty() {
                emit_event(&OutboundEvent::MessageDelete {
                    channel_id,
                    message_id,
                });
            }
        }

        "TYPING_START" => {
            let channel_id = data
                .get("channel_id")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            if channel_id.is_empty() {
                return;
            }
            let user_id = data.get("user_id").and_then(|v| v.as_str()).unwrap_or("");

            // Skip emitting typing indicator for our own user
            let is_self = ENGINE_STATE
                .current_user_id
                .read()
                .ok()
                .and_then(|g| g.clone())
                .map(|me| me == user_id)
                .unwrap_or(false);
            if is_self {
                return;
            }

            let username = data
                .get("member")
                .and_then(|m| {
                    m.get("nick")
                        .and_then(|n| n.as_str())
                        .filter(|s| !s.is_empty())
                        .or_else(|| {
                            m.get("user").and_then(|u| {
                                u.get("global_name")
                                    .and_then(|g| g.as_str())
                                    .filter(|s| !s.is_empty())
                                    .or_else(|| u.get("username").and_then(|n| n.as_str()))
                            })
                        })
                })
                .map(str::to_string)
                .or_else(|| ENGINE_STATE.resolve_username(user_id))
                .unwrap_or_else(|| "Someone".to_string());

            emit_event(&OutboundEvent::TypingStart {
                channel_id,
                username,
            });
        }

        "PRESENCE_UPDATE" => {
            let user_id = data
                .get("user")
                .and_then(|u| u.get("id"))
                .and_then(|v| v.as_str())
                .or_else(|| data.get("user_id").and_then(|v| v.as_str()));
            if let Some(uid) = user_id {
                let status = normalize_status(data.get("status").and_then(|s| s.as_str()));
                if let Ok(mut pres) = ENGINE_STATE.presences.write() {
                    pres.insert(uid.to_string(), status.clone());
                }
                emit_event(&OutboundEvent::PresenceUpdate {
                    user_id: uid.to_string(),
                    status,
                });
            }
        }

        "CHANNEL_CREATE" | "CHANNEL_UPDATE" => {
            if let Some(ch) = parse_channel(data, None) {
                if let Some(gid) = ch.guild_id.clone() {
                    let updated = if let Ok(mut map) = ENGINE_STATE.channels_by_guild.write() {
                        let list = map.entry(gid.clone()).or_default();
                        if let Some(slot) = list.iter_mut().find(|c| c.id == ch.id) {
                            *slot = ch;
                        } else {
                            list.push(ch);
                        }
                        list.sort_by(|a, b| {
                            a.position.cmp(&b.position).then_with(|| a.id.cmp(&b.id))
                        });
                        Some(list.clone())
                    } else {
                        None
                    };
                    if let Some(channels) = updated {
                        emit_event(&OutboundEvent::GuildChannels {
                            guild_id: gid,
                            channels,
                        });
                    }
                }
            }
        }

        "GUILD_MEMBER_LIST_UPDATE" => {
            let guild_id_opt = data
                .get("guild_id")
                .and_then(|v| v.as_str())
                .map(str::to_string);
            let Some(guild_id) = guild_id_opt else {
                return;
            };

            let presences_snapshot = ENGINE_STATE
                .presences
                .read()
                .map(|g| g.clone())
                .unwrap_or_default();
            let roles_snapshot = ENGINE_STATE
                .roles_by_guild
                .read()
                .ok()
                .and_then(|m| m.get(&guild_id).cloned());

            let updated_members = if let Ok(mut m_map) = ENGINE_STATE.members_by_guild.write() {
                let list = m_map.entry(guild_id.clone()).or_default();
                if apply_guild_member_list_update(
                    data,
                    list,
                    &presences_snapshot,
                    roles_snapshot.as_ref(),
                )
                .is_some()
                {
                    Some(list.clone())
                } else {
                    None
                }
            } else {
                None
            };

            if let Some(members) = updated_members {
                emit_event(&OutboundEvent::MemberList { guild_id, members });
            }
        }

        "VOICE_STATE_UPDATE" => {
            let user_id = data.get("user_id").and_then(|v| v.as_str()).unwrap_or("");
            let is_self = ENGINE_STATE
                .current_user_id
                .read()
                .ok()
                .and_then(|g| g.clone())
                .map(|me| me == user_id)
                .unwrap_or(false);
            if !is_self {
                return;
            }

            let guild_id = data
                .get("guild_id")
                .and_then(|v| v.as_str())
                .map(str::to_string);
            let channel_id = data
                .get("channel_id")
                .and_then(|v| v.as_str())
                .map(str::to_string);
            let session_id = data
                .get("session_id")
                .and_then(|v| v.as_str())
                .map(str::to_string);

            if channel_id.is_none() {
                if let Ok(mut v) = ENGINE_STATE.voice.write() {
                    *v = VoiceSessionTracker::default();
                }
                emit_event(&OutboundEvent::VoiceState {
                    guild_id: None,
                    channel_id: None,
                    connected: false,
                    endpoint: None,
                    token: None,
                    session_id: None,
                    detail: "Disconnected from voice channel".to_string(),
                });
                return;
            }

            let snapshot = if let Ok(mut v) = ENGINE_STATE.voice.write() {
                v.guild_id = guild_id;
                v.channel_id = channel_id;
                v.session_id = session_id;
                v.clone()
            } else {
                VoiceSessionTracker::default()
            };

            let ready = snapshot.endpoint.is_some() && snapshot.token.is_some();
            emit_event(&OutboundEvent::VoiceState {
                guild_id: snapshot.guild_id,
                channel_id: snapshot.channel_id,
                connected: ready,
                endpoint: snapshot.endpoint,
                token: snapshot.token,
                session_id: snapshot.session_id,
                detail: if ready {
                    "Voice signaling ready".to_string()
                } else {
                    "Awaiting voice server endpoint...".to_string()
                },
            });
        }

        "VOICE_SERVER_UPDATE" => {
            let guild_id = data
                .get("guild_id")
                .and_then(|v| v.as_str())
                .map(str::to_string);
            let endpoint = data
                .get("endpoint")
                .and_then(|v| v.as_str())
                .map(str::to_string);
            let token = data
                .get("token")
                .and_then(|v| v.as_str())
                .map(str::to_string);

            let snapshot = if let Ok(mut v) = ENGINE_STATE.voice.write() {
                if v.guild_id.is_none() {
                    v.guild_id = guild_id;
                }
                v.endpoint = endpoint;
                v.token = token;
                v.clone()
            } else {
                VoiceSessionTracker::default()
            };

            let connected = snapshot.endpoint.is_some() && snapshot.token.is_some();
            emit_event(&OutboundEvent::VoiceState {
                guild_id: snapshot.guild_id,
                channel_id: snapshot.channel_id,
                connected,
                endpoint: snapshot.endpoint,
                token: snapshot.token,
                session_id: snapshot.session_id,
                detail: if connected {
                    "Voice server connected".to_string()
                } else {
                    "Voice server unavailable".to_string()
                },
            });
        }

        _ => {}
    }
}
