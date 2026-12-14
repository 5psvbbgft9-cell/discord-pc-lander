use std::collections::HashMap;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::RwLock;

use once_cell::sync::Lazy;
use serde_json::Value;
use tokio::runtime::{Builder, Runtime};
use tokio::sync::mpsc::UnboundedSender;

use crate::config::normalize_release_channel;
use crate::models::{CachedUser, ChannelDto, MemberDto};

#[derive(Debug)]
pub enum GatewayCommand {
    SendPayload(Value),
    Disconnect,
}

#[derive(Debug, Default, Clone)]
pub struct VoiceSessionTracker {
    pub guild_id: Option<String>,
    pub channel_id: Option<String>,
    pub session_id: Option<String>,
    pub endpoint: Option<String>,
    pub token: Option<String>,
}

pub struct EngineState {
    pub token: RwLock<Option<String>>,
    pub release_channel: RwLock<String>,
    pub current_user_id: RwLock<Option<String>>,
    pub gateway_tx: RwLock<Option<UnboundedSender<GatewayCommand>>>,
    pub gateway_generation: AtomicU64,
    pub users_cache: RwLock<HashMap<String, CachedUser>>,
    pub presences: RwLock<HashMap<String, String>>,
    pub roles_by_guild: RwLock<HashMap<String, HashMap<String, String>>>,
    pub channels_by_guild: RwLock<HashMap<String, Vec<ChannelDto>>>,
    pub members_by_guild: RwLock<HashMap<String, Vec<MemberDto>>>,
    pub voice: RwLock<VoiceSessionTracker>,
}

impl Default for EngineState {
    fn default() -> Self {
        Self {
            token: RwLock::new(None),
            release_channel: RwLock::new("stable".to_string()),
            current_user_id: RwLock::new(None),
            gateway_tx: RwLock::new(None),
            gateway_generation: AtomicU64::new(0),
            users_cache: RwLock::new(HashMap::new()),
            presences: RwLock::new(HashMap::new()),
            roles_by_guild: RwLock::new(HashMap::new()),
            channels_by_guild: RwLock::new(HashMap::new()),
            members_by_guild: RwLock::new(HashMap::new()),
            voice: RwLock::new(VoiceSessionTracker::default()),
        }
    }
}

impl EngineState {
    pub fn set_credentials(&self, token: String, release_channel: &str) {
        if let Ok(mut t) = self.token.write() {
            *t = Some(token);
        }
        if let Ok(mut ch) = self.release_channel.write() {
            *ch = normalize_release_channel(release_channel);
        }
    }

    pub fn get_token_and_channel(&self) -> (Option<String>, String) {
        let token = self.token.read().ok().and_then(|g| g.clone());
        let channel = self
            .release_channel
            .read()
            .ok()
            .map(|g| g.clone())
            .unwrap_or_else(|| "stable".to_string());
        (token, channel)
    }

    pub fn next_generation(&self) -> u64 {
        self.gateway_generation.fetch_add(1, Ordering::SeqCst) + 1
    }

    pub fn current_generation(&self) -> u64 {
        self.gateway_generation.load(Ordering::SeqCst)
    }

    pub fn set_gateway_tx(&self, tx: Option<UnboundedSender<GatewayCommand>>) {
        if let Ok(mut guard) = self.gateway_tx.write() {
            if let Some(old) = guard.take() {
                let _ = old.send(GatewayCommand::Disconnect);
            }
            *guard = tx;
        }
    }

    pub fn send_gateway_payload(&self, payload: Value) -> bool {
        if let Ok(guard) = self.gateway_tx.read() {
            if let Some(tx) = guard.as_ref() {
                return tx.send(GatewayCommand::SendPayload(payload)).is_ok();
            }
        }
        false
    }

    pub fn disconnect_gateway(&self) {
        self.next_generation();
        if let Ok(mut guard) = self.gateway_tx.write() {
            if let Some(tx) = guard.take() {
                let _ = tx.send(GatewayCommand::Disconnect);
            }
        }
        if let Ok(mut voice) = self.voice.write() {
            *voice = VoiceSessionTracker::default();
        }
    }

    pub fn resolve_username(&self, user_id: &str) -> Option<String> {
        self.users_cache.read().ok().and_then(|map| {
            map.get(user_id)
                .map(|u| u.global_name.clone().unwrap_or_else(|| u.username.clone()))
        })
    }
}

pub static ENGINE_STATE: Lazy<EngineState> = Lazy::new(EngineState::default);

pub static RUNTIME: Lazy<Runtime> = Lazy::new(|| {
    Builder::new_multi_thread()
        .worker_threads(4)
        .thread_name("dpc-rust-worker")
        .enable_all()
        .build()
        .expect("Failed to create Discord PC Core Tokio runtime")
});
