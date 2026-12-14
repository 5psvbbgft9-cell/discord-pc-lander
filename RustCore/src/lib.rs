pub mod audio;
pub mod config;
pub mod events;
pub mod ffi;
pub mod gateway;
pub mod models;
pub mod rest;
pub mod state;
pub mod zlib;

pub use ffi::*;

#[cfg(test)]
mod tests {
    use std::collections::HashMap;
    use std::ffi::{c_char, c_void, CStr, CString};
    use std::sync::Mutex;

    use base64::engine::general_purpose::STANDARD as BASE64_STANDARD;
    use base64::Engine;
    use flate2::{Compress, Compression, FlushCompress};
    use serde_json::{json, Value};

    use crate::audio::process_audio_rms_db;
    use crate::config::{
        build_engine_info, encode_reaction_emoji, super_properties_base64, SuperProperties,
        USER_AGENT,
    };
    use crate::events::{emit_event, OutboundEvent};
    use crate::ffi::{
        dpc_engine_info_json, dpc_init, dpc_process_audio_rms_db, dpc_string_free,
        dpc_super_properties_base64,
    };
    use crate::gateway::{
        build_identify_payload, build_lazy_guild_subscribe_payload, build_presence_update_payload,
        build_voice_state_payload,
    };
    use crate::models::{
        apply_guild_member_list_update, parse_message, parse_ready_payload, MemberDto,
    };
    use crate::rest::parse_login_response_body;
    use crate::zlib::{ZlibStreamInflater, ZLIB_SUFFIX};

    #[test]
    fn test_engine_info_json_ffi_and_schema() {
        let ptr = dpc_engine_info_json();
        assert!(!ptr.is_null());
        let raw = unsafe { CStr::from_ptr(ptr) }.to_str().unwrap().to_string();
        dpc_string_free(ptr);

        let v: Value = serde_json::from_str(&raw).expect("valid engine info JSON");
        assert_eq!(v["engine"], "discord_pc_core (Rust)");
        assert_eq!(v["version"], "8.0.0");
        assert_eq!(v["target"], std::env::consts::ARCH);
        assert_eq!(v["protocol"], "Discord Gateway v9 (zlib-stream) + REST v9");
        assert_eq!(v["identity"], "Windows 11 · Discord Client 1.0.9256");

        let info = build_engine_info();
        assert_eq!(info.version, "8.0.0");
    }

    #[test]
    fn test_super_properties_base64_ffi() {
        let ch = CString::new("canary").unwrap();
        let ptr = dpc_super_properties_base64(ch.as_ptr());
        assert!(!ptr.is_null());
        let b64 = unsafe { CStr::from_ptr(ptr) }.to_str().unwrap().to_string();
        dpc_string_free(ptr);

        assert_eq!(b64, super_properties_base64("canary"));
        let decoded = BASE64_STANDARD
            .decode(b64.as_bytes())
            .expect("valid base64");
        let props: SuperProperties =
            serde_json::from_slice(&decoded).expect("valid super properties JSON");

        assert_eq!(props.os, "Windows");
        assert_eq!(props.browser, "Discord Client");
        assert_eq!(props.release_channel, "canary");
        assert_eq!(props.client_version, "1.0.9256");
        assert_eq!(props.os_version, "10.0.22631");
        assert_eq!(props.os_arch, "x64");
        assert_eq!(props.app_arch, "x64");
        assert_eq!(props.system_locale, "es-ES");
        assert_eq!(props.browser_user_agent, USER_AGENT);
        assert_eq!(props.browser_version, "37.6.1");
        assert_eq!(props.client_build_number, 694427);
        assert_eq!(props.native_build_number, 54821);
        assert_eq!(props.client_event_source, None);
    }

    #[test]
    fn test_zlib_stream_incremental_and_split_frames() {
        let mut compressor = Compress::new(Compression::default(), true);
        let mut inflater = ZlibStreamInflater::new();

        let messages = vec![
            json!({"op": 10, "d": {"heartbeat_interval": 41250}}).to_string(),
            json!({"op": 0, "s": 1, "t": "READY", "d": {"session_id": "abc123", "padding": "x".repeat(12000)}}).to_string(),
            json!({"op": 11}).to_string(),
        ];

        for original in messages {
            let input = original.as_bytes();
            let mut compressed = vec![0u8; input.len() + 256];
            let before_out = compressor.total_out();
            compressor
                .compress(input, &mut compressed, FlushCompress::Sync)
                .expect("compress sync flush");
            let written = (compressor.total_out() - before_out) as usize;
            compressed.truncate(written);
            assert!(compressed.ends_with(&ZLIB_SUFFIX));

            // Split into two WebSocket frames to verify incremental buffering
            let mid = compressed.len() / 2;
            let first = inflater.push_frame(&compressed[..mid]).expect("part 1");
            assert!(first.is_none());
            let second = inflater.push_frame(&compressed[mid..]).expect("part 2");
            assert_eq!(second.as_deref(), Some(original.as_str()));
        }
    }

    #[test]
    fn test_ready_payload_parsing_v9_and_classic() {
        let ready = json!({
            "session_id": "sess_999",
            "resume_gateway_url": "wss://gateway-us-east1-b.discord.gg",
            "user": {
                "id": "10001",
                "username": "alice",
                "global_name": "Alice PC",
                "avatar": "a_12345",
                "discriminator": "0"
            },
            "users": [
                {
                    "id": "20002",
                    "username": "bob",
                    "global_name": "Bob Builder",
                    "avatar": "deadbeef"
                }
            ],
            "guilds": [
                {
                    "id": "5001",
                    "member_count": 42,
                    "properties": {
                        "name": "Rust HQ",
                        "icon": "iconhash1"
                    },
                    "roles": [
                        { "id": "r1", "name": "Maintainer" },
                        { "id": "5001", "name": "@everyone" }
                    ],
                    "channels": [
                        { "id": "c2", "name": "voice-lounge", "type": 2, "position": 2 },
                        { "id": "c1", "name": "general", "type": 0, "position": 1, "topic": "Welcome" }
                    ],
                    "members": [
                        {
                            "user": { "id": "20002", "username": "bob", "global_name": "Bob Builder", "avatar": "deadbeef" },
                            "nick": "Bobby",
                            "roles": ["r1"]
                        }
                    ]
                }
            ],
            "private_channels": [
                {
                    "id": "dm_1",
                    "type": 1,
                    "recipient_ids": ["20002"],
                    "last_message_id": "999999"
                }
            ],
            "merged_presences": {
                "friends": [
                    { "user_id": "20002", "status": "dnd" }
                ],
                "guilds": []
            }
        });

        let parsed = parse_ready_payload(&ready).expect("READY should parse");
        assert_eq!(parsed.session_id, "sess_999");
        assert_eq!(parsed.user.id, "10001");
        assert_eq!(
            parsed.user.avatar_url.as_deref(),
            Some("https://cdn.discordapp.com/avatars/10001/a_12345.gif?size=128")
        );
        assert_eq!(parsed.guilds.len(), 1);
        assert_eq!(parsed.guilds[0].name, "Rust HQ");
        assert_eq!(parsed.guilds[0].channels[0].name, "general");
        assert_eq!(parsed.guilds[0].channels[1].name, "voice-lounge");
        assert_eq!(parsed.dms.len(), 1);
        assert_eq!(parsed.dms[0].name, "Bob Builder");
        assert_eq!(parsed.dms[0].recipient_username, "bob");
        assert_eq!(
            parsed.presences.get("20002").map(String::as_str),
            Some("dnd")
        );

        let guild_members = parsed.members_by_guild.get("5001").expect("members");
        assert_eq!(guild_members.len(), 1);
        assert_eq!(guild_members[0].display_name, "Bobby");
        assert_eq!(guild_members[0].status, "dnd");
        assert_eq!(guild_members[0].role_name.as_deref(), Some("Maintainer"));
    }

    #[test]
    fn test_message_parsing_full_fields() {
        let raw_msg = json!({
            "id": "m100",
            "channel_id": "c1",
            "content": "Hello native Discord!",
            "timestamp": "2026-12-14T17:00:00.000000+00:00",
            "edited_timestamp": "2026-12-14T17:01:00.000000+00:00",
            "author": {
                "id": "10001",
                "username": "alice",
                "global_name": "Alice",
                "avatar": "abc",
                "bot": false
            },
            "attachments": [
                {
                    "id": "att1",
                    "filename": "shot.png",
                    "url": "https://cdn.discordapp.com/attachments/c1/att1/shot.png",
                    "content_type": "image/png",
                    "width": 1920,
                    "height": 1080,
                    "size": 123456
                }
            ],
            "embeds": [
                {
                    "title": "Rust Core",
                    "description": "Zero WebView",
                    "url": "https://discord.com",
                    "color": 5793266,
                    "thumbnail": { "url": "https://example.com/t.png" },
                    "image": { "url": "https://example.com/i.png" }
                }
            ],
            "reactions": [
                { "emoji": { "name": "🔥", "id": null }, "count": 3, "me": true },
                { "emoji": { "name": "rust", "id": "777" }, "count": 2, "me": false }
            ],
            "referenced_message": {
                "author": { "id": "20002", "username": "bob", "global_name": "Bob" },
                "content": "Previous message"
            }
        });

        let msg = parse_message(&raw_msg).expect("message should parse");
        assert_eq!(msg.id, "m100");
        assert!(msg.edited);
        assert_eq!(msg.author_name, "Alice");
        assert_eq!(msg.attachments.len(), 1);
        assert_eq!(msg.attachments[0].width, Some(1920));
        assert_eq!(msg.embeds.len(), 1);
        assert_eq!(msg.embeds[0].color, Some(5793266));
        assert_eq!(msg.reactions.len(), 2);
        assert_eq!(msg.reactions[0].emoji, "🔥");
        assert!(msg.reactions[0].me);
        assert_eq!(msg.reactions[1].emoji, "rust:777");
        assert_eq!(msg.referenced_author.as_deref(), Some("Bob"));
        assert_eq!(msg.referenced_content.as_deref(), Some("Previous message"));
    }

    #[test]
    fn test_guild_member_list_update_parsing() {
        let mut members: Vec<MemberDto> = Vec::new();
        let presences = HashMap::new();
        let mut roles = HashMap::new();
        roles.insert("r_admin".to_string(), "Admin".to_string());

        let payload = json!({
            "guild_id": "5001",
            "ops": [
                {
                    "op": "SYNC",
                    "items": [
                        { "group": { "id": "r_admin", "count": 1 } },
                        {
                            "member": {
                                "user": { "id": "30003", "username": "charlie", "global_name": "Charlie" },
                                "roles": ["r_admin"],
                                "presence": { "status": "online" }
                            }
                        }
                    ]
                }
            ]
        });

        let gid = apply_guild_member_list_update(&payload, &mut members, &presences, Some(&roles));
        assert_eq!(gid.as_deref(), Some("5001"));
        assert_eq!(members.len(), 1);
        assert_eq!(members[0].username, "charlie");
        assert_eq!(members[0].status, "online");
        assert_eq!(members[0].role_name.as_deref(), Some("Admin"));
    }

    #[test]
    fn test_audio_rms_dsp_and_ffi() {
        // Silence -> -80 dB, gate closed
        let silence = [0.0f32; 256];
        let (db_silent, open_silent) = process_audio_rms_db(&silence, 1.0, -45.0);
        assert_eq!(db_silent, -80.0);
        assert!(!open_silent);

        // Full-scale square wave -> 0 dB, gate open
        let loud = [1.0f32; 128];
        let mut gate_open = false;
        let db_loud = dpc_process_audio_rms_db(
            loud.as_ptr(),
            loud.len() as i32,
            1.0,
            -45.0,
            &mut gate_open as *mut bool,
        );
        assert!((db_loud - 0.0).abs() < 0.01);
        assert!(gate_open);

        // Half-scale (~ -6.02 dB) with 2x gain -> 0 dB
        let half = [0.5f32; 65]; // non-multiple-of-4 length tests remainder path
        let (db_boosted, open_boosted) = process_audio_rms_db(&half, 2.0, -10.0);
        assert!((db_boosted - 0.0).abs() < 0.05);
        assert!(open_boosted);

        // Null pointer safety
        let mut gate_null = true;
        let db_null =
            dpc_process_audio_rms_db(std::ptr::null(), 0, 1.0, -45.0, &mut gate_null as *mut bool);
        assert_eq!(db_null, -80.0);
        assert!(!gate_null);
    }

    #[test]
    fn test_gateway_builders_and_login_response_parser() {
        let identify = build_identify_payload("tok123", "ptb");
        assert_eq!(identify["op"], 2);
        assert_eq!(identify["d"]["capabilities"], 16381);
        assert_eq!(identify["d"]["properties"]["release_channel"], "ptb");
        assert_eq!(identify["d"]["properties"]["browser"], "Discord Client");

        let sub = build_lazy_guild_subscribe_payload("5001", "c1");
        assert_eq!(sub["op"], 14);
        assert_eq!(sub["d"]["channels"]["c1"], json!([[0, 99]]));

        let pres = build_presence_update_payload("dnd", 0, "Xcode", "Building v8", "Native Rust");
        assert_eq!(pres["op"], 3);
        assert_eq!(pres["d"]["status"], "dnd");
        assert_eq!(pres["d"]["activities"][0]["name"], "Xcode");

        let voice = build_voice_state_payload(Some("5001"), Some("c2"), true, false);
        assert_eq!(voice["op"], 4);
        assert_eq!(voice["d"]["self_mute"], true);

        let ok_login = parse_login_response_body(200, &json!({"token": "secret.tok"}));
        assert!(ok_login.ok);
        assert_eq!(ok_login.token.as_deref(), Some("secret.tok"));

        let mfa_login = parse_login_response_body(200, &json!({"mfa": true, "ticket": "tkt_1"}));
        assert!(!mfa_login.ok);
        assert!(mfa_login.mfa_required);
        assert_eq!(mfa_login.ticket.as_deref(), Some("tkt_1"));

        let captcha_login =
            parse_login_response_body(400, &json!({"captcha_key": ["captcha-required"]}));
        assert!(captcha_login.captcha_required);

        assert_eq!(encode_reaction_emoji("🔥"), "%F0%9F%94%A5");
        assert_eq!(encode_reaction_emoji("<:rust:777>"), "rust:777");
    }

    #[test]
    fn test_ffi_event_callback_serialization() {
        extern "C" fn capture_cb(event_json: *const c_char, ctx: *mut c_void) {
            if event_json.is_null() || ctx.is_null() {
                return;
            }
            let s = unsafe { CStr::from_ptr(event_json) }
                .to_string_lossy()
                .into_owned();
            let store = unsafe { &*(ctx as *const Mutex<Vec<String>>) };
            store.lock().unwrap().push(s);
        }

        let captured = Box::new(Mutex::new(Vec::<String>::new()));
        let ctx_ptr = (&*captured as *const Mutex<Vec<String>>) as *mut c_void;

        dpc_init(Some(capture_cb), ctx_ptr);
        emit_event(&OutboundEvent::GatewayState {
            state: "connected".to_string(),
            detail: "OK".to_string(),
            ping_ms: 42,
        });
        emit_event(&OutboundEvent::MessageDelete {
            channel_id: "c1".to_string(),
            message_id: "m1".to_string(),
        });
        // Detach callback before dropping `captured`
        dpc_init(None, std::ptr::null_mut());

        let events = captured.lock().unwrap();
        assert_eq!(events.len(), 2);

        let e0: Value = serde_json::from_str(&events[0]).unwrap();
        assert_eq!(e0["type"], "gateway_state");
        assert_eq!(e0["state"], "connected");
        assert_eq!(e0["ping_ms"], 42);

        let e1: Value = serde_json::from_str(&events[1]).unwrap();
        assert_eq!(e1["type"], "message_delete");
        assert_eq!(e1["channel_id"], "c1");
        assert_eq!(e1["message_id"], "m1");
    }
}
