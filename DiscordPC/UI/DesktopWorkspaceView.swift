import SwiftUI
import UIKit

struct DesktopWorkspaceView: View {
    @ObservedObject var store: DiscordClientStore
    @ObservedObject var preferences: DiscordPreferences

    let onOpenQuickSwitcher: () -> Void
    let onOpenControls: () -> Void

    @State private var composerText: String = ""
    @State private var lastTypingSentAt: Date = .distantPast
    @State private var collapsedCategories: Set<String> = []
    @State private var previewImageItem: PreviewImageItem? = nil

    // Authentic Discord PC Dark Palette
    private let bgGuildRail = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)       // #1E1F22
    private let bgSidebar = Color(red: 43 / 255, green: 45 / 255, blue: 49 / 255)         // #2B2D31
    private let bgUserDock = Color(red: 35 / 255, green: 36 / 255, blue: 40 / 255)        // #232428
    private let bgChat = Color(red: 49 / 255, green: 51 / 255, blue: 56 / 255)            // #313338
    private let bgComposer = Color(red: 56 / 255, green: 58 / 255, blue: 64 / 255)        // #383A40
    private let bgSelectedRow = Color(red: 64 / 255, green: 66 / 255, blue: 73 / 255)     // #404249
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)  // #5865F2
    private let discordGreen = Color(red: 35 / 255, green: 165 / 255, blue: 90 / 255)     // #23A55A
    private let discordYellow = Color(red: 240 / 255, green: 178 / 255, blue: 50 / 255)   // #F0B232
    private let discordRed = Color(red: 242 / 255, green: 63 / 255, blue: 66 / 255)       // #F23F42
    private let discordMuted = Color(red: 148 / 255, green: 155 / 255, blue: 164 / 255)   // #949BA4
    private let hairlineColor = Color.black.opacity(0.28)

    @MainActor
    init(
        store: DiscordClientStore,
        preferences: DiscordPreferences,
        onOpenQuickSwitcher: @escaping () -> Void,
        onOpenControls: @escaping () -> Void
    ) {
        self._store = ObservedObject(wrappedValue: store)
        self._preferences = ObservedObject(wrappedValue: preferences)
        self.onOpenQuickSwitcher = onOpenQuickSwitcher
        self.onOpenControls = onOpenControls
    }

    var body: some View {
        HStack(spacing: 0) {
            // COLUMN 1: Guild Rail (72pt, #1E1F22)
            guildRailColumn
                .frame(width: 72)

            // COLUMN 2: Channel / DM Sidebar (240pt, #2B2D31)
            channelSidebarColumn
                .frame(width: 240)

            // COLUMN 3: Main Chat Area (flex, #313338)
            mainChatColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // COLUMN 4: Member List (240pt, #2B2D31, toggleable)
            if preferences.showMemberList && store.selectedGuildID != nil {
                memberListColumn
                    .frame(width: 240)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .background(bgChat)
        .sheet(item: $previewImageItem) { item in
            ImageAttachmentPreviewSheet(item: item)
        }
    }

    // MARK: - Column 1: Guild Rail (72pt)

    private var guildRailColumn: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    // Home / Direct Messages Button
                    guildRailItem(
                        isSelected: store.selectedGuildID == nil,
                        accessibilityLabel: "Mensajes Directos"
                    ) {
                        ZStack {
                            RoundedRectangle(
                                cornerRadius: store.selectedGuildID == nil ? 16 : 24,
                                style: .continuous
                            )
                            .fill(store.selectedGuildID == nil ? discordBlurple : bgChat)
                            .frame(width: 48, height: 48)

                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                    } action: {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        store.selectHomeDMs()
                    }
                    .padding(.top, 10)

                    // Separator
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.1))
                        .frame(width: 32, height: 2)
                        .padding(.vertical, 2)

                    // Guilds List
                    ForEach(store.guilds) { guild in
                        let isSelected = store.selectedGuildID == guild.id
                        guildRailItem(
                            isSelected: isSelected,
                            accessibilityLabel: guild.name
                        ) {
                            guildIconView(guild: guild, isSelected: isSelected)
                        } action: {
                            DiscordUtilsModule.shared.triggerLightHaptic()
                            store.selectGuild(guild.id)
                        }
                        .contextMenu {
                            Button {
                                DiscordMediaModule.shared.copyText(guild.name)
                            } label: {
                                Label("Copiar nombre del servidor", systemImage: "doc.on.doc")
                            }

                            Button {
                                DiscordMediaModule.shared.copyText(guild.id)
                            } label: {
                                Label("Copiar ID del servidor", systemImage: "number")
                            }
                        }
                    }
                }
                .padding(.bottom, 12)
            }

            Divider()
                .background(Color.white.opacity(0.06))

            // Bottom Gateway Status Pill in Guild Rail
            VStack(spacing: 3) {
                Circle()
                    .fill(gatewayStatusColor)
                    .frame(width: 9, height: 9)

                Text(store.gatewayPingMs > 0 ? "\(store.gatewayPingMs)ms" : (store.connectionState.isConnected ? "OK" : "..."))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(discordMuted)
            }
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
        }
        .background(bgGuildRail)
    }

    private func guildRailItem<Content: View>(
        isSelected: Bool,
        accessibilityLabel: String,
        @ViewBuilder icon: () -> Content,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 0) {
            // Left white active pill indicator
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color.white)
                .frame(width: 4, height: isSelected ? 36 : 0)
                .opacity(isSelected ? 1 : 0)
                .animation(.easeOut(duration: 0.16), value: isSelected)

            Spacer(minLength: 0)

            Button(action: action) {
                icon()
                    .animation(.easeOut(duration: 0.16), value: isSelected)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)

            Spacer(minLength: 0)
        }
        .frame(width: 72, height: 50)
    }

    @ViewBuilder
    private func guildIconView(guild: DPCGuild, isSelected: Bool) -> some View {
        let radius: CGFloat = isSelected ? 16 : 24
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(isSelected ? discordBlurple : bgChat)

            if let iconURL = guild.iconURL, let url = URL(string: iconURL) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        Text(guild.initials)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            } else {
                Text(guild.initials)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    // MARK: - Column 2: Channel / DM Sidebar (240pt)

    private var channelSidebarColumn: some View {
        VStack(spacing: 0) {
            // Top Header (48pt)
            sidebarHeader
                .frame(height: 48)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(hairlineColor)
                        .frame(height: 1)
                }

            // Channel List or DM List
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: 2) {
                    if store.selectedGuildID == nil {
                        dmSidebarList
                    } else {
                        guildChannelsSidebarList
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 10)
            }

            // Active Voice Connected Strip (when in voice channel)
            if store.activeVoiceChannelID != nil {
                activeVoiceBanner
            }

            // Bottom Windows User Dock (54pt, #232428)
            userDockBar
                .frame(height: 54)
        }
        .background(bgSidebar)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(hairlineColor)
                .frame(width: 1)
        }
    }

    @ViewBuilder
    private var sidebarHeader: some View {
        if let guild = store.selectedGuild {
            HStack(spacing: 8) {
                Text(guild.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if guild.memberCount > 0 {
                    Text("\(guild.memberCount)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(discordMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.white.opacity(0.06)))
                }
            }
            .padding(.horizontal, 14)
        } else {
            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                onOpenQuickSwitcher()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(discordMuted)
                    Text("Buscar o iniciar conversación")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(discordMuted)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(bgGuildRail)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 10)
        }
    }

    @ViewBuilder
    private var dmSidebarList: some View {
        Text("MENSAJES DIRECTOS")
            .font(.system(size: 11, weight: .bold))
            .tracking(0.5)
            .foregroundColor(discordMuted)
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

        if store.dmChannels.isEmpty {
            Text("Sin conversaciones directas recientes")
                .font(.system(size: 12))
                .foregroundColor(discordMuted.opacity(0.75))
                .padding(.horizontal, 8)
                .padding(.top, 4)
        } else {
            ForEach(store.dmChannels) { dm in
                let isSelected = store.selectedChannelID == dm.id
                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    store.selectChannel(dm.id)
                } label: {
                    HStack(spacing: 10) {
                        avatarCircle(
                            urlString: dm.avatarURL,
                            initials: dm.initials,
                            seed: dm.id,
                            size: 32,
                            status: nil
                        )

                        VStack(alignment: .leading, spacing: 1) {
                            Text(dm.displayName)
                                .font(.system(size: 14, weight: isSelected ? .semibold : .medium))
                                .foregroundColor(isSelected ? .white : Color.white.opacity(0.78))
                                .lineLimit(1)

                            if !dm.recipientUsername.isEmpty && dm.recipientUsername != dm.displayName {
                                Text("@\(dm.recipientUsername)")
                                    .font(.system(size: 11))
                                    .foregroundColor(discordMuted)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isSelected ? bgSelectedRow : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var guildChannelsSidebarList: some View {
        let allChannels = store.currentChannels
        let categories = allChannels
            .filter { $0.isCategory }
            .sorted { $0.position < $1.position }
        let categoryIDs = Set(categories.map { $0.id })

        let uncategorized = allChannels
            .filter { !$0.isCategory && ($0.parentID == nil || !categoryIDs.contains($0.parentID ?? "")) }
            .sorted { lhs, rhs in
                if lhs.isVoice != rhs.isVoice { return !lhs.isVoice }
                return lhs.position < rhs.position
            }

        if allChannels.isEmpty {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(discordBlurple)
                    .scaleEffect(0.75)
                Text("Cargando canales...")
                    .font(.system(size: 12))
                    .foregroundColor(discordMuted)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
        } else {
            ForEach(uncategorized) { channel in
                channelRow(channel)
            }

            ForEach(categories) { category in
                let isCollapsed = collapsedCategories.contains(category.id)
                let children = allChannels
                    .filter { !$0.isCategory && $0.parentID == category.id }
                    .sorted { lhs, rhs in
                        if lhs.isVoice != rhs.isVoice { return !lhs.isVoice }
                        return lhs.position < rhs.position
                    }

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    withAnimation(.easeInOut(duration: 0.14)) {
                        if isCollapsed {
                            collapsedCategories.remove(category.id)
                        } else {
                            collapsedCategories.insert(category.id)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(discordMuted)
                            .frame(width: 12)

                        Text(category.name.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.4)
                            .foregroundColor(discordMuted)
                            .lineLimit(1)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                }
                .buttonStyle(.plain)

                if !isCollapsed {
                    ForEach(children) { channel in
                        channelRow(channel)
                    }
                }
            }
        }
    }

    private func channelRow(_ channel: DPCChannel) -> some View {
        let isSelected = store.selectedChannelID == channel.id
        let isActiveVoice = store.activeVoiceChannelID == channel.id

        return Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            if channel.isVoice {
                store.joinVoiceChannel(channel)
            } else {
                store.selectChannel(channel.id)
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: channelIconName(for: channel))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(
                        isActiveVoice
                            ? discordGreen
                            : (isSelected ? .white : discordMuted)
                    )
                    .frame(width: 18)

                Text(channel.name)
                    .font(.system(size: 14, weight: (isSelected || isActiveVoice) ? .semibold : .medium))
                    .foregroundColor(
                        isActiveVoice
                            ? discordGreen
                            : (isSelected ? .white : Color.white.opacity(0.75))
                    )
                    .lineLimit(1)

                Spacer(minLength: 4)

                if isActiveVoice {
                    Image(systemName: "waveform")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(discordGreen)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isSelected ? bgSelectedRow : (isActiveVoice ? discordGreen.opacity(0.12) : Color.clear))
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                DiscordMediaModule.shared.copyText(channel.name)
            } label: {
                Label("Copiar nombre del canal", systemImage: "doc.on.doc")
            }

            Button {
                DiscordMediaModule.shared.copyText(channel.id)
            } label: {
                Label("Copiar ID del canal", systemImage: "number")
            }
        }
    }

    private func channelIconName(for channel: DPCChannel) -> String {
        switch channel.kind {
        case 2:
            return "speaker.wave.2.fill"
        case 13:
            return "antenna.radiowaves.left.and.right"
        case 5:
            return "megaphone.fill"
        case 15:
            return "bubble.left.and.bubble.right.fill"
        default:
            return "number"
        }
    }

    private var activeVoiceBanner: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(discordGreen)
                    Text("Voz conectada")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(discordGreen)
                }

                Text(activeVoiceChannelName)
                    .font(.system(size: 11))
                    .foregroundColor(discordMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                store.leaveVoiceChannel()
            } label: {
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 30, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(discordRed.opacity(0.88))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Desconectar de voz")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(bgUserDock)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 1)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 1)
        }
    }

    private var activeVoiceChannelName: String {
        if let voiceID = store.activeVoiceChannelID {
            for guild in store.guilds {
                if let match = guild.channels.first(where: { $0.id == voiceID }) {
                    return "\(match.name) / \(guild.name)"
                }
            }
        }
        return store.voiceStatusDetail.isEmpty ? "Canal de voz" : store.voiceStatusDetail
    }

    private var userDockBar: some View {
        let user = store.currentUser
        let status = user?.status ?? "online"

        return HStack(spacing: 8) {
            Menu {
                Button {
                    store.updateStatus("online")
                } label: {
                    Label("En línea", systemImage: "circle.fill")
                }
                Button {
                    store.updateStatus("idle")
                } label: {
                    Label("Ausente", systemImage: "moon.fill")
                }
                Button {
                    store.updateStatus("dnd")
                } label: {
                    Label("No molestar", systemImage: "minus.circle.fill")
                }
                Button {
                    store.updateStatus("invisible")
                } label: {
                    Label("Invisible", systemImage: "eye.slash")
                }
            } label: {
                HStack(spacing: 8) {
                    avatarCircle(
                        urlString: user?.avatarURL,
                        initials: user?.initials ?? "PC",
                        seed: user?.id ?? "me",
                        size: 32,
                        status: status
                    )

                    VStack(alignment: .leading, spacing: 1) {
                        Text(user?.displayName ?? "Discord PC")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        Text(statusDisplayLabel(status))
                            .font(.system(size: 10))
                            .foregroundColor(discordMuted)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 2)

            HStack(spacing: 2) {
                dockIconButton(
                    systemImage: store.isSelfMuted ? "mic.slash.fill" : "mic.fill",
                    isAlert: store.isSelfMuted,
                    accessibilityLabel: store.isSelfMuted ? "Activar micrófono" : "Silenciar micrófono"
                ) {
                    store.toggleMute()
                }

                dockIconButton(
                    systemImage: store.isSelfDeafened ? "speaker.slash.fill" : "headphones",
                    isAlert: store.isSelfDeafened,
                    accessibilityLabel: store.isSelfDeafened ? "Activar audio" : "Ensordecer"
                ) {
                    store.toggleDeafen()
                }

                dockIconButton(
                    systemImage: "gearshape.fill",
                    isAlert: false,
                    accessibilityLabel: "Ajustes de Discord PC"
                ) {
                    onOpenControls()
                }
            }
        }
        .padding(.horizontal, 8)
        .background(bgUserDock)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 1)
        }
    }

    private func dockIconButton(
        systemImage: String,
        isAlert: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            DiscordUtilsModule.shared.triggerLightHaptic()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(isAlert ? discordRed : Color.white.opacity(0.78))
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isAlert ? discordRed.opacity(0.16) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }

    // MARK: - Column 3: Main Chat Area (flex, #313338)

    private var mainChatColumn: some View {
        VStack(spacing: 0) {
            // Top Channel Header Bar (48pt)
            chatHeaderBar
                .frame(height: 48)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(hairlineColor)
                        .frame(height: 1)
                }

            // Message Stream
            messageStreamView

            // Typing Indicator Bar
            if let channelID = store.selectedChannelID,
               let typingUser = store.typingUsersByChannel[channelID],
               !typingUser.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(discordBlurple)
                    Text("\(typingUser) está escribiendo...")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.82))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 4)
            }

            // Reply Banner
            if let reply = store.replyingToMessage {
                HStack(spacing: 8) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                        .font(.system(size: 11))
                        .foregroundColor(discordBlurple)

                    Text("Respondiendo a ")
                        .font(.system(size: 12))
                        .foregroundColor(discordMuted)
                    + Text(reply.authorName)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)

                    if !reply.content.isEmpty {
                        Text("· \(reply.content)")
                            .font(.system(size: 12))
                            .foregroundColor(discordMuted)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        store.replyingToMessage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundColor(discordMuted)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(bgSidebar)
                )
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }

            // Desktop Message Composer (#383A40)
            messageComposerBar
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 14)
        }
        .background(bgChat)
    }

    private var chatHeaderBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: store.selectedGuildID == nil ? "at" : "number")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(discordMuted)

                Text(store.selectedChannelTitle)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }

            if let topic = store.selectedChannelTopic, !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 1, height: 18)

                Text(topic)
                    .font(.system(size: 12))
                    .foregroundColor(discordMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                if store.selectedChannelID != nil {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        store.loadOlderMessages()
                    } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(discordMuted)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Cargar mensajes anteriores")
                }

                if store.selectedGuildID != nil {
                    Button {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            preferences.showMemberList.toggle()
                        }
                    } label: {
                        Image(systemName: "person.2.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(preferences.showMemberList ? .white : discordMuted)
                            .frame(width: 30, height: 30)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(preferences.showMemberList ? Color.white.opacity(0.08) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Mostrar u ocultar lista de miembros")
                }

                Button {
                    DiscordUtilsModule.shared.triggerLightHaptic()
                    onOpenQuickSwitcher()
                } label: {
                    HStack(spacing: 5) {
                        Text("Buscar")
                            .font(.system(size: 12))
                            .foregroundColor(discordMuted)
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(discordMuted)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(bgGuildRail)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Abrir buscador rápido")
            }
        }
        .padding(.horizontal, 16)
        .background(bgChat)
    }

    private var messageStreamView: some View {
        let messages = store.currentMessages

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(alignment: .leading, spacing: preferences.compactMessages ? 4 : 12) {
                    if store.selectedChannelID == nil {
                        emptyChannelState(
                            title: "Selecciona un servidor o canal",
                            subtitle: "Elige un servidor en la barra izquierda o abre el Buscador Rápido (Ctrl+K) para saltar a cualquier canal o mensaje directo."
                        )
                    } else if messages.isEmpty {
                        emptyChannelState(
                            title: "¡Te damos la bienvenida a \(store.selectedGuildID == nil ? "@" : "#")\(store.selectedChannelTitle)!",
                            subtitle: "Este es el comienzo del historial cargado en el canal."
                        )
                    } else {
                        HStack {
                            Spacer()
                            Button {
                                DiscordUtilsModule.shared.triggerLightHaptic()
                                store.loadOlderMessages()
                            } label: {
                                Label("Cargar mensajes anteriores", systemImage: "arrow.up.circle")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(discordBlurple)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule(style: .continuous)
                                            .fill(discordBlurple.opacity(0.14))
                                    )
                            }
                            .buttonStyle(.plain)
                            Spacer()
                        }
                        .padding(.top, 8)

                        ForEach(messages) { message in
                            messageRow(message)
                                .id(message.id)
                        }
                    }

                    Color.clear
                        .frame(height: 2)
                        .id("dpc_bottom_anchor")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .onChange(of: messages.last?.id) { _, lastID in
                guard let lastID else { return }
                withAnimation(.easeOut(duration: 0.16)) {
                    proxy.scrollTo(lastID, anchor: .bottom)
                }
            }
            .onChange(of: store.selectedChannelID) { _, _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    if let lastID = store.currentMessages.last?.id {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    private func emptyChannelState(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle()
                    .fill(bgSidebar)
                    .frame(width: 60, height: 60)
                Image(systemName: store.selectedGuildID == nil ? "at" : "number")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
            }

            Text(title)
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white)

            Text(subtitle)
                .font(.system(size: 14))
                .foregroundColor(discordMuted)
        }
        .padding(.vertical, 36)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func messageRow(_ message: DPCMessage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            // Reply Reference Header
            if message.referencedAuthor != nil || message.referencedContent != nil {
                HStack(spacing: 6) {
                    Image(systemName: "arrowshape.turn.up.right.fill")
                        .font(.system(size: 10))
                        .foregroundColor(discordMuted)
                        .padding(.leading, 18)

                    Text("@\(message.referencedAuthor ?? "Usuario")")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))

                    if let refContent = message.referencedContent, !refContent.isEmpty {
                        Text(refContent)
                            .font(.system(size: 11))
                            .foregroundColor(discordMuted)
                            .lineLimit(1)
                    }
                }
                .padding(.bottom, 1)
            }

            HStack(alignment: .top, spacing: preferences.compactMessages ? 8 : 12) {
                if !preferences.compactMessages {
                    avatarCircle(
                        urlString: message.authorAvatarURL,
                        initials: DPCModelFormatting.initials(from: message.authorName),
                        seed: message.authorID.isEmpty ? message.authorName : message.authorID,
                        size: 38,
                        status: nil
                    )
                    .padding(.top, 2)
                }

                VStack(alignment: .leading, spacing: 4) {
                    // Author & Timestamp Header
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(message.authorName)
                            .font(.system(size: preferences.compactMessages ? 13 : 14, weight: .semibold))
                            .foregroundColor(message.authorBot ? Color(red: 136 / 255, green: 152 / 255, blue: 255 / 255) : .white)

                        if message.authorBot {
                            Text("BOT")
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(discordBlurple)
                                )
                        }

                        if !message.formattedTimestamp.isEmpty {
                            Text(message.formattedTimestamp)
                                .font(.system(size: 11))
                                .foregroundColor(discordMuted)
                        }

                        if message.edited {
                            Text("(editado)")
                                .font(.system(size: 10))
                                .foregroundColor(discordMuted.opacity(0.8))
                        }
                    }

                    // Message Body Text
                    if !message.content.isEmpty {
                        Text(message.content)
                            .font(.system(size: preferences.compactMessages ? 13.5 : 14.5))
                            .foregroundColor(Color.white.opacity(0.92))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // Attachments (Images & Files)
                    if !message.attachments.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(message.attachments) { attachment in
                                attachmentView(attachment)
                            }
                        }
                        .padding(.top, 2)
                    }

                    // Rich Embeds
                    if !message.embeds.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(message.embeds) { embed in
                                embedCardView(embed)
                            }
                        }
                        .padding(.top, 2)
                    }

                    // Reactions
                    if !message.reactions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(message.reactions) { reaction in
                                    Button {
                                        DiscordUtilsModule.shared.triggerLightHaptic()
                                        store.toggleReaction(message: message, emoji: reaction.emoji)
                                    } label: {
                                        HStack(spacing: 4) {
                                            Text(reaction.emoji)
                                                .font(.system(size: 13))
                                            Text("\(reaction.count)")
                                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                                .foregroundColor(reaction.me ? .white : Color.white.opacity(0.8))
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .fill(reaction.me ? discordBlurple.opacity(0.32) : bgSidebar)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                        .stroke(
                                                            reaction.me ? discordBlurple : Color.white.opacity(0.08),
                                                            lineWidth: 1
                                                        )
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.top, 2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                store.replyingToMessage = message
            } label: {
                Label("Responder", systemImage: "arrowshape.turn.up.left")
            }

            Menu {
                ForEach(["👍", "❤️", "😂", "🔥"], id: \.self) { emoji in
                    Button("Reaccionar \(emoji)") {
                        DiscordUtilsModule.shared.triggerLightHaptic()
                        store.toggleReaction(message: message, emoji: emoji)
                    }
                }
            } label: {
                Label("Reaccionar 👍 ❤️ 😂 🔥", systemImage: "face.smiling")
            }

            if !message.content.isEmpty {
                Button {
                    DiscordMediaModule.shared.copyText(message.content)
                } label: {
                    Label("Copiar texto", systemImage: "doc.on.doc")
                }
            }

            Button {
                DiscordMediaModule.shared.copyText(message.id)
            } label: {
                Label("Copiar ID", systemImage: "number")
            }

            Divider()

            Button(role: .destructive) {
                DiscordUtilsModule.shared.triggerContextMenuHaptic()
                store.deleteMessage(message)
            } label: {
                Label("Eliminar mensaje", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func attachmentView(_ attachment: DPCAttachment) -> some View {
        if attachment.isImage, let url = URL(string: attachment.url) {
            Button {
                DiscordUtilsModule.shared.triggerLightHaptic()
                previewImageItem = PreviewImageItem(url: url, filename: attachment.filename)
            } label: {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 360, maxHeight: 260)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    case .failure:
                        fileAttachmentCard(attachment)
                    default:
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(bgSidebar)
                            .frame(width: 220, height: 140)
                            .overlay(ProgressView().tint(discordBlurple))
                    }
                }
            }
            .buttonStyle(.plain)
        } else {
            fileAttachmentCard(attachment)
        }
    }

    private func fileAttachmentCard(_ attachment: DPCAttachment) -> some View {
        Button {
            if let url = URL(string: attachment.url) {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 20))
                    .foregroundColor(discordBlurple)

                VStack(alignment: .leading, spacing: 2) {
                    Text(attachment.filename)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(red: 0 / 255, green: 168 / 255, blue: 252 / 255))
                        .lineLimit(1)

                    Text(attachment.formattedSize)
                        .font(.system(size: 11))
                        .foregroundColor(discordMuted)
                }

                Spacer(minLength: 8)

                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 16))
                    .foregroundColor(discordMuted)
            }
            .padding(10)
            .frame(maxWidth: 340, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(bgSidebar)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func embedCardView(_ embed: DPCEmbed) -> some View {
        let accentColor = colorFromRGBInt(embed.color) ?? discordBlurple

        return HStack(spacing: 0) {
            Rectangle()
                .fill(accentColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let title = embed.title, !title.isEmpty {
                            if let urlString = embed.url, let url = URL(string: urlString) {
                                Button {
                                    UIApplication.shared.open(url)
                                } label: {
                                    Text(title)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(Color(red: 0 / 255, green: 168 / 255, blue: 252 / 255))
                                        .multilineTextAlignment(.leading)
                                }
                                .buttonStyle(.plain)
                            } else {
                                Text(title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                            }
                        }

                        if let description = embed.description, !description.isEmpty {
                            Text(description)
                                .font(.system(size: 13))
                                .foregroundColor(Color.white.opacity(0.86))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let thumbStr = embed.thumbnailURL, let thumbURL = URL(string: thumbStr) {
                        Spacer(minLength: 4)
                        AsyncImage(url: thumbURL) { phase in
                            if case .success(let image) = phase {
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 64, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }
                    }
                }

                if let imageStr = embed.imageURL, let imageURL = URL(string: imageStr) {
                    Button {
                        previewImageItem = PreviewImageItem(url: imageURL, filename: "embed_image.png")
                    } label: {
                        AsyncImage(url: imageURL) { phase in
                            if case .success(let image) = phase {
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 320, maxHeight: 220)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
        }
        .frame(maxWidth: 440, alignment: .leading)
        .background(bgSidebar)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private var messageComposerBar: some View {
        let placeholderTarget = store.selectedChannelID == nil
            ? "un canal"
            : (store.selectedGuildID == nil ? "@\(store.selectedChannelTitle)" : "#\(store.selectedChannelTitle)")

        return HStack(spacing: 10) {
            Menu {
                ForEach(["👍", "❤️", "😂", "🔥", "🎉", "👀"], id: \.self) { emoji in
                    Button("Insertar \(emoji)") {
                        composerText.append(emoji)
                    }
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(discordMuted)
            }
            .buttonStyle(.plain)

            TextField("Enviar mensaje a \(placeholderTarget)", text: $composerText, axis: .vertical)
                .lineLimit(1...4)
                .font(.system(size: 14.5))
                .foregroundColor(.white)
                .disabled(store.selectedChannelID == nil)
                .onSubmit {
                    sendComposerMessage()
                }
                .onChange(of: composerText) { _, newValue in
                    guard !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    let now = Date()
                    if now.timeIntervalSince(lastTypingSentAt) >= 4.0 {
                        lastTypingSentAt = now
                        store.sendTyping()
                    }
                }

            Button {
                sendComposerMessage()
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(canSendMessage ? discordBlurple : Color.white.opacity(0.08))
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSendMessage)
            .accessibilityLabel("Enviar mensaje")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(bgComposer)
        )
    }

    private var canSendMessage: Bool {
        store.selectedChannelID != nil &&
        !composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func sendComposerMessage() {
        let trimmed = composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, store.selectedChannelID != nil else { return }
        DiscordUtilsModule.shared.triggerLightHaptic()
        store.sendMessage(trimmed)
        composerText = ""
    }

    // MARK: - Column 4: Member List (240pt, #2B2D31)

    private var memberListColumn: some View {
        let members = store.currentMembers
        let onlineMembers = members.filter { member in
            let liveStatus = (store.presences[member.id] ?? member.status).lowercased()
            return liveStatus != "offline" && liveStatus != "invisible" && !liveStatus.isEmpty
        }
        let offlineMembers = members.filter { member in
            let liveStatus = (store.presences[member.id] ?? member.status).lowercased()
            return liveStatus == "offline" || liveStatus == "invisible" || liveStatus.isEmpty
        }

        return ScrollView(.vertical, showsIndicators: true) {
            LazyVStack(alignment: .leading, spacing: 4) {
                if members.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("MIEMBROS")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(discordMuted)
                        Text("Sin miembros sincronizados aún para este servidor.")
                            .font(.system(size: 12))
                            .foregroundColor(discordMuted.opacity(0.75))
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 14)
                } else {
                    if !onlineMembers.isEmpty {
                        memberSectionHeader("CONECTADOS — \(onlineMembers.count)")
                        ForEach(onlineMembers) { member in
                            let liveStatus = store.presences[member.id] ?? member.status
                            memberRow(member, status: liveStatus, isDimmed: false)
                        }
                    }

                    if !offlineMembers.isEmpty {
                        memberSectionHeader("DESCONECTADOS — \(offlineMembers.count)")
                            .padding(.top, onlineMembers.isEmpty ? 0 : 10)
                        ForEach(offlineMembers) { member in
                            memberRow(member, status: "offline", isDimmed: true)
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 12)
        }
        .background(bgSidebar)
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(hairlineColor)
                .frame(width: 1)
        }
    }

    private func memberSectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .tracking(0.5)
            .foregroundColor(discordMuted)
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
    }

    private func memberRow(_ member: DPCMember, status: String, isDimmed: Bool) -> some View {
        HStack(spacing: 10) {
            avatarCircle(
                urlString: member.avatarURL,
                initials: member.initials,
                seed: member.id,
                size: 32,
                status: status
            )

            VStack(alignment: .leading, spacing: 1) {
                Text(member.displayName)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(isDimmed ? discordMuted : Color.white.opacity(0.9))
                    .lineLimit(1)

                if let role = member.roleName, !role.isEmpty {
                    Text(role)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(discordBlurple.opacity(isDimmed ? 0.6 : 0.95))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .opacity(isDimmed ? 0.58 : 1.0)
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                DiscordMediaModule.shared.copyText(member.username)
            } label: {
                Label("Copiar usuario (@\(member.username))", systemImage: "at")
            }
            Button {
                DiscordMediaModule.shared.copyText(member.id)
            } label: {
                Label("Copiar ID de usuario", systemImage: "number")
            }
        }
    }

    // MARK: - Shared Avatar & Status Helpers

    private func avatarCircle(
        urlString: String?,
        initials: String,
        seed: String,
        size: CGFloat,
        status: String?
    ) -> some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                Circle()
                    .fill(avatarFallbackColor(seed: seed))

                if let urlString, let url = URL(string: urlString) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            Text(initials)
                                .font(.system(size: size * 0.36, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                } else {
                    Text(initials)
                        .font(.system(size: size * 0.36, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())

            if let status {
                Circle()
                    .fill(statusColor(status))
                    .frame(width: size * 0.32, height: size * 0.32)
                    .overlay(
                        Circle()
                            .stroke(bgSidebar, lineWidth: 2)
                    )
                    .offset(x: 1, y: 1)
            }
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch status.lowercased() {
        case "online":
            return discordGreen
        case "idle":
            return discordYellow
        case "dnd":
            return discordRed
        default:
            return Color(red: 128 / 255, green: 132 / 255, blue: 142 / 255)
        }
    }

    private func statusDisplayLabel(_ status: String) -> String {
        switch status.lowercased() {
        case "online":
            return "En línea"
        case "idle":
            return "Ausente"
        case "dnd":
            return "No molestar"
        case "invisible":
            return "Invisible"
        default:
            return "Desconectado"
        }
    }

    private var gatewayStatusColor: Color {
        switch store.connectionState {
        case .connected:
            return discordGreen
        case .connecting, .reconnecting:
            return discordYellow
        case .error:
            return discordRed
        case .disconnected:
            return discordMuted
        }
    }

    private func avatarFallbackColor(seed: String) -> Color {
        let palette: [Color] = [
            Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255),
            Color(red: 59 / 255, green: 165 / 255, blue: 92 / 255),
            Color(red: 235 / 255, green: 69 / 255, blue: 158 / 255),
            Color(red: 250 / 255, green: 166 / 255, blue: 26 / 255),
            Color(red: 237 / 255, green: 66 / 255, blue: 69 / 255),
            Color(red: 0 / 255, green: 168 / 255, blue: 252 / 255)
        ]
        var hash = 0
        for scalar in seed.unicodeScalars {
            hash = (hash &* 31) &+ Int(scalar.value)
        }
        return palette[abs(hash) % palette.count]
    }

    private func colorFromRGBInt(_ value: Int?) -> Color? {
        guard let value, value > 0 else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}

// MARK: - Image Attachment Preview & Save to Photos Sheet

private struct PreviewImageItem: Identifiable {
    let id = UUID()
    let url: URL
    let filename: String
}

private struct ImageAttachmentPreviewSheet: View {
    let item: PreviewImageItem

    @Environment(\.dismiss) private var dismiss
    @State private var isSaving: Bool = false
    @State private var saveFeedback: String? = nil

    private let discordDarkBG = Color(red: 30 / 255, green: 31 / 255, blue: 34 / 255)
    private let discordBlurple = Color(red: 88 / 255, green: 101 / 255, blue: 242 / 255)

    var body: some View {
        NavigationStack {
            ZStack {
                discordDarkBG.ignoresSafeArea()

                VStack(spacing: 14) {
                    Spacer()

                    AsyncImage(url: item.url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .padding(.horizontal, 16)
                        case .failure:
                            VStack(spacing: 8) {
                                Image(systemName: "photo.badge.exclamationmark")
                                    .font(.system(size: 32))
                                    .foregroundColor(.secondary)
                                Text("No se pudo cargar la imagen")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                        default:
                            ProgressView()
                                .tint(discordBlurple)
                        }
                    }

                    if let saveFeedback {
                        Text(saveFeedback)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.9))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        Button {
                            saveImageToPhotos()
                        } label: {
                            HStack(spacing: 6) {
                                if isSaving {
                                    ProgressView().tint(.white).scaleEffect(0.8)
                                } else {
                                    Image(systemName: "square.and.arrow.down")
                                }
                                Text("Guardar en Fotos")
                                    .font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(discordBlurple)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isSaving)

                        Button {
                            UIApplication.shared.open(item.url)
                        } label: {
                            Label("Abrir", systemImage: "safari")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 11)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.white.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle(item.filename)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(discordDarkBG, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(discordBlurple)
    }

    private func saveImageToPhotos() {
        guard !isSaving else { return }
        isSaving = true
        saveFeedback = nil

        let targetURL = item.url
        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: targetURL)
                await MainActor.run {
                    DiscordMediaModule.shared.saveImageToPhotos(data: data) { _, message in
                        isSaving = false
                        saveFeedback = message
                    }
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    saveFeedback = "Error al descargar imagen: \(error.localizedDescription)"
                }
            }
        }
    }
}
