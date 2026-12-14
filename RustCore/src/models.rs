use std::collections::HashMap;

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::config::DISCORD_CDN_BASE;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct UserDto {
    pub id: String,
    pub username: String,
    pub global_name: Option<String>,
    pub avatar_url: Option<String>,
    pub discriminator: Option<String>,
    pub status: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ChannelDto {
    pub id: String,
    pub guild_id: Option<String>,
    pub name: String,
    pub kind: i32,
    pub position: i32,
    pub parent_id: Option<String>,
    pub topic: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct GuildDto {
    pub id: String,
    pub name: String,
    pub icon_url: Option<String>,
    pub member_count: i64,
    pub channels: Vec<ChannelDto>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct DmChannelDto {
    pub id: String,
    pub name: String,
    pub recipient_username: String,
    pub avatar_url: Option<String>,
    pub last_message_id: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct AttachmentDto {
    pub id: String,
    pub filename: String,
    pub url: String,
    pub content_type: Option<String>,
    pub width: Option<i32>,
    pub height: Option<i32>,
    pub size: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct EmbedDto {
    pub title: Option<String>,
    pub description: Option<String>,
    pub url: Option<String>,
    pub color: Option<i64>,
    pub thumbnail_url: Option<String>,
    pub image_url: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct ReactionDto {
    pub emoji: String,
    pub count: i32,
    pub me: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct MessageDto {
    pub id: String,
    pub channel_id: String,
    pub content: String,
    pub timestamp: String,
    pub edited: bool,
    pub author_id: String,
    pub author_name: String,
    pub author_avatar_url: Option<String>,
    pub author_bot: bool,
    pub attachments: Vec<AttachmentDto>,
    pub embeds: Vec<EmbedDto>,
    pub reactions: Vec<ReactionDto>,
    pub referenced_author: Option<String>,
    pub referenced_content: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct MemberDto {
    pub id: String,
    pub username: String,
    pub display_name: String,
    pub avatar_url: Option<String>,
    pub status: String,
    pub role_name: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct LoginResultDto {
    pub ok: bool,
    pub token: Option<String>,
    pub mfa_required: bool,
    pub ticket: Option<String>,
    pub captcha_required: bool,
    pub error: Option<String>,
}

#[derive(Debug, Clone)]
pub struct CachedUser {
    #[allow(dead_code)]
    pub id: String,
    pub username: String,
    pub global_name: Option<String>,
    pub avatar_url: Option<String>,
}

#[derive(Debug, Clone)]
pub struct ParsedReady {
    pub session_id: String,
    pub resume_gateway_url: Option<String>,
    pub user: UserDto,
    pub guilds: Vec<GuildDto>,
    pub dms: Vec<DmChannelDto>,
    pub presences: HashMap<String, String>,
    pub users_cache: HashMap<String, CachedUser>,
    pub roles_by_guild: HashMap<String, HashMap<String, String>>,
    pub members_by_guild: HashMap<String, Vec<MemberDto>>,
}

pub fn user_avatar_url(user_id: &str, avatar_hash: Option<&str>) -> Option<String> {
    let hash = avatar_hash.map(str::trim).filter(|s| !s.is_empty())?;
    let ext = if hash.starts_with("a_") { "gif" } else { "png" };
    Some(format!(
        "{}/avatars/{}/{}.{}?size=128",
        DISCORD_CDN_BASE, user_id, hash, ext
    ))
}

pub fn guild_icon_url(guild_id: &str, icon_hash: Option<&str>) -> Option<String> {
    let hash = icon_hash.map(str::trim).filter(|s| !s.is_empty())?;
    let ext = if hash.starts_with("a_") { "gif" } else { "png" };
    Some(format!(
        "{}/icons/{}/{}.{}?size=128",
        DISCORD_CDN_BASE, guild_id, hash, ext
    ))
}

pub fn channel_icon_url(channel_id: &str, icon_hash: Option<&str>) -> Option<String> {
    let hash = icon_hash.map(str::trim).filter(|s| !s.is_empty())?;
    Some(format!(
        "{}/channel-icons/{}/{}.png?size=128",
        DISCORD_CDN_BASE, channel_id, hash
    ))
}

pub fn normalize_status(raw: Option<&str>) -> String {
    match raw.map(str::trim).unwrap_or("offline") {
        "online" => "online".to_string(),
        "idle" => "idle".to_string(),
        "dnd" => "dnd".to_string(),
        _ => "offline".to_string(),
    }
}

fn opt_str(v: &Value, key: &str) -> Option<String> {
    v.get(key)
        .and_then(|x| x.as_str())
        .map(|s| s.to_string())
        .filter(|s| !s.is_empty())
}

fn display_name_from_user_value(user: &Value) -> String {
    opt_str(user, "global_name")
        .or_else(|| opt_str(user, "username"))
        .unwrap_or_else(|| "Unknown".to_string())
}

pub fn parse_channel(v: &Value, default_guild_id: Option<&str>) -> Option<ChannelDto> {
    let id = opt_str(v, "id")?;
    let guild_id = opt_str(v, "guild_id").or_else(|| default_guild_id.map(str::to_string));
    let name = v
        .get("name")
        .and_then(|x| x.as_str())
        .unwrap_or("")
        .to_string();
    let kind = v.get("type").and_then(|x| x.as_i64()).unwrap_or(0) as i32;
    let position = v.get("position").and_then(|x| x.as_i64()).unwrap_or(0) as i32;
    let parent_id = opt_str(v, "parent_id");
    let topic = opt_str(v, "topic");

    Some(ChannelDto {
        id,
        guild_id,
        name,
        kind,
        position,
        parent_id,
        topic,
    })
}

pub fn parse_channels_array(v: &Value, default_guild_id: Option<&str>) -> Vec<ChannelDto> {
    let mut channels: Vec<ChannelDto> = v
        .as_array()
        .map(|arr| {
            arr.iter()
                .filter_map(|item| parse_channel(item, default_guild_id))
                .collect()
        })
        .unwrap_or_default();
    channels.sort_by(|a, b| a.position.cmp(&b.position).then_with(|| a.id.cmp(&b.id)));
    channels
}

pub fn parse_message(v: &Value) -> Option<MessageDto> {
    let id = opt_str(v, "id")?;
    let channel_id = opt_str(v, "channel_id")?;
    let content = v
        .get("content")
        .and_then(|x| x.as_str())
        .unwrap_or("")
        .to_string();
    let timestamp = v
        .get("timestamp")
        .and_then(|x| x.as_str())
        .unwrap_or("")
        .to_string();
    let edited = v
        .get("edited_timestamp")
        .map(|x| !x.is_null())
        .unwrap_or(false);

    let author = v.get("author");
    let author_id = author
        .and_then(|a| opt_str(a, "id"))
        .unwrap_or_else(|| "0".to_string());
    let author_name = author
        .map(display_name_from_user_value)
        .unwrap_or_else(|| "Discord".to_string());
    let author_avatar_url = author.and_then(|a| {
        let hash = a.get("avatar").and_then(|x| x.as_str());
        user_avatar_url(&author_id, hash)
    });
    let author_bot = author
        .and_then(|a| a.get("bot"))
        .and_then(|x| x.as_bool())
        .unwrap_or(false);

    let attachments = v
        .get("attachments")
        .and_then(|x| x.as_array())
        .map(|arr| {
            arr.iter()
                .filter_map(|att| {
                    let att_id = opt_str(att, "id")?;
                    let filename = att
                        .get("filename")
                        .and_then(|x| x.as_str())
                        .unwrap_or("file")
                        .to_string();
                    let url = opt_str(att, "url")?;
                    Some(AttachmentDto {
                        id: att_id,
                        filename,
                        url,
                        content_type: opt_str(att, "content_type"),
                        width: att.get("width").and_then(|x| x.as_i64()).map(|n| n as i32),
                        height: att.get("height").and_then(|x| x.as_i64()).map(|n| n as i32),
                        size: att.get("size").and_then(|x| x.as_i64()).unwrap_or(0),
                    })
                })
                .collect()
        })
        .unwrap_or_default();

    let embeds = v
        .get("embeds")
        .and_then(|x| x.as_array())
        .map(|arr| {
            arr.iter()
                .map(|emb| EmbedDto {
                    title: opt_str(emb, "title"),
                    description: opt_str(emb, "description"),
                    url: opt_str(emb, "url"),
                    color: emb.get("color").and_then(|x| x.as_i64()),
                    thumbnail_url: emb
                        .get("thumbnail")
                        .and_then(|t| opt_str(t, "url").or_else(|| opt_str(t, "proxy_url"))),
                    image_url: emb
                        .get("image")
                        .and_then(|i| opt_str(i, "url").or_else(|| opt_str(i, "proxy_url"))),
                })
                .collect()
        })
        .unwrap_or_default();

    let reactions = v
        .get("reactions")
        .and_then(|x| x.as_array())
        .map(|arr| {
            arr.iter()
                .filter_map(|r| {
                    let emoji_obj = r.get("emoji")?;
                    let name = opt_str(emoji_obj, "name")?;
                    let emoji = match opt_str(emoji_obj, "id") {
                        Some(eid) => format!("{}:{}", name, eid),
                        None => name,
                    };
                    let count = r.get("count").and_then(|x| x.as_i64()).unwrap_or(1) as i32;
                    let me = r.get("me").and_then(|x| x.as_bool()).unwrap_or(false);
                    Some(ReactionDto { emoji, count, me })
                })
                .collect()
        })
        .unwrap_or_default();

    let referenced = v.get("referenced_message").filter(|x| x.is_object());
    let referenced_author = referenced
        .and_then(|rm| rm.get("author"))
        .map(display_name_from_user_value);
    let referenced_content = referenced.and_then(|rm| {
        rm.get("content")
            .and_then(|c| c.as_str())
            .map(|s| s.to_string())
    });

    Some(MessageDto {
        id,
        channel_id,
        content,
        timestamp,
        edited,
        author_id,
        author_name,
        author_avatar_url,
        author_bot,
        attachments,
        embeds,
        reactions,
        referenced_author,
        referenced_content,
    })
}

fn collect_presences_from_array(arr: &[Value], presences: &mut HashMap<String, String>) {
    for p in arr {
        let user_id = p
            .get("user")
            .and_then(|u| opt_str(u, "id"))
            .or_else(|| opt_str(p, "user_id"));
        if let Some(uid) = user_id {
            let status = normalize_status(p.get("status").and_then(|s| s.as_str()));
            presences.insert(uid, status);
        }
    }
}

pub fn extract_merged_presences(d: &Value) -> HashMap<String, String> {
    let mut presences = HashMap::new();

    if let Some(arr) = d.get("presences").and_then(|x| x.as_array()) {
        collect_presences_from_array(arr, &mut presences);
    }

    if let Some(merged) = d.get("merged_presences") {
        if let Some(friends) = merged.get("friends").and_then(|x| x.as_array()) {
            collect_presences_from_array(friends, &mut presences);
        }
        if let Some(guild_lists) = merged.get("guilds").and_then(|x| x.as_array()) {
            for guild_pres in guild_lists {
                if let Some(arr) = guild_pres.as_array() {
                    collect_presences_from_array(arr, &mut presences);
                }
            }
        }
    }

    presences
}

pub fn parse_member_object(
    member_val: &Value,
    presences: &HashMap<String, String>,
    roles_map: Option<&HashMap<String, String>>,
    fallback_role_name: Option<&str>,
) -> Option<MemberDto> {
    let user = member_val.get("user")?;
    let id = opt_str(user, "id")?;
    let username = opt_str(user, "username").unwrap_or_else(|| "unknown".to_string());
    let nick = opt_str(member_val, "nick");
    let global_name = opt_str(user, "global_name");
    let display_name = nick.or(global_name).unwrap_or_else(|| username.clone());
    let avatar_url = user_avatar_url(&id, user.get("avatar").and_then(|x| x.as_str()));

    let inline_status = member_val
        .get("presence")
        .and_then(|p| p.get("status"))
        .and_then(|s| s.as_str());
    let status = if let Some(st) = inline_status {
        normalize_status(Some(st))
    } else if let Some(st) = presences.get(&id) {
        st.clone()
    } else {
        "offline".to_string()
    };

    let role_name = member_val
        .get("roles")
        .and_then(|r| r.as_array())
        .and_then(|role_ids| {
            let map = roles_map?;
            role_ids
                .iter()
                .filter_map(|rid| rid.as_str())
                .find_map(|rid| map.get(rid).cloned())
        })
        .or_else(|| fallback_role_name.map(str::to_string));

    Some(MemberDto {
        id,
        username,
        display_name,
        avatar_url,
        status,
        role_name,
    })
}

pub fn parse_ready_payload(d: &Value) -> Result<ParsedReady, String> {
    let session_id = opt_str(d, "session_id").unwrap_or_default();
    let resume_gateway_url = opt_str(d, "resume_gateway_url");

    let user_val = d
        .get("user")
        .ok_or_else(|| "READY payload missing 'user' object".to_string())?;
    let user_id = opt_str(user_val, "id").ok_or_else(|| "READY user missing 'id'".to_string())?;
    let username = opt_str(user_val, "username").unwrap_or_else(|| "User".to_string());
    let global_name = opt_str(user_val, "global_name");
    let avatar_url = user_avatar_url(&user_id, user_val.get("avatar").and_then(|x| x.as_str()));
    let discriminator = opt_str(user_val, "discriminator");

    let mut presences = extract_merged_presences(d);

    let self_status = d
        .get("sessions")
        .and_then(|s| s.as_array())
        .and_then(|arr| arr.first())
        .and_then(|sess| sess.get("status"))
        .and_then(|s| s.as_str())
        .or_else(|| {
            d.get("user_settings")
                .and_then(|u| u.get("status"))
                .and_then(|s| s.as_str())
        })
        .map(|s| normalize_status(Some(s)))
        .unwrap_or_else(|| "online".to_string());

    presences.insert(user_id.clone(), self_status.clone());

    let user = UserDto {
        id: user_id.clone(),
        username: username.clone(),
        global_name: global_name.clone(),
        avatar_url: avatar_url.clone(),
        discriminator,
        status: self_status,
    };

    // Build user lookup table from READY.users (used by v9 private_channels recipient_ids)
    let mut users_cache: HashMap<String, CachedUser> = HashMap::new();
    users_cache.insert(
        user_id.clone(),
        CachedUser {
            id: user_id,
            username,
            global_name,
            avatar_url,
        },
    );

    if let Some(users_arr) = d.get("users").and_then(|x| x.as_array()) {
        for u in users_arr {
            if let Some(uid) = opt_str(u, "id") {
                let uname = opt_str(u, "username").unwrap_or_else(|| "User".to_string());
                let gname = opt_str(u, "global_name");
                let av = user_avatar_url(&uid, u.get("avatar").and_then(|x| x.as_str()));
                users_cache.insert(
                    uid.clone(),
                    CachedUser {
                        id: uid,
                        username: uname,
                        global_name: gname,
                        avatar_url: av,
                    },
                );
            }
        }
    }

    // Parse guilds (supporting both flat guild objects and v9 `guild.properties` wrapper)
    let mut guilds = Vec::new();
    let mut roles_by_guild: HashMap<String, HashMap<String, String>> = HashMap::new();
    let mut members_by_guild: HashMap<String, Vec<MemberDto>> = HashMap::new();

    if let Some(guilds_arr) = d.get("guilds").and_then(|x| x.as_array()) {
        for g in guilds_arr {
            let props = g.get("properties").filter(|p| p.is_object()).unwrap_or(g);
            let Some(gid) = opt_str(g, "id").or_else(|| opt_str(props, "id")) else {
                continue;
            };
            let name = opt_str(props, "name")
                .or_else(|| opt_str(g, "name"))
                .unwrap_or_else(|| "Server".to_string());
            let icon_hash = props
                .get("icon")
                .and_then(|x| x.as_str())
                .or_else(|| g.get("icon").and_then(|x| x.as_str()));
            let icon_url = guild_icon_url(&gid, icon_hash);
            let member_count = g
                .get("member_count")
                .and_then(|x| x.as_i64())
                .or_else(|| props.get("member_count").and_then(|x| x.as_i64()))
                .unwrap_or(0);

            if let Some(guild_pres) = g.get("presences").and_then(|x| x.as_array()) {
                collect_presences_from_array(guild_pres, &mut presences);
            }

            let mut role_map = HashMap::new();
            if let Some(roles_arr) = g.get("roles").and_then(|x| x.as_array()) {
                for role in roles_arr {
                    if let (Some(rid), Some(rname)) = (opt_str(role, "id"), opt_str(role, "name")) {
                        if rname != "@everyone" {
                            role_map.insert(rid, rname);
                        }
                    }
                }
            }

            let channels = g
                .get("channels")
                .map(|c| parse_channels_array(c, Some(&gid)))
                .unwrap_or_default();

            if let Some(members_arr) = g.get("members").and_then(|x| x.as_array()) {
                let mut parsed_members = Vec::new();
                for m in members_arr {
                    if let Some(user_obj) = m.get("user") {
                        if let Some(uid) = opt_str(user_obj, "id") {
                            users_cache
                                .entry(uid.clone())
                                .or_insert_with(|| CachedUser {
                                    id: uid.clone(),
                                    username: opt_str(user_obj, "username")
                                        .unwrap_or_else(|| "User".to_string()),
                                    global_name: opt_str(user_obj, "global_name"),
                                    avatar_url: user_avatar_url(
                                        &uid,
                                        user_obj.get("avatar").and_then(|x| x.as_str()),
                                    ),
                                });
                        }
                    }
                    if let Some(dto) = parse_member_object(m, &presences, Some(&role_map), None) {
                        parsed_members.push(dto);
                    }
                }
                if !parsed_members.is_empty() {
                    members_by_guild.insert(gid.clone(), parsed_members);
                }
            }

            roles_by_guild.insert(gid.clone(), role_map);

            guilds.push(GuildDto {
                id: gid,
                name,
                icon_url,
                member_count,
                channels,
            });
        }
    }

    // Parse private_channels (DM type 1 & Group DM type 3), resolving both inline recipients and recipient_ids
    let mut dms = Vec::new();
    if let Some(priv_arr) = d.get("private_channels").and_then(|x| x.as_array()) {
        for ch in priv_arr {
            let Some(cid) = opt_str(ch, "id") else {
                continue;
            };
            let ch_type = ch.get("type").and_then(|x| x.as_i64()).unwrap_or(1);
            if ch_type != 1 && ch_type != 3 {
                continue;
            }

            let mut resolved_recipients: Vec<CachedUser> = Vec::new();

            if let Some(recs) = ch.get("recipients").and_then(|x| x.as_array()) {
                for r in recs {
                    if let Some(rid) = opt_str(r, "id") {
                        let uname = opt_str(r, "username").unwrap_or_else(|| "User".to_string());
                        let gname = opt_str(r, "global_name");
                        let av = user_avatar_url(&rid, r.get("avatar").and_then(|x| x.as_str()));
                        let cached = CachedUser {
                            id: rid.clone(),
                            username: uname,
                            global_name: gname,
                            avatar_url: av,
                        };
                        users_cache.entry(rid).or_insert_with(|| cached.clone());
                        resolved_recipients.push(cached);
                    }
                }
            } else if let Some(rec_ids) = ch.get("recipient_ids").and_then(|x| x.as_array()) {
                for rid_val in rec_ids {
                    if let Some(rid) = rid_val.as_str() {
                        if let Some(cached) = users_cache.get(rid) {
                            resolved_recipients.push(cached.clone());
                        } else {
                            resolved_recipients.push(CachedUser {
                                id: rid.to_string(),
                                username: format!("User {}", &rid[..rid.len().min(6)]),
                                global_name: None,
                                avatar_url: None,
                            });
                        }
                    }
                }
            }

            let explicit_name = opt_str(ch, "name");
            let name = if let Some(n) = explicit_name {
                n
            } else if resolved_recipients.len() == 1 {
                resolved_recipients[0]
                    .global_name
                    .clone()
                    .unwrap_or_else(|| resolved_recipients[0].username.clone())
            } else if !resolved_recipients.is_empty() {
                resolved_recipients
                    .iter()
                    .map(|r| r.global_name.as_deref().unwrap_or(&r.username))
                    .collect::<Vec<_>>()
                    .join(", ")
            } else {
                "Direct Message".to_string()
            };

            let recipient_username = resolved_recipients
                .first()
                .map(|r| r.username.clone())
                .unwrap_or_else(|| name.clone());

            let avatar_url = channel_icon_url(&cid, ch.get("icon").and_then(|x| x.as_str()))
                .or_else(|| {
                    resolved_recipients
                        .first()
                        .and_then(|r| r.avatar_url.clone())
                });

            let last_message_id = opt_str(ch, "last_message_id");

            dms.push(DmChannelDto {
                id: cid,
                name,
                recipient_username,
                avatar_url,
                last_message_id,
            });
        }
    }

    // Sort DMs by last_message_id descending so recent chats appear first
    dms.sort_by(|a, b| {
        let a_id = a
            .last_message_id
            .as_deref()
            .and_then(|s| s.parse::<u64>().ok())
            .unwrap_or(0);
        let b_id = b
            .last_message_id
            .as_deref()
            .and_then(|s| s.parse::<u64>().ok())
            .unwrap_or(0);
        b_id.cmp(&a_id).then_with(|| a.id.cmp(&b.id))
    });

    Ok(ParsedReady {
        session_id,
        resume_gateway_url,
        user,
        guilds,
        dms,
        presences,
        users_cache,
        roles_by_guild,
        members_by_guild,
    })
}

/// Parses `GUILD_MEMBER_LIST_UPDATE` ops and merges them into an existing member list.
/// Returns `Some((guild_id, updated_members))` if members were parsed or updated.
pub fn apply_guild_member_list_update(
    d: &Value,
    existing: &mut Vec<MemberDto>,
    presences: &HashMap<String, String>,
    roles_map: Option<&HashMap<String, String>>,
) -> Option<String> {
    let guild_id = opt_str(d, "guild_id")?;
    let ops = d.get("ops").and_then(|x| x.as_array())?;

    let mut changed = false;
    let mut current_group_label: Option<String> = None;

    for op_obj in ops {
        let op_name = op_obj.get("op").and_then(|x| x.as_str()).unwrap_or("");
        match op_name {
            "SYNC" => {
                if let Some(items) = op_obj.get("items").and_then(|x| x.as_array()) {
                    let mut synced = Vec::new();
                    for item in items {
                        if let Some(group) = item.get("group") {
                            let group_id = opt_str(group, "id");
                            current_group_label = group_id.and_then(|gid| match gid.as_str() {
                                "online" => Some("Online".to_string()),
                                "offline" => Some("Offline".to_string()),
                                other => roles_map.and_then(|m| m.get(other).cloned()).or(None),
                            });
                            continue;
                        }
                        if let Some(member_val) = item.get("member") {
                            if let Some(dto) = parse_member_object(
                                member_val,
                                presences,
                                roles_map,
                                current_group_label.as_deref(),
                            ) {
                                synced.push(dto);
                            }
                        }
                    }
                    if !synced.is_empty() {
                        // Merge into existing while preserving uniqueness by user id
                        let mut by_id: HashMap<String, MemberDto> = HashMap::new();
                        let mut order: Vec<String> = Vec::new();
                        for m in synced {
                            if !by_id.contains_key(&m.id) {
                                order.push(m.id.clone());
                            }
                            by_id.insert(m.id.clone(), m);
                        }
                        for m in existing.drain(..) {
                            if !by_id.contains_key(&m.id) {
                                order.push(m.id.clone());
                                by_id.insert(m.id.clone(), m);
                            }
                        }
                        for id in order {
                            if let Some(m) = by_id.remove(&id) {
                                existing.push(m);
                            }
                        }
                        changed = true;
                    }
                }
            }
            "INSERT" | "UPDATE" => {
                if let Some(member_val) = op_obj.get("item").and_then(|i| i.get("member")) {
                    if let Some(dto) = parse_member_object(member_val, presences, roles_map, None) {
                        if let Some(slot) = existing.iter_mut().find(|m| m.id == dto.id) {
                            *slot = dto;
                        } else {
                            existing.push(dto);
                        }
                        changed = true;
                    }
                }
            }
            _ => {}
        }
    }

    if changed {
        Some(guild_id)
    } else {
        None
    }
}
