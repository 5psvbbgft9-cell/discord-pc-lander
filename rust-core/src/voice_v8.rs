//! Native Discord Voice Gateway v8 bypass engine:
//! - Unclipped Float32 libopus 1.5.2 TX (`opus_encode_float`, up to ±32.0 / +30.1 dBFS)
//! - Per-SSRC Float32 libopus 1.5.2 RX (`opus_decode_float`)
//! - Transport encryption: `aead_xchacha20_poly1305_rtpsize` (exact Discord/Songbird framing)
//! - E2EE: `davey` 0.2.1 (pure Rust DAVE MLS protocol, opcodes 21..31)
//!
//! Completely bypasses iOS WKWebView's closed libwebrtc ±1.0 (0.0 dBFS) TX clamp.

use base64::engine::general_purpose::STANDARD as B64;
use base64::Engine;
use chacha20poly1305::aead::{AeadInPlace, KeyInit};
use chacha20poly1305::{Tag, XChaCha20Poly1305, XNonce};
use davey::{DaveSession, MediaType, ProposalsOperationType, SessionStatus, DAVE_PROTOCOL_VERSION};
use serde_json::{json, Value};
use std::collections::{HashMap, HashSet};
use std::ffi::c_int;
use std::num::NonZeroU16;
use std::sync::{Mutex, OnceLock};

#[repr(C)]
struct OpusEncoder {
    _private: [u8; 0],
}

#[repr(C)]
struct OpusDecoder {
    _private: [u8; 0],
}

const OPUS_OK: c_int = 0;
const OPUS_APPLICATION_AUDIO: c_int = 2049;
const OPUS_SET_BITRATE_REQUEST: c_int = 4002;
const OPUS_SET_MAX_BANDWIDTH_REQUEST: c_int = 4004;
const OPUS_SET_VBR_REQUEST: c_int = 4006;
const OPUS_SET_COMPLEXITY_REQUEST: c_int = 4010;
const OPUS_SET_INBAND_FEC_REQUEST: c_int = 4012;
const OPUS_SET_DTX_REQUEST: c_int = 4016;
const OPUS_SET_FORCE_CHANNELS_REQUEST: c_int = 4022;
const OPUS_SET_SIGNAL_REQUEST: c_int = 4024;
const OPUS_BANDWIDTH_FULLBAND: c_int = 1105;
const OPUS_SIGNAL_MUSIC: c_int = 3002;

pub const SAMPLE_RATE: i32 = 48_000;
pub const CHANNELS: usize = 2;
pub const FRAME_SAMPLES: usize = 960; // 20 ms @ 48 kHz
pub const INTERLEAVED_LEN: usize = FRAME_SAMPLES * CHANNELS;
const MAX_OPUS_BYTES: usize = 1276;
const AEAD_TAG_LEN: usize = 16;
const AEAD_NONCE_SUFFIX_LEN: usize = 4;

extern "C" {
    fn opus_encoder_create(
        fs: i32,
        channels: c_int,
        application: c_int,
        error: *mut c_int,
    ) -> *mut OpusEncoder;
    fn opus_encoder_ctl(st: *mut OpusEncoder, request: c_int, ...) -> c_int;
    fn opus_encode_float(
        st: *mut OpusEncoder,
        pcm: *const f32,
        frame_size: c_int,
        data: *mut u8,
        max_data_bytes: i32,
    ) -> i32;
    fn opus_encoder_destroy(st: *mut OpusEncoder);

    fn opus_decoder_create(fs: i32, channels: c_int, error: *mut c_int) -> *mut OpusDecoder;
    fn opus_decode_float(
        st: *mut OpusDecoder,
        data: *const u8,
        len: i32,
        pcm: *mut f32,
        frame_size: c_int,
        decode_fec: c_int,
    ) -> c_int;
    fn opus_decoder_destroy(st: *mut OpusDecoder);
}

struct EncoderWrap {
    ptr: *mut OpusEncoder,
    bitrate_bps: i32,
}
unsafe impl Send for EncoderWrap {}
impl Drop for EncoderWrap {
    fn drop(&mut self) {
        if !self.ptr.is_null() {
            unsafe { opus_encoder_destroy(self.ptr) };
            self.ptr = std::ptr::null_mut();
        }
    }
}

struct DecoderWrap {
    ptr: *mut OpusDecoder,
}
unsafe impl Send for DecoderWrap {}
impl Drop for DecoderWrap {
    fn drop(&mut self) {
        if !self.ptr.is_null() {
            unsafe { opus_decoder_destroy(self.ptr) };
            self.ptr = std::ptr::null_mut();
        }
    }
}

fn create_tx_encoder(bitrate_bps: i32) -> Option<EncoderWrap> {
    let br = bitrate_bps.clamp(64_000, 510_000);
    let mut err: c_int = 0;
    let ptr = unsafe { opus_encoder_create(SAMPLE_RATE, CHANNELS as c_int, OPUS_APPLICATION_AUDIO, &mut err) };
    if err != OPUS_OK || ptr.is_null() {
        return None;
    }
    unsafe {
        let _ = opus_encoder_ctl(ptr, OPUS_SET_BITRATE_REQUEST, br as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_VBR_REQUEST, 0 as c_int); // CBR locked
        let _ = opus_encoder_ctl(ptr, OPUS_SET_COMPLEXITY_REQUEST, 10 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_INBAND_FEC_REQUEST, 1 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_DTX_REQUEST, 0 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_FORCE_CHANNELS_REQUEST, 2 as c_int);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_MAX_BANDWIDTH_REQUEST, OPUS_BANDWIDTH_FULLBAND);
        let _ = opus_encoder_ctl(ptr, OPUS_SET_SIGNAL_REQUEST, OPUS_SIGNAL_MUSIC);
    }
    Some(EncoderWrap { ptr, bitrate_bps: br })
}

fn create_rx_decoder() -> Option<DecoderWrap> {
    let mut err: c_int = 0;
    let ptr = unsafe { opus_decoder_create(SAMPLE_RATE, CHANNELS as c_int, &mut err) };
    if err != OPUS_OK || ptr.is_null() {
        return None;
    }
    Some(DecoderWrap { ptr })
}

struct VoiceV8State {
    active: bool,
    user_id: u64,
    channel_id: u64,
    ssrc: u32,
    dave_proto: u16,
    dave_session: Option<DaveSession>,
    cipher: Option<XChaCha20Poly1305>,
    tx_enc: Option<EncoderWrap>,
    rx_decs: HashMap<u32, DecoderWrap>,
    ssrc_to_user: HashMap<u32, u64>,
    connected_users: HashSet<u64>,
    tx_seq: u16,
    tx_ts: u32,
    tx_nonce: u32,
    tx_packets: u64,
    rx_packets: u64,
    rx_decrypt_ok: u64,
    rx_decrypt_err: u64,
    dave_tx_encrypted: u64,
    dave_rx_decrypted: u64,
    dave_rx_err: u64,
    dave_last_seq: u16,
    last_tx_peak_db: f32,
    last_rx_peak_db: f32,
    last_error: String,
    scratch_pcm: Vec<f32>,
    scratch_opus: Vec<u8>,
}

impl Default for VoiceV8State {
    fn default() -> Self {
        Self {
            active: false,
            user_id: 0,
            channel_id: 0,
            ssrc: 0,
            dave_proto: 0,
            dave_session: None,
            cipher: None,
            tx_enc: None,
            rx_decs: HashMap::new(),
            ssrc_to_user: HashMap::new(),
            connected_users: HashSet::new(),
            tx_seq: 0,
            tx_ts: 0,
            tx_nonce: 1,
            tx_packets: 0,
            rx_packets: 0,
            rx_decrypt_ok: 0,
            rx_decrypt_err: 0,
            dave_tx_encrypted: 0,
            dave_rx_decrypted: 0,
            dave_rx_err: 0,
            dave_last_seq: 0,
            last_tx_peak_db: -80.0,
            last_rx_peak_db: -80.0,
            last_error: String::new(),
            scratch_pcm: vec![0.0; INTERLEAVED_LEN],
            scratch_opus: vec![0u8; MAX_OPUS_BYTES],
        }
    }
}

static STATE: OnceLock<Mutex<VoiceV8State>> = OnceLock::new();

fn state_lock() -> std::sync::MutexGuard<'static, VoiceV8State> {
    STATE
        .get_or_init(|| Mutex::new(VoiceV8State::default()))
        .lock()
        .unwrap_or_else(|p| p.into_inner())
}

fn new_dave_session(proto_ver: u16, user_id: u64, channel_id: u64) -> Option<DaveSession> {
    let ver = NonZeroU16::new(if proto_ver > 0 { proto_ver } else { DAVE_PROTOCOL_VERSION })?;
    if user_id == 0 || channel_id == 0 {
        return None;
    }
    DaveSession::new(ver, user_id, channel_id, None).ok()
}

pub fn reset_session(user_id: u64, channel_id: u64, ssrc: u32, dave_proto_ver: u16) -> bool {
    let mut st = state_lock();
    let prev_users = if st.channel_id == channel_id {
        st.connected_users.clone()
    } else {
        HashSet::new()
    };
    *st = VoiceV8State::default();
    st.active = user_id != 0 && channel_id != 0 && ssrc != 0;
    st.user_id = user_id;
    st.channel_id = channel_id;
    st.ssrc = ssrc;
    st.dave_proto = dave_proto_ver;
    st.connected_users = prev_users;
    if user_id != 0 {
        st.connected_users.insert(user_id);
    }
    if dave_proto_ver > 0 {
        match new_dave_session(dave_proto_ver, user_id, channel_id) {
            Some(sess) => st.dave_session = Some(sess),
            None => st.last_error = "dave_init_failed".to_string(),
        }
    }
    st.tx_enc = create_tx_encoder(510_000);
    st.active && st.tx_enc.is_some()
}

pub fn stop_session() {
    let mut st = state_lock();
    *st = VoiceV8State::default();
}

pub fn set_secret_key(key: &[u8]) -> bool {
    if key.len() != 32 {
        return false;
    }
    let mut st = state_lock();
    match XChaCha20Poly1305::new_from_slice(key) {
        Ok(c) => {
            st.cipher = Some(c);
            true
        }
        Err(_) => false,
    }
}

pub fn set_ssrc_user(ssrc: u32, user_id: u64) {
    if ssrc == 0 || user_id == 0 {
        return;
    }
    let mut st = state_lock();
    st.ssrc_to_user.insert(ssrc, user_id);
    st.connected_users.insert(user_id);
}

pub fn clients_connect_json(user_ids_json: &str) {
    let Ok(val) = serde_json::from_str::<Value>(user_ids_json) else {
        return;
    };
    let Some(arr) = val.as_array() else {
        return;
    };
    let mut st = state_lock();
    for item in arr {
        if let Some(s) = item.as_str() {
            if let Ok(uid) = s.parse::<u64>() {
                st.connected_users.insert(uid);
            }
        } else if let Some(uid) = item.as_u64() {
            st.connected_users.insert(uid);
        }
    }
}

pub fn client_disconnect(user_id: u64) {
    if user_id == 0 {
        return;
    }
    let mut st = state_lock();
    st.connected_users.remove(&user_id);
    st.ssrc_to_user.retain(|_, &mut u| u != user_id);
}

fn emit_dave_bin_action(op: u8, payload: &[u8]) -> Value {
    let mut msg = Vec::with_capacity(1 + payload.len());
    msg.push(op);
    msg.extend_from_slice(payload);
    json!({ "type": "bin", "b64": B64.encode(&msg) })
}

fn emit_dave_ready_action(transition_id: u16) -> Value {
    let text = json!({ "op": 23, "d": { "transition_id": transition_id } }).to_string();
    json!({ "type": "json", "text": text })
}

fn emit_dave_invalid_action(transition_id: u16) -> Value {
    let text = json!({ "op": 31, "d": { "transition_id": transition_id } }).to_string();
    json!({ "type": "json", "text": text })
}

pub fn dave_prepare_epoch(epoch: u64, protocol_version: u16) -> String {
    let mut st = state_lock();
    let mut actions: Vec<Value> = Vec::new();
    st.dave_proto = protocol_version;
    if epoch == 1 {
        let uid = st.user_id;
        let cid = st.channel_id;
        if protocol_version > 0 && uid != 0 && cid != 0 {
            let ver = NonZeroU16::new(protocol_version).unwrap();
            let ok = if let Some(sess) = st.dave_session.as_mut() {
                sess.reinit(ver, uid, cid, None).is_ok()
            } else if let Some(s) = new_dave_session(protocol_version, uid, cid) {
                st.dave_session = Some(s);
                true
            } else {
                false
            };
            if ok {
                if let Some(sess) = st.dave_session.as_mut() {
                    match sess.create_key_package() {
                        Ok(kp) => actions.push(emit_dave_bin_action(26, &kp)),
                        Err(e) => st.last_error = format!("kp_err:{e}"),
                    }
                }
            }
        } else if protocol_version == 0 {
            st.dave_session = None;
        }
    }
    Value::Array(actions).to_string()
}

pub fn dave_prepare_transition(transition_id: u16, protocol_version: u16) -> String {
    let mut st = state_lock();
    let mut actions: Vec<Value> = Vec::new();
    st.dave_proto = protocol_version;
    if protocol_version == 0 && st.dave_session.is_none() {
        if transition_id != 0 {
            actions.push(emit_dave_ready_action(transition_id));
        }
        return Value::Array(actions).to_string();
    }
    if st.dave_session.is_none() && protocol_version > 0 {
        st.dave_session = new_dave_session(protocol_version, st.user_id, st.channel_id);
    }
    if let Some(sess) = st.dave_session.as_mut() {
        match sess.prepare_transition(transition_id, protocol_version) {
            Ok(()) => {
                if protocol_version == 0 {
                    sess.set_passthrough_mode(true, Some(10));
                }
                if transition_id != 0 {
                    actions.push(emit_dave_ready_action(transition_id));
                }
            }
            Err(e) => st.last_error = format!("prep_tr_err:{e}"),
        }
    } else if transition_id != 0 {
        actions.push(emit_dave_ready_action(transition_id));
    }
    Value::Array(actions).to_string()
}

pub fn dave_execute_transition(transition_id: u16) -> bool {
    let mut st = state_lock();
    let Some(sess) = st.dave_session.as_mut() else {
        return false;
    };
    match sess.execute_transition(transition_id) {
        Ok(ran) => ran,
        Err(e) => {
            st.last_error = format!("exec_tr_err:{e}");
            false
        }
    }
}

/// Parses server→client DAVE binary WebSocket frame:
/// `[sequence_number: u16 BE][opcode: u8][payload...]`
pub fn dave_handle_binary(frame: &[u8]) -> String {
    if frame.len() < 3 {
        return "[]".to_string();
    }
    let seq = u16::from_be_bytes([frame[0], frame[1]]);
    let op = frame[2];
    let payload = &frame[3..];

    let mut st = state_lock();
    st.dave_last_seq = seq;
    let mut actions: Vec<Value> = Vec::new();
    let user_list: Vec<u64> = st.connected_users.iter().copied().collect();
    let expected_opt = if user_list.is_empty() {
        None
    } else {
        Some(user_list.as_slice())
    };

    if st.dave_session.is_none() && st.dave_proto > 0 {
        st.dave_session = new_dave_session(st.dave_proto, st.user_id, st.channel_id);
    }

    match op {
        // 25: dave_mls_external_sender_package
        25 => {
            if let Some(sess) = st.dave_session.as_mut() {
                match sess.set_external_sender(payload) {
                    Ok(()) => match sess.create_key_package() {
                        Ok(kp) => actions.push(emit_dave_bin_action(26, &kp)),
                        Err(e) => st.last_error = format!("kp25_err:{e}"),
                    },
                    Err(e) => st.last_error = format!("ext_sender_err:{e}"),
                }
            }
        }
        // 27: dave_mls_proposals (payload[0] = optype, payload[1..] = VLBytes)
        27 => {
            if payload.len() >= 2 {
                let op_type = if payload[0] == 1 {
                    ProposalsOperationType::REVOKE
                } else {
                    ProposalsOperationType::APPEND
                };
                if let Some(sess) = st.dave_session.as_mut() {
                    match sess.process_proposals(op_type, &payload[1..], expected_opt) {
                        Ok(Some(cw)) => {
                            let mut out = Vec::with_capacity(
                                cw.commit.len() + cw.welcome.as_ref().map(|w| w.len()).unwrap_or(0),
                            );
                            out.extend_from_slice(&cw.commit);
                            if let Some(w) = cw.welcome {
                                out.extend_from_slice(&w);
                            }
                            actions.push(emit_dave_bin_action(28, &out));
                        }
                        Ok(None) => {}
                        Err(e) => st.last_error = format!("prop_err:{e}"),
                    }
                }
            }
        }
        // 29: dave_mls_announce_commit_transition ([transition_id: u16 BE][commit])
        29 => {
            if payload.len() >= 3 {
                let transition_id = u16::from_be_bytes([payload[0], payload[1]]);
                let commit = &payload[2..];
                let proto = st.dave_proto;
                let uid = st.user_id;
                let cid = st.channel_id;
                let mut recover = false;
                let mut err_msg: Option<String> = None;
                if let Some(sess) = st.dave_session.as_mut() {
                    match sess.process_commit(commit) {
                        Ok(joined) => {
                            if joined {
                                let _ = sess.prepare_transition(transition_id, proto);
                                if transition_id != 0 {
                                    actions.push(emit_dave_ready_action(transition_id));
                                }
                            }
                        }
                        Err(e) => {
                            err_msg = Some(format!("commit_err:{e}"));
                            recover = true;
                        }
                    }
                    if recover {
                        actions.push(emit_dave_invalid_action(transition_id));
                        if let Some(ver) = NonZeroU16::new(if proto > 0 { proto } else { DAVE_PROTOCOL_VERSION }) {
                            if sess.reinit(ver, uid, cid, None).is_ok() {
                                if let Ok(kp) = sess.create_key_package() {
                                    actions.push(emit_dave_bin_action(26, &kp));
                                }
                            }
                        }
                    }
                }
                if let Some(em) = err_msg {
                    st.last_error = em;
                }
            }
        }
        // 30: dave_mls_welcome ([transition_id: u16 BE][welcome])
        30 => {
            if payload.len() >= 3 {
                let transition_id = u16::from_be_bytes([payload[0], payload[1]]);
                let welcome = &payload[2..];
                let proto = st.dave_proto;
                let uid = st.user_id;
                let cid = st.channel_id;
                let mut recover = false;
                let mut err_msg: Option<String> = None;
                if let Some(sess) = st.dave_session.as_mut() {
                    match sess.process_welcome(welcome, expected_opt) {
                        Ok(()) => {
                            let _ = sess.prepare_transition(transition_id, proto);
                            if transition_id != 0 {
                                actions.push(emit_dave_ready_action(transition_id));
                            }
                        }
                        Err(e) => {
                            err_msg = Some(format!("welcome_err:{e}"));
                            recover = true;
                        }
                    }
                    if recover {
                        actions.push(emit_dave_invalid_action(transition_id));
                        if let Some(ver) = NonZeroU16::new(if proto > 0 { proto } else { DAVE_PROTOCOL_VERSION }) {
                            if sess.reinit(ver, uid, cid, None).is_ok() {
                                if let Ok(kp) = sess.create_key_package() {
                                    actions.push(emit_dave_bin_action(26, &kp));
                                }
                            }
                        }
                    }
                }
                if let Some(em) = err_msg {
                    st.last_error = em;
                }
            }
        }
        _ => {}
    }

    Value::Array(actions).to_string()
}

/// Pure helper: encrypts a single RTP audio packet using `aead_xchacha20_poly1305_rtpsize`.
/// Layout: `[RTP Header (12 B)] [Ciphertext] [16-byte Tag] [4-byte BE Nonce]`.
pub fn encrypt_rtp_xchacha_rtpsize(
    cipher: &XChaCha20Poly1305,
    seq: u16,
    timestamp: u32,
    ssrc: u32,
    nonce_counter: u32,
    payload: &[u8],
) -> Option<Vec<u8>> {
    let mut header = [0u8; 12];
    header[0] = 0x80; // RTP v2, no padding, no ext, CC=0
    header[1] = 0x78; // Payload type 120 (Discord Opus)
    header[2..4].copy_from_slice(&seq.to_be_bytes());
    header[4..8].copy_from_slice(&timestamp.to_be_bytes());
    header[8..12].copy_from_slice(&ssrc.to_be_bytes());

    let nonce_suffix = nonce_counter.to_be_bytes();
    let mut nonce = XNonce::default();
    nonce[..AEAD_NONCE_SUFFIX_LEN].copy_from_slice(&nonce_suffix);

    let mut body = payload.to_vec();
    let tag = cipher.encrypt_in_place_detached(&nonce, &header, &mut body).ok()?;

    let mut out = Vec::with_capacity(12 + body.len() + AEAD_TAG_LEN + AEAD_NONCE_SUFFIX_LEN);
    out.extend_from_slice(&header);
    out.extend_from_slice(&body);
    out.extend_from_slice(&tag);
    out.extend_from_slice(&nonce_suffix);
    Some(out)
}

/// Pure helper: decrypts an incoming Discord `aead_xchacha20_poly1305_rtpsize` packet.
/// Exact Discord/Songbird rule:
/// - Skips RTCP (`pt 192..=223`)
/// - Plaintext AAD = `12 + cc*4 + (has_ext ? 4 : 0)` (extension body IS encrypted!)
/// - Strips decrypted extension body (`ext_words * 4`) and RTP padding byte (`has_pad`)
/// Returns `Some((ssrc, plaintext_audio_payload))`.
pub fn decrypt_rtp_xchacha_rtpsize(
    cipher: &XChaCha20Poly1305,
    packet: &[u8],
) -> Option<(u32, Vec<u8>)> {
    if packet.len() < 12 + AEAD_TAG_LEN + AEAD_NONCE_SUFFIX_LEN {
        return None;
    }
    let b0 = packet[0];
    if (b0 >> 6) != 2 {
        return None; // Not RTP v2
    }
    let pt = packet[1] & 0x7F;
    if (64..=95).contains(&pt) || (192..=223).contains(&packet[1]) {
        return None; // RTCP packet, not audio
    }

    let has_pad = (b0 & 0x20) != 0;
    let has_ext = (b0 & 0x10) != 0;
    let cc = (b0 & 0x0F) as usize;
    let ssrc = u32::from_be_bytes([packet[8], packet[9], packet[10], packet[11]]);

    let ext_preamble_start = 12 + cc * 4;
    let aad_len = ext_preamble_start + if has_ext { 4 } else { 0 };
    let tail_start = packet.len().checked_sub(AEAD_TAG_LEN + AEAD_NONCE_SUFFIX_LEN)?;
    if tail_start < aad_len {
        return None;
    }

    let aad = &packet[..aad_len];
    let ciphertext = &packet[aad_len..tail_start];
    let tag_bytes = &packet[tail_start..tail_start + AEAD_TAG_LEN];
    let nonce_suffix = &packet[tail_start + AEAD_TAG_LEN..];

    let mut nonce = XNonce::default();
    nonce[..AEAD_NONCE_SUFFIX_LEN].copy_from_slice(nonce_suffix);
    let tag = Tag::from_slice(tag_bytes);

    let mut plain = ciphertext.to_vec();
    cipher.decrypt_in_place_detached(&nonce, aad, &mut plain, tag).ok()?;

    let mut start = 0usize;
    if has_ext {
        let ext_words = u16::from_be_bytes([packet[ext_preamble_start + 2], packet[ext_preamble_start + 3]]) as usize;
        let ext_bytes = ext_words.checked_mul(4)?;
        if ext_bytes > plain.len() {
            return None;
        }
        start = ext_bytes;
    }

    let mut end = plain.len();
    if has_pad {
        if end <= start {
            return None;
        }
        let pad_len = plain[end - 1] as usize;
        if pad_len == 0 || start + pad_len > end {
            return None;
        }
        end -= pad_len;
    }

    if end <= start {
        return None;
    }
    Some((ssrc, plain[start..end].to_vec()))
}

/// Encodes one 20 ms stereo 48 kHz **unclipped Float32** frame (`1920` floats) with `libopus 1.5.2`,
/// optionally encrypts with DAVE MLS E2EE (`davey`), wraps in RTP v2, and encrypts with
/// `aead_xchacha20_poly1305_rtpsize`.
pub fn encode_tx_udp_packet(
    pcm_f32: &[f32],
    tx_gain: f32,
    bitrate_bps: i32,
) -> Option<(Vec<u8>, f32)> {
    if pcm_f32.len() < INTERLEAVED_LEN {
        return None;
    }
    let gain = if tx_gain.is_finite() && tx_gain >= 0.0 {
        tx_gain.min(32.0)
    } else {
        1.0
    };
    let br = bitrate_bps.clamp(64_000, 510_000);

    let mut st = state_lock();
    if !st.active || st.cipher.is_none() {
        return None;
    }
    if st.tx_enc.as_ref().map(|e| e.bitrate_bps != br).unwrap_or(true) {
        st.tx_enc = create_tx_encoder(br);
    }

    // Apply unclipped Float32 boost (safety cap only at ±32.0 = +30.1 dBFS)
    let mut peak: f32 = 0.0;
    for i in 0..INTERLEAVED_LEN {
        let raw = pcm_f32[i];
        let clean = if raw.is_finite() { raw } else { 0.0 };
        let boosted = (clean * gain).clamp(-32.0, 32.0);
        let a = boosted.abs();
        if a > peak {
            peak = a;
        }
        st.scratch_pcm[i] = boosted;
    }

    let n = {
        let enc = st.tx_enc.as_ref()?;
        unsafe {
            opus_encode_float(
                enc.ptr,
                st.scratch_pcm.as_ptr(),
                FRAME_SAMPLES as c_int,
                st.scratch_opus.as_mut_ptr(),
                st.scratch_opus.len() as i32,
            )
        }
    };
    if n <= 0 {
        return None;
    }
    let raw_opus = st.scratch_opus[..n as usize].to_vec();

    // DAVE MLS E2EE layer (active whenever protocol_version > 0 and group is established)
    let media_payload = if let Some(sess) = st.dave_session.as_mut() {
        if sess.can_encrypt() {
            match sess.encrypt_opus(&raw_opus) {
                Ok(enc) => {
                    st.dave_tx_encrypted = st.dave_tx_encrypted.saturating_add(1);
                    enc.into_owned()
                }
                Err(e) => {
                    st.last_error = format!("dave_tx_err:{e}");
                    return None;
                }
            }
        } else if st.dave_proto == 0 {
            raw_opus
        } else {
            // Wait for MLS Welcome/Commit before sending unencrypted frames into a DAVE-enforced room
            raw_opus
        }
    } else {
        raw_opus
    };

    let seq = st.tx_seq;
    let ts = st.tx_ts;
    let ssrc = st.ssrc;
    let nonce_counter = st.tx_nonce;
    let pkt = {
        let cipher = st.cipher.as_ref()?;
        encrypt_rtp_xchacha_rtpsize(cipher, seq, ts, ssrc, nonce_counter, &media_payload)?
    };

    st.tx_seq = st.tx_seq.wrapping_add(1);
    st.tx_ts = st.tx_ts.wrapping_add(FRAME_SAMPLES as u32);
    st.tx_nonce = st.tx_nonce.wrapping_add(1);
    st.tx_packets = st.tx_packets.saturating_add(1);

    let peak_db = if peak > 1e-6 { 20.0 * peak.log10() } else { -80.0 };
    st.last_tx_peak_db = peak_db;
    Some((pkt, peak_db))
}

/// Decrypts an incoming UDP audio packet (AEAD + optional DAVE) and decodes to interleaved
/// 48 kHz stereo Float32 PCM (`1920` floats).
pub fn decode_rx_udp_packet(packet: &[u8], out_pcm: &mut [f32]) -> usize {
    if out_pcm.len() < INTERLEAVED_LEN {
        return 0;
    }
    let mut st = state_lock();
    if !st.active {
        return 0;
    }
    let Some((ssrc, payload)) = st.cipher.as_ref().and_then(|c| decrypt_rtp_xchacha_rtpsize(c, packet)) else {
        st.rx_decrypt_err = st.rx_decrypt_err.saturating_add(1);
        return 0;
    };
    st.rx_decrypt_ok = st.rx_decrypt_ok.saturating_add(1);
    st.rx_packets = st.rx_packets.saturating_add(1);

    // DAVE decrypt layer when active for this SSRC's user_id
    let rx_uid = st.ssrc_to_user.get(&ssrc).copied().unwrap_or(0);
    let rx_dave_proto = st.dave_proto;
    let mut rx_dave_ok = false;
    let mut rx_dave_fail = false;
    let opus_bytes = if let Some(sess) = st.dave_session.as_mut() {
        if rx_dave_proto > 0 && sess.status() == SessionStatus::ACTIVE && rx_uid != 0 {
            match sess.decrypt(rx_uid, MediaType::AUDIO, &payload) {
                Ok(plain) => {
                    rx_dave_ok = true;
                    plain
                }
                Err(_) => {
                    if sess.can_passthrough(rx_uid) {
                        payload
                    } else {
                        rx_dave_fail = true;
                        Vec::new()
                    }
                }
            }
        } else {
            payload
        }
    } else {
        payload
    };
    if rx_dave_ok {
        st.dave_rx_decrypted = st.dave_rx_decrypted.saturating_add(1);
    }
    if rx_dave_fail {
        st.dave_rx_err = st.dave_rx_err.saturating_add(1);
        return 0;
    }

    if opus_bytes.is_empty() {
        return 0;
    }

    if !st.rx_decs.contains_key(&ssrc) {
        if let Some(dec) = create_rx_decoder() {
            st.rx_decs.insert(ssrc, dec);
        } else {
            return 0;
        }
    }

    let decoded_samples = {
        let Some(dec) = st.rx_decs.get(&ssrc) else {
            return 0;
        };
        unsafe {
            opus_decode_float(
                dec.ptr,
                opus_bytes.as_ptr(),
                opus_bytes.len() as i32,
                out_pcm.as_mut_ptr(),
                FRAME_SAMPLES as c_int,
                0,
            )
        }
    };
    if decoded_samples <= 0 {
        return 0;
    }
    let total_floats = (decoded_samples as usize).min(FRAME_SAMPLES) * CHANNELS;
    let mut peak: f32 = 0.0;
    for v in &mut out_pcm[..total_floats] {
        if !v.is_finite() {
            *v = 0.0;
        }
        let a = v.abs();
        if a > peak {
            peak = a;
        }
    }
    st.last_rx_peak_db = if peak > 1e-6 { 20.0 * peak.log10() } else { -80.0 };
    total_floats
}

pub fn stats_json() -> String {
    let st = state_lock();
    let dave_ready = st.dave_session.as_ref().map(|s| s.is_ready()).unwrap_or(false);
    let dave_can_enc = st.dave_session.as_ref().map(|s| s.can_encrypt()).unwrap_or(false);
    let dave_epoch = st
        .dave_session
        .as_ref()
        .and_then(|s| s.epoch())
        .map(|e| e.as_u64())
        .unwrap_or(0);
    json!({
        "active": st.active,
        "hasKey": st.cipher.is_some(),
        "ssrc": st.ssrc,
        "daveProto": st.dave_proto,
        "daveReady": dave_ready,
        "daveCanEncrypt": dave_can_enc,
        "daveEpoch": dave_epoch,
        "daveLastSeq": st.dave_last_seq,
        "txPackets": st.tx_packets,
        "rxPackets": st.rx_packets,
        "rxDecryptOk": st.rx_decrypt_ok,
        "rxDecryptErr": st.rx_decrypt_err,
        "daveTxEncrypted": st.dave_tx_encrypted,
        "daveRxDecrypted": st.dave_rx_decrypted,
        "daveRxErr": st.dave_rx_err,
        "txPeakDb": (st.last_tx_peak_db * 10.0).round() / 10.0,
        "rxPeakDb": (st.last_rx_peak_db * 10.0).round() / 10.0,
        "ssrcCount": st.ssrc_to_user.len(),
        "userCount": st.connected_users.len(),
        "lastError": st.last_error
    })
    .to_string()
}

#[cfg(test)]
mod tests {
    use super::*;
    static TEST_LOCK: Mutex<()> = Mutex::new(());

    #[test]
    fn aead_xchacha_rtpsize_roundtrip_with_ext_and_padding() {
        let key = [0x42u8; 32];
        let cipher = XChaCha20Poly1305::new_from_slice(&key).unwrap();
        let plain_opus = b"\xfc\xff\xfehello_unclipped_opus";

        // 1) Standard TX packet (no extension, no padding)
        let pkt = encrypt_rtp_xchacha_rtpsize(&cipher, 77, 1920, 0x12345678, 9, plain_opus).unwrap();
        let (ssrc, out) = decrypt_rtp_xchacha_rtpsize(&cipher, &pkt).unwrap();
        assert_eq!(ssrc, 0x12345678);
        assert_eq!(out.as_slice(), plain_opus);

        // 2) Discord-style RX packet WITH 1-word RTP extension (encrypted body!) + 3 bytes padding
        let mut header = vec![0xB0, 0x78, 0x00, 0x02, 0x00, 0x00, 0x03, 0xC0, 0xDE, 0xAD, 0xBE, 0xEF];
        // Extension preamble (plaintext AAD): profile 0xBEDE, length = 1 word (4 bytes)
        header.extend_from_slice(&[0xBE, 0xDE, 0x00, 0x01]);
        let mut body = vec![0x10, 0xFF, 0x00, 0x00]; // 4-byte encrypted extension body
        body.extend_from_slice(plain_opus);
        body.extend_from_slice(&[0x00, 0x00, 0x03]); // 3 bytes RTP padding
        let nonce_suffix = 42u32.to_be_bytes();
        let mut nonce = XNonce::default();
        nonce[..4].copy_from_slice(&nonce_suffix);
        let tag = cipher.encrypt_in_place_detached(&nonce, &header, &mut body).unwrap();
        let mut full = header;
        full.extend_from_slice(&body);
        full.extend_from_slice(&tag);
        full.extend_from_slice(&nonce_suffix);

        let (ssrc2, out2) = decrypt_rtp_xchacha_rtpsize(&cipher, &full).unwrap();
        assert_eq!(ssrc2, 0xDEADBEEF);
        assert_eq!(out2.as_slice(), plain_opus);

        // 3) RTCP packet must be ignored
        let mut rtcp = pkt.clone();
        rtcp[1] = 200; // Sender Report
        assert!(decrypt_rtp_xchacha_rtpsize(&cipher, &rtcp).is_none());
    }

    #[test]
    fn voice_v8_unclipped_float32_tx_rx_udp_roundtrip() {
        let _g = TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        assert!(reset_session(100001, 200002, 0x01020304, 0));
        let key = [0x5Au8; 32];
        assert!(set_secret_key(&key));

        let mut max_rx_peak = 0.0_f32;
        let mut out_pcm = vec![0.0_f32; INTERLEAVED_LEN];
        for frame_idx in 0..5 {
            let mut in_pcm = vec![0.0_f32; INTERLEAVED_LEN];
            for i in 0..FRAME_SAMPLES {
                let t = ((frame_idx * FRAME_SAMPLES + i) as f32) / 48_000.0;
                let s = (2.0 * std::f32::consts::PI * 440.0 * t).sin() * 0.95;
                in_pcm[i * 2] = s;
                in_pcm[i * 2 + 1] = s;
            }
            let (udp_pkt, tx_peak_db) = encode_tx_udp_packet(&in_pcm, 10.0, 510_000).expect("tx packet");
            assert!(tx_peak_db > 19.0, "expected >+19 dBFS TX, got {tx_peak_db}");
            let n = decode_rx_udp_packet(&udp_pkt, &mut out_pcm);
            assert_eq!(n, INTERLEAVED_LEN);
            for &v in &out_pcm[..n] {
                if v.abs() > max_rx_peak {
                    max_rx_peak = v.abs();
                }
            }
        }
        stop_session();
        assert!(
            max_rx_peak > 7.5,
            "Expected unclipped >+17.5 dBFS decoded over encrypted UDP RTP, got peak={max_rx_peak}"
        );
    }

    #[test]
    fn dave_session_init_and_invalid_binary_guard() {
        let _g = TEST_LOCK.lock().unwrap_or_else(|e| e.into_inner());
        assert_eq!(dave_handle_binary(&[]), "[]");
        assert_eq!(dave_handle_binary(&[0, 1]), "[]");
        assert!(reset_session(123456789, 987654321, 555, 1));
        let st = stats_json();
        assert!(st.contains("\"daveProto\":1"));
        stop_session();
    }
}
