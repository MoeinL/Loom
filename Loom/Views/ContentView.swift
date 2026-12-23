import SwiftUI

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            ChatListView()
                .tabItem {
                    Label("对话", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(0)

            AgentListView()
                .tabItem {
                    Label("智能体", systemImage: "cpu.fill")
                }
                .tag(1)

            WorkspaceView()
                .tabItem {
                    Label("工作台", systemImage: "terminal.fill")
                }
                .tag(2)

            SettingsView()
                .tabItem {
                    Label("设定", systemImage: "gearshape.fill")
                }
                .tag(3)
        }
        .tint(.blue)
    }
}
