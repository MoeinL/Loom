import SwiftUI

struct WorkspaceView: View {
    @EnvironmentObject private var store: AppStore
    @State private var code = """
    const nums = [1, 2, 3, 4, 5];
    const sum = nums.reduce((a, b) => a + b, 0);
    console.log("求和:", sum);
    sum * 2;
    """
    @State private var output = "点右上角运行"
    @State private var isError = false
    @State private var durationMs = 0

    var body: some View {
        NavigationStack {
            List {
                Section("本地沙盒") {
                    HStack(spacing: 12) {
                        badge("chevron.left.forwardslash.chevron.right", color: .blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("JavaScript 沙盒")
                                .font(.body.weight(.medium))
                            Text("离线可用 · JavaScriptCore")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            let res = JSSandbox.run(code)
                            output = res.output
                            isError = res.isError
                            durationMs = res.durationMs
                        } label: {
                            Label("运行", systemImage: "play.fill")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.blue, in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)

                    TextEditor(text: $code)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 120)
                        .padding(6)
                        .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .listRowSeparator(.hidden)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("输出")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if durationMs > 0 {
                                Text("\(durationMs) ms")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text(output)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(isError ? .red : .white)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .padding(12)
                    .background(Color(red: 0.11, green: 0.12, blue: 0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }

                Section("远程执行") {
                    Toggle(isOn: $store.remoteCompute.sshEnabled) {
                        HStack(spacing: 12) {
                            badge("desktopcomputer", color: .indigo)
                            Text("SSH 远程电脑")
                        }
                    }
                    if store.remoteCompute.sshEnabled {
                        TextField("主机地址 / IP", text: $store.remoteCompute.sshHost)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("用户名", text: $store.remoteCompute.sshUsername)
                            .textInputAutocapitalization(.never)
                        Stepper("端口：\(store.remoteCompute.sshPort)", value: $store.remoteCompute.sshPort, in: 1...65535)
                    }

                    Toggle(isOn: $store.remoteCompute.cloudEnabled) {
                        HStack(spacing: 12) {
                            badge("cloud.fill", color: .teal)
                            Text("云沙盒（Daytona / E2B）")
                        }
                    }
                    if store.remoteCompute.cloudEnabled {
                        Picker("平台", selection: $store.remoteCompute.cloudProvider) {
                            Text("Daytona").tag("daytona")
                            Text("E2B").tag("e2b")
                        }
                        SecureField("API Key", text: $store.remoteCompute.cloudApiKey)
                            .textInputAutocapitalization(.never)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("工作台")
            .onDisappear {
                store.save()
            }
        }
    }

    private func badge(_ icon: String, color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
