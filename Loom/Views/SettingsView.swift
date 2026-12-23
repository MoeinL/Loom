import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAddKey = false
    @State private var editingProvider: KeyProvider?

    var body: some View {
        NavigationStack {
            List {
                Section("Key 池") {
                    ForEach(store.providers) { provider in
                        Button {
                            editingProvider = provider
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(statusColor(for: provider))
                                    .frame(width: 9, height: 9)
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(provider.name)
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.primary)
                                        Text(provider.apiProtocol.shortLabel)
                                            .font(.caption2.weight(.medium))
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.blue.opacity(0.1))
                                            .foregroundStyle(.blue)
                                            .clipShape(Capsule())
                                        Spacer()
                                        Text(provider.statusLabel)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(provider.models.isEmpty ? provider.normalizedBaseURL : "\(provider.models.count) 个模型 · \(provider.normalizedBaseURL)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .onDelete { offsets in
                        let ids = offsets.map { store.providers[$0].id }
                        for id in ids {
                            store.deleteProvider(id: id)
                        }
                    }

                    Button {
                        showAddKey = true
                    } label: {
                        HStack(spacing: 12) {
                            settingsBadge("plus", color: .blue)
                            Text("添加 Key / 中转站")
                                .foregroundStyle(.primary)
                        }
                    }

                    if !store.providers.isEmpty {
                        Button {
                            Task { await store.probeAllProviders() }
                        } label: {
                            HStack(spacing: 12) {
                                settingsBadge("arrow.triangle.2.circlepath", color: .green)
                                Text("检测全部并拉取模型")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if store.isProbingKeys {
                                    ProgressView().controlSize(.small)
                                }
                            }
                        }
                        .disabled(store.isProbingKeys)
                    }
                }

                Section("路由") {
                    HStack(spacing: 12) {
                        settingsBadge("arrow.left.arrow.right", color: .indigo)
                        Text("故障自动切换")
                        Spacer()
                        Text("已开启")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        settingsBadge("bolt.horizontal.fill", color: .orange)
                        Text("支持协议")
                        Spacer()
                        Text("Chat / Responses / Claude")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("关于") {
                    HStack(spacing: 12) {
                        settingsBadge("info.circle.fill", color: .gray)
                        Text("版本")
                        Spacer()
                        Text("0.2.0 (build 2)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("设定")
            .sheet(isPresented: $showAddKey) {
                ProviderEditSheet(provider: nil)
            }
            .sheet(item: $editingProvider) { provider in
                ProviderEditSheet(provider: provider)
            }
        }
    }

    private func settingsBadge(_ icon: String, color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func statusColor(for provider: KeyProvider) -> Color {
        if let until = provider.cooldownUntil, until > Date() { return .orange }
        switch provider.health {
        case .online: return .green
        case .cooldown: return .orange
        case .offline: return .red
        case .unknown: return .gray
        }
    }
}

private struct ProviderEditSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var id = UUID()
    @State private var name = ""
    @State private var baseURL = "https://api.openai.com/v1"
    @State private var apiKey = ""
    @State private var apiProtocol: ProviderProtocol = .auto
    @State private var modelsText = ""
    @State private var isEnabled = true
    @State private var isFetching = false
    @State private var fetchNote = ""

    let original: KeyProvider?

    init(provider: KeyProvider?) {
        self.original = provider
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("节点信息") {
                    TextField("备注名（如：主力站）", text: $name)
                    TextField("接口地址", text: $baseURL)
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
            .navigationTitle(original == nil ? "添加 Key" : "编辑 Key")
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
                        updated.name = name.trimmingCharacters(in: .whitespaces).isEmpty ? "中转站" : name.trimmingCharacters(in: .whitespaces)
                        updated.baseURL = baseURL.trimmingCharacters(in: .whitespaces)
                        updated.apiKey = apiKey.trimmingCharacters(in: .whitespaces)
                        updated.apiProtocol = apiProtocol
                        updated.models = parsed
                        updated.isEnabled = isEnabled
                        store.upsertProvider(updated)
                        dismiss()
                    }
                    .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty || baseURL.trimmingCharacters(in: .whitespaces).isEmpty)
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
