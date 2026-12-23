import SwiftUI

struct ChatListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showNewGroup = false
    @State private var activeThreadId: UUID?
    @State private var showBrowser = false
    @State private var showBrowserSettings = false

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
                                Text("先到「设定 → 管理 AI 服務商」添加 API Key 即可开聊")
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
            .navigationTitle("Loom")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button {
                            showBrowser = true
                        } label: {
                            Label("打开浏览器", systemImage: "globe")
                        }
                        Button {
                            showBrowserSettings = true
                        } label: {
                            Label("浏览器设定", systemImage: "gearshape")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            let created = store.createQuickSingleChat()
                            activeThreadId = created.id
                        } label: {
                            Label("新建单聊", systemImage: "square.and.pencil")
                        }
                        Button {
                            showNewGroup = true
                        } label: {
                            Label("新建群聊", systemImage: "person.3.fill")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                }
            }
            .sheet(isPresented: $showBrowser) {
                InAppBrowserView()
            }
            .sheet(isPresented: $showBrowserSettings) {
                NavigationStack {
                    BrowserSettingsView()
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("完成") { showBrowserSettings = false }
                                    .fontWeight(.semibold)
                            }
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

struct NewSingleChatSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let onCreated: (UUID) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("选择一个智能体开始 1 对 1 对话") {
                    ForEach(store.agents) { agent in
                        Button {
                            let thread = store.createThread(
                                title: agent.name,
                                isGroup: false,
                                memberIds: [agent.id],
                                maxRounds: 1
                            )
                            dismiss()
                            onCreated(thread.id)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color.blue.opacity(0.12))
                                    .frame(width: 36, height: 36)
                                    .overlay(Text(agent.avatarInitial).font(.subheadline.weight(.bold)).foregroundStyle(.blue))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(agent.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                    Text(agent.preferredModel.isEmpty ? "自动跟随 AI 服務商" : agent.preferredModel)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("新建单聊")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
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

                Section("选择成员（2–10 个）") {
                    ForEach(store.agents) { agent in
                        Button {
                            toggle(agent.id)
                        } label: {
                            HStack {
                                Circle()
                                    .fill(Color.blue.opacity(0.12))
                                    .frame(width: 32, height: 32)
                                    .overlay(Text(agent.avatarInitial).font(.caption.weight(.bold)).foregroundStyle(.blue))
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
                                        .foregroundStyle(.blue)
                                } else {
                                    Image(systemName: "circle")
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }

                if selectedIds.count >= 2 {
                    Section("群聊回复轮数") {
                        Picker("每轮发言", selection: $maxRounds) {
                            Text("1 轮（并发最快）").tag(1)
                            Text("2 轮").tag(2)
                            Text("3 轮").tag(3)
                        }
                    }
                }
            }
            .navigationTitle("新建群聊")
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
                    .disabled(selectedIds.count < 2)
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
