import SwiftUI
import Network
import UniformTypeIdentifiers

// MARK: - 连接你的电脑（对齐 IMG_4962）

struct ComputersView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showAdd = false
    @State private var editingComputer: RemoteComputer?
    @State private var showTailscale = false

    var body: some View {
        Group {
            if store.remoteCompute.computers.isEmpty {
                emptyOnboarding
            } else {
                computerList
            }
        }
        .navigationTitle(store.remoteCompute.computers.isEmpty ? "" : "我的电脑")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            AddComputerSheet(original: nil)
        }
        .sheet(item: $editingComputer) { comp in
            AddComputerSheet(original: comp)
        }
        .sheet(isPresented: $showTailscale) {
            TailscaleSettingsSheet()
        }
    }

    private var emptyOnboarding: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                // Hero illustration: iPhone ··· 🔒 SSH ··· Mac / Server
                HStack(spacing: 14) {
                    Spacer()
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.blue.opacity(0.08))
                        .frame(width: 68, height: 84)
                        .overlay(
                            Image(systemName: "iphone")
                                .font(.system(size: 32, weight: .light))
                                .foregroundStyle(.blue)
                        )

                    HStack(spacing: 4) {
                        dotLine
                        VStack(spacing: 3) {
                            Circle()
                                .fill(Color.blue)
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white)
                                )
                            Text("SSH")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.blue)
                        }
                        dotLine
                    }

                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.blue.opacity(0.08))
                            .frame(width: 72, height: 42)
                            .overlay(
                                Image(systemName: "laptopcomputer")
                                    .font(.system(size: 20, weight: .regular))
                                    .foregroundStyle(.blue)
                            )
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.blue.opacity(0.08))
                            .frame(width: 72, height: 42)
                            .overlay(
                                Image(systemName: "server.rack")
                                    .font(.system(size: 18, weight: .regular))
                                    .foregroundStyle(.blue)
                            )
                    }
                    Spacer()
                }
                .padding(.top, 26)
                .padding(.bottom, 6)

                VStack(alignment: .leading, spacing: 8) {
                    Text("连接你的电脑")
                        .font(.title2.weight(.bold))
                    Text("新增一台 Loom 可透过 SSH 存取的电脑：已开启「远程登录」的 Mac、Linux 电脑或服务器。可以新增多台。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                }

                Button {
                    showAdd = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.body.weight(.semibold))
                        Text("通过 SSH 新增电脑")
                            .font(.body.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    showTailscale = true
                } label: {
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.blue.opacity(0.10))
                            .frame(width: 38, height: 38)
                            .overlay(
                                Image(systemName: "point.3.connected.trianglepath.dotted")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(.blue)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("设定 Tailscale")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("用于其他网络中、透过你的 tailnet 连线的电脑。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        Text(store.remoteCompute.tailscaleEnabled ? "已开启" : "关闭")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var dotLine: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(Color.blue.opacity(0.35))
                    .frame(width: 4, height: 4)
            }
        }
    }

    private var computerList: some View {
        List {
            Section("已连接电脑") {
                ForEach(store.remoteCompute.computers) { comp in
                    Button {
                        editingComputer = comp
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(comp.lastReachable == true ? Color.green : (comp.lastReachable == false ? Color.red : Color.gray))
                                .frame(width: 8, height: 8)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(comp.displayName)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(comp.addressSummary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let ms = comp.lastLatencyMs, comp.lastReachable == true {
                                    Text("SSH 端口可达 · \(ms) ms")
                                        .font(.caption2)
                                        .foregroundStyle(.green)
                                } else if comp.lastReachable == false {
                                    Text("连接失败或端口未开")
                                        .font(.caption2)
                                        .foregroundStyle(.red)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .onDelete { offsets in
                    for idx in offsets {
                        let comp = store.remoteCompute.computers[idx]
                        KeychainStore.deleteSecret(for: comp.keychainAccount)
                    }
                    store.remoteCompute.computers.remove(atOffsets: offsets)
                    store.save()
                }
            }

            Section("网络") {
                Button {
                    showTailscale = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "point.3.connected.trianglepath.dotted")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Color.blue, in: Circle())
                        Text("Tailscale 设定")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text(store.remoteCompute.tailscaleEnabled ? "已开启" : "关闭")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }
}

// MARK: - 新增电脑（对齐 IMG_4963–4965）

struct AddComputerSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    let original: RemoteComputer?

    @State private var id = UUID()
    @State private var name = ""
    @State private var host = ""
    @State private var portText = "22"
    @State private var username = ""
    @State private var useTailscale = false
    @State private var storageFolder = ""
    @State private var authMode: ComputerAuthMode = .password
    @State private var password = ""
    @State private var privateKeyText = ""
    @State private var publicKeyPreview = ""
    @State private var showTailscale = false
    @State private var showPasteKey = false
    @State private var showImportKey = false
    @State private var isTesting = false
    @State private var testResultMessage = ""
    @State private var testSucceeded: Bool?

    private var canConnect: Bool {
        let h = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !h.isEmpty, !u.isEmpty else { return false }
        if authMode == .password {
            return !password.isEmpty
        } else {
            return !privateKeyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    labeledField("名称", placeholder: "选填", text: $name)
                    labeledField("主机", placeholder: "192.168.1.20", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    labeledField("连接埠", placeholder: "22", text: $portText)
                        .keyboardType(.numberPad)
                    labeledField("使用者", placeholder: "必填", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("电脑")
                } footer: {
                    Text("任何已开启 SSH 的 Apple 芯片 Mac、Linux 或 Windows (x64) 电脑。Mac 上：系统设定 > 一般 > 共享 > 远程登录。Windows 上：设定 > 系统 > 选配功能 > OpenSSH 服务器。")
                }

                Section {
                    Toggle(isOn: $useTailscale) {
                        HStack(spacing: 10) {
                            Image(systemName: "point.3.connected.trianglepath.dotted")
                                .foregroundStyle(.blue)
                            Text("透过 Tailscale 连线")
                        }
                    }
                    Button {
                        showTailscale = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "gearshape.fill")
                                .foregroundStyle(.blue)
                            Text("Tailscale 设定")
                                .foregroundStyle(.primary)
                            Spacer()
                            Text(store.remoteCompute.tailscaleEnabled ? "已开启" : "关闭")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                } header: {
                    Text("网络")
                } footer: {
                    Text("关闭时：透过这台 iPhone 本身的网络连线电脑；如果你把系统 Tailscale App 当作 VPN 使用，也会包含它。")
                }

                Section {
                    labeledField("存放资料夹", placeholder: "家目录", text: $storageFolder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("存储")
                } footer: {
                    Text("可选。Loom 会把工作文件放在电脑的这个资料夹里，而不是家目录。")
                }

                Section {
                    Picker("登录方式", selection: $authMode) {
                        ForEach(ComputerAuthMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))

                    if authMode == .password {
                        HStack {
                            Text("密码")
                            Spacer()
                            SecureField("必填", text: $password)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                    } else {
                        Button {
                            let pair = KeychainStore.generateEd25519Keypair()
                            privateKeyText = pair.privateKeyPEM
                            publicKeyPreview = pair.publicKeyOpenSSH
                            testResultMessage = "已生成 Ed25519 密钥，请将公钥加入电脑 ~/.ssh/authorized_keys"
                            testSucceeded = true
                        } label: {
                            Label("产生新密钥", systemImage: "key.fill")
                        }
                        Button {
                            showImportKey = true
                        } label: {
                            Label("汇入密钥档案", systemImage: "doc.badge.plus")
                        }
                        Button {
                            showPasteKey = true
                        } label: {
                            Label("使用现有密钥", systemImage: "doc.on.clipboard")
                        }
                        if !privateKeyText.isEmpty {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text("已载入私密密钥")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        if !publicKeyPreview.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("公钥（长按复制）")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(publicKeyPreview)
                                    .font(.system(.caption2, design: .monospaced))
                                    .textSelection(.enabled)
                                    .lineLimit(3)
                            }
                        }
                    }
                } header: {
                    Text("登入")
                } footer: {
                    Text("密码和密钥保存在这台 iPhone 的钥匙圈中，除登录外绝不会离开本机。")
                }

                if !testResultMessage.isEmpty {
                    Section {
                        HStack(spacing: 8) {
                            Image(systemName: testSucceeded == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(testSucceeded == true ? .green : .orange)
                            Text(testResultMessage)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Button {
                        Task { await testAndSave() }
                    } label: {
                        HStack {
                            Spacer()
                            if isTesting {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "paperplane.fill")
                                Text("连线并保存")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }
                    .disabled(!canConnect || isTesting)
                }
            }
            .navigationTitle(original == nil ? "新增电脑" : "编辑电脑")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("连线") {
                        Task { await testAndSave() }
                    }
                    .disabled(!canConnect || isTesting)
                }
            }
            .sheet(isPresented: $showTailscale) {
                TailscaleSettingsSheet()
            }
            .sheet(isPresented: $showPasteKey) {
                PastePrivateKeySheet(privateKeyText: $privateKeyText)
            }
            .fileImporter(isPresented: $showImportKey, allowedContentTypes: [.data, .plainText, .item]) { result in
                if case .success(let url) = result {
                    let granted = url.startAccessingSecurityScopedResource()
                    defer { if granted { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        privateKeyText = content
                    }
                }
            }
            .onAppear {
                if let c = original {
                    id = c.id
                    name = c.name
                    host = c.host
                    portText = String(c.port)
                    username = c.username
                    useTailscale = c.useTailscale
                    storageFolder = c.storageFolder
                    authMode = c.authMode
                    publicKeyPreview = c.generatedPublicKey
                    let savedSecret = KeychainStore.loadSecret(for: c.keychainAccount)
                    if c.authMode == .password {
                        password = savedSecret
                    } else {
                        privateKeyText = savedSecret
                    }
                }
            }
        }
    }

    private func labeledField(_ title: String, placeholder: String, text: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(placeholder, text: text)
                .multilineTextAlignment(.trailing)
        }
    }

    private func testAndSave() async {
        isTesting = true
        defer { isTesting = false }

        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let parsedPort = Int(portText.trimmingCharacters(in: .whitespaces)) ?? 22
        let port = max(1, min(65535, parsedPort))

        let probe = await probeTCP(host: trimmedHost, port: UInt16(port))
        var updated = original ?? RemoteComputer(id: id)
        updated.id = id
        updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.host = trimmedHost
        updated.port = port
        updated.username = username.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.storageFolder = storageFolder.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.useTailscale = useTailscale
        updated.authMode = authMode
        updated.generatedPublicKey = publicKeyPreview
        updated.lastReachable = probe.reachable
        updated.lastLatencyMs = probe.latencyMs
        updated.lastCheckedAt = Date()

        let secret = authMode == .password ? password : privateKeyText
        KeychainStore.saveSecret(secret, for: updated.keychainAccount)

        if let idx = store.remoteCompute.computers.firstIndex(where: { $0.id == updated.id }) {
            store.remoteCompute.computers[idx] = updated
        } else {
            store.remoteCompute.computers.append(updated)
        }
        store.save()

        testSucceeded = probe.reachable
        if probe.reachable {
            testResultMessage = "SSH 端口可达（\(probe.latencyMs) ms），已保存到我的电脑。"
            try? await Task.sleep(nanoseconds: 550_000_000)
            dismiss()
        } else {
            testResultMessage = "已保存配置，但 \(trimmedHost):\(port) 暂时连不上，请检查 IP/端口/VPN。"
        }
    }

    private func probeTCP(host: String, port: UInt16) async -> (reachable: Bool, latencyMs: Int) {
        await withCheckedContinuation { continuation in
            let start = Date()
            let endpointPort = NWEndpoint.Port(rawValue: port) ?? 22
            let conn = NWConnection(host: NWEndpoint.Host(host), port: endpointPort, using: .tcp)
            let stateBox = ProbeOnce()

            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    stateBox.finish(conn: conn, value: (true, ms), continuation: continuation)
                case .failed, .cancelled:
                    stateBox.finish(conn: conn, value: (false, 0), continuation: continuation)
                default:
                    break
                }
            }
            conn.start(queue: .global(qos: .userInitiated))

            DispatchQueue.global().asyncAfter(deadline: .now() + 4.0) {
                stateBox.finish(conn: conn, value: (false, 0), continuation: continuation)
            }
        }
    }
}

private final class ProbeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func finish(conn: NWConnection, value: (reachable: Bool, latencyMs: Int), continuation: CheckedContinuation<(reachable: Bool, latencyMs: Int), Never>) {
        lock.lock()
        guard !done else {
            lock.unlock()
            return
        }
        done = true
        lock.unlock()
        conn.cancel()
        continuation.resume(returning: value)
    }
}

// MARK: - Tailscale 设定（对齐 IMG_4966 / IMG_4967）

struct TailscaleSettingsSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $store.remoteCompute.tailscaleEnabled) {
                        HStack(spacing: 12) {
                            circleBadge("point.3.connected.trianglepath.dotted", color: .blue)
                            Text("Tailscale（系统 VPN）")
                        }
                    }

                    if store.remoteCompute.tailscaleEnabled {
                        HStack(spacing: 12) {
                            circleBadge("antenna.radiowaves.left.and.right", color: .orange)
                            Text("状态")
                            Spacer()
                            Text("请通过系统 Tailscale App 连接")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                        HStack(spacing: 12) {
                            circleBadge("server.rack", color: .cyan)
                            Text("控制服务器")
                            Spacer()
                            Text(store.remoteCompute.tailscaleControlServer)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 12) {
                            circleBadge("tag.fill", color: .gray)
                            Text("装置名称")
                            Spacer()
                            TextField("自动", text: $store.remoteCompute.tailscaleDeviceName)
                                .multilineTextAlignment(.trailing)
                        }
                        Toggle(isOn: $store.remoteCompute.tailscaleUseSubnets) {
                            HStack(spacing: 12) {
                                circleBadge("arrow.triangle.branch", color: .purple)
                                Text("使用子网路由")
                            }
                        }
                    }
                } header: {
                    Text("Tailscale")
                } footer: {
                    Text("当前版本直接复用 iPhone 上已安装的官方 Tailscale App VPN 隧道连入你的 tailnet（无需内置庞大的 Go 内核，也不占额外内存）。")
                }
            }
            .navigationTitle("Tailscale")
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

    private func circleBadge(_ icon: String, color: Color) -> some View {
        Image(systemName: icon)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: Circle())
    }
}

private struct PastePrivateKeySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var privateKeyText: String
    @State private var draft = ""

    var body: some View {
        NavigationStack {
            VStack {
                TextEditor(text: $draft)
                    .font(.system(.footnote, design: .monospaced))
                    .padding(12)
            }
            .navigationTitle("粘贴私密密钥")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("使用") {
                        privateKeyText = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                        dismiss()
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { draft = privateKeyText }
        }
    }
}
