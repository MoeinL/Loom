import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published var providers: [KeyProvider] = []
    @Published var modelGroups: [ModelGroup] = []
    @Published var agents: [AgentPersona] = []
    @Published var threads: [ChatThread] = []
    @Published var globalUserMarkdown: String = AgentPersona.defaultUser
    @Published var remoteCompute: RemoteComputeConfig = RemoteComputeConfig()
    @Published var activeSendTasks: [UUID: Task<Void, Never>] = [:]
    @Published var isProbingKeys: Bool = false

    private let saveURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.saveURL = docs.appendingPathComponent("loom_data.json")
        load()
        if agents.isEmpty {
            seedStarters()
        }
    }

    private func seedStarters() {
        let architect = AgentPersona(
            name: "架构师",
            soulMarkdown: """
            # 架构师

            负责拆解复杂问题、设计方案与审查代码边界。

            ## 风格
            - 先给核心结论，再列取舍。
            - 指出风险与最简替代方案。
            """,
            memoryMarkdown: AgentPersona.defaultMemory,
            userMarkdown: globalUserMarkdown,
            preferredModel: "",
            autoFallbackEnabled: true
        )
        let coder = AgentPersona(
            name: "代码手",
            soulMarkdown: """
            # 代码手

            擅长快速编写清晰、可运行的代码与脚本，排查接口与报错。

            ## 风格
            - 直接给完整可用代码，少废话。
            - 顺手说明怎么运行与验证。
            """,
            memoryMarkdown: AgentPersona.defaultMemory,
            userMarkdown: globalUserMarkdown,
            preferredModel: "",
            autoFallbackEnabled: true
        )
        let quick = AgentPersona(
            name: "快查",
            soulMarkdown: """
            # 快查

            负责快速总结、润色文案、翻译和日常问答。

            ## 风格
            - 两三句话讲清楚，不拖泥带水。
            """,
            memoryMarkdown: AgentPersona.defaultMemory,
            userMarkdown: globalUserMarkdown,
            preferredModel: "",
            autoFallbackEnabled: true
        )
        agents = [architect, coder, quick]
        threads = [
            ChatThread(
                title: "技术小组",
                isGroup: true,
                memberIds: [architect.id, coder.id, quick.id],
                maxRounds: 1,
                messages: []
            )
        ]
        save()
    }

    func save() {
        let backup = LoomBackup(
            providers: providers,
            agents: agents,
            threads: threads,
            globalUserMarkdown: globalUserMarkdown,
            remoteCompute: remoteCompute,
            modelGroups: modelGroups
        )
        if let data = try? JSONEncoder().encode(backup) {
            try? data.write(to: saveURL, options: .atomic)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let backup = try? JSONDecoder().decode(LoomBackup.self, from: data) else { return }
        providers = backup.providers
        agents = backup.agents
        threads = backup.threads
        globalUserMarkdown = backup.globalUserMarkdown
        remoteCompute = backup.remoteCompute
        modelGroups = backup.modelGroups
    }

    var availableProviderCount: Int {
        providers.filter { $0.isCurrentlyAvailable && $0.health != .offline }.count
    }

    func agent(by id: UUID) -> AgentPersona? {
        agents.first(where: { $0.id == id })
    }

    func provider(by id: UUID?) -> KeyProvider? {
        guard let id else { return nil }
        return providers.first(where: { $0.id == id })
    }

    func upsertProvider(_ provider: KeyProvider) {
        if let idx = providers.firstIndex(where: { $0.id == provider.id }) {
            providers[idx] = provider
        } else {
            providers.append(provider)
        }
        save()
    }

    func deleteProvider(id: UUID) {
        providers.removeAll { $0.id == id }
        save()
    }

    func upsertAgent(_ agent: AgentPersona) {
        if let idx = agents.firstIndex(where: { $0.id == agent.id }) {
            agents[idx] = agent
        } else {
            agents.append(agent)
        }
        save()
    }

    func deleteAgent(id: UUID) {
        agents.removeAll { $0.id == id }
        for idx in threads.indices {
            threads[idx].memberIds.removeAll { $0 == id }
        }
        save()
    }

    func createQuickSingleChat() -> ChatThread {
        let defaultGroup = modelGroups.first(where: { $0.isDefault }) ?? modelGroups.first
        let firstOnline = providers.first(where: { $0.isCurrentlyAvailable && $0.health != .offline }) ?? providers.first
        let thread = ChatThread(
            title: "新对话",
            isGroup: false,
            memberIds: [],
            maxRounds: 1,
            selectedModelGroupId: defaultGroup?.id,
            selectedProviderId: defaultGroup == nil ? firstOnline?.id : nil,
            selectedModel: defaultGroup == nil ? firstOnline?.models.first : nil
        )
        threads.insert(thread, at: 0)
        save()
        return thread
    }

    func upsertModelGroup(_ group: ModelGroup) {
        var copy = group
        if copy.isDefault {
            for idx in modelGroups.indices { modelGroups[idx].isDefault = false }
        }
        if let idx = modelGroups.firstIndex(where: { $0.id == copy.id }) {
            modelGroups[idx] = copy
        } else {
            if modelGroups.isEmpty { copy.isDefault = true }
            modelGroups.append(copy)
        }
        save()
    }

    func deleteModelGroup(id: UUID) {
        modelGroups.removeAll { $0.id == id }
        for idx in threads.indices where threads[idx].selectedModelGroupId == id {
            threads[idx].selectedModelGroupId = nil
        }
        save()
    }

    func createThread(title: String, isGroup: Bool, memberIds: [UUID], maxRounds: Int = 1) -> ChatThread {
        let limited = Array(memberIds.prefix(10))
        let thread = ChatThread(title: title, isGroup: isGroup, memberIds: limited, maxRounds: max(1, min(3, maxRounds)))
        threads.insert(thread, at: 0)
        save()
        return thread
    }

    func probeAllProviders() async {
        guard !isProbingKeys else { return }
        isProbingKeys = true
        defer { isProbingKeys = false }

        let ids = providers.map(\.id)
        for id in ids {
            guard let idx = providers.firstIndex(where: { $0.id == id }) else { continue }
            let target = providers[idx]
            do {
                let res = try await OpenAIClient.fetchModels(for: target)
                if let liveIdx = providers.firstIndex(where: { $0.id == id }) {
                    providers[liveIdx].health = .online
                    providers[liveIdx].latencyMs = res.latencyMs
                    providers[liveIdx].cooldownUntil = nil
                    providers[liveIdx].lastError = nil
                    if !res.models.isEmpty {
                        providers[liveIdx].models = res.models
                    }
                }
            } catch {
                if let liveIdx = providers.firstIndex(where: { $0.id == id }) {
                    providers[liveIdx].health = .offline
                    providers[liveIdx].lastError = error.localizedDescription
                }
            }
        }
        save()
    }

    func stopGenerating(in threadId: UUID) {
        activeSendTasks[threadId]?.cancel()
        activeSendTasks[threadId] = nil
        if let tIdx = threads.firstIndex(where: { $0.id == threadId }) {
            for mIdx in threads[tIdx].messages.indices where threads[tIdx].messages[mIdx].isStreaming {
                threads[tIdx].messages[mIdx].isStreaming = false
            }
        }
        save()
    }

    func sendMessage(in threadId: UUID, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let tIdx = threads.firstIndex(where: { $0.id == threadId }) else { return }

        stopGenerating(in: threadId)

        let userMsg = ChatMessage(role: .user, content: trimmed)
        threads[tIdx].messages.append(userMsg)
        threads[tIdx].updatedAt = Date()

        // Auto-title blank single chats from the first user prompt (like Minis "在嗎？")
        if !threads[tIdx].isGroup && threads[tIdx].messages.count == 1 && (threads[tIdx].title == "新对话" || threads[tIdx].title.isEmpty) {
            threads[tIdx].title = String(trimmed.prefix(18))
        }

        // Direct single-chat mode (Minis style: no persona required, uses selected ModelGroup / Model)
        if !threads[tIdx].isGroup && threads[tIdx].memberIds.isEmpty {
            let snapshotMessages = threads[tIdx].messages
            let groupId = threads[tIdx].selectedModelGroupId
            let providerId = threads[tIdx].selectedProviderId
            let modelName = threads[tIdx].selectedModel
            let placeholder = ChatMessage(role: .assistant, content: "", senderName: "Loom", isStreaming: true)
            threads[tIdx].messages.append(placeholder)
            save()

            let task = Task { @MainActor in
                await self.runDirectChatReply(
                    threadId: threadId,
                    messageId: placeholder.id,
                    groupId: groupId,
                    providerId: providerId,
                    model: modelName,
                    history: snapshotMessages
                )
                self.activeSendTasks[threadId] = nil
                self.save()
            }
            activeSendTasks[threadId] = task
            return
        }

        // Pick target agents: if @Name is present, target only mentioned members; otherwise all members
        let allMembers = threads[tIdx].memberIds.compactMap { agent(by: $0) }
        let mentioned = allMembers.filter { trimmed.contains("@\($0.name)") }
        let targets = mentioned.isEmpty ? allMembers : mentioned
        guard !targets.isEmpty else {
            save()
            return
        }

        let snapshotMessages = threads[tIdx].messages
        let rounds = threads[tIdx].isGroup ? max(1, min(3, threads[tIdx].maxRounds)) : 1

        // Pre-create streaming placeholders for round 1 so all agents appear immediately and stream in parallel
        var roundOneMap: [(AgentPersona, UUID)] = []
        for agent in targets {
            let placeholder = ChatMessage(
                role: .assistant,
                content: "",
                senderAgentId: agent.id,
                senderName: agent.name,
                isStreaming: true
            )
            threads[tIdx].messages.append(placeholder)
            roundOneMap.append((agent, placeholder.id))
        }
        save()

        let task = Task { @MainActor in
            await withTaskGroup(of: Void.self) { group in
                for (agent, msgId) in roundOneMap {
                    group.addTask {
                        await self.runSingleAgentReply(
                            threadId: threadId,
                            messageId: msgId,
                            agent: agent,
                            history: snapshotMessages
                        )
                    }
                }
            }

            // Optional follow-up rounds in group chat (sequential after parallel round 1)
            if rounds > 1, !Task.isCancelled, targets.count > 1 {
                for _ in 2...rounds {
                    if Task.isCancelled { break }
                    guard let liveIdx = self.threads.firstIndex(where: { $0.id == threadId }) else { break }
                    let latestHistory = self.threads[liveIdx].messages
                    let responder = targets.first!
                    let followMsg = ChatMessage(
                        role: .assistant,
                        content: "",
                        senderAgentId: responder.id,
                        senderName: responder.name,
                        isStreaming: true
                    )
                    self.threads[liveIdx].messages.append(followMsg)
                    await self.runSingleAgentReply(
                        threadId: threadId,
                        messageId: followMsg.id,
                        agent: responder,
                        history: latestHistory
                    )
                }
            }

            self.activeSendTasks[threadId] = nil
            self.save()
        }
        activeSendTasks[threadId] = task
    }

    private func buildSystemPrompt(for agent: AgentPersona) -> String {
        let userText = agent.userMarkdown.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? globalUserMarkdown
            : agent.userMarkdown
        return """
        \(agent.soulMarkdown)

        ---
        [长期记忆]
        \(agent.memoryMarkdown)

        ---
        [用户信息]
        \(userText)
        """
    }

    private func runDirectChatReply(
        threadId: UUID,
        messageId: UUID,
        groupId: UUID?,
        providerId: UUID?,
        model: String?,
        history: [ChatMessage]
    ) async {
        let candidates: [RouteCandidate]
        if let gid = groupId, let group = modelGroups.first(where: { $0.id == gid }) {
            let groupCandidates = KeyPoolRouter.buildCandidates(group: group, from: providers)
            candidates = groupCandidates.isEmpty
                ? KeyPoolRouter.buildCandidates(providerId: providerId, model: model, from: providers)
                : groupCandidates
        } else {
            candidates = KeyPoolRouter.buildCandidates(providerId: providerId, model: model, from: providers)
        }

        guard !candidates.isEmpty else {
            updateMessage(threadId: threadId, messageId: messageId) { msg in
                msg.isStreaming = false
                msg.errorText = "没有可用的 Key，请先到「设定 → 管理 AI 服務商」添加"
            }
            return
        }

        var apiMessages: [[String: String]] = [["role": "system", "content": globalUserMarkdown]]
        for item in history.suffix(24) {
            if item.role == .user {
                apiMessages.append(["role": "user", "content": item.content])
            } else if item.role == .assistant, !item.content.isEmpty {
                apiMessages.append(["role": "assistant", "content": item.content])
            }
        }

        var lastError = "所有可用 Key 均请求失败"
        for candidate in candidates {
            if Task.isCancelled { return }
            updateMessage(threadId: threadId, messageId: messageId) { msg in
                msg.content = ""
                msg.errorText = nil
                msg.usedProviderName = candidate.provider.name
                msg.usedModel = candidate.model
                msg.didFallback = !candidate.isPreferred
                msg.isStreaming = true
            }
            do {
                try await OpenAIClient.streamChat(
                    provider: candidate.provider,
                    model: candidate.model,
                    messages: apiMessages
                ) { [weak self] delta in
                    Task { @MainActor in
                        self?.appendDelta(threadId: threadId, messageId: messageId, delta: delta)
                    }
                }
                if let pIdx = providers.firstIndex(where: { $0.id == candidate.provider.id }) {
                    providers[pIdx].health = .online
                    providers[pIdx].cooldownUntil = nil
                    providers[pIdx].lastError = nil
                }
                updateMessage(threadId: threadId, messageId: messageId) { msg in
                    msg.isStreaming = false
                }
                return
            } catch is CancellationError {
                updateMessage(threadId: threadId, messageId: messageId) { msg in
                    msg.isStreaming = false
                }
                return
            } catch {
                lastError = error.localizedDescription
                let code = (error as? OpenAIStreamError)?.statusCode
                if let cd = KeyPoolRouter.shouldCooldown(for: code),
                   let pIdx = providers.firstIndex(where: { $0.id == candidate.provider.id }) {
                    providers[pIdx].health = .cooldown
                    providers[pIdx].cooldownUntil = Date().addingTimeInterval(cd)
                    providers[pIdx].lastError = lastError
                }
            }
        }

        updateMessage(threadId: threadId, messageId: messageId) { msg in
            msg.isStreaming = false
            msg.errorText = lastError
        }
    }

    private func runSingleAgentReply(
        threadId: UUID,
        messageId: UUID,
        agent: AgentPersona,
        history: [ChatMessage]
    ) async {
        let candidates = KeyPoolRouter.buildCandidates(for: agent, from: providers)
        guard !candidates.isEmpty else {
            updateMessage(threadId: threadId, messageId: messageId) { msg in
                msg.isStreaming = false
                msg.errorText = "没有可用的 Key，请先到「设置 → Key 池」添加"
            }
            return
        }

        var apiMessages: [[String: String]] = [["role": "system", "content": buildSystemPrompt(for: agent)]]
        for item in history.suffix(20) {
            if item.role == .user {
                apiMessages.append(["role": "user", "content": item.content])
            } else if item.role == .assistant, !item.content.isEmpty {
                let prefix = item.senderName.map { "[\($0)] " } ?? ""
                apiMessages.append(["role": "assistant", "content": "\(prefix)\(item.content)"])
            }
        }

        var lastError = "所有可用 Key 均请求失败"

        for candidate in candidates {
            if Task.isCancelled { return }

            updateMessage(threadId: threadId, messageId: messageId) { msg in
                msg.content = ""
                msg.errorText = nil
                msg.usedProviderName = candidate.provider.name
                msg.usedModel = candidate.model
                msg.didFallback = !candidate.isPreferred
                msg.isStreaming = true
            }

            do {
                try await OpenAIClient.streamChat(
                    provider: candidate.provider,
                    model: candidate.model,
                    messages: apiMessages
                ) { [weak self] delta in
                    Task { @MainActor in
                        self?.appendDelta(threadId: threadId, messageId: messageId, delta: delta)
                    }
                }

                // Mark provider healthy on success
                if let pIdx = providers.firstIndex(where: { $0.id == candidate.provider.id }) {
                    providers[pIdx].health = .online
                    providers[pIdx].cooldownUntil = nil
                    providers[pIdx].lastError = nil
                }

                updateMessage(threadId: threadId, messageId: messageId) { msg in
                    msg.isStreaming = false
                }
                return
            } catch is CancellationError {
                updateMessage(threadId: threadId, messageId: messageId) { msg in
                    msg.isStreaming = false
                }
                return
            } catch {
                lastError = error.localizedDescription
                let code = (error as? OpenAIStreamError)?.statusCode
                if let cd = KeyPoolRouter.shouldCooldown(for: code),
                   let pIdx = providers.firstIndex(where: { $0.id == candidate.provider.id }) {
                    providers[pIdx].health = .cooldown
                    providers[pIdx].cooldownUntil = Date().addingTimeInterval(cd)
                    providers[pIdx].lastError = lastError
                }
            }
        }

        updateMessage(threadId: threadId, messageId: messageId) { msg in
            msg.isStreaming = false
            msg.errorText = lastError
        }
    }

    private func appendDelta(threadId: UUID, messageId: UUID, delta: String) {
        guard let tIdx = threads.firstIndex(where: { $0.id == threadId }),
              let mIdx = threads[tIdx].messages.firstIndex(where: { $0.id == messageId }) else { return }
        threads[tIdx].messages[mIdx].content += delta
    }

    private func updateMessage(threadId: UUID, messageId: UUID, mutate: (inout ChatMessage) -> Void) {
        guard let tIdx = threads.firstIndex(where: { $0.id == threadId }),
              let mIdx = threads[tIdx].messages.firstIndex(where: { $0.id == messageId }) else { return }
        mutate(&threads[tIdx].messages[mIdx])
    }
}
