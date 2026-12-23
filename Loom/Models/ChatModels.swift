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

struct RemoteComputeConfig: Codable, Hashable {
    var sshHost: String = ""
    var sshPort: Int = 22
    var sshUsername: String = "root"
    var sshEnabled: Bool = false

    var cloudProvider: String = "daytona" // daytona | e2b
    var cloudApiKey: String = ""
    var cloudEnabled: Bool = false
}

struct LoomBackup: Codable {
    var providers: [KeyProvider]
    var agents: [AgentPersona]
    var threads: [ChatThread]
    var globalUserMarkdown: String
    var remoteCompute: RemoteComputeConfig
}
