import Combine
import Foundation

private func dpcRustEventCallback(
    _ eventJSON: UnsafePointer<CChar>?,
    _ ctx: UnsafeMutableRawPointer?
) {
    guard let eventJSON else { return }
    let payload = String(cString: eventJSON)
    Task { @MainActor in
        DiscordClientStore.shared.handleRustEventJSON(payload)
    }
}

@MainActor
final class DiscordClientStore: ObservableObject {
    static let shared = DiscordClientStore()

    private static let tokenKeychainAccount = "discord_user_token"

    @Published var authToken: String = ""
    @Published var isAuthenticated: Bool = false
    @Published var isLoggingIn: Bool = false
    @Published var mfaTicket: String? = nil
    @Published var authError: String? = nil

    @Published var connectionState: DPCGatewayConnectionState = .disconnected
    @Published var gatewayPingMs: Int = 0
    @Published var engineInfo: DPCEngineInfo = .fallback

    @Published var currentUser: DPCUser? = nil
    @Published var guilds: [DPCGuild] = []
    @Published var dmChannels: [DPCDMChannel] = []
    @Published var selectedGuildID: String? = nil
    @Published var selectedChannelID: String? = nil

    @Published var messagesByChannel: [String: [DPCMessage]] = [:]
    @Published var membersByGuild: [String: [DPCMember]] = [:]
    @Published var presences: [String: String] = [:]
    @Published var typingUsersByChannel: [String: String] = [:]
    @Published var replyingToMessage: DPCMessage? = nil

    @Published var activeVoiceChannelID: String? = nil
    @Published var activeVoiceGuildID: String? = nil
    @Published var isSelfMuted: Bool = false
    @Published var isSelfDeafened: Bool = false
    @Published var voiceStatusDetail: String = ""
    @Published var lastErrorBanner: String? = nil

    private var hasBootstrapped: Bool = false
    private var rpcObserver: NSObjectProtocol?
    private var lastTypingSentByChannel: [String: Date] = [:]
    private var typingClearTasks: [String: Task<Void, Never>] = [:]
    private var errorDismissTask: Task<Void, Never>?
    private var unreadCount: Int = 0

    private let decoder = JSONDecoder()

    private init() {}

    // MARK: - Computed Helpers

    var selectedGuild: DPCGuild? {
        guard let selectedGuildID else { return nil }
        return guilds.first(where: { $0.id == selectedGuildID })
    }

    var currentChannels: [DPCChannel] {
        guard let guild = selectedGuild else { return [] }
        return guild.channels.sorted { lhs, rhs in
            if lhs.position != rhs.position {
                return lhs.position < rhs.position
            }
            return lhs.id < rhs.id
        }
    }

    var selectedChannelTitle: String {
        if let channelID = selectedChannelID {
            if let guild = selectedGuild,
               let channel = guild.channels.first(where: { $0.id == channelID }) {
                return channel.name
            }
            if let dm = dmChannels.first(where: { $0.id == channelID }) {
                return dm.displayName
            }
        }
        return selectedGuild?.name ?? "Mensajes Directos"
    }

    var selectedChannelTopic: String? {
        guard let channelID = selectedChannelID,
              let guild = selectedGuild,
              let channel = guild.channels.first(where: { $0.id == channelID }) else {
            return nil
        }
        let trimmed = channel.topic?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    var currentMessages: [DPCMessage] {
        guard let selectedChannelID else { return [] }
        return messagesByChannel[selectedChannelID] ?? []
    }

    var currentMembers: [DPCMember] {
        guard let selectedGuildID else { return [] }
        let baseMembers = membersByGuild[selectedGuildID] ?? []
        return baseMembers.map { member in
            var copy = member
            if let liveStatus = presences[member.id], !liveStatus.isEmpty {
                copy.status = liveStatus
            }
            return copy
        }
    }

    // MARK: - Lifecycle & Auth

    func bootstrap() {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true

        dpc_init(dpcRustEventCallback, nil)

        loadEngineInfo()
        installRPCObserver()

        if let savedToken = DesktopSettingsStore.shared.loadKeychainString(account: Self.tokenKeychainAccount) {
            let trimmed = savedToken.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                authToken = trimmed
                isAuthenticated = true
                connectGateway(token: trimmed)
            }
        }
    }

    func loginWithToken(_ token: String) {
        let cleaned = token
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))

        guard !cleaned.isEmpty else {
            authError = "Ingresa un token de Discord válido."
            return
        }

        authError = nil
        mfaTicket = nil
        isLoggingIn = false
        authToken = cleaned
        isAuthenticated = true
        DesktopSettingsStore.shared.saveKeychainString(cleaned, account: Self.tokenKeychainAccount)
        connectGateway(token: cleaned)
    }

    func loginWithCredentials(email: String, password: String) {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            authError = "Ingresa tu correo electrónico y contraseña."
            return
        }

        isLoggingIn = true
        authError = nil
        mfaTicket = nil

        Task.detached(priority: .userInitiated) {
            let json = cleanEmail.withCString { emailPtr in
                password.withCString { passPtr in
                    Self.takeRustString(dpc_login_credentials_sync(emailPtr, passPtr))
                }
            }
            let response = Self.decodeLoginResponse(from: json)

            await MainActor.run {
                let store = DiscordClientStore.shared
                store.isLoggingIn = false

                if response.mfaRequired {
                    if let ticket = response.ticket, !ticket.isEmpty {
                        store.mfaTicket = ticket
                        store.authError = nil
                    } else {
                        store.authError = response.error ?? "Se requiere código 2FA pero no se recibió ticket."
                    }
                    return
                }

                if response.ok, let token = response.token, !token.isEmpty {
                    store.loginWithToken(token)
                    return
                }

                if response.captchaRequired {
                    store.authError = response.error
                        ?? "Discord solicitó captcha de verificación. Usa la pestaña de Token directo para conectar al instante."
                    return
                }

                store.authError = response.error ?? "No se pudo iniciar sesión. Revisa tus credenciales."
            }
        }
    }

    func submitMFACode(_ code: String) {
        guard let ticket = mfaTicket, !ticket.isEmpty else {
            authError = "Sesión 2FA expirada. Inicia sesión nuevamente."
            return
        }

        let cleanCode = code
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
        guard !cleanCode.isEmpty else {
            authError = "Ingresa tu código de autenticación de 6 dígitos."
            return
        }

        isLoggingIn = true
        authError = nil

        Task.detached(priority: .userInitiated) {
            let json = ticket.withCString { ticketPtr in
                cleanCode.withCString { codePtr in
                    Self.takeRustString(dpc_submit_mfa_totp_sync(ticketPtr, codePtr))
                }
            }
            let response = Self.decodeLoginResponse(from: json)

            await MainActor.run {
                let store = DiscordClientStore.shared
                store.isLoggingIn = false

                if response.ok, let token = response.token, !token.isEmpty {
                    store.mfaTicket = nil
                    store.loginWithToken(token)
                } else {
                    store.authError = response.error ?? "Código 2FA incorrecto o expirado."
                }
            }
        }
    }

    func logout() {
        if activeVoiceChannelID != nil {
            leaveVoiceChannel()
        }

        dpc_disconnect_gateway()
        DesktopSettingsStore.shared.deleteKeychainString(account: Self.tokenKeychainAccount)

        for task in typingClearTasks.values {
            task.cancel()
        }
        typingClearTasks.removeAll()
        lastTypingSentByChannel.removeAll()
        errorDismissTask?.cancel()
        errorDismissTask = nil

        authToken = ""
        isAuthenticated = false
        isLoggingIn = false
        mfaTicket = nil
        authError = nil
        connectionState = .disconnected
        gatewayPingMs = 0
        currentUser = nil
        guilds = []
        dmChannels = []
        selectedGuildID = nil
        selectedChannelID = nil
        messagesByChannel = [:]
        membersByGuild = [:]
        presences = [:]
        typingUsersByChannel = [:]
        replyingToMessage = nil
        activeVoiceChannelID = nil
        activeVoiceGuildID = nil
        isSelfMuted = false
        isSelfDeafened = false
        voiceStatusDetail = ""
        lastErrorBanner = nil
        unreadCount = 0

        DiscordUtilsModule.shared.updateBadgeCount(0)
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rust_core",
            status: .standby,
            detail: "Sesión cerrada · listo para conectar"
        )
    }

    func reconnectGateway() {
        guard !authToken.isEmpty else { return }
        dpc_disconnect_gateway()
        connectGateway(token: authToken)
    }

    func dismissErrorBanner() {
        errorDismissTask?.cancel()
        errorDismissTask = nil
        lastErrorBanner = nil
    }

    // MARK: - Navigation & Messaging

    func selectHomeDMs() {
        selectedGuildID = nil
        replyingToMessage = nil

        if let currentID = selectedChannelID,
           dmChannels.contains(where: { $0.id == currentID }) {
            return
        }

        if let firstDM = dmChannels.first {
            selectChannel(firstDM.id)
        } else {
            selectedChannelID = nil
        }
    }

    func selectGuild(_ guildID: String) {
        selectedGuildID = guildID
        replyingToMessage = nil

        let guild = guilds.first(where: { $0.id == guildID })
        if guild == nil || guild?.channels.isEmpty == true {
            guildID.withCString { guildPtr in
                dpc_request_guild_channels(guildPtr)
            }
        }

        if let channels = guild?.channels, !channels.isEmpty {
            let sorted = channels.sorted { $0.position < $1.position }
            if let firstText = sorted.first(where: { $0.isTextLike && !$0.isCategory }) {
                selectChannel(firstText.id)
                return
            }
        }

        selectedChannelID = nil
    }

    func selectChannel(_ channelID: String) {
        guard !channelID.isEmpty else { return }

        if let ownerGuild = guilds.first(where: { $0.channels.contains(where: { $0.id == channelID }) }) {
            selectedGuildID = ownerGuild.id
        } else if dmChannels.contains(where: { $0.id == channelID }) {
            selectedGuildID = nil
        }

        selectedChannelID = channelID
        replyingToMessage = nil

        if unreadCount > 0 {
            unreadCount = 0
            DiscordUtilsModule.shared.updateBadgeCount(0)
        }

        let guildID = selectedGuildID ?? ""
        guildID.withCString { guildPtr in
            channelID.withCString { channelPtr in
                dpc_select_channel(guildPtr, channelPtr)
            }
        }
    }

    func loadOlderMessages() {
        guard let channelID = selectedChannelID, !channelID.isEmpty else { return }
        let beforeID = messagesByChannel[channelID]?.first?.id ?? ""
        channelID.withCString { channelPtr in
            beforeID.withCString { beforePtr in
                dpc_load_messages(channelPtr, beforePtr)
            }
        }
    }

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let channelID = selectedChannelID, !channelID.isEmpty else { return }

        let replyID = replyingToMessage?.id ?? ""
        replyingToMessage = nil
        lastTypingSentByChannel.removeValue(forKey: channelID)

        channelID.withCString { channelPtr in
            trimmed.withCString { contentPtr in
                replyID.withCString { replyPtr in
                    dpc_send_message(channelPtr, contentPtr, replyPtr)
                }
            }
        }
    }

    func sendTyping() {
        guard let channelID = selectedChannelID, !channelID.isEmpty else { return }
        let now = Date()
        if let lastSent = lastTypingSentByChannel[channelID], now.timeIntervalSince(lastSent) < 5.0 {
            return
        }
        lastTypingSentByChannel[channelID] = now
        channelID.withCString { channelPtr in
            dpc_trigger_typing(channelPtr)
        }
    }

    func toggleReaction(message: DPCMessage, emoji: String) {
        let cleanEmoji = emoji.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmoji.isEmpty else { return }

        message.channelID.withCString { channelPtr in
            message.id.withCString { msgPtr in
                cleanEmoji.withCString { emojiPtr in
                    dpc_add_reaction(channelPtr, msgPtr, emojiPtr)
                }
            }
        }

        if var list = messagesByChannel[message.channelID],
           let msgIdx = list.firstIndex(where: { $0.id == message.id }) {
            if let reactionIdx = list[msgIdx].reactions.firstIndex(where: { $0.emoji == cleanEmoji }) {
                if !list[msgIdx].reactions[reactionIdx].me {
                    list[msgIdx].reactions[reactionIdx].count += 1
                    list[msgIdx].reactions[reactionIdx].me = true
                }
            } else {
                list[msgIdx].reactions.append(DPCReaction(emoji: cleanEmoji, count: 1, me: true))
            }
            messagesByChannel[message.channelID] = list
        }
    }

    func deleteMessage(_ message: DPCMessage) {
        message.channelID.withCString { channelPtr in
            message.id.withCString { msgPtr in
                dpc_delete_message(channelPtr, msgPtr)
            }
        }
    }

    // MARK: - Voice & Presence

    func toggleMute() {
        isSelfMuted.toggle()
        if !isSelfMuted && isSelfDeafened {
            isSelfDeafened = false
        }
        DiscordVoiceModule.shared.playSoundEffect(isSelfMuted ? .mute : .unmute)
        syncVoiceStateToGatewayIfConnected()
    }

    func toggleDeafen() {
        isSelfDeafened.toggle()
        if isSelfDeafened {
            isSelfMuted = true
        }
        DiscordVoiceModule.shared.playSoundEffect(isSelfDeafened ? .deafen : .undeafen)
        syncVoiceStateToGatewayIfConnected()
    }

    func joinVoiceChannel(_ channel: DPCChannel) {
        let guildID = channel.guildID ?? selectedGuildID ?? ""
        activeVoiceGuildID = guildID
        activeVoiceChannelID = channel.id
        voiceStatusDetail = "Conectando a \(channel.name)..."

        let prefs = DiscordPreferences.shared
        DiscordVoiceModule.shared.beginCallAudio(
            mode: prefs.callAudioMode,
            speakerPreferred: prefs.speakerRoutePreferred
        )
        DiscordVoiceModule.shared.playSoundEffect(.callJoin)

        guildID.withCString { guildPtr in
            channel.id.withCString { channelPtr in
                dpc_join_voice(guildPtr, channelPtr, isSelfMuted, isSelfDeafened)
            }
        }

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_webrtc_native",
            status: .active,
            detail: "Canal de voz: \(channel.name)"
        )
    }

    func leaveVoiceChannel() {
        let wasConnected = activeVoiceChannelID != nil
        activeVoiceChannelID = nil
        activeVoiceGuildID = nil
        voiceStatusDetail = ""

        dpc_leave_voice()
        DiscordVoiceModule.shared.endCallAudio()
        if wasConnected {
            DiscordVoiceModule.shared.playSoundEffect(.callLeave)
        }

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_webrtc_native",
            status: .standby,
            detail: "WebRTC ARM64 nativo embebido · listo para canales de voz"
        )
    }

    func pushPresenceUpdate() {
        let status = currentUser?.status ?? "online"
        DiscordRPCModule.shared.pushPresence(
            status: status,
            preferences: DiscordPreferences.shared
        )
    }

    func updateStatus(_ status: String) {
        let normalized = status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed: Set<String> = ["online", "idle", "dnd", "invisible"]
        let finalStatus = allowed.contains(normalized) ? normalized : "online"

        if var user = currentUser {
            user.status = finalStatus
            currentUser = user
            presences[user.id] = finalStatus
        }

        DiscordRPCModule.shared.pushPresence(
            status: finalStatus,
            preferences: DiscordPreferences.shared
        )
    }

    // MARK: - Rust Event Dispatch

    func handleRustEventJSON(_ rawJSON: String) {
        guard let data = rawJSON.data(using: .utf8),
              let envelope = try? decoder.decode(DPCBaseEventEnvelope.self, from: data) else {
            return
        }

        switch envelope.type {
        case "gateway_state":
            handleGatewayStateEvent(data)
        case "ready":
            handleReadyEvent(data)
        case "guild_channels":
            handleGuildChannelsEvent(data)
        case "messages_loaded":
            handleMessagesLoadedEvent(data)
        case "message_create":
            handleMessageCreateEvent(data)
        case "message_update":
            handleMessageUpdateEvent(data)
        case "message_delete":
            handleMessageDeleteEvent(data)
        case "typing_start":
            handleTypingStartEvent(data)
        case "presence_update":
            handlePresenceUpdateEvent(data)
        case "member_list":
            handleMemberListEvent(data)
        case "voice_state":
            handleVoiceStateEvent(data)
        case "qr_auth":
            handleQRAuthEvent(data)
        case "error":
            handleErrorEvent(data)
        default:
            break
        }
    }

    // MARK: - Private Event Handlers

    private func handleGatewayStateEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCGatewayStateEvent.self, from: data) else { return }
        if let ping = event.pingMs, ping >= 0 {
            gatewayPingMs = ping
        }

        let detail = event.detail ?? ""
        switch event.state {
        case "connecting":
            connectionState = .connecting
        case "connected":
            connectionState = .connected
            if DiscordPreferences.shared.rpcEnabled {
                pushPresenceUpdate()
            }
        case "reconnecting":
            connectionState = .reconnecting
        case "error":
            connectionState = .error(detail)
            if !detail.isEmpty {
                presentErrorBanner(detail)
            }
        default:
            connectionState = .disconnected
        }

        let pingText = gatewayPingMs > 0 ? " · \(gatewayPingMs) ms" : ""
        let detailText = detail.isEmpty ? "\(connectionState.statusText)\(pingText)" : "\(detail)\(pingText)"
        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rust_core",
            status: connectionState.isConnected ? .active : .standby,
            detail: detailText
        )
    }

    private func handleReadyEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCReadyEvent.self, from: data) else { return }

        if let user = event.user {
            currentUser = user
        }
        guilds = event.guilds ?? []
        dmChannels = event.dms ?? []
        if let initialPresences = event.presences {
            for (userID, status) in initialPresences {
                presences[userID] = status
            }
        }
        connectionState = .connected

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rust_core",
            status: .active,
            detail: "Gateway v9 conectado · \(guilds.count) servidores · \(dmChannels.count) DMs"
        )

        if DiscordPreferences.shared.rpcEnabled {
            pushPresenceUpdate()
        }

        if selectedChannelID == nil {
            if let firstGuild = guilds.first {
                selectGuild(firstGuild.id)
            } else if let firstDM = dmChannels.first {
                selectHomeDMs()
                selectChannel(firstDM.id)
            }
        }
    }

    private func handleGuildChannelsEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCGuildChannelsEvent.self, from: data),
              let guildID = event.guildID,
              let channels = event.channels else {
            return
        }

        let sorted = channels.sorted { lhs, rhs in
            if lhs.position != rhs.position {
                return lhs.position < rhs.position
            }
            return lhs.id < rhs.id
        }

        if let idx = guilds.firstIndex(where: { $0.id == guildID }) {
            guilds[idx].channels = sorted
        }

        if selectedGuildID == guildID && selectedChannelID == nil,
           let firstText = sorted.first(where: { $0.isTextLike && !$0.isCategory }) {
            selectChannel(firstText.id)
        }
    }

    private func handleMessagesLoadedEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCMessagesLoadedEvent.self, from: data),
              let channelID = event.channelID else {
            return
        }
        let incoming = event.messages ?? []

        if event.prepend == true {
            let existing = messagesByChannel[channelID] ?? []
            let existingIDs = Set(existing.map(\.id))
            let uniqueOlder = incoming.filter { !existingIDs.contains($0.id) }
            messagesByChannel[channelID] = uniqueOlder + existing
        } else {
            messagesByChannel[channelID] = incoming
        }
    }

    private func handleMessageCreateEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCMessageMutationEvent.self, from: data),
              let message = event.message else {
            return
        }
        let channelID = (event.channelID?.isEmpty == false) ? event.channelID! : message.channelID
        guard !channelID.isEmpty else { return }

        var list = messagesByChannel[channelID] ?? []
        if let existingIdx = list.firstIndex(where: { $0.id == message.id }) {
            list[existingIdx] = message
        } else {
            list.append(message)
        }
        messagesByChannel[channelID] = list

        if typingUsersByChannel[channelID] == message.authorName {
            typingUsersByChannel.removeValue(forKey: channelID)
            typingClearTasks[channelID]?.cancel()
            typingClearTasks.removeValue(forKey: channelID)
        }

        if channelID != selectedChannelID, message.authorID != currentUser?.id {
            unreadCount += 1
            DiscordUtilsModule.shared.updateBadgeCount(unreadCount)
        }
    }

    private func handleMessageUpdateEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCMessageMutationEvent.self, from: data),
              let message = event.message else {
            return
        }
        let channelID = (event.channelID?.isEmpty == false) ? event.channelID! : message.channelID
        guard var list = messagesByChannel[channelID],
              let idx = list.firstIndex(where: { $0.id == message.id }) else {
            return
        }
        list[idx] = message
        messagesByChannel[channelID] = list
    }

    private func handleMessageDeleteEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCMessageDeleteEvent.self, from: data),
              let channelID = event.channelID,
              let messageID = event.messageID,
              var list = messagesByChannel[channelID] else {
            return
        }
        list.removeAll { $0.id == messageID }
        messagesByChannel[channelID] = list
    }

    private func handleTypingStartEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCTypingStartEvent.self, from: data),
              let channelID = event.channelID,
              let username = event.username,
              !username.isEmpty else {
            return
        }
        if username == currentUser?.username || username == currentUser?.displayName {
            return
        }

        typingUsersByChannel[channelID] = username
        typingClearTasks[channelID]?.cancel()
        typingClearTasks[channelID] = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.typingUsersByChannel[channelID] == username {
                self.typingUsersByChannel.removeValue(forKey: channelID)
            }
            self.typingClearTasks.removeValue(forKey: channelID)
        }
    }

    private func handlePresenceUpdateEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCPresenceUpdateEvent.self, from: data),
              let userID = event.userID,
              let status = event.status else {
            return
        }

        presences[userID] = status
        if var user = currentUser, user.id == userID {
            user.status = status
            currentUser = user
        }

        for guildID in membersByGuild.keys {
            if var list = membersByGuild[guildID],
               let idx = list.firstIndex(where: { $0.id == userID }) {
                list[idx].status = status
                membersByGuild[guildID] = list
            }
        }
    }

    private func handleMemberListEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCMemberListEvent.self, from: data),
              let guildID = event.guildID,
              let members = event.members else {
            return
        }

        membersByGuild[guildID] = members
        for member in members where !member.status.isEmpty {
            presences[member.id] = member.status
        }
    }

    private func handleVoiceStateEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCVoiceStateEvent.self, from: data) else { return }
        let connected = event.connected ?? false
        let detail = event.detail ?? ""
        voiceStatusDetail = detail

        if connected {
            if let guildID = event.guildID, !guildID.isEmpty {
                activeVoiceGuildID = guildID
            }
            if let channelID = event.channelID, !channelID.isEmpty {
                activeVoiceChannelID = channelID
            }
            let endpointInfo = event.endpoint?.isEmpty == false ? " (\(event.endpoint!))" : ""
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_webrtc_native",
                status: .active,
                detail: (detail.isEmpty ? "Voz conectada" : detail) + endpointInfo
            )
        } else if event.channelID == nil || event.channelID?.isEmpty == true {
            activeVoiceChannelID = nil
            activeVoiceGuildID = nil
            DiscordVoiceModule.shared.endCallAudio()
            DiscordModuleRegistry.shared.updateStatus(
                id: "discord_webrtc_native",
                status: .standby,
                detail: detail.isEmpty ? "WebRTC ARM64 nativo · en espera" : detail
            )
        }
    }

    private func handleQRAuthEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCQRAuthEvent.self, from: data) else { return }
        if event.state == "authenticated", let token = event.token, !token.isEmpty {
            loginWithToken(token)
        } else if event.state == "error", let detail = event.detail, !detail.isEmpty {
            presentErrorBanner(detail)
        }
    }

    private func handleErrorEvent(_ data: Data) {
        guard let event = try? decoder.decode(DPCErrorEvent.self, from: data),
              let message = event.message,
              !message.isEmpty else {
            return
        }
        presentErrorBanner(message)
    }

    // MARK: - Private Helpers

    private func connectGateway(token: String) {
        connectionState = .connecting
        let channelName = DiscordPreferences.shared.releaseChannel.releaseChannelName
        token.withCString { tokenPtr in
            channelName.withCString { channelPtr in
                dpc_connect_gateway(tokenPtr, channelPtr)
            }
        }
    }

    private func syncVoiceStateToGatewayIfConnected() {
        guard let guildID = activeVoiceGuildID,
              let channelID = activeVoiceChannelID,
              !channelID.isEmpty else {
            return
        }
        guildID.withCString { guildPtr in
            channelID.withCString { channelPtr in
                dpc_join_voice(guildPtr, channelPtr, isSelfMuted, isSelfDeafened)
            }
        }
    }

    private func loadEngineInfo() {
        let raw = Self.takeRustString(dpc_engine_info_json())
        if let data = raw.data(using: .utf8),
           let decoded = try? decoder.decode(DPCEngineInfo.self, from: data) {
            engineInfo = decoded
        } else {
            engineInfo = .fallback
        }

        DiscordModuleRegistry.shared.updateStatus(
            id: "discord_rust_core",
            status: .active,
            detail: "\(engineInfo.engine) v\(engineInfo.version) · \(engineInfo.protocolName)"
        )
    }

    private func installRPCObserver() {
        rpcObserver = NotificationCenter.default.addObserver(
            forName: .discordRPCDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isAuthenticated else { return }
                self.pushPresenceUpdate()
            }
        }
    }

    private func presentErrorBanner(_ message: String) {
        lastErrorBanner = message
        errorDismissTask?.cancel()
        errorDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.lastErrorBanner == message {
                self.lastErrorBanner = nil
            }
        }
    }

    private nonisolated static func takeRustString(_ ptr: UnsafeMutablePointer<CChar>?) -> String {
        guard let ptr else { return "" }
        defer { dpc_string_free(ptr) }
        return String(cString: ptr)
    }

    private nonisolated static func decodeLoginResponse(from json: String) -> DPCLoginResponse {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(DPCLoginResponse.self, from: data) else {
            return DPCLoginResponse(
                ok: false,
                error: "Respuesta inválida del motor nativo Rust."
            )
        }
        return decoded
    }
}

// MARK: - Internal Rust JSON Event Decoders

private struct DPCBaseEventEnvelope: Decodable {
    let type: String
}

private struct DPCGatewayStateEvent: Decodable {
    let state: String?
    let detail: String?
    let pingMs: Int?

    enum CodingKeys: String, CodingKey {
        case state
        case detail
        case pingMs = "ping_ms"
    }
}

private struct DPCReadyEvent: Decodable {
    let sessionID: String?
    let user: DPCUser?
    let guilds: [DPCGuild]?
    let dms: [DPCDMChannel]?
    let presences: [String: String]?

    enum CodingKeys: String, CodingKey {
        case sessionID = "session_id"
        case user
        case guilds
        case dms
        case presences
    }
}

private struct DPCGuildChannelsEvent: Decodable {
    let guildID: String?
    let channels: [DPCChannel]?

    enum CodingKeys: String, CodingKey {
        case guildID = "guild_id"
        case channels
    }
}

private struct DPCMessagesLoadedEvent: Decodable {
    let channelID: String?
    let prepend: Bool?
    let messages: [DPCMessage]?

    enum CodingKeys: String, CodingKey {
        case channelID = "channel_id"
        case prepend
        case messages
    }
}

private struct DPCMessageMutationEvent: Decodable {
    let channelID: String?
    let message: DPCMessage?

    enum CodingKeys: String, CodingKey {
        case channelID = "channel_id"
        case message
    }
}

private struct DPCMessageDeleteEvent: Decodable {
    let channelID: String?
    let messageID: String?

    enum CodingKeys: String, CodingKey {
        case channelID = "channel_id"
        case messageID = "message_id"
    }
}

private struct DPCTypingStartEvent: Decodable {
    let channelID: String?
    let username: String?

    enum CodingKeys: String, CodingKey {
        case channelID = "channel_id"
        case username
    }
}

private struct DPCPresenceUpdateEvent: Decodable {
    let userID: String?
    let status: String?

    enum CodingKeys: String, CodingKey {
        case userID = "user_id"
        case status
    }
}

private struct DPCMemberListEvent: Decodable {
    let guildID: String?
    let members: [DPCMember]?

    enum CodingKeys: String, CodingKey {
        case guildID = "guild_id"
        case members
    }
}

private struct DPCVoiceStateEvent: Decodable {
    let guildID: String?
    let channelID: String?
    let connected: Bool?
    let endpoint: String?
    let token: String?
    let sessionID: String?
    let detail: String?

    enum CodingKeys: String, CodingKey {
        case guildID = "guild_id"
        case channelID = "channel_id"
        case connected
        case endpoint
        case token
        case sessionID = "session_id"
        case detail
    }
}

private struct DPCQRAuthEvent: Decodable {
    let state: String?
    let qrURL: String?
    let userTag: String?
    let token: String?
    let detail: String?

    enum CodingKeys: String, CodingKey {
        case state
        case qrURL = "qr_url"
        case userTag = "user_tag"
        case token
        case detail
    }
}

private struct DPCErrorEvent: Decodable {
    let message: String?
}
