import Foundation

enum MessageRole: String, Codable {
    case user
    case assistant
    case system
}

struct ChatMessage: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var role: MessageRole
    var content: String
    var senderAgentId: UUID?
    var senderName: String?
    var usedProviderName: String?
    var usedModel: String?
    var didFallback: Bool = false
    var isStreaming: Bool = false
    var errorText: String?
    var createdAt: Date = Date()
}

struct ModelGroupMember: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var providerId: UUID
    var model: String
}

struct ModelGroup: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var members: [ModelGroupMember] = []
    var isDefault: Bool = false
}

struct ChatThread: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var isGroup: Bool
    var memberIds: [UUID]
    var maxRounds: Int = 1
    var selectedModelGroupId: UUID?
    var selectedProviderId: UUID?
    var selectedModel: String?
    var messages: [ChatMessage] = []
    var updatedAt: Date = Date()

    enum CodingKeys: String, CodingKey {
        case id, title, isGroup, memberIds, maxRounds
        case selectedModelGroupId, selectedProviderId, selectedModel
        case messages, updatedAt
    }

    init(
        id: UUID = UUID(),
        title: String,
        isGroup: Bool,
        memberIds: [UUID],
        maxRounds: Int = 1,
        selectedModelGroupId: UUID? = nil,
        selectedProviderId: UUID? = nil,
        selectedModel: String? = nil,
        messages: [ChatMessage] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.isGroup = isGroup
        self.memberIds = memberIds
        self.maxRounds = maxRounds
        self.selectedModelGroupId = selectedModelGroupId
        self.selectedProviderId = selectedProviderId
        self.selectedModel = selectedModel
        self.messages = messages
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "新对话"
        isGroup = try c.decodeIfPresent(Bool.self, forKey: .isGroup) ?? false
        memberIds = try c.decodeIfPresent([UUID].self, forKey: .memberIds) ?? []
        maxRounds = try c.decodeIfPresent(Int.self, forKey: .maxRounds) ?? 1
        selectedModelGroupId = try c.decodeIfPresent(UUID.self, forKey: .selectedModelGroupId)
        selectedProviderId = try c.decodeIfPresent(UUID.self, forKey: .selectedProviderId)
        selectedModel = try c.decodeIfPresent(String.self, forKey: .selectedModel)
        messages = try c.decodeIfPresent([ChatMessage].self, forKey: .messages) ?? []
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }

    var lastMessagePreview: String {
        guard let last = messages.last else { return "暂无消息" }
        let text = last.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty, let err = last.errorText { return err }
        if text.isEmpty { return "思考中…" }
        if let name = last.senderName, last.role == .assistant {
            return "\(name)：\(text)"
        }
        return text
    }
}

enum ComputerAuthMode: String, Codable, CaseIterable, Identifiable {
    case password
    case privateKey

    var id: String { rawValue }

    var label: String {
        switch self {
        case .password: return "密码"
        case .privateKey: return "私密密钥"
        }
    }
}

struct RemoteComputer: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String = ""
    var host: String = ""
    var port: Int = 22
    var username: String = ""
    var storageFolder: String = ""
    var useTailscale: Bool = false
    var authMode: ComputerAuthMode = .password
    var generatedPublicKey: String = ""
    var lastReachable: Bool?
    var lastLatencyMs: Int?
    var lastCheckedAt: Date?

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? host : trimmed
    }

    var addressSummary: String {
        let userPart = username.isEmpty ? "" : "\(username)@"
        return "\(userPart)\(host):\(port)"
    }

    var keychainAccount: String {
        "computer-\(id.uuidString)-\(authMode.rawValue)"
    }
}

struct RemoteComputeConfig: Codable, Hashable {
    var sshHost: String = ""
    var sshPort: Int = 22
    var sshUsername: String = "root"
    var sshEnabled: Bool = false

    var computers: [RemoteComputer] = []
    var tailscaleEnabled: Bool = false
    var tailscaleControlServer: String = "Tailscale（预设）"
    var tailscaleDeviceName: String = ""
    var tailscaleUseSubnets: Bool = false

    var cloudProvider: String = "daytona" // daytona | e2b
    var cloudApiKey: String = ""
    var cloudEnabled: Bool = false

    enum CodingKeys: String, CodingKey {
        case sshHost, sshPort, sshUsername, sshEnabled
        case computers, tailscaleEnabled, tailscaleControlServer, tailscaleDeviceName, tailscaleUseSubnets
        case cloudProvider, cloudApiKey, cloudEnabled
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sshHost = try c.decodeIfPresent(String.self, forKey: .sshHost) ?? ""
        sshPort = try c.decodeIfPresent(Int.self, forKey: .sshPort) ?? 22
        sshUsername = try c.decodeIfPresent(String.self, forKey: .sshUsername) ?? "root"
        sshEnabled = try c.decodeIfPresent(Bool.self, forKey: .sshEnabled) ?? false
        computers = try c.decodeIfPresent([RemoteComputer].self, forKey: .computers) ?? []
        tailscaleEnabled = try c.decodeIfPresent(Bool.self, forKey: .tailscaleEnabled) ?? false
        tailscaleControlServer = try c.decodeIfPresent(String.self, forKey: .tailscaleControlServer) ?? "Tailscale（预设）"
        tailscaleDeviceName = try c.decodeIfPresent(String.self, forKey: .tailscaleDeviceName) ?? ""
        tailscaleUseSubnets = try c.decodeIfPresent(Bool.self, forKey: .tailscaleUseSubnets) ?? false
        cloudProvider = try c.decodeIfPresent(String.self, forKey: .cloudProvider) ?? "daytona"
        cloudApiKey = try c.decodeIfPresent(String.self, forKey: .cloudApiKey) ?? ""
        cloudEnabled = try c.decodeIfPresent(Bool.self, forKey: .cloudEnabled) ?? false
    }
}

struct LoomBackup: Codable {
    var providers: [KeyProvider]
    var agents: [AgentPersona]
    var threads: [ChatThread]
    var globalUserMarkdown: String
    var remoteCompute: RemoteComputeConfig
    var modelGroups: [ModelGroup] = []

    enum CodingKeys: String, CodingKey {
        case providers, agents, threads, globalUserMarkdown, remoteCompute, modelGroups
    }

    init(
        providers: [KeyProvider],
        agents: [AgentPersona],
        threads: [ChatThread],
        globalUserMarkdown: String,
        remoteCompute: RemoteComputeConfig,
        modelGroups: [ModelGroup] = []
    ) {
        self.providers = providers
        self.agents = agents
        self.threads = threads
        self.globalUserMarkdown = globalUserMarkdown
        self.remoteCompute = remoteCompute
        self.modelGroups = modelGroups
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        providers = try c.decodeIfPresent([KeyProvider].self, forKey: .providers) ?? []
        agents = try c.decodeIfPresent([AgentPersona].self, forKey: .agents) ?? []
        threads = try c.decodeIfPresent([ChatThread].self, forKey: .threads) ?? []
        globalUserMarkdown = try c.decodeIfPresent(String.self, forKey: .globalUserMarkdown) ?? AgentPersona.defaultUser
        remoteCompute = try c.decodeIfPresent(RemoteComputeConfig.self, forKey: .remoteCompute) ?? RemoteComputeConfig()
        modelGroups = try c.decodeIfPresent([ModelGroup].self, forKey: .modelGroups) ?? []
    }
}
