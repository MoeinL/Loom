import Foundation

enum ProviderProtocol: String, Codable, CaseIterable, Identifiable {
    case auto
    case chatCompletions
    case responses
    case anthropic

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "自动识别"
        case .chatCompletions: return "Chat Completions"
        case .responses: return "Responses API"
        case .anthropic: return "Anthropic Messages"
        }
    }

    var shortLabel: String {
        switch self {
        case .auto: return "自动"
        case .chatCompletions: return "Chat"
        case .responses: return "Responses"
        case .anthropic: return "Anthropic"
        }
    }
}

enum ProviderHealth: String, Codable {
    case unknown
    case online
    case cooldown
    case offline
}

struct KeyProvider: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var baseURL: String
    var apiKey: String
    var models: [String] = []
    var isEnabled: Bool = true
    var apiProtocol: ProviderProtocol = .auto
    var health: ProviderHealth = .unknown
    var latencyMs: Int?
    var cooldownUntil: Date?
    var lastError: String?

    enum CodingKeys: String, CodingKey {
        case id, name, baseURL, apiKey, models, isEnabled, apiProtocol, health, latencyMs, cooldownUntil, lastError
    }

    init(
        id: UUID = UUID(),
        name: String,
        baseURL: String,
        apiKey: String,
        models: [String] = [],
        isEnabled: Bool = true,
        apiProtocol: ProviderProtocol = .auto,
        health: ProviderHealth = .unknown,
        latencyMs: Int? = nil,
        cooldownUntil: Date? = nil,
        lastError: String? = nil
    ) {
        self.id = id
        self.name = name
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.models = models
        self.isEnabled = isEnabled
        self.apiProtocol = apiProtocol
        self.health = health
        self.latencyMs = latencyMs
        self.cooldownUntil = cooldownUntil
        self.lastError = lastError
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        baseURL = try c.decode(String.self, forKey: .baseURL)
        apiKey = try c.decode(String.self, forKey: .apiKey)
        models = try c.decodeIfPresent([String].self, forKey: .models) ?? []
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        apiProtocol = try c.decodeIfPresent(ProviderProtocol.self, forKey: .apiProtocol) ?? .auto
        health = try c.decodeIfPresent(ProviderHealth.self, forKey: .health) ?? .unknown
        latencyMs = try c.decodeIfPresent(Int.self, forKey: .latencyMs)
        cooldownUntil = try c.decodeIfPresent(Date.self, forKey: .cooldownUntil)
        lastError = try c.decodeIfPresent(String.self, forKey: .lastError)
    }

    var normalizedBaseURL: String {
        var cleaned = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasSuffix("/") { cleaned.removeLast() }
        if !cleaned.hasSuffix("/v1") && !cleaned.contains("/v1/") {
            cleaned += "/v1"
        }
        return cleaned
    }

    var maskedKey: String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 10 else { return trimmed.isEmpty ? "未填写" : "••••••" }
        let prefix = trimmed.prefix(6)
        let suffix = trimmed.suffix(4)
        return "\(prefix)...\(suffix)"
    }

    var isCurrentlyAvailable: Bool {
        guard isEnabled, !apiKey.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        if let until = cooldownUntil, until > Date() {
            return false
        }
        return true
    }

    var statusLabel: String {
        if let until = cooldownUntil, until > Date() {
            let secs = max(1, Int(until.timeIntervalSinceNow))
            let mins = max(1, (secs + 59) / 60)
            return "冷却中 (\(mins)m)"
        }
        switch health {
        case .online:
            if let ms = latencyMs { return "\(ms)ms" }
            return "在线"
        case .cooldown:
            return "冷却中"
        case .offline:
            return "离线"
        case .unknown:
            return "未检测"
        }
    }
}
