import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        ProviderListView()
                    } label: {
                        settingsRow(icon: "key.fill", color: .blue, title: "管理 AI 服务商", detail: store.providers.isEmpty ? nil : "\(store.providers.count)")
                    }

                    NavigationLink {
                        ModelRoutingView()
                    } label: {
                        settingsRow(icon: "gearshape.2.fill", color: Color(red: 0.25, green: 0.45, blue: 0.95), title: "模型分组", detail: "自动切换")
                    }
                } header: {
                    Text("AI 服务商")
                } footer: {
                    Text("管理各 AI 服务商的 API Key，并在角色调用失败或超时时自动切换到可用节点。")
                }

                Section("记忆与技能") {
                    NavigationLink {
                        GlobalMemoryView()
                    } label: {
                        settingsRow(
                            icon: "brain.head.profile",
                            color: .pink,
                            title: "全局记忆与用户信息",
                            detail: store.crossSessionRecallEnabled ? "已开启" : "已关闭"
                        )
                    }

                    NavigationLink {
                        SkillsListView()
                    } label: {
                        settingsRow(
                            icon: "sparkles",
                            color: .orange,
                            title: "Skills 技能",
                            detail: store.skills.isEmpty ? nil : "\(store.skills.count)"
                        )
                    }

                    NavigationLink {
                        BrowserSettingsView()
                    } label: {
                        settingsRow(
                            icon: "globe",
                            color: .cyan,
                            title: "浏览器设定",
                            detail: store.browserSettings.userAgentMode.label
                        )
                    }
                }

                Section("外观") {
                    settingsRow(icon: "paintbrush.fill", color: .indigo, title: "外观", detail: "浅色极简")
                }

                Section("智能体运行时") {
                    NavigationLink {
                        ComputersView()
                    } label: {
                        settingsRow(
                            icon: "desktopcomputer",
                            color: .purple,
                            title: "远程电脑 (SSH)",
                            detail: store.remoteCompute.computers.isEmpty ? "未连接" : "\(store.remoteCompute.computers.count) 台"
                        )
                    }

                    NavigationLink {
                        CloudSandboxSettingsView()
                    } label: {
                        settingsRow(
                            icon: "cloud.fill",
                            color: .teal,
                            title: "云沙盒 (Daytona / E2B)",
                            detail: store.remoteCompute.cloudEnabled ? "已开启" : "未开启"
                        )
                    }
                }

                Section("关于") {
                    settingsRow(icon: "info.circle.fill", color: .gray, title: "版本", detail: "0.6.0 (build 6)")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("设定")
        }
    }

    private func settingsRow(icon: String, color: Color, title: String, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(color, in: Circle())
            Text(title)
                .foregroundStyle(.primary)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 1)
    }
}

// MARK: - AI 服务商列表（对齐 Minis IMG_4959 / IMG_4960）

struct ProviderListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showPicker = false
    @State private var selectedPreset: ProviderPreset?
    @State private var editingProvider: KeyProvider?

    private var groupedProviders: [(ProviderProtocol, [KeyProvider])] {
        let order: [ProviderProtocol] = [.responses, .chatCompletions, .anthropic, .auto]
        return order.compactMap { proto in
            let list = store.providers.filter { $0.apiProtocol == proto }
            return list.isEmpty ? nil : (proto, list)
        }
    }

    var body: some View {
        List {
            if store.providers.isEmpty {
                Section {
                    Button {
                        showPicker = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("加入 AI 服务商")
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text("支持 OpenAI、Responses API、Anthropic 等兼容接口")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }
            } else {
                ForEach(groupedProviders, id: \.0) { proto, items in
                    Section(proto.label) {
                        ForEach(items) { provider in
                            Button {
                                editingProvider = provider
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(statusColor(for: provider))
                                        .frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(provider.name)
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text("API Key  ·  \(provider.maskedKey)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("\(provider.models.count) 个模型")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.vertical, 3)
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { items[$0].id }
                            for id in ids {
                                store.deleteProvider(id: id)
                            }
                        }
                    }
                }

                Section {
                    Button {
                        Task { await store.probeAllProviders() }
                    } label: {
                        HStack {
                            Label("检测全部并拉取模型", systemImage: "arrow.triangle.2.circlepath")
                            Spacer()
                            if store.isProbingKeys {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .disabled(store.isProbingKeys)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("AI 服务商")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showPicker = true
                    } label: {
                        Label("加入 AI 服务商", systemImage: "plus")
                    }
                    if !store.providers.isEmpty {
                        Button {
                            Task { await store.probeAllProviders() }
                        } label: {
                            Label("检测全部节点", systemImage: "arrow.triangle.2.circlepath")
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            AddProviderPickerSheet { preset in
                selectedPreset = preset
            }
        }
        .sheet(item: $selectedPreset) { preset in
            ProviderEditSheet(original: nil, preset: preset)
        }
        .sheet(item: $editingProvider) { provider in
            ProviderEditSheet(original: provider, preset: nil)
        }
    }

    private func statusColor(for provider: KeyProvider) -> Color {
        if let until = provider.cooldownUntil, until > Date() { return .orange }
        switch provider.health {
        case .online: return .green
        case .cooldown: return .orange
        case .offline: return .red
        case .unknown: return .green.opacity(0.65)
        }
    }
}

// MARK: - 选择 AI 服务商（对齐 Minis IMG_4961）

struct ProviderPreset: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let baseURL: String
    let apiProtocol: ProviderProtocol
    let icon: String
    let tint: Color
    let isCloud: Bool
}

extension ProviderPreset {
    static let primaryPresets: [ProviderPreset] = [
        ProviderPreset(id: "openai-resp", name: "Responses API / 兼容", subtitle: "星驰、Codex、OmniAi、Casa 等中转站", baseURL: "https://api.openai.com/v1", apiProtocol: .responses, icon: "point.3.connected.trianglepath.dotted", tint: .green, isCloud: false),
        ProviderPreset(id: "openai", name: "OpenAI / 兼容 API", subtitle: "支持 DeepSeek、Moonshot、Groq 等兼容厂商", baseURL: "https://api.openai.com/v1", apiProtocol: .chatCompletions, icon: "sparkles.rectangle.stack", tint: Color(red: 0.2, green: 0.68, blue: 0.42), isCloud: false),
        ProviderPreset(id: "anthropic", name: "Anthropic / 兼容 API", subtitle: "支持 Claude 及兼容 Anthropic 协议服务商", baseURL: "https://api.anthropic.com/v1", apiProtocol: .anthropic, icon: "sparkles", tint: .purple, isCloud: false),
        ProviderPreset(id: "gemini", name: "Google Gemini", subtitle: "支持 Gemini 系列及 Google AI Studio", baseURL: "https://generativelanguage.googleapis.com/v1beta/openai", apiProtocol: .chatCompletions, icon: "diamond.fill", tint: .blue, isCloud: false),
        ProviderPreset(id: "openrouter", name: "OpenRouter", subtitle: "聚合 GPT、Claude、Gemini、Llama 主流模型", baseURL: "https://openrouter.ai/api/v1", apiProtocol: .chatCompletions, icon: "arrow.triangle.branch", tint: .cyan, isCloud: false),
        ProviderPreset(id: "xai", name: "xAI (Grok)", subtitle: "支持 Grok 系列模型", baseURL: "https://api.x.ai/v1", apiProtocol: .chatCompletions, icon: "xmark", tint: .primary, isCloud: false)
    ]

    static let cloudPresets: [ProviderPreset] = [
        ProviderPreset(id: "deepseek", name: "DeepSeek", subtitle: "OpenAI / Anthropic", baseURL: "https://api.deepseek.com/v1", apiProtocol: .chatCompletions, icon: "d.square.fill", tint: .blue, isCloud: true),
        ProviderPreset(id: "kimi", name: "月之暗面 Kimi", subtitle: "中国大陆站 / 国际站 · OpenAI / Anthropic", baseURL: "https://api.moonshot.cn/v1", apiProtocol: .chatCompletions, icon: "moon.stars.fill", tint: .indigo, isCloud: true),
        ProviderPreset(id: "zhipu", name: "智谱 GLM", subtitle: "按量付费 / Coding Plan · OpenAI / Anthropic", baseURL: "https://open.bigmodel.cn/api/paas/v4", apiProtocol: .chatCompletions, icon: "z.square.fill", tint: .blue, isCloud: true),
        ProviderPreset(id: "bailian", name: "Alibaba Bailian", subtitle: "按量付费 / Coding Plan · OpenAI / Anthropic", baseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1", apiProtocol: .chatCompletions, icon: "q.square.fill", tint: .orange, isCloud: true),
        ProviderPreset(id: "minimax", name: "MiniMax", subtitle: "中国大陆站 / 国际站 · OpenAI / Anthropic", baseURL: "https://api.minimax.chat/v1", apiProtocol: .chatCompletions, icon: "m.square.fill", tint: .pink, isCloud: true),
        ProviderPreset(id: "doubao", name: "Doubao (Volcano)", subtitle: "按量付费 / Coding Plan · OpenAI", baseURL: "https://ark.cn-beijing.volces.com/api/v3", apiProtocol: .chatCompletions, icon: "v.square.fill", tint: .blue, isCloud: true),
        ProviderPreset(id: "stepfun", name: "阶跃星辰", subtitle: "按量付费 / Step Plan · OpenAI", baseURL: "https://api.stepfun.com/v1", apiProtocol: .chatCompletions, icon: "s.square.fill", tint: .teal, isCloud: true),
        ProviderPreset(id: "mimo", name: "Xiaomi MiMo", subtitle: "按量付费 / Token Plan · OpenAI", baseURL: "https://api.xiaomimimo.com/v1", apiProtocol: .chatCompletions, icon: "cpu.fill", tint: .orange, isCloud: true),
        ProviderPreset(id: "siliconflow", name: "硅基流动", subtitle: "中国大陆站 / 国际站 · OpenAI", baseURL: "https://api.siliconflow.cn/v1", apiProtocol: .chatCompletions, icon: "square.stack.3d.up.fill", tint: .purple, isCloud: true),
        ProviderPreset(id: "groq", name: "Groq", subtitle: "OpenAI", baseURL: "https://api.groq.com/openai/v1", apiProtocol: .chatCompletions, icon: "bolt.fill", tint: .orange, isCloud: true),
        ProviderPreset(id: "mistral", name: "Mistral", subtitle: "OpenAI", baseURL: "https://api.mistral.ai/v1", apiProtocol: .chatCompletions, icon: "m.circle.fill", tint: .orange, isCloud: true),
        ProviderPreset(id: "together", name: "Together AI", subtitle: "OpenAI", baseURL: "https://api.together.xyz/v1", apiProtocol: .chatCompletions, icon: "t.square.fill", tint: .blue, isCloud: true),
        ProviderPreset(id: "fireworks", name: "Fireworks AI", subtitle: "OpenAI", baseURL: "https://api.fireworks.ai/inference/v1", apiProtocol: .chatCompletions, icon: "flame.fill", tint: .pink, isCloud: true),
        ProviderPreset(id: "cerebras", name: "Cerebras", subtitle: "OpenAI", baseURL: "https://api.cerebras.ai/v1", apiProtocol: .chatCompletions, icon: "c.square.fill", tint: .orange, isCloud: true),
        ProviderPreset(id: "opencode", name: "OpenCode", subtitle: "Zen / Go · OpenAI", baseURL: "https://opencode.ai/zen/v1", apiProtocol: .chatCompletions, icon: "chevron.left.forwardslash.chevron.right", tint: .gray, isCloud: true),
        ProviderPreset(id: "nvidia", name: "NVIDIA NIM", subtitle: "OpenAI", baseURL: "https://integrate.api.nvidia.com/v1", apiProtocol: .chatCompletions, icon: "n.square.fill", tint: .green, isCloud: true),
        ProviderPreset(id: "huggingface", name: "Hugging Face", subtitle: "OpenAI", baseURL: "https://router.huggingface.co/v1", apiProtocol: .chatCompletions, icon: "face.smiling.fill", tint: .yellow, isCloud: true),
        ProviderPreset(id: "modelscope", name: "魔搭 ModelScope", subtitle: "OpenAI", baseURL: "https://api-inference.modelscope.cn/v1", apiProtocol: .chatCompletions, icon: "square.grid.2x2.fill", tint: .indigo, isCloud: true),
        ProviderPreset(id: "qianfan", name: "百度千帆", subtitle: "OpenAI", baseURL: "https://qianfan.baidubce.com/v2", apiProtocol: .chatCompletions, icon: "b.square.fill", tint: .blue, isCloud: true),
        ProviderPreset(id: "longcat", name: "美团 LongCat", subtitle: "OpenAI / Anthropic", baseURL: "https://api.longcat.chat/openai/v1", apiProtocol: .chatCompletions, icon: "l.square.fill", tint: .yellow, isCloud: true)
    ]

    static let localPresets: [ProviderPreset] = [
        ProviderPreset(id: "ollama", name: "Ollama", subtitle: "无需 API Key", baseURL: "http://127.0.0.1:11434/v1", apiProtocol: .chatCompletions, icon: "desktopcomputer", tint: .gray, isCloud: false),
        ProviderPreset(id: "lmstudio", name: "LM Studio", subtitle: "无需 API Key", baseURL: "http://127.0.0.1:1234/v1", apiProtocol: .chatCompletions, icon: "display", tint: .purple, isCloud: false)
    ]
}

struct AddProviderPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSelect: (ProviderPreset) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ProviderPreset.primaryPresets) { preset in
                        presetRow(preset)
                    }
                } header: {
                    Text("选择 AI 服务商")
                } footer: {
                    Text("同一服务商可添加多个实例。OpenAI、Responses API 和 Anthropic 均支持自定义第三方地址。")
                }

                Section {
                    ForEach(ProviderPreset.cloudPresets) { preset in
                        presetRow(preset)
                    }
                } header: {
                    Text("云端服务商")
                } footer: {
                    Text("服务商类型和 Base URL 已预填；地区、方案和协议可在下一页修改。")
                }

                Section("本机服务") {
                    ForEach(ProviderPreset.localPresets) { preset in
                        presetRow(preset)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("加入 AI 服务商")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }

    private func presetRow(_ preset: ProviderPreset) -> some View {
        Button {
            dismiss()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                onSelect(preset)
            }
        } label: {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(preset.tint.opacity(0.14))
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: preset.icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(preset.tint)
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(preset.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 3)
        }
    }
}

// MARK: - 编辑 / 新增具体节点

private struct ProviderEditSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var id = UUID()
    @State private var name = ""
    @State private var baseURL = "https://api.openai.com/v1"
    @State private var apiKey = ""
    @State private var apiProtocol: ProviderProtocol = .responses
    @State private var modelsText = ""
    @State private var isEnabled = true
    @State private var isFetching = false
    @State private var fetchNote = ""

    let original: KeyProvider?
    let preset: ProviderPreset?

    var body: some View {
        NavigationStack {
            Form {
                Section("节点信息") {
                    TextField("备注名（如：Casa / 星驰）", text: $name)
                    TextField("API 地址", text: $baseURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("API Key (sk-...)", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Picker("接口协议", selection: $apiProtocol) {
                        ForEach(ProviderProtocol.allCases) { p in
                            Text(p.label).tag(p)
                        }
                    }
                    Toggle("启用此节点", isOn: $isEnabled)
                }

                Section("可用模型") {
                    Button {
                        Task { await fetchModels() }
                    } label: {
                        HStack {
                            Label("拉取模型列表", systemImage: "arrow.down.circle")
                            Spacer()
                            if isFetching { ProgressView().controlSize(.small) }
                        }
                    }
                    .disabled(isFetching || apiKey.trimmingCharacters(in: .whitespaces).isEmpty)

                    if !fetchNote.isEmpty {
                        Text(fetchNote)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    TextField("模型列表（逗号分隔）", text: $modelsText, axis: .vertical)
                        .lineLimit(2...5)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle(original == nil ? (preset?.name ?? "添加服务商") : "编辑服务商")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let parsed = modelsText
                            .components(separatedBy: CharacterSet(charactersIn: ",\n"))
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                        var updated = original ?? KeyProvider(name: "", baseURL: "", apiKey: "")
                        updated.id = id
                        let fallbackName = preset?.name ?? "中转站"
                        updated.name = name.trimmingCharacters(in: .whitespaces).isEmpty ? fallbackName : name.trimmingCharacters(in: .whitespaces)
                        updated.baseURL = baseURL.trimmingCharacters(in: .whitespaces)
                        updated.apiKey = apiKey.trimmingCharacters(in: .whitespaces)
                        updated.apiProtocol = apiProtocol
                        updated.models = parsed
                        updated.isEnabled = isEnabled
                        store.upsertProvider(updated)
                        dismiss()
                    }
                    .disabled((apiKey.trimmingCharacters(in: .whitespaces).isEmpty && !(baseURL.contains("127.0.0.1") || baseURL.contains("localhost"))) || baseURL.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let p = original {
                    id = p.id
                    name = p.name
                    baseURL = p.baseURL
                    apiKey = p.apiKey
                    apiProtocol = p.apiProtocol
                    modelsText = p.models.joined(separator: ", ")
                    isEnabled = p.isEnabled
                } else if let preset {
                    baseURL = preset.baseURL
                    apiProtocol = preset.apiProtocol
                }
            }
        }
    }

    private func fetchModels() async {
        isFetching = true
        defer { isFetching = false }
        let temp = KeyProvider(name: name, baseURL: baseURL, apiKey: apiKey, apiProtocol: apiProtocol)
        do {
            let res = try await OpenAIClient.fetchModels(for: temp)
            modelsText = res.models.joined(separator: ", ")
            fetchNote = "成功：\(res.models.count) 个模型（\(res.latencyMs)ms）"
        } catch {
            fetchNote = "拉取失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 辅助设置页

private struct ModelRoutingView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section("自动回退策略") {
                HStack {
                    Text("可用节点数")
                    Spacer()
                    Text("\(store.availableProviderCount) / \(store.providers.count)")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text("切换顺序")
                    Spacer()
                    Text("同模型 → 同档位 → 任意可用")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("模型分组")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct RemoteComputeSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Form {
            Section {
                Toggle("启用 SSH 远程电脑", isOn: $store.remoteCompute.sshEnabled)
                if store.remoteCompute.sshEnabled {
                    TextField("主机地址 / IP", text: $store.remoteCompute.sshHost)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("用户名", text: $store.remoteCompute.sshUsername)
                        .textInputAutocapitalization(.never)
                    Stepper("端口：\(store.remoteCompute.sshPort)", value: $store.remoteCompute.sshPort, in: 1...65535)
                }
            }
        }
        .navigationTitle("SSH 远程电脑")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { store.save() }
    }
}

private struct CloudSandboxSettingsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        Form {
            Section {
                Toggle("启用云沙盒", isOn: $store.remoteCompute.cloudEnabled)
                if store.remoteCompute.cloudEnabled {
                    Picker("平台", selection: $store.remoteCompute.cloudProvider) {
                        Text("Daytona").tag("daytona")
                        Text("E2B").tag("e2b")
                    }
                    SecureField("API Key", text: $store.remoteCompute.cloudApiKey)
                        .textInputAutocapitalization(.never)
                }
            }
        }
        .navigationTitle("云沙盒")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { store.save() }
    }
}
