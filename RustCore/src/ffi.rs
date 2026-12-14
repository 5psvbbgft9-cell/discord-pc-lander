use std::ffi::{c_char, c_void, CStr, CString};
use std::panic::{catch_unwind, AssertUnwindSafe};

use crate::audio::{process_audio_rms_db, MIN_DB};
use crate::config::{build_engine_info, super_properties_base64};
use crate::events::{
    emit_error, emit_event, emit_gateway_state, register_callback, EventCallbackFn, OutboundEvent,
};
use crate::gateway::{
    build_lazy_guild_subscribe_payload, build_presence_update_payload, build_voice_state_payload,
    start_gateway,
};
use crate::models::normalize_status;
use crate::rest;
use crate::state::{VoiceSessionTracker, ENGINE_STATE, RUNTIME};

fn cstr_to_string(ptr: *const c_char) -> String {
    if ptr.is_null() {
        return String::new();
    }
    unsafe { CStr::from_ptr(ptr) }
        .to_string_lossy()
        .into_owned()
}

fn cstr_to_opt_nonempty(ptr: *const c_char) -> Option<String> {
    let s = cstr_to_string(ptr);
    let trimmed = s.trim();
    if trimmed.is_empty() {
        None
    } else {
        Some(trimmed.to_string())
    }
}

fn string_to_c_ptr(s: String) -> *mut c_char {
    let sanitized = if s.as_bytes().contains(&0) {
        s.replace('\0', "")
    } else {
        s
    };
    match CString::new(sanitized) {
        Ok(cs) => cs.into_raw(),
        Err(_) => CString::new("{}").expect("static json").into_raw(),
    }
}

#[no_mangle]
pub extern "C" fn dpc_init(cb: Option<EventCallbackFn>, ctx: *mut c_void) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        register_callback(cb, ctx);
        // Eagerly initialize the multi-threaded Tokio runtime
        let _ = &*RUNTIME;
    }));
}

#[no_mangle]
pub extern "C" fn dpc_engine_info_json() -> *mut c_char {
    let json = catch_unwind(|| {
        let info = build_engine_info();
        serde_json::to_string(&info).unwrap_or_else(|_| "{}".to_string())
    })
    .unwrap_or_else(|_| "{}".to_string());
    string_to_c_ptr(json)
}

#[no_mangle]
pub extern "C" fn dpc_super_properties_base64(release_channel: *const c_char) -> *mut c_char {
    let encoded = catch_unwind(AssertUnwindSafe(|| {
        let ch = cstr_to_string(release_channel);
        super_properties_base64(&ch)
    }))
    .unwrap_or_default();
    string_to_c_ptr(encoded)
}

#[no_mangle]
pub extern "C" fn dpc_login_credentials_sync(
    login: *const c_char,
    password: *const c_char,
) -> *mut c_char {
    let json = catch_unwind(AssertUnwindSafe(|| {
        let login_str = cstr_to_string(login);
        let password_str = cstr_to_string(password);
        let result = rest::login_credentials_sync(&login_str, &password_str);
        serde_json::to_string(&result).unwrap_or_else(|_| {
            r#"{"ok":false,"token":null,"mfa_required":false,"ticket":null,"captcha_required":false,"error":"Serialization error"}"#.to_string()
        })
    }))
    .unwrap_or_else(|_| {
        r#"{"ok":false,"token":null,"mfa_required":false,"ticket":null,"captcha_required":false,"error":"Internal Rust engine panic"}"#.to_string()
    });
    string_to_c_ptr(json)
}

#[no_mangle]
pub extern "C" fn dpc_submit_mfa_totp_sync(
    ticket: *const c_char,
    code: *const c_char,
) -> *mut c_char {
    let json = catch_unwind(AssertUnwindSafe(|| {
        let ticket_str = cstr_to_string(ticket);
        let code_str = cstr_to_string(code);
        let result = rest::submit_mfa_totp_sync(&ticket_str, &code_str);
        serde_json::to_string(&result).unwrap_or_else(|_| {
            r#"{"ok":false,"token":null,"mfa_required":false,"ticket":null,"captcha_required":false,"error":"Serialization error"}"#.to_string()
        })
    }))
    .unwrap_or_else(|_| {
        r#"{"ok":false,"token":null,"mfa_required":false,"ticket":null,"captcha_required":false,"error":"Internal Rust engine panic"}"#.to_string()
    });
    string_to_c_ptr(json)
}

#[no_mangle]
pub extern "C" fn dpc_connect_gateway(token: *const c_char, release_channel: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let tok = cstr_to_string(token).trim().to_string();
        let ch = cstr_to_string(release_channel);
        if tok.is_empty() {
            emit_gateway_state("error", "Empty authentication token", 0);
            emit_error("Cannot connect to Discord Gateway without an auth token");
            return;
        }
        start_gateway(tok, ch);
    }));
}

#[no_mangle]
pub extern "C" fn dpc_disconnect_gateway() {
    let _ = catch_unwind(|| {
        ENGINE_STATE.disconnect_gateway();
        emit_gateway_state("disconnected", "Disconnected", 0);
    });
}

#[no_mangle]
pub extern "C" fn dpc_request_guild_channels(guild_id: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(gid) = cstr_to_opt_nonempty(guild_id) else {
            return;
        };
        RUNTIME.spawn(async move {
            rest::request_guild_channels(gid).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_select_channel(guild_id: *const c_char, channel_id: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let gid = cstr_to_opt_nonempty(guild_id);
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };

        // Send Gateway op: 14 Lazy Guild Subscription when selecting a guild channel
        if let Some(guild) = gid {
            let sub_payload = build_lazy_guild_subscribe_payload(&guild, &cid);
            let _ = ENGINE_STATE.send_gateway_payload(sub_payload);

            // Emit cached guild members right away if already available
            if let Ok(m_map) = ENGINE_STATE.members_by_guild.read() {
                if let Some(members) = m_map.get(&guild) {
                    if !members.is_empty() {
                        emit_event(&OutboundEvent::MemberList {
                            guild_id: guild.clone(),
                            members: members.clone(),
                        });
                    }
                }
            }
        }

        // Load latest 50 messages for the selected channel
        RUNTIME.spawn(async move {
            rest::load_messages(cid, None).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_load_messages(channel_id: *const c_char, before_message_id: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };
        let before = cstr_to_opt_nonempty(before_message_id);
        RUNTIME.spawn(async move {
            rest::load_messages(cid, before).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_send_message(
    channel_id: *const c_char,
    content: *const c_char,
    reply_to_id: *const c_char,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };
        let body = cstr_to_string(content);
        if body.trim().is_empty() {
            return;
        }
        let reply = cstr_to_opt_nonempty(reply_to_id);
        RUNTIME.spawn(async move {
            rest::send_message(cid, body, reply).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_trigger_typing(channel_id: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };
        RUNTIME.spawn(async move {
            rest::trigger_typing(cid).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_add_reaction(
    channel_id: *const c_char,
    message_id: *const c_char,
    emoji: *const c_char,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };
        let Some(mid) = cstr_to_opt_nonempty(message_id) else {
            return;
        };
        let Some(em) = cstr_to_opt_nonempty(emoji) else {
            return;
        };
        RUNTIME.spawn(async move {
            rest::add_reaction(cid, mid, em).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_delete_message(channel_id: *const c_char, message_id: *const c_char) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let Some(cid) = cstr_to_opt_nonempty(channel_id) else {
            return;
        };
        let Some(mid) = cstr_to_opt_nonempty(message_id) else {
            return;
        };
        RUNTIME.spawn(async move {
            rest::delete_message(cid, mid).await;
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_update_presence(
    status: *const c_char,
    activity_type: i32,
    app_name: *const c_char,
    details: *const c_char,
    state_text: *const c_char,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let status_str = cstr_to_string(status);
        let app_str = cstr_to_string(app_name);
        let details_str = cstr_to_string(details);
        let state_str = cstr_to_string(state_text);

        let payload = build_presence_update_payload(
            &status_str,
            activity_type,
            &app_str,
            &details_str,
            &state_str,
        );
        let _ = ENGINE_STATE.send_gateway_payload(payload);

        if let Ok(uid_guard) = ENGINE_STATE.current_user_id.read() {
            if let Some(uid) = uid_guard.as_ref() {
                let norm = normalize_status(Some(&status_str));
                if let Ok(mut pres) = ENGINE_STATE.presences.write() {
                    pres.insert(uid.clone(), norm.clone());
                }
                emit_event(&OutboundEvent::PresenceUpdate {
                    user_id: uid.clone(),
                    status: norm,
                });
            }
        }
    }));
}

#[no_mangle]
pub extern "C" fn dpc_join_voice(
    guild_id: *const c_char,
    channel_id: *const c_char,
    self_mute: bool,
    self_deaf: bool,
) {
    let _ = catch_unwind(AssertUnwindSafe(|| {
        let gid = cstr_to_opt_nonempty(guild_id);
        let cid = cstr_to_opt_nonempty(channel_id);

        if let Ok(mut voice) = ENGINE_STATE.voice.write() {
            *voice = VoiceSessionTracker {
                guild_id: gid.clone(),
                channel_id: cid.clone(),
                session_id: None,
                endpoint: None,
                token: None,
            };
        }

        let payload =
            build_voice_state_payload(gid.as_deref(), cid.as_deref(), self_mute, self_deaf);
        let sent = ENGINE_STATE.send_gateway_payload(payload);

        emit_event(&OutboundEvent::VoiceState {
            guild_id: gid,
            channel_id: cid,
            connected: false,
            endpoint: None,
            token: None,
            session_id: None,
            detail: if sent {
                "Connecting to voice channel...".to_string()
            } else {
                "Gateway not connected; cannot join voice".to_string()
            },
        });
    }));
}

#[no_mangle]
pub extern "C" fn dpc_leave_voice() {
    let _ = catch_unwind(|| {
        let active_guild = ENGINE_STATE
            .voice
            .read()
            .ok()
            .and_then(|v| v.guild_id.clone());

        let payload = build_voice_state_payload(active_guild.as_deref(), None, false, false);
        let _ = ENGINE_STATE.send_gateway_payload(payload);

        if let Ok(mut voice) = ENGINE_STATE.voice.write() {
            *voice = VoiceSessionTracker::default();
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
    });
}

#[no_mangle]
pub extern "C" fn dpc_process_audio_rms_db(
    samples: *const f32,
    count: i32,
    gain: f32,
    gate_db: f32,
    gate_open_out: *mut bool,
) -> f32 {
    catch_unwind(AssertUnwindSafe(|| {
        if samples.is_null() || count <= 0 {
            if !gate_open_out.is_null() {
                unsafe {
                    *gate_open_out = false;
                }
            }
            return MIN_DB;
        }

        let slice = unsafe { std::slice::from_raw_parts(samples, count as usize) };
        let (db, open) = process_audio_rms_db(slice, gain, gate_db);
        if !gate_open_out.is_null() {
            unsafe {
                *gate_open_out = open;
            }
        }
        db
    }))
    .unwrap_or(MIN_DB)
}

#[no_mangle]
pub extern "C" fn dpc_string_free(ptr: *mut c_char) {
    if ptr.is_null() {
        return;
    }
    let _ = catch_unwind(AssertUnwindSafe(|| unsafe {
        drop(CString::from_raw(ptr));
    }));
}
