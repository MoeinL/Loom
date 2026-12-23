import Foundation

enum ModelTier: String {
    case reasoning
    case coding
    case fast
}

struct RouteCandidate {
    let provider: KeyProvider
    let model: String
    let isPreferred: Bool
}

enum KeyPoolRouter {
    /// Automatically infers model tier from the model name or role soul — zero manual tag needed.
    static func inferTier(model: String, soul: String) -> ModelTier {
        let m = model.lowercased()
        let s = soul.lowercased()

        let reasoningKeywords = ["opus", "astra", "carbon", "o1", "o3", "o4", "r1", "reason", "think", "pro-max"]
        if reasoningKeywords.contains(where: { m.contains($0) }) { return .reasoning }

        let fastKeywords = ["flash", "mini", "haiku", "nano", "lite", "turbo", "hydrogen", "instant", "fast"]
        if fastKeywords.contains(where: { m.contains($0) }) { return .fast }

        let codingKeywords = ["sol", "sonnet", "codex", "coder", "code", "dev", "neon", "terra", "deepseek", "gpt-6", "gpt-5", "gpt-4"]
        if codingKeywords.contains(where: { m.contains($0) }) { return .coding }

        // Fallback to role persona text when preferredModel is blank
        let roleReasoning = ["架构", "逆向", "安全", "ctf", "推理", "审计", "architect", "security", "reverse"]
        if roleReasoning.contains(where: { s.contains($0) }) { return .reasoning }

        let roleFast = ["快", "总结", "翻译", "客服", "润色", "轻量", "summary", "quick", "assistant"]
        if roleFast.contains(where: { s.contains($0) }) { return .fast }

        return .coding
    }

    static func modelTier(_ model: String) -> ModelTier {
        inferTier(model: model, soul: "")
    }

    /// Builds an ordered list of (provider, model) candidates:
    /// 1. The agent's preferred provider + model (if configured and available)
    /// 2. If autoFallbackEnabled: other healthy providers supporting the exact same model
    /// 3. If autoFallbackEnabled: other healthy providers supporting a model of the inferred same tier
    /// 4. If autoFallbackEnabled: any remaining healthy provider + its first available model
    static func buildCandidates(for agent: AgentPersona, from providers: [KeyProvider]) -> [RouteCandidate] {
        let active = providers.filter { $0.isCurrentlyAvailable }
        guard !active.isEmpty else { return [] }

        let preferredModel = agent.preferredModel.trimmingCharacters(in: .whitespacesAndNewlines)
        var result: [RouteCandidate] = []
        var seen = Set<String>()

        func push(_ p: KeyProvider, _ m: String, isPreferred: Bool) {
            let modelName = m.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !modelName.isEmpty else { return }
            let key = "\(p.id.uuidString)|\(modelName.lowercased())"
            guard seen.insert(key).inserted else { return }
            result.append(RouteCandidate(provider: p, model: modelName, isPreferred: isPreferred))
        }

        // 1. Preferred provider + model
        if let pid = agent.preferredProviderId,
           let p = active.first(where: { $0.id == pid }) {
            let chosen = !preferredModel.isEmpty ? preferredModel : (p.models.first ?? "")
            push(p, chosen, isPreferred: true)
        } else if !preferredModel.isEmpty,
                  let p = active.first(where: { $0.models.contains(where: { $0.caseInsensitiveCompare(preferredModel) == .orderedSame }) }) {
            push(p, preferredModel, isPreferred: true)
        }

        guard agent.autoFallbackEnabled || result.isEmpty else {
            return result
        }

        // 2. Same exact model on any other available provider
        if !preferredModel.isEmpty {
            for p in active {
                if let exact = p.models.first(where: { $0.caseInsensitiveCompare(preferredModel) == .orderedSame }) {
                    push(p, exact, isPreferred: false)
                }
            }
        }

        // 3. Same automatically-inferred tier across all available providers
        let targetTier = inferTier(model: preferredModel, soul: agent.soulMarkdown)
        for p in active {
            if let sameTier = p.models.first(where: { modelTier($0) == targetTier }) {
                push(p, sameTier, isPreferred: result.isEmpty)
            }
        }

        // 4. Last resort: any working model from any healthy provider
        for p in active {
            if let firstModel = p.models.first {
                push(p, firstModel, isPreferred: result.isEmpty)
            } else if !preferredModel.isEmpty {
                push(p, preferredModel, isPreferred: result.isEmpty)
            }
        }

        return result
    }

    /// Builds ordered candidates from a Minis-style Model Group (FB failover chain).
    static func buildCandidates(group: ModelGroup, from providers: [KeyProvider]) -> [RouteCandidate] {
        let active = providers.filter { $0.isCurrentlyAvailable }
        guard !active.isEmpty else { return [] }

        var result: [RouteCandidate] = []
        var seen = Set<String>()

        for (index, member) in group.members.enumerated() {
            guard let p = active.first(where: { $0.id == member.providerId }) else { continue }
            let m = member.model.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !m.isEmpty else { continue }
            let key = "\(p.id.uuidString)|\(m.lowercased())"
            guard seen.insert(key).inserted else { continue }
            result.append(RouteCandidate(provider: p, model: m, isPreferred: index == 0))
        }
        return result
    }

    /// Builds ordered candidates for a direct single-chat model selection (with auto-failover to other keys).
    static func buildCandidates(providerId: UUID?, model: String?, from providers: [KeyProvider]) -> [RouteCandidate] {
        let active = providers.filter { $0.isCurrentlyAvailable }
        guard !active.isEmpty else { return [] }

        var result: [RouteCandidate] = []
        var seen = Set<String>()
        func push(_ p: KeyProvider, _ m: String, isPreferred: Bool) {
            let trimmed = m.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            let key = "\(p.id.uuidString)|\(trimmed.lowercased())"
            guard seen.insert(key).inserted else { return }
            result.append(RouteCandidate(provider: p, model: trimmed, isPreferred: isPreferred))
        }

        let targetModel = (model ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if let pid = providerId, let p = active.first(where: { $0.id == pid }) {
            let chosen = !targetModel.isEmpty ? targetModel : (p.models.first ?? "")
            push(p, chosen, isPreferred: true)
        } else if !targetModel.isEmpty,
                  let p = active.first(where: { $0.models.contains(where: { $0.caseInsensitiveCompare(targetModel) == .orderedSame }) }) {
            push(p, targetModel, isPreferred: true)
        }

        // Same model on any other available key
        if !targetModel.isEmpty {
            for p in active {
                if let exact = p.models.first(where: { $0.caseInsensitiveCompare(targetModel) == .orderedSame }) {
                    push(p, exact, isPreferred: result.isEmpty)
                }
            }
        }

        // Fallback to any healthy provider
        for p in active {
            if let first = p.models.first {
                push(p, first, isPreferred: result.isEmpty)
            }
        }
        return result
    }

    static func shouldCooldown(for statusCode: Int?) -> TimeInterval? {
        guard let code = statusCode else { return 90 }
        switch code {
        case 401, 403: return 300
        case 429: return 120
        case 500...599: return 180
        default: return nil
        }
    }
}
