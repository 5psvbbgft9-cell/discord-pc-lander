use std::collections::HashMap;
use std::ffi::{c_char, c_void, CString};
use std::sync::RwLock;

use once_cell::sync::Lazy;
use serde::Serialize;

use crate::models::{ChannelDto, DmChannelDto, GuildDto, MemberDto, MessageDto, UserDto};

pub type EventCallbackFn = extern "C" fn(*const c_char, *mut c_void);

#[derive(Default)]
struct CallbackSlot {
    cb: Option<EventCallbackFn>,
    ctx: usize,
}

static CALLBACK: Lazy<RwLock<CallbackSlot>> = Lazy::new(|| RwLock::new(CallbackSlot::default()));

/// All outbound JSON events matching contract #50 Section B byte-for-byte.
#[derive(Debug, Clone, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum OutboundEvent {
    GatewayState {
        state: String,
        detail: String,
        ping_ms: i64,
    },
    Ready {
        session_id: String,
        user: UserDto,
        guilds: Vec<GuildDto>,
        dms: Vec<DmChannelDto>,
        presences: HashMap<String, String>,
    },
    GuildChannels {
        guild_id: String,
        channels: Vec<ChannelDto>,
    },
    MessagesLoaded {
        channel_id: String,
        prepend: bool,
        messages: Vec<MessageDto>,
    },
    MessageCreate {
        channel_id: String,
        message: MessageDto,
    },
    MessageUpdate {
        channel_id: String,
        message: MessageDto,
    },
    MessageDelete {
        channel_id: String,
        message_id: String,
    },
    TypingStart {
        channel_id: String,
        username: String,
    },
    PresenceUpdate {
        user_id: String,
        status: String,
    },
    MemberList {
        guild_id: String,
        members: Vec<MemberDto>,
    },
    VoiceState {
        guild_id: Option<String>,
        channel_id: Option<String>,
        connected: bool,
        endpoint: Option<String>,
        token: Option<String>,
        session_id: Option<String>,
        detail: String,
    },
    #[allow(dead_code)]
    QrAuth {
        state: String,
        qr_url: Option<String>,
        user_tag: Option<String>,
        token: Option<String>,
        detail: Option<String>,
    },
    Error {
        message: String,
    },
}

pub fn register_callback(cb: Option<EventCallbackFn>, ctx: *mut c_void) {
    if let Ok(mut guard) = CALLBACK.write() {
        guard.cb = cb;
        guard.ctx = ctx as usize;
    }
}

pub fn emit_event(event: &OutboundEvent) {
    let json = match serde_json::to_string(event) {
        Ok(s) => s,
        Err(_) => return,
    };
    emit_raw_json(&json);
}

pub fn emit_raw_json(json: &str) {
    let (cb, ctx) = match CALLBACK.read() {
        Ok(guard) => (guard.cb, guard.ctx),
        Err(_) => return,
    };

    if let Some(callback) = cb {
        let sanitized = if json.as_bytes().contains(&0) {
            json.replace('\0', "")
        } else {
            json.to_string()
        };
        if let Ok(cstr) = CString::new(sanitized) {
            callback(cstr.as_ptr(), ctx as *mut c_void);
        }
    }
}

pub fn emit_gateway_state(state: &str, detail: impl Into<String>, ping_ms: i64) {
    emit_event(&OutboundEvent::GatewayState {
        state: state.to_string(),
        detail: detail.into(),
        ping_ms,
    });
}

pub fn emit_error(message: impl Into<String>) {
    emit_event(&OutboundEvent::Error {
        message: message.into(),
    });
}
