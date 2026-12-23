import SwiftUI

struct AgentListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showCreate = false
    @State private var newName = ""
    @State private var createdAgentId: UUID?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.agents) { agent in
                    NavigationLink(value: agent.id) {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color(uiColor: .systemGray6))
                                .frame(width: 42, height: 42)
                                .overlay(
                                    Text(agent.avatarInitial)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(agent.name)
                                    .font(.body.weight(.semibold))
                                HStack(spacing: 6) {
                                    Text(agent.preferredModel.isEmpty ? "自动匹配模型" : agent.preferredModel)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                    if agent.autoFallbackEnabled {
                                        Text("自动切换")
                                            .font(.caption2)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1)
                                            .background(Color.green.opacity(0.12))
                                            .foregroundStyle(.green)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { store.agents[$0].id }
                    for id in ids {
                        store.deleteAgent(id: id)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.white)
            .navigationTitle("智能体")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        newName = ""
                        showCreate = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                AgentEditorView(agentId: id)
            }
            .navigationDestination(item: $createdAgentId) { id in
                AgentEditorView(agentId: id)
            }
            .alert("新建智能体", isPresented: $showCreate) {
                TextField("角色名称", text: $newName)
                Button("取消", role: .cancel) {}
                Button("创建") {
                    let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                    let agent = AgentPersona.makeStarter(name: trimmed.isEmpty ? "新角色" : trimmed)
                    store.upsertAgent(agent)
                    createdAgentId = agent.id
                }
            } message: {
                Text("创建后默认自带 SOUL / MEMORY / USER 模板，只需按需修改或导入 .md 文件。")
            }
        }
    }
}
