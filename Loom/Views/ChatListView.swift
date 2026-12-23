import SwiftUI

struct ChatListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showNewGroup = false
    @State private var activeThreadId: UUID?

    var body: some View {
        NavigationStack {
            List {
                if store.providers.isEmpty {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("尚未添加 Key")
                                    .font(.subheadline.weight(.semibold))
                                Text("先到「设定 → Key 池」添加一个中转站 Key 即可开聊")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    ForEach(store.threads) { thread in
                        NavigationLink(value: thread.id) {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(Color(uiColor: .systemGray6))
                                        .frame(width: 44, height: 44)
                                    Image(systemName: thread.isGroup ? "person.3.fill" : "person.fill")
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundStyle(.primary)
                                }
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(thread.title)
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        if thread.isGroup {
                                            Text("\(thread.memberIds.count)人")
                                                .font(.caption2.weight(.medium))
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color(uiColor: .systemGray6))
                                                .clipShape(Capsule())
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(thread.updatedAt, style: .time)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(thread.lastMessagePreview)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .onDelete { idx in
                        store.threads.remove(atOffsets: idx)
                        store.save()
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.white)
            .navigationTitle("Loom")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showNewGroup = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ChatDetailView(threadId: id)
            }
            .navigationDestination(item: $activeThreadId) { id in
                ChatDetailView(threadId: id)
            }
            .sheet(isPresented: $showNewGroup) {
                NewThreadSheet { createdId in
                    activeThreadId = createdId
                }
            }
        }
    }
}

struct NewThreadSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var selectedIds: [UUID] = []
    @State private var maxRounds = 1
    let onCreated: (UUID) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("会话名称") {
                    TextField("例如：技术小组（留空自动命名）", text: $title)
                }

                Section("选择智能体（最多 10 个）") {
                    ForEach(store.agents) { agent in
                        Button {
                            toggle(agent.id)
                        } label: {
                            HStack {
                                Circle()
                                    .fill(Color(uiColor: .systemGray6))
                                    .frame(width: 32, height: 32)
                                    .overlay(Text(agent.avatarInitial).font(.caption.weight(.bold)).foregroundStyle(.primary))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(agent.name)
                                        .foregroundStyle(.primary)
                                    Text(agent.preferredModel.isEmpty ? "自动跟随 Key 池" : agent.preferredModel)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if selectedIds.contains(agent.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.primary)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }

                if selectedIds.count > 1 {
                    Section("群聊回复轮数") {
                        Picker("每轮发言", selection: $maxRounds) {
                            Text("1 轮（并发最快）").tag(1)
                            Text("2 轮").tag(2)
                            Text("3 轮").tag(3)
                        }
                    }
                }
            }
            .navigationTitle("新建对话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("创建") {
                        let isGroup = selectedIds.count > 1
                        let finalTitle: String
                        if !title.trimmingCharacters(in: .whitespaces).isEmpty {
                            finalTitle = title.trimmingCharacters(in: .whitespaces)
                        } else if isGroup {
                            finalTitle = "群聊（\(selectedIds.count)人）"
                        } else if let first = selectedIds.first, let agent = store.agent(by: first) {
                            finalTitle = agent.name
                        } else {
                            finalTitle = "新对话"
                        }
                        let thread = store.createThread(
                            title: finalTitle,
                            isGroup: isGroup,
                            memberIds: selectedIds,
                            maxRounds: maxRounds
                        )
                        dismiss()
                        onCreated(thread.id)
                    }
                    .disabled(selectedIds.isEmpty)
                }
            }
        }
    }

    private func toggle(_ id: UUID) {
        if let idx = selectedIds.firstIndex(of: id) {
            selectedIds.remove(at: idx)
        } else if selectedIds.count < 10 {
            selectedIds.append(id)
        }
    }
}
