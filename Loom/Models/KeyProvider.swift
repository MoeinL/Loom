import Foundation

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
    var health: ProviderHealth = .unknown
    var latencyMs: Int?
    var cooldownUntil: Date?
    var lastError: String?

    var normalizedBaseURL: String {
        var cleaned = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while cleaned.hasSuffix("/") { cleaned.removeLast() }
        if !cleaned.hasSuffix("/v1") && !cleaned.contains("/v1/") {
            cleaned += "/v1"
        }
        return cleaned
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
