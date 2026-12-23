import SwiftUI

struct ModelPickerSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let threadId: UUID

    @State private var searchText = ""
    @State private var showGroupEditor = false
    @State private var editingGroup: ModelGroup?

    private var threadIndex: Int? {
        store.threads.firstIndex(where: { $0.id == threadId })
    }

    private var selectedGroupId: UUID? {
        guard let idx = threadIndex else { return nil }
        return store.threads[idx].selectedModelGroupId
    }

    private var selectedProviderId: UUID? {
        guard let idx = threadIndex else { return nil }
        return store.threads[idx].selectedProviderId
    }

    private var selectedModel: String? {
        guard let idx = threadIndex else { return nil }
        return store.threads[idx].selectedModel
    }

    private var query: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var filteredGroups: [ModelGroup] {
        guard !query.isEmpty else { return store.modelGroups }
        return store.modelGroups.filter {
            $0.name.lowercased().contains(query) ||
            $0.members.contains(where: { $0.model.lowercased().contains(query) })
        }
    }

    private func filteredModels(for provider: KeyProvider) -> [String] {
        guard !query.isEmpty else { return provider.models }
        if provider.name.lowercased().contains(query) { return provider.models }
        return provider.models.filter { $0.lowercased().contains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                // 模型分组（自动故障转移 FB）
                Section {
                    if filteredGroups.isEmpty {
                        Button {
                            editingGroup = nil
                            showGroupEditor = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "square.stack.3d.up.fill")
                                    .foregroundStyle(.blue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("新建模型分组")
                                        .foregroundStyle(.primary)
                                        .font(.subheadline.weight(.medium))
                                    Text("把多家服务商的多个模型放一组，出错自动切换")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } else {
                        ForEach(filteredGroups) { group in
                            let isSelected = selectedGroupId == group.id
                            let availableCount = group.members.filter { m in
                                store.providers.first(where: { $0.id == m.providerId })?.isCurrentlyAvailable == true
                            }.count
                            Button {
                                selectGroup(group.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .font(.title3)
                                        .foregroundStyle(isSelected ? .blue : Color(uiColor: .systemGray3))
                                    Image(systemName: "square.stack.3d.up.fill")
                                        .foregroundStyle(.blue)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack(spacing: 6) {
                                            Text(group.name)
                                                .font(.body.weight(.semibold))
                                                .foregroundStyle(.primary)
                                            Text("FB")
                                                .font(.system(size: 10, weight: .bold))
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(Color(uiColor: .systemGray5))
                                                .foregroundStyle(.secondary)
                                                .clipShape(Capsule())
                                        }
                                        Text("\(availableCount)/\(group.members.count) 可用")
                                            .font(.caption)
                                            .foregroundStyle(availableCount == 0 ? .red : (availableCount < group.members.count ? .orange : .secondary))
                                    }
                                    Spacer()
                                    if group.isDefault {
                                        Text("预设")
                                            .font(.caption2.weight(.semibold))
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Color.blue.opacity(0.12))
                                            .foregroundStyle(.blue)
                                            .clipShape(Capsule())
                                    }
                                    Button {
                                        editingGroup = group
                                        showGroupEditor = true
                                    } label: {
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                            .padding(.leading, 4)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                        .onDelete { offsets in
                            let targets = offsets.map { filteredGroups[$0].id }
                            for id in targets {
                                store.deleteModelGroup(id: id)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("模型分组")
                        Spacer()
                        Button(filteredGroups.isEmpty ? "新建" : "新建分组") {
                            editingGroup = nil
                            showGroupEditor = true
                        }
                        .font(.caption.weight(.semibold))
                        .textCase(nil)
                    }
                } footer: {
                    Text("绑定到分组后，请求失败会自动按顺序切换到下一可用模型。")
                }

                // 各家服务商模型列表
                ForEach(store.providers) { provider in
                    let models = filteredModels(for: provider)
                    if !models.isEmpty || (query.isEmpty && provider.models.isEmpty) {
                        Section {
                            if models.isEmpty {
                                Text("暂无模型，请在「设定 → 管理 AI 服務商」拉取模型")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(models, id: \.self) { model in
                                    let isSelected = selectedGroupId == nil
                                        && selectedProviderId == provider.id
                                        && selectedModel == model
                                    Button {
                                        selectDirect(providerId: provider.id, model: model)
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundStyle(isSelected ? .blue : Color(uiColor: .systemGray3))
                                            Circle()
                                                .fill(provider.isCurrentlyAvailable && provider.health != .offline ? Color.green : Color.orange)
                                                .frame(width: 8, height: 8)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(model)
                                                    .font(.body)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Text(provider.protocolType.label)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                        }
                                        .padding(.vertical, 2)
                                    }
                                }
                            }
                        } header: {
                            HStack(spacing: 6) {
                                Text(provider.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .textCase(nil)
                                if let ms = provider.latencyMs {
                                    Text("\(ms) ms")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .textCase(nil)
                                }
                            }
                        }
                    }
                }

                if store.providers.isEmpty {
                    Section {
                        Text("还没有添加 AI 服务商，请先去「设定 → 管理 AI 服務商」添加 API Key。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "搜索模型")
            .navigationTitle("选择模型")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showGroupEditor) {
                ModelGroupEditorSheet(existing: editingGroup)
            }
        }
    }

    private func selectGroup(_ id: UUID) {
        guard let idx = threadIndex else { return }
        store.threads[idx].selectedModelGroupId = id
        store.threads[idx].selectedProviderId = nil
        store.threads[idx].selectedModel = nil
        store.save()
        dismiss()
    }

    private func selectDirect(providerId: UUID, model: String) {
        guard let idx = threadIndex else { return }
        store.threads[idx].selectedModelGroupId = nil
        store.threads[idx].selectedProviderId = providerId
        store.threads[idx].selectedModel = model
        store.save()
        dismiss()
    }
}

struct ModelGroupEditorSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let existing: ModelGroup?

    @State private var name = ""
    @State private var isDefault = false
    @State private var selectedMembers: [ModelGroupMember] = []

    var body: some View {
        NavigationStack {
            Form {
                Section("分组信息") {
                    TextField("例如：开发小组 / 主程", text: $name)
                    Toggle("设为新建单聊默认分组", isOn: $isDefault)
                }

                if !selectedMembers.isEmpty {
                    Section("当前顺序（从上到下自动切换）") {
                        ForEach(selectedMembers) { m in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.model)
                                        .font(.subheadline.weight(.medium))
                                    Text(store.provider(by: m.providerId)?.name ?? "服务商")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                        .onDelete { idx in selectedMembers.remove(atOffsets: idx) }
                        .onMove { from, to in selectedMembers.move(fromOffsets: from, toOffset: to) }
                    }
                }

                ForEach(store.providers) { provider in
                    if !provider.models.isEmpty {
                        Section(provider.name) {
                            ForEach(provider.models, id: \.self) { model in
                                let exists = selectedMembers.contains { $0.providerId == provider.id && $0.model == model }
                                Button {
                                    toggle(providerId: provider.id, model: model)
                                } label: {
                                    HStack {
                                        Text(model)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Image(systemName: exists ? "checkmark.circle.fill" : "plus.circle")
                                            .foregroundStyle(exists ? .blue : .secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if let existing {
                    Section {
                        Button(role: .destructive) {
                            store.deleteModelGroup(id: existing.id)
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Text("删除分组")
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "新建模型分组" : "编辑模型分组")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        var group = existing ?? ModelGroup(name: trimmed)
                        group.name = trimmed.isEmpty ? "默认分组" : trimmed
                        group.isDefault = isDefault
                        group.members = selectedMembers
                        store.upsertModelGroup(group)
                        dismiss()
                    }
                    .disabled(selectedMembers.isEmpty)
                }
            }
            .onAppear {
                if let existing {
                    name = existing.name
                    isDefault = existing.isDefault
                    selectedMembers = existing.members
                }
            }
        }
    }

    private func toggle(providerId: UUID, model: String) {
        if let idx = selectedMembers.firstIndex(where: { $0.providerId == providerId && $0.model == model }) {
            selectedMembers.remove(at: idx)
        } else {
            selectedMembers.append(ModelGroupMember(providerId: providerId, model: model))
        }
    }
}
