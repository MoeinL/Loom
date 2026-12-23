import SwiftUI

struct ChatDetailView: View {
    @EnvironmentObject private var store: AppStore
    let threadId: UUID

    @State private var inputText = ""
    @State private var showGroupSettings = false
    @State private var showModelPicker = false
    @State private var showBrowser = false
    @State private var memoryToast: String?

    private var thread: ChatThread? {
        store.threads.first(where: { $0.id == threadId })
    }

    private var isDirectSingleChat: Bool {
        guard let thread else { return false }
        return !thread.isGroup && thread.memberIds.isEmpty
    }

    private var currentSelectionTitle: String {
        guard let thread else { return "选择模型" }
        if let gid = thread.selectedModelGroupId,
           let group = store.modelGroups.first(where: { $0.id == gid }) {
            return group.name
        }
        if let m = thread.selectedModel, !m.isEmpty {
            return m
        }
        if let pid = thread.selectedProviderId,
           let p = store.provider(by: pid),
           let first = p.models.first {
            return first
        }
        return store.availableProviderCount > 0 ? "自动选择" : "未配可用 Key"
    }

    private var currentSelectionSubtitle: String {
        guard let thread else { return "" }
        if let gid = thread.selectedModelGroupId,
           let group = store.modelGroups.first(where: { $0.id == gid }),
           let firstMember = group.members.first {
            let pName = store.provider(by: firstMember.providerId)?.name ?? "模型组"
            return "\(pName) · \(firstMember.model)"
        }
        if let pid = thread.selectedProviderId,
           let p = store.provider(by: pid) {
            let m = (thread.selectedModel?.isEmpty == false ? thread.selectedModel : p.models.first) ?? ""
            return m.isEmpty ? p.name : "\(p.name) · \(m)"
        }
        return store.availableProviderCount > 0 ? "\(store.availableProviderCount) 个 Key 可用" : "点击选择模型或分组"
    }

    private var isGenerating: Bool {
        store.activeSendTasks[threadId] != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            if let thread {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            if thread.messages.isEmpty {
                                VStack(spacing: 8) {
                                    Text(thread.isGroup ? "并发群聊已就绪" : "开始对话")
                                        .font(.headline)
                                    Text(thread.isGroup
                                         ? "发一条消息，群里 \(thread.memberIds.count) 个角色会同时并发回复；也可点下方 @ 指定谁回答。"
                                         : "发送消息开始聊天，出错会自动从你的 Key 池切换可用模型。")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                                .padding(.horizontal, 28)
                                .padding(.top, 70)
                            }

                            ForEach(thread.messages) { message in
                                MessageBubbleView(message: message)
                                    .id(message.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    .background(Color.white)
                    .onChange(of: thread.messages.count) { _, _ in
                        if let lastId = thread.messages.last?.id {
                            withAnimation(.easeOut(duration: 0.2)) {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()

                // Quick @mention strip for group chats
                if thread.isGroup && !thread.memberIds.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(thread.memberIds, id: \.self) { id in
                                if let agent = store.agent(by: id) {
                                    Button {
                                        let token = "@\(agent.name) "
                                        if !inputText.contains(token) {
                                            inputText += token
                                        }
                                    } label: {
                                        Text("@\(agent.name)")
                                            .font(.caption.weight(.medium))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .background(Color(uiColor: .systemGray6))
                                            .foregroundStyle(.primary)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                    .background(Color.white)
                }

                // Input bar
                HStack(alignment: .bottom, spacing: 10) {
                    TextField(thread.isGroup ? "发消息或 @点名…" : "发消息…", text: $inputText, axis: .vertical)
                        .lineLimit(1...5)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(uiColor: .systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    if isGenerating {
                        Button {
                            store.stopGenerating(in: threadId)
                        } label: {
                            Image(systemName: "stop.circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(.primary)
                        }
                    } else {
                        Button {
                            let text = inputText
                            inputText = ""
                            store.sendMessage(in: threadId, text: text)
                        } label: {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 32))
                                .foregroundStyle(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color(uiColor: .systemGray4) : Color.primary)
                        }
                        .disabled(inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white)
            }
        }
        .navigationTitle(thread?.title ?? "对话")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if isDirectSingleChat {
                    Button {
                        showModelPicker = true
                    } label: {
                        VStack(spacing: 1) {
                            Text("Loom")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(store.availableProviderCount > 0 ? Color.green : Color.orange)
                                    .frame(width: 6, height: 6)
                                Text(currentSelectionTitle)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            if !currentSelectionSubtitle.isEmpty {
                                Text(currentSelectionSubtitle)
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    VStack(spacing: 1) {
                        Text(thread?.title ?? "对话")
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 4) {
                            Circle()
                                .fill(store.availableProviderCount > 0 ? Color.green : Color.orange)
                                .frame(width: 6, height: 6)
                            Text(store.availableProviderCount > 0 ? "\(store.availableProviderCount) 个 Key 可用" : "未配可用 Key")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if thread?.isGroup == true {
                        Button {
                            showGroupSettings = true
                        } label: {
                            Label("群聊成员与轮数", systemImage: "person.3")
                        }
                    } else if isDirectSingleChat {
                        Button {
                            showModelPicker = true
                        } label: {
                            Label("选择模型 / 分组", systemImage: "cpu")
                        }
                    }
                    Button {
                        Task {
                            memoryToast = await store.summarizeThreadToMemory(threadId: threadId)
                        }
                    } label: {
                        Label("记要点到全局记忆", systemImage: "bookmark")
                    }
                    Button {
                        showBrowser = true
                    } label: {
                        Label("打开浏览器", systemImage: "globe")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showGroupSettings) {
            GroupMembersSheet(threadId: threadId)
        }
        .sheet(isPresented: $showModelPicker) {
            ModelPickerSheet(threadId: threadId)
        }
        .sheet(isPresented: $showBrowser) {
            InAppBrowserView()
        }
        .alert("全局记忆", isPresented: Binding(
            get: { memoryToast != nil },
            set: { if !$0 { memoryToast = nil } }
        )) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(memoryToast ?? "")
        }
    }
}

private struct MessageBubbleView: View {
    let message: ChatMessage

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.role == .user {
                Spacer(minLength: 48)
                Text(message.content)
                    .font(.body)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.primary)
                    .foregroundStyle(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(uiColor: .systemGray6))
                            .frame(width: 24, height: 24)
                            .overlay(
                                Text(String((message.senderName ?? "A").prefix(1)))
                                    .font(.caption2.weight(.bold))
                            )
                        Text(message.senderName ?? "助手")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.primary)
                        if let model = message.usedModel, !model.isEmpty {
                            Text(model)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        if message.didFallback {
                            Text("已自动切换")
                                .font(.caption2.weight(.medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(Color.orange.opacity(0.14))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        if !message.content.isEmpty {
                            Text(.init(message.content))
                                .font(.body)
                                .textSelection(.enabled)
                        } else if message.isStreaming {
                            HStack(spacing: 6) {
                                ProgressView()
                                    .controlSize(.small)
                                Text("正在思考…")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let err = message.errorText {
                            Text(err)
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(uiColor: .systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                Spacer(minLength: 32)
            }
        }
    }
}

private struct GroupMembersSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let threadId: UUID

    var body: some View {
        NavigationStack {
            Form {
                if let idx = store.threads.firstIndex(where: { $0.id == threadId }) {
                    Section("群名称") {
                        TextField("群名称", text: $store.threads[idx].title)
                    }
                    Section("每轮发言上限") {
                        Picker("轮数", selection: $store.threads[idx].maxRounds) {
                            Text("1 轮（并发）").tag(1)
                            Text("2 轮").tag(2)
                            Text("3 轮").tag(3)
                        }
                    }
                    Section("群成员（最多 10 个）") {
                        ForEach(store.agents) { agent in
                            Button {
                                if let mIdx = store.threads[idx].memberIds.firstIndex(of: agent.id) {
                                    store.threads[idx].memberIds.remove(at: mIdx)
                                } else if store.threads[idx].memberIds.count < 10 {
                                    store.threads[idx].memberIds.append(agent.id)
                                }
                                store.save()
                            } label: {
                                HStack {
                                    Text(agent.name).foregroundStyle(.primary)
                                    Spacer()
                                    if store.threads[idx].memberIds.contains(agent.id) {
                                        Image(systemName: "checkmark").foregroundStyle(.primary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("群聊设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        store.save()
                        dismiss()
                    }
                }
            }
        }
    }
}
