import SwiftUI
import UniformTypeIdentifiers

struct GlobalMemoryView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            Section {
                Toggle("跨窗口自动检索旧对话", isOn: $store.crossSessionRecallEnabled)
                    .onChange(of: store.crossSessionRecallEnabled) { _, _ in store.save() }
            } header: {
                Text("跨窗口记忆")
            } footer: {
                Text("开启后，不管是新开单聊还是群聊，AI 都会自动带入下面这份全局记忆，并从历史会话里检索最相关的旧片段。")
            }

            Section {
                TextEditor(text: $store.globalMemoryMarkdown)
                    .font(.system(.subheadline, design: .monospaced))
                    .frame(minHeight: 200)
                    .onChange(of: store.globalMemoryMarkdown) { _, _ in store.save() }
            } header: {
                HStack {
                    Text("全局长期记忆 (MEMORY.md)")
                    Spacer()
                    if !store.globalMemoryMarkdown.isEmpty {
                        Button("清空", role: .destructive) {
                            store.globalMemoryMarkdown = ""
                            store.save()
                        }
                        .font(.caption)
                    }
                }
            } footer: {
                Text("也可在任意对话右上角点「记要点」，自动用快模型把关键结论追加进来。")
            }

            Section("全局用户信息 (USER.md)") {
                TextEditor(text: $store.globalUserMarkdown)
                    .font(.system(.subheadline, design: .monospaced))
                    .frame(minHeight: 160)
                    .onChange(of: store.globalUserMarkdown) { _, _ in store.save() }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("全局记忆")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SkillsListView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showNewSkill = false
    @State private var showImporter = false
    @State private var importError: String?
    @State private var editingSkill: SkillItem?

    var body: some View {
        List {
            if store.skills.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("还没有导入技能")
                            .font(.body.weight(.medium))
                        Text("支持直接导入 Claude / Open Minis / Codex 通用的 SKILL.md 文件，对话时会自动按关键词触发。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            } else {
                Section("已安装技能（\(store.skills.count)）") {
                    ForEach(store.skills) { skill in
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(skill.name)
                                    .font(.body.weight(.medium))
                                if !skill.description.isEmpty {
                                    Text(skill.description)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingSkill = skill
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { skill.isEnabled },
                                set: { _ in store.toggleSkill(id: skill.id) }
                            ))
                            .labelsHidden()
                        }
                    }
                    .onDelete { offsets in
                        for idx in offsets {
                            store.deleteSkill(id: store.skills[idx].id)
                        }
                    }
                }
            }

            Section {
                Button {
                    showImporter = true
                } label: {
                    Label("导入 SKILL.md / .txt", systemImage: "square.and.arrow.down")
                }
                Button {
                    showNewSkill = true
                } label: {
                    Label("新建技能", systemImage: "plus")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Skills 技能")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showNewSkill) {
            SkillEditorView(skill: SkillItem(name: "", description: "", content: ""))
        }
        .sheet(item: $editingSkill) { skill in
            SkillEditorView(skill: skill)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.plainText, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let text = String(data: data, encoding: .utf8) ?? String(decoding: data, as: UTF8.self)
                    let fallback = url.deletingPathExtension().lastPathComponent
                    let item = SkillItem.parse(markdown: text, fallbackName: fallback)
                    store.upsertSkill(item)
                } catch {
                    importError = error.localizedDescription
                }
            case .failure(let error):
                importError = error.localizedDescription
            }
        }
        .alert("导入失败", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }
}

struct SkillEditorView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State var skill: SkillItem

    var body: some View {
        NavigationStack {
            Form {
                Section("基本信息") {
                    TextField("技能名称（如：代码审查）", text: $skill.name)
                    TextField("触发描述（何时自动调用）", text: $skill.description)
                    Toggle("启用此技能", isOn: $skill.isEnabled)
                }
                Section("技能正文 (Markdown)") {
                    TextEditor(text: $skill.content)
                        .font(.system(.subheadline, design: .monospaced))
                        .frame(minHeight: 260)
                }
            }
            .navigationTitle(skill.name.isEmpty ? "新建技能" : skill.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("保存") {
                        var copy = skill
                        copy.name = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        copy.updatedAt = Date()
                        if !copy.name.isEmpty && !copy.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            store.upsertSkill(copy)
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(skill.name.trimmingCharacters(in: .whitespaces).isEmpty || skill.content.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
