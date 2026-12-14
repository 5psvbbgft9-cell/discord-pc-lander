import Foundation

enum DPCClientConstants {
    static let desktopVersion = "1.0.9256"
    static let appVersion = "8.0.0"
}

enum DPCGatewayConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case reconnecting
    case error(String)

    var isConnected: Bool {
        if case .connected = self {
            return true
        }
        return false
    }

    var statusText: String {
        switch self {
        case .disconnected:
            return "Desconectado"
        case .connecting:
            return "Conectando..."
        case .connected:
            return "Conectado"
        case .reconnecting:
            return "Reconectando..."
        case .error(let detail):
            let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Error de conexión" : "Error: \(trimmed)"
        }
    }
}

struct DPCEngineInfo: Codable, Equatable, Sendable {
    let engine: String
    let version: String
    let target: String
    let `protocol`: String
    let identity: String

    var protocolName: String { `protocol` }

    static let fallback = DPCEngineInfo(
        engine: "discord_pc_core (Rust)",
        version: DPCClientConstants.appVersion,
        target: "aarch64-apple-ios",
        protocol: "Discord Gateway v9 (zlib-stream) + REST v9",
        identity: "Windows 11 · Discord Client \(DPCClientConstants.desktopVersion)"
    )

    enum CodingKeys: String, CodingKey {
        case engine
        case version
        case target
        case `protocol`
        case identity
    }

    init(
        engine: String = "discord_pc_core (Rust)",
        version: String = DPCClientConstants.appVersion,
        target: String = "aarch64-apple-ios",
        protocol protocolName: String = "Discord Gateway v9 (zlib-stream) + REST v9",
        identity: String = "Windows 11 · Discord Client \(DPCClientConstants.desktopVersion)"
    ) {
        self.engine = engine
        self.version = version
        self.target = target
        self.`protocol` = protocolName
        self.identity = identity
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.engine = (try? container.decodeIfPresent(String.self, forKey: .engine)) ?? Self.fallback.engine
        self.version = (try? container.decodeIfPresent(String.self, forKey: .version)) ?? Self.fallback.version
        self.target = (try? container.decodeIfPresent(String.self, forKey: .target)) ?? Self.fallback.target
        self.`protocol` = (try? container.decodeIfPresent(String.self, forKey: .protocol)) ?? Self.fallback.`protocol`
        self.identity = (try? container.decodeIfPresent(String.self, forKey: .identity)) ?? Self.fallback.identity
    }
}

struct DPCUser: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let username: String
    let globalName: String?
    let avatarURL: String?
    let discriminator: String?
    var status: String

    var global_name: String? { globalName }
    var avatar_url: String? { avatarURL }

    var displayName: String {
        if let globalName, !globalName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return globalName
        }
        return username
    }

    var initials: String {
        DPCModelFormatting.initials(from: displayName)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case globalName = "global_name"
        case avatarURL = "avatar_url"
        case discriminator
        case status
    }

    init(
        id: String,
        username: String,
        globalName: String? = nil,
        avatarURL: String? = nil,
        discriminator: String? = nil,
        status: String = "online"
    ) {
        self.id = id
        self.username = username
        self.globalName = globalName
        self.avatarURL = avatarURL
        self.discriminator = discriminator
        self.status = status
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        self.username = (try? container.decodeIfPresent(String.self, forKey: .username)) ?? "Usuario"
        self.globalName = try? container.decodeIfPresent(String.self, forKey: .globalName)
        self.avatarURL = try? container.decodeIfPresent(String.self, forKey: .avatarURL)
        self.discriminator = try? container.decodeIfPresent(String.self, forKey: .discriminator)
        self.status = (try? container.decodeIfPresent(String.self, forKey: .status)) ?? "online"
    }
}

struct DPCChannel: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let guildID: String?
    let name: String
    let kind: Int
    let position: Int
    let parentID: String?
    let topic: String?

    var guild_id: String? { guildID }
    var parent_id: String? { parentID }

    var isCategory: Bool { kind == 4 }
    var isVoice: Bool { kind == 2 || kind == 13 }
    var isStage: Bool { kind == 13 }
    var isAnnouncement: Bool { kind == 5 }
    var isForum: Bool { kind == 15 }
    var isTextLike: Bool { kind == 0 || kind == 1 || kind == 3 || kind == 5 || kind == 15 }

    enum CodingKeys: String, CodingKey {
        case id
        case guildID = "guild_id"
        case name
        case kind
        case position
        case parentID = "parent_id"
        case topic
    }

    init(
        id: String,
        guildID: String? = nil,
        name: String,
        kind: Int = 0,
        position: Int = 0,
        parentID: String? = nil,
        topic: String? = nil
    ) {
        self.id = id
        self.guildID = guildID
        self.name = name
        self.kind = kind
        self.position = position
        self.parentID = parentID
        self.topic = topic
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        self.guildID = try? container.decodeIfPresent(String.self, forKey: .guildID)
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "canal"
        self.kind = (try? container.decodeIfPresent(Int.self, forKey: .kind)) ?? 0
        self.position = (try? container.decodeIfPresent(Int.self, forKey: .position)) ?? 0
        self.parentID = try? container.decodeIfPresent(String.self, forKey: .parentID)
        self.topic = try? container.decodeIfPresent(String.self, forKey: .topic)
    }
}

struct DPCGuild: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let iconURL: String?
    let memberCount: Int
    var channels: [DPCChannel]

    var icon_url: String? { iconURL }
    var member_count: Int { memberCount }

    var initials: String {
        DPCModelFormatting.initials(from: name)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case iconURL = "icon_url"
        case memberCount = "member_count"
        case channels
    }

    init(
        id: String,
        name: String,
        iconURL: String? = nil,
        memberCount: Int = 0,
        channels: [DPCChannel] = []
    ) {
        self.id = id
        self.name = name
        self.iconURL = iconURL
        self.memberCount = memberCount
        self.channels = channels
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        self.name = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? "Servidor"
        self.iconURL = try? container.decodeIfPresent(String.self, forKey: .iconURL)
        self.memberCount = (try? container.decodeIfPresent(Int.self, forKey: .memberCount)) ?? 0
        self.channels = (try? container.decodeIfPresent([DPCChannel].self, forKey: .channels)) ?? []
    }
}

struct DPCDMChannel: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let recipientUsername: String
    let avatarURL: String?
    let lastMessageID: String?

    var recipient_username: String { recipientUsername }
    var avatar_url: String? { avatarURL }
    var last_message_id: String? { lastMessageID }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? recipientUsername : trimmed
    }

    var initials: String {
        DPCModelFormatting.initials(from: displayName)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case recipientUsername = "recipient_username"
        case avatarURL = "avatar_url"
        case lastMessageID = "last_message_id"
    }

    init(
        id: String,
        name: String,
        recipientUsername: String = "",
        avatarURL: String? = nil,
        lastMessageID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.recipientUsername = recipientUsername
        self.avatarURL = avatarURL
        self.lastMessageID = lastMessageID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        let rawRecipient = (try? container.decodeIfPresent(String.self, forKey: .recipientUsername)) ?? ""
        let rawName = (try? container.decodeIfPresent(String.self, forKey: .name)) ?? ""
        self.recipientUsername = rawRecipient.isEmpty ? rawName : rawRecipient
        self.name = rawName.isEmpty ? rawRecipient : rawName
        self.avatarURL = try? container.decodeIfPresent(String.self, forKey: .avatarURL)
        self.lastMessageID = try? container.decodeIfPresent(String.self, forKey: .lastMessageID)
    }
}

struct DPCAttachment: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let filename: String
    let url: String
    let contentType: String?
    let width: Int?
    let height: Int?
    let size: Int

    var content_type: String? { contentType }

    var isImage: Bool {
        if let contentType, contentType.lowercased().hasPrefix("image/") {
            return true
        }
        let lower = filename.lowercased()
        return lower.hasSuffix(".png")
            || lower.hasSuffix(".jpg")
            || lower.hasSuffix(".jpeg")
            || lower.hasSuffix(".gif")
            || lower.hasSuffix(".webp")
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(max(0, size)), countStyle: .file)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case filename
        case url
        case contentType = "content_type"
        case width
        case height
        case size
    }

    init(
        id: String = UUID().uuidString,
        filename: String,
        url: String,
        contentType: String? = nil,
        width: Int? = nil,
        height: Int? = nil,
        size: Int = 0
    ) {
        self.id = id
        self.filename = filename
        self.url = url
        self.contentType = contentType
        self.width = width
        self.height = height
        self.size = size
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.url = (try? container.decodeIfPresent(String.self, forKey: .url)) ?? ""
        self.filename = (try? container.decodeIfPresent(String.self, forKey: .filename)) ?? "archivo"
        let decodedID = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? ""
        self.id = decodedID.isEmpty ? (self.url.isEmpty ? UUID().uuidString : self.url) : decodedID
        self.contentType = try? container.decodeIfPresent(String.self, forKey: .contentType)
        self.width = try? container.decodeIfPresent(Int.self, forKey: .width)
        self.height = try? container.decodeIfPresent(Int.self, forKey: .height)
        self.size = (try? container.decodeIfPresent(Int.self, forKey: .size)) ?? 0
    }
}

struct DPCEmbed: Codable, Identifiable, Equatable, Sendable {
    let title: String?
    let description: String?
    let url: String?
    let color: Int?
    let thumbnailURL: String?
    let imageURL: String?

    var thumbnail_url: String? { thumbnailURL }
    var image_url: String? { imageURL }

    var id: String {
        [title ?? "", url ?? "", description ?? "", imageURL ?? "", thumbnailURL ?? ""]
            .joined(separator: "|")
    }

    enum CodingKeys: String, CodingKey {
        case title
        case description
        case url
        case color
        case thumbnailURL = "thumbnail_url"
        case imageURL = "image_url"
    }

    init(
        title: String? = nil,
        description: String? = nil,
        url: String? = nil,
        color: Int? = nil,
        thumbnailURL: String? = nil,
        imageURL: String? = nil
    ) {
        self.title = title
        self.description = description
        self.url = url
        self.color = color
        self.thumbnailURL = thumbnailURL
        self.imageURL = imageURL
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.title = try? container.decodeIfPresent(String.self, forKey: .title)
        self.description = try? container.decodeIfPresent(String.self, forKey: .description)
        self.url = try? container.decodeIfPresent(String.self, forKey: .url)
        self.color = try? container.decodeIfPresent(Int.self, forKey: .color)
        self.thumbnailURL = try? container.decodeIfPresent(String.self, forKey: .thumbnailURL)
        self.imageURL = try? container.decodeIfPresent(String.self, forKey: .imageURL)
    }
}

struct DPCReaction: Codable, Identifiable, Equatable, Sendable {
    let emoji: String
    var count: Int
    var me: Bool

    var id: String { emoji }

    enum CodingKeys: String, CodingKey {
        case emoji
        case count
        case me
    }

    init(emoji: String, count: Int = 1, me: Bool = false) {
        self.emoji = emoji
        self.count = count
        self.me = me
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.emoji = (try? container.decodeIfPresent(String.self, forKey: .emoji)) ?? "👍"
        self.count = (try? container.decodeIfPresent(Int.self, forKey: .count)) ?? 1
        self.me = (try? container.decodeIfPresent(Bool.self, forKey: .me)) ?? false
    }
}

struct DPCMessage: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let channelID: String
    let content: String
    let timestamp: String
    let edited: Bool
    let authorID: String
    let authorName: String
    let authorAvatarURL: String?
    let authorBot: Bool
    let attachments: [DPCAttachment]
    let embeds: [DPCEmbed]
    var reactions: [DPCReaction]
    let referencedAuthor: String?
    let referencedContent: String?

    var channel_id: String { channelID }
    var author_id: String { authorID }
    var author_name: String { authorName }
    var author_avatar_url: String? { authorAvatarURL }
    var author_bot: Bool { authorBot }
    var referenced_author: String? { referencedAuthor }
    var referenced_content: String? { referencedContent }

    var formattedTimestamp: String {
        DPCModelFormatting.formatDiscordTimestamp(timestamp)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case channelID = "channel_id"
        case content
        case timestamp
        case edited
        case authorID = "author_id"
        case authorName = "author_name"
        case authorAvatarURL = "author_avatar_url"
        case authorBot = "author_bot"
        case attachments
        case embeds
        case reactions
        case referencedAuthor = "referenced_author"
        case referencedContent = "referenced_content"
    }

    init(
        id: String,
        channelID: String,
        content: String,
        timestamp: String = "",
        edited: Bool = false,
        authorID: String = "",
        authorName: String = "Usuario",
        authorAvatarURL: String? = nil,
        authorBot: Bool = false,
        attachments: [DPCAttachment] = [],
        embeds: [DPCEmbed] = [],
        reactions: [DPCReaction] = [],
        referencedAuthor: String? = nil,
        referencedContent: String? = nil
    ) {
        self.id = id
        self.channelID = channelID
        self.content = content
        self.timestamp = timestamp
        self.edited = edited
        self.authorID = authorID
        self.authorName = authorName
        self.authorAvatarURL = authorAvatarURL
        self.authorBot = authorBot
        self.attachments = attachments
        self.embeds = embeds
        self.reactions = reactions
        self.referencedAuthor = referencedAuthor
        self.referencedContent = referencedContent
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.channelID = (try? container.decodeIfPresent(String.self, forKey: .channelID)) ?? ""
        self.content = (try? container.decodeIfPresent(String.self, forKey: .content)) ?? ""
        self.timestamp = (try? container.decodeIfPresent(String.self, forKey: .timestamp)) ?? ""
        self.edited = (try? container.decodeIfPresent(Bool.self, forKey: .edited)) ?? false
        self.authorID = (try? container.decodeIfPresent(String.self, forKey: .authorID)) ?? ""
        self.authorName = (try? container.decodeIfPresent(String.self, forKey: .authorName)) ?? "Usuario"
        self.authorAvatarURL = try? container.decodeIfPresent(String.self, forKey: .authorAvatarURL)
        self.authorBot = (try? container.decodeIfPresent(Bool.self, forKey: .authorBot)) ?? false
        self.attachments = (try? container.decodeIfPresent([DPCAttachment].self, forKey: .attachments)) ?? []
        self.embeds = (try? container.decodeIfPresent([DPCEmbed].self, forKey: .embeds)) ?? []
        self.reactions = (try? container.decodeIfPresent([DPCReaction].self, forKey: .reactions)) ?? []
        self.referencedAuthor = try? container.decodeIfPresent(String.self, forKey: .referencedAuthor)
        self.referencedContent = try? container.decodeIfPresent(String.self, forKey: .referencedContent)
    }
}

struct DPCMember: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let username: String
    let displayName: String
    let avatarURL: String?
    var status: String
    let roleName: String?

    var display_name: String { displayName }
    var avatar_url: String? { avatarURL }
    var role_name: String? { roleName }

    var isOnline: Bool {
        let lowered = status.lowercased()
        return lowered != "offline" && lowered != "invisible" && !lowered.isEmpty
    }

    var initials: String {
        DPCModelFormatting.initials(from: displayName)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName = "display_name"
        case avatarURL = "avatar_url"
        case status
        case roleName = "role_name"
    }

    init(
        id: String,
        username: String,
        displayName: String? = nil,
        avatarURL: String? = nil,
        status: String = "offline",
        roleName: String? = nil
    ) {
        self.id = id
        self.username = username
        self.displayName = (displayName?.isEmpty == false) ? displayName! : username
        self.avatarURL = avatarURL
        self.status = status
        self.roleName = roleName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(String.self, forKey: .id)) ?? UUID().uuidString
        self.username = (try? container.decodeIfPresent(String.self, forKey: .username)) ?? "Usuario"
        let rawDisplay = (try? container.decodeIfPresent(String.self, forKey: .displayName)) ?? ""
        self.displayName = rawDisplay.isEmpty ? self.username : rawDisplay
        self.avatarURL = try? container.decodeIfPresent(String.self, forKey: .avatarURL)
        self.status = (try? container.decodeIfPresent(String.self, forKey: .status)) ?? "offline"
        self.roleName = try? container.decodeIfPresent(String.self, forKey: .roleName)
    }
}

struct DPCLoginResponse: Codable, Equatable, Sendable {
    let ok: Bool
    let token: String?
    let mfaRequired: Bool
    let ticket: String?
    let captchaRequired: Bool
    let error: String?

    enum CodingKeys: String, CodingKey {
        case ok
        case token
        case mfaRequired = "mfa_required"
        case ticket
        case captchaRequired = "captcha_required"
        case error
    }

    init(
        ok: Bool = false,
        token: String? = nil,
        mfaRequired: Bool = false,
        ticket: String? = nil,
        captchaRequired: Bool = false,
        error: String? = nil
    ) {
        self.ok = ok
        self.token = token
        self.mfaRequired = mfaRequired
        self.ticket = ticket
        self.captchaRequired = captchaRequired
        self.error = error
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.ok = (try? container.decodeIfPresent(Bool.self, forKey: .ok)) ?? false
        self.token = try? container.decodeIfPresent(String.self, forKey: .token)
        self.mfaRequired = (try? container.decodeIfPresent(Bool.self, forKey: .mfaRequired)) ?? false
        self.ticket = try? container.decodeIfPresent(String.self, forKey: .ticket)
        self.captchaRequired = (try? container.decodeIfPresent(Bool.self, forKey: .captchaRequired)) ?? false
        self.error = try? container.decodeIfPresent(String.self, forKey: .error)
    }
}

enum DPCModelFormatting {
    static func initials(from raw: String) -> String {
        let words = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace || $0 == "-" || $0 == "_" })
            .filter { !$0.isEmpty }
        if words.isEmpty {
            return "?"
        }
        if words.count == 1 {
            return String(words[0].prefix(2)).uppercased()
        }
        let first = words[0].prefix(1)
        let second = words[1].prefix(1)
        return (String(first) + String(second)).uppercased()
    }

    static func formatDiscordTimestamp(_ isoString: String) -> String {
        guard !isoString.isEmpty else { return "" }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]

        guard let date = fractional.date(from: isoString) ?? standard.date(from: isoString) else {
            return isoString
        }

        let calendar = Calendar.current
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "es_ES")
        timeFormatter.dateFormat = "HH:mm"
        let timeText = timeFormatter.string(from: date)

        if calendar.isDateInToday(date) {
            return "Hoy a las \(timeText)"
        }
        if calendar.isDateInYesterday(date) {
            return "Ayer a las \(timeText)"
        }

        let fullFormatter = DateFormatter()
        fullFormatter.locale = Locale(identifier: "es_ES")
        fullFormatter.dateFormat = "dd/MM/yyyy HH:mm"
        return fullFormatter.string(from: date)
    }
}
