import SwiftUI

struct WorkspaceView: View {
    @EnvironmentObject private var store: AppStore
    @State private var code = """
    // 内置 JS 沙盒，直接在 iPhone 上运行
    const nums = [1, 2, 3, 4, 5];
    const sum = nums.reduce((a, b) => a + b, 0);
    console.log("求和结果:", sum);
    sum * 2;
    """
    @State private var output = "点「运行」试试看"
    @State private var isError = false
    @State private var durationMs = 0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("手机本地沙盒 (JS)")
                                .font(.body.weight(.semibold))
                            Text("零成本、离线可用，基于系统 JavaScriptCore")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("已启用")
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.green.opacity(0.14))
                            .foregroundStyle(.green)
                            .clipShape(Capsule())
                    }

                    TextEditor(text: $code)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 130)

                    HStack {
                        Button {
                            let res = JSSandbox.run(code)
                            output = res.output
                            isError = res.isError
                            durationMs = res.durationMs
                        } label: {
                            Label("运行脚本", systemImage: "play.fill")
                                .font(.subheadline.weight(.semibold))
                        }
                        Spacer()
                        if durationMs > 0 {
                            Text("\(durationMs)ms")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Text(output)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(isError ? .red : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color(uiColor: .systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .textSelection(.enabled)
                } header: {
                    Text("默认执行环境")
                }

                Section {
                    Toggle("预留 SSH 远程电脑 / 小鸡", isOn: $store.remoteCompute.sshEnabled)
                    if store.remoteCompute.sshEnabled {
                        TextField("主机地址 / IP", text: $store.remoteCompute.sshHost)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("用户名", text: $store.remoteCompute.sshUsername)
                            .textInputAutocapitalization(.never)
                        Stepper("端口：\(store.remoteCompute.sshPort)", value: $store.remoteCompute.sshPort, in: 1...65535)
                        Text("后续版本将接入真实 SSH 终端执行与文件挂载。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("SSH 远程电脑")
                }

                Section {
                    Toggle("预留云沙盒（Daytona / E2B）", isOn: $store.remoteCompute.cloudEnabled)
                    if store.remoteCompute.cloudEnabled {
                        Picker("平台", selection: $store.remoteCompute.cloudProvider) {
                            Text("Daytona").tag("daytona")
                            Text("E2B").tag("e2b")
                        }
                        SecureField("API Key", text: $store.remoteCompute.cloudApiKey)
                            .textInputAutocapitalization(.never)
                        Text("填自己的 Key，各用各的免费额度，零服务器成本。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("云沙盒")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.white)
            .navigationTitle("工作台")
            .onDisappear {
                store.save()
            }
        }
    }
}
