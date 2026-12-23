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

struct ChatThread: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var isGroup: Bool
    var memberIds: [UUID]
    var maxRounds: Int = 1
    var messages: [ChatMessage] = []
    var updatedAt: Date = Date()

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
}
