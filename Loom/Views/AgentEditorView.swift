import SwiftUI
import UniformTypeIdentifiers

enum PersonaTab: String, CaseIterable {
    case soul = "SOUL"
    case memory = "MEMORY"
    case user = "USER"

    var fileName: String { "\(rawValue).md" }
}

struct AgentEditorView: View {
    @EnvironmentObject private var store: AppStore
    let agentId: UUID

    @State private var selectedTab: PersonaTab = .soul
    @State private var isEditing = false
    @State private var showModelSheet = false
    @State private var showImporter = false

    private var agentIndex: Int? {
        store.agents.firstIndex(where: { $0.id == agentId })
    }

    private var currentTextBinding: Binding<String> {
        guard let idx = agentIndex else { return .constant("") }
        switch selectedTab {
        case .soul: return $store.agents[idx].soulMarkdown
        case .memory: return $store.agents[idx].memoryMarkdown
        case .user: return $store.agents[idx].userMarkdown
        }
    }

    var body: some View {
        Group {
            if let idx = agentIndex {
                VStack(spacing: 0) {
                    // Clean 3-tab picker: SOUL | MEMORY | USER
                    Picker("文档", selection: $selectedTab) {
                        ForEach(PersonaTab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    // Filename bar with Edit / Preview + Import .md
                    HStack {
                        Text(selectedTab.fileName)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            showImporter = true
                        } label: {
                            Label("导入", systemImage: "square.and.arrow.down")
                                .font(.subheadline)
                        }
                        .padding(.trailing, 10)

                        Button {
                            isEditing.toggle()
                            if !isEditing {
                                store.save()
                            }
                        } label: {
                            Label(isEditing ? "预览" : "编辑", systemImage: isEditing ? "eye" : "pencil")
                                .font(.subheadline.weight(.medium))
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)

                    Divider()

                    if isEditing {
                        TextEditor(text: currentTextBinding)
                            .font(.system(.body, design: .monospaced))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .onChange(of: currentTextBinding.wrappedValue) { _, _ in
                                store.save()
                            }
                    } else {
                        ScrollView {
                            MarkdownDocumentView(text: currentTextBinding.wrappedValue)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(18)
                        }
                        .background(Color.white)
                    }
                }
                .background(Color.white)
                .navigationTitle(store.agents[idx].name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showModelSheet = true
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
                .sheet(isPresented: $showModelSheet) {
                    AgentModelSheet(agentId: agentId)
                }
                .fileImporter(
                    isPresented: $showImporter,
                    allowedContentTypes: [UTType.plainText, UTType(filenameExtension: "md") ?? .plainText],
                    allowsMultipleSelection: false
                ) { result in
                    guard case .success(let urls) = result, let url = urls.first else { return }
                    let secured = url.startAccessingSecurityScopedResource()
                    defer { if secured { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        currentTextBinding.wrappedValue = content
                        store.save()
                    }
                }
            } else {
                Text("角色不存在")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct MarkdownDocumentView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(text.components(separatedBy: "\n").enumerated()), id: \.offset) { _, line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("### ") {
                    Text(String(trimmed.dropFirst(4)))
                        .font(.headline)
                        .padding(.top, 4)
                } else if trimmed.hasPrefix("## ") {
                    Text(String(trimmed.dropFirst(3)))
                        .font(.title3.weight(.bold))
                        .padding(.top, 6)
                } else if trimmed.hasPrefix("# ") {
                    Text(String(trimmed.dropFirst(2)))
                        .font(.title2.weight(.bold))
                        .padding(.top, 4)
                } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                            .foregroundStyle(.secondary)
                        Text(.init(String(trimmed.dropFirst(2))))
                            .font(.body)
                    }
                } else if trimmed == "---" {
                    Divider().padding(.vertical, 4)
                } else if !trimmed.isEmpty {
                    Text(.init(trimmed))
                        .font(.body)
                        .lineSpacing(4)
                }
            }
        }
    }
}

private struct AgentModelSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let agentId: UUID

    var body: some View {
        NavigationStack {
            Form {
                if let idx = store.agents.firstIndex(where: { $0.id == agentId }) {
                    Section("角色信息") {
                        TextField("角色名称", text: $store.agents[idx].name)
                    }

                    Section {
                        Picker("首选 Key", selection: $store.agents[idx].preferredProviderId) {
                            Text("自动选择").tag(UUID?.none)
                            ForEach(store.providers) { p in
                                Text(p.name).tag(UUID?.some(p.id))
                            }
                        }

                        TextField("首选模型（留空自动匹配）", text: $store.agents[idx].preferredModel)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if let pid = store.agents[idx].preferredProviderId,
                           let p = store.provider(by: pid), !p.models.isEmpty {
                            Picker("快速选择模型", selection: $store.agents[idx].preferredModel) {
                                Text("自动").tag("")
                                ForEach(p.models, id: \.self) { m in
                                    Text(m).tag(m)
                                }
                            }
                        }

                        Toggle("不可用时自动切换", isOn: $store.agents[idx].autoFallbackEnabled)
                    } header: {
                        Text("模型设置")
                    } footer: {
                        Text("开启后，当首选模型出错或超时时，App 会自动根据这个角色自动判断同档位，从你已添加的 Key 池里切换可用模型。")
                    }

                    Section("当前 Key 池") {
                        HStack {
                            Text("可用节点")
                            Spacer()
                            Text("\(store.availableProviderCount) / \(store.providers.count)")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("模型与角色")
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
