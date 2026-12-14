#ifndef DISCORD_PC_CORE_H
#define DISCORD_PC_CORE_H
#include <stdint.h>
#include <stdbool.h>

typedef void (*dpc_event_callback_t)(const char *event_json, void *ctx);

void dpc_init(dpc_event_callback_t cb, void *ctx);
char *dpc_engine_info_json(void);
char *dpc_super_properties_base64(const char *release_channel);
char *dpc_login_credentials_sync(const char *login, const char *password);
char *dpc_submit_mfa_totp_sync(const char *ticket, const char *code);
void dpc_connect_gateway(const char *token, const char *release_channel);
void dpc_disconnect_gateway(void);
void dpc_request_guild_channels(const char *guild_id);
void dpc_select_channel(const char *guild_id, const char *channel_id);
void dpc_load_messages(const char *channel_id, const char *before_message_id);
void dpc_send_message(const char *channel_id, const char *content, const char *reply_to_id);
void dpc_trigger_typing(const char *channel_id);
void dpc_add_reaction(const char *channel_id, const char *message_id, const char *emoji);
void dpc_delete_message(const char *channel_id, const char *message_id);
void dpc_update_presence(const char *status, int32_t activity_type, const char *app_name, const char *details, const char *state_text);
void dpc_join_voice(const char *guild_id, const char *channel_id, bool self_mute, bool self_deaf);
void dpc_leave_voice(void);
float dpc_process_audio_rms_db(const float *samples, int32_t count, float gain, float gate_db, bool *gate_open_out);
void dpc_string_free(char *ptr);
#endif
