import Foundation

struct AgentPersona: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var soulMarkdown: String
    var memoryMarkdown: String
    var userMarkdown: String
    var preferredProviderId: UUID?
    var preferredModel: String
    var autoFallbackEnabled: Bool = true
    var createdAt: Date = Date()

    var avatarInitial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(1)).uppercased().isEmpty ? "A" : String(trimmed.prefix(1)).uppercased()
    }

    static func defaultSoul(for name: String) -> String {
        """
        # \(name)

        你是一个在 iPhone 上运行的 AI 助手，回答直接、清晰、可靠。

        ## 核心风格
        - **直接切重点**：少客套，直接给结论和可执行步骤。
        - **诚实透明**：不确定或没查到的地方直说，不编造。
        - **按需展开**：简单问题简短答，复杂问题分条讲清。
        - **代码清晰**：涉及代码或命令时使用规范代码块。
        """
    }

    static var defaultMemory: String {
        """
        # Memory

        对话中沉淀的长期信息，AI 会逐步补充，也可以随时手动编辑。

        ## 用户偏好
        （待积累）

        ## 关键事实
        （待积累）

        ## 项目笔记
        （按需记录）
        """
    }

    static var defaultUser: String {
        """
        # User Profile

        关于你的基本信息，帮助所有角色更懂你的习惯（留空也能正常使用）。

        ## 称呼
        （未填写）

        ## 偏好
        - 语言：跟随提问
        - 详细程度：适中

        ## 背景信息
        （可随时补充）
        """
    }

    static func makeStarter(name: String, preferredModel: String = "") -> AgentPersona {
        AgentPersona(
            name: name,
            soulMarkdown: defaultSoul(for: name),
            memoryMarkdown: defaultMemory,
            userMarkdown: defaultUser,
            preferredProviderId: nil,
            preferredModel: preferredModel,
            autoFallbackEnabled: true
        )
    }
}
