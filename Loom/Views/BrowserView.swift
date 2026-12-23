import SwiftUI
import WebKit

private struct BrowserTabState: Identifiable {
    let id = UUID()
    var title: String = "新分页"
    var urlString: String = ""
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var pendingURL: URL?
    var reloadNonce: Int = 0
    var goBackNonce: Int = 0
    var goForwardNonce: Int = 0
}

struct InAppBrowserView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    @State private var tabs: [BrowserTabState] = [BrowserTabState()]
    @State private var activeTabIndex: Int = 0
    @State private var addressText: String = ""
    @State private var showBrowserSettings = false

    private var currentTab: BrowserTabState {
        tabs.indices.contains(activeTabIndex) ? tabs[activeTabIndex] : tabs[0]
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                tabStrip
                addressBar
                Divider()
                if tabs.indices.contains(activeTabIndex) {
                    BrowserWebView(
                        tabId: tabs[activeTabIndex].id,
                        userAgent: store.browserSettings.effectiveUserAgent,
                        pendingURL: tabs[activeTabIndex].pendingURL,
                        reloadNonce: tabs[activeTabIndex].reloadNonce,
                        goBackNonce: tabs[activeTabIndex].goBackNonce,
                        goForwardNonce: tabs[activeTabIndex].goForwardNonce,
                        onNavigate: { url, title, canBack, canForward in
                            guard let idx = tabs.firstIndex(where: { $0.id == tabs[activeTabIndex].id }) else { return }
                            tabs[idx].urlString = url
                            if !title.isEmpty { tabs[idx].title = title }
                            tabs[idx].canGoBack = canBack
                            tabs[idx].canGoForward = canForward
                            if idx == activeTabIndex {
                                addressText = url
                            }
                        }
                    )
                    .id(tabs[activeTabIndex].id)
                }
                Divider()
                bottomBar
            }
            .navigationTitle("Browser")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showBrowserSettings = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.semibold)
                }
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
        }
    }

    private var tabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { idx, tab in
                    HStack(spacing: 6) {
                        Image(systemName: "globe")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(tab.title.isEmpty ? "分页 \(idx + 1)" : tab.title)
                            .font(.caption.weight(idx == activeTabIndex ? .semibold : .regular))
                            .lineLimit(1)
                            .frame(maxWidth: 110)
                        if tabs.count > 1 {
                            Button {
                                closeTab(at: idx)
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(idx == activeTabIndex ? Color.white : Color(uiColor: .systemGray5))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(idx == activeTabIndex ? Color(uiColor: .systemGray4) : Color.clear, lineWidth: 0.5)
                    )
                    .onTapGesture {
                        activeTabIndex = idx
                        addressText = tabs[idx].urlString
                    }
                }
                Button {
                    let newTab = BrowserTabState(title: "分页 \(tabs.count + 1)")
                    tabs.append(newTab)
                    activeTabIndex = tabs.count - 1
                    addressText = ""
                } label: {
                    Image(systemName: "plus")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 28, height: 28)
                        .background(Color(uiColor: .systemGray5), in: Circle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .background(Color(uiColor: .systemGray6))
    }

    private var addressBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "globe")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("搜索或输入网址", text: $addressText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit {
                        navigate(to: addressText)
                    }
                Button {
                    tabs[activeTabIndex].reloadNonce += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(uiColor: .systemGray6))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .background(Color(uiColor: .systemGray6))
    }

    private var bottomBar: some View {
        HStack {
            Button {
                tabs[activeTabIndex].goBackNonce += 1
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(!currentTab.canGoBack)

            Spacer()

            Button {
                tabs[activeTabIndex].goForwardNonce += 1
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(!currentTab.canGoForward)

            Spacer()

            if let shareURL = URL(string: currentTab.urlString), !currentTab.urlString.isEmpty {
                ShareLink(item: shareURL) {
                    Image(systemName: "square.and.arrow.up")
                }
            } else {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Color(uiColor: .systemGray3))
            }

            Spacer()

            Text("\(tabs.count)")
                .font(.caption2.weight(.semibold))
                .frame(width: 22, height: 22)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary, lineWidth: 1.5))

            Spacer()

            Button {
                showBrowserSettings = true
            } label: {
                Image(systemName: "gearshape")
            }
        }
        .font(.system(size: 18))
        .padding(.horizontal, 24)
        .padding(.vertical, 10)
        .background(Color.white)
    }

    private func closeTab(at idx: Int) {
        tabs.remove(at: idx)
        if activeTabIndex >= tabs.count {
            activeTabIndex = max(0, tabs.count - 1)
        }
        addressText = tabs[activeTabIndex].urlString
    }

    private func navigate(to raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let targetURL: URL?
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            targetURL = URL(string: trimmed)
        } else if trimmed.contains(".") && !trimmed.contains(" ") {
            targetURL = URL(string: "https://\(trimmed)")
        } else {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            targetURL = URL(string: "https://www.google.com/search?q=\(encoded)")
        }
        if let targetURL {
            tabs[activeTabIndex].pendingURL = targetURL
            tabs[activeTabIndex].urlString = targetURL.absoluteString
        }
    }
}

private struct BrowserWebView: UIViewRepresentable {
    let tabId: UUID
    let userAgent: String
    let pendingURL: URL?
    let reloadNonce: Int
    let goBackNonce: Int
    let goForwardNonce: Int
    let onNavigate: (String, String, Bool, Bool) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onNavigate: onNavigate)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.customUserAgent = userAgent
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.customUserAgent != userAgent {
            webView.customUserAgent = userAgent
        }
        if let url = pendingURL, context.coordinator.lastLoadedURL != url {
            context.coordinator.lastLoadedURL = url
            webView.load(URLRequest(url: url))
        }
        if context.coordinator.lastReloadNonce != reloadNonce {
            context.coordinator.lastReloadNonce = reloadNonce
            webView.reload()
        }
        if context.coordinator.lastBackNonce != goBackNonce {
            context.coordinator.lastBackNonce = goBackNonce
            if webView.canGoBack { webView.goBack() }
        }
        if context.coordinator.lastForwardNonce != goForwardNonce {
            context.coordinator.lastForwardNonce = goForwardNonce
            if webView.canGoForward { webView.goForward() }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onNavigate: (String, String, Bool, Bool) -> Void
        var lastLoadedURL: URL?
        var lastReloadNonce: Int = 0
        var lastBackNonce: Int = 0
        var lastForwardNonce: Int = 0

        init(onNavigate: @escaping (String, String, Bool, Bool) -> Void) {
            self.onNavigate = onNavigate
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            onNavigate(
                webView.url?.absoluteString ?? "",
                webView.title ?? "",
                webView.canGoBack,
                webView.canGoForward
            )
        }
    }
}

struct BrowserSettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var cookies: [HTTPCookie] = []
    @State private var domainFilter: String = ""
    @State private var showClearConfirm = false

    private var groupedDomains: [(String, [HTTPCookie])] {
        let filtered = domainFilter.trimmingCharacters(in: .whitespaces).isEmpty
            ? cookies
            : cookies.filter { $0.domain.localizedCaseInsensitiveContains(domainFilter) }
        let grouped = Dictionary(grouping: filtered, by: { $0.domain })
        return grouped.sorted { $0.key < $1.key }
    }

    var body: some View {
        List {
            Section {
                ForEach(BrowserUserAgentMode.allCases) { mode in
                    Button {
                        store.browserSettings.userAgentMode = mode
                        store.save()
                    } label: {
                        HStack {
                            Image(systemName: mode == .mobile ? "iphone" : (mode == .desktop ? "desktopcomputer" : "pencil"))
                                .frame(width: 22)
                                .foregroundStyle(.primary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.label)
                                    .foregroundStyle(.primary)
                                if mode == .mobile {
                                    Text(BrowserUserAgentMode.mobileUA)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                } else if mode == .desktop {
                                    Text(BrowserUserAgentMode.desktopUA)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer()
                            if store.browserSettings.userAgentMode == mode {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.blue)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                }
                if store.browserSettings.userAgentMode == .custom {
                    TextField("输入自定义 User Agent…", text: $store.browserSettings.customUserAgent)
                        .font(.caption)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: store.browserSettings.customUserAgent) { _, _ in store.save() }
                }
            } header: {
                Text("User Agent")
            } footer: {
                Text("视口：\(store.browserSettings.effectiveViewportSummary)")
            }

            Section("网页视窗") {
                Button {
                    store.browserSettings.viewportMode = .auto
                    store.save()
                } label: {
                    HStack {
                        Text("预设（依 UA 自动）")
                            .foregroundStyle(.primary)
                        Spacer()
                        if store.browserSettings.viewportMode == .auto {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }
                Button {
                    store.browserSettings.viewportMode = .custom
                    store.save()
                } label: {
                    HStack {
                        Text("自订")
                            .foregroundStyle(.primary)
                        Spacer()
                        if store.browserSettings.viewportMode == .custom {
                            Image(systemName: "checkmark").foregroundStyle(.blue)
                        }
                    }
                }
                if store.browserSettings.viewportMode == .custom {
                    Stepper("宽度：\(store.browserSettings.customViewportWidth)", value: $store.browserSettings.customViewportWidth, in: 320...1920, step: 10)
                        .onChange(of: store.browserSettings.customViewportWidth) { _, _ in store.save() }
                    Stepper("高度：\(store.browserSettings.customViewportHeight)", value: $store.browserSettings.customViewportHeight, in: 480...1200, step: 10)
                        .onChange(of: store.browserSettings.customViewportHeight) { _, _ in store.save() }
                }
            }

            Section {
                HStack {
                    Text("Cookie")
                    Spacer()
                    Text("\(cookies.count)")
                        .foregroundStyle(.secondary)
                }
                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    Label("清除所有 Cookie", systemImage: "trash")
                }
                .disabled(cookies.isEmpty)
            } header: {
                Text("Cookie 和资料")
            } footer: {
                Text("清除 Cookie 将退出内置浏览器中所有网站的登录。")
            }

            Section("域名") {
                TextField("按域名筛选…", text: $domainFilter)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                ForEach(groupedDomains, id: \.0) { domain, list in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(domain)
                                .font(.subheadline)
                            Text("\(list.count) 个 Cookie")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("清除", role: .destructive) {
                            clearCookies(for: domain)
                        }
                        .font(.caption)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("浏览器设定")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadCookies() }
        .confirmationDialog("清除所有 Cookie？", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("清除全部", role: .destructive) { clearAllCookies() }
            Button("取消", role: .cancel) {}
        }
    }

    private func loadCookies() {
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { list in
            Task { @MainActor in
                self.cookies = list
            }
        }
    }

    private func clearAllCookies() {
        let store = WKWebsiteDataStore.default().httpCookieStore
        store.getAllCookies { list in
            for cookie in list {
                store.delete(cookie)
            }
            Task { @MainActor in
                self.cookies = []
            }
        }
    }

    private func clearCookies(for domain: String) {
        let store = WKWebsiteDataStore.default().httpCookieStore
        store.getAllCookies { list in
            for cookie in list where cookie.domain == domain {
                store.delete(cookie)
            }
            Task { @MainActor in
                self.cookies.removeAll { $0.domain == domain }
            }
        }
    }
}
