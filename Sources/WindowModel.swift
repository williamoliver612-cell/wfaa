import Foundation
import WebKit
import Combine

enum UserAgents {
    static let desktop = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"
    static let mobile = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
}

/// Recebe mensagens das páginas internas sem prender a janela na memória.
final class BridgeProxy: NSObject, WKScriptMessageHandler {
    weak var window: WindowModel?
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let w = window else { return }
        Bridge.handle(message.body, window: w)
    }
}

/// Uma janela aberta na área de trabalho (um navegador com abas dedicado a um app).
final class WindowModel: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    let id = UUID()
    let app: DeskApp

    @Published private(set) var tabs: [WKWebView] = []
    @Published private(set) var selectedTab = 0
    var webView: WKWebView { tabs[min(selectedTab, tabs.count - 1)] }

    @Published var frame: CGRect
    @Published var isMaximized: Bool
    @Published var isMinimized = false
    @Published var isFullScreen = false
    /// Encaixada numa metade/quarto da tela.
    var isTiled = false
    @Published var space: Int = 0
    @Published var title: String
    @Published var addressText = ""
    @Published var isEditingAddress = false
    @Published var addressReplaceOnType = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published private(set) var desktopMode: Bool

    var restoreFrame: CGRect
    /// Moldura antes de entrar em tela cheia.
    var preFullScreenFrame: CGRect = .zero
    var preFullScreenMaximized = false

    private var currentBag = Set<AnyCancellable>()
    private var titleWatchers: [ObjectIdentifier: AnyCancellable] = [:]
    private let bridgeProxy = BridgeProxy()

    var isInternalPage: Bool {
        if case .page = app.kind { return true }
        return false
    }

    /// Só janelas de sites têm abas e botão de nova aba.
    var supportsTabs: Bool {
        if case .web = app.kind { return true }
        return false
    }

    var showsTabBar: Bool { tabs.count > 1 }

    private var showingInternalPage: Bool {
        isInternalPage && (webView.url == nil || webView.url?.host == "wfdesk.local")
    }

    /// Endereço atual, para salvar a sessão.
    var currentURLString: String? { urlString(for: webView) }

    var tabURLStrings: [String] { tabs.compactMap { urlString(for: $0) } }

    private func urlString(for wv: WKWebView) -> String? {
        if isInternalPage && (wv.url == nil || wv.url?.host == "wfdesk.local") { return nil }
        if let url = wv.url {
            if url.isFileURL { return "wffile://" + FileService.relative(url) }
            if url.scheme == "http" || url.scheme == "https" { return url.absoluteString }
        }
        return wv === webView && addressText.hasPrefix("http") ? addressText : nil
    }

    static func resolve(_ saved: String) -> URL? {
        if saved.hasPrefix("wffile://") { return FileService.url(String(saved.dropFirst("wffile://".count))) }
        return URL(string: saved)
    }

    init(app: DeskApp, frame: CGRect, maximized: Bool, url startURL: URL? = nil, desktop: Bool? = nil) {
        self.app = app
        self.frame = frame
        self.restoreFrame = frame
        self.isMaximized = maximized
        self.title = app.name
        self.desktopMode = desktop ?? (app.orientation == .landscape)
        super.init()
        bridgeProxy.window = self

        let first = makeWebView()
        tabs = [first]
        bindCurrentTab()
        load(startURL, in: first)
    }

    private func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default() // mantém logins entre janelas e aberturas
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        if isInternalPage {
            config.userContentController.add(bridgeProxy, name: "wf")
            config.userContentController.addUserScript(
                WKUserScript(source: WebScripts.bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        let wv = WKWebView(frame: CGRect(origin: .zero, size: frame.size), configuration: config)
        wv.allowsBackForwardNavigationGestures = false
        wv.isOpaque = false
        wv.backgroundColor = .black
        wv.customUserAgent = desktopMode ? UserAgents.desktop : UserAgents.mobile
        wv.navigationDelegate = self
        wv.uiDelegate = self
        titleWatchers[ObjectIdentifier(wv)] = wv.publisher(for: \.title)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
        return wv
    }

    private func load(_ startURL: URL?, in wv: WKWebView) {
        if let url = startURL, url.isFileURL {
            addressText = url.lastPathComponent
            title = url.lastPathComponent
            wv.loadFileURL(url, allowingReadAccessTo: FileService.root)
        } else if case .page(let pageID) = app.kind, startURL == nil || startURL?.host == "wfdesk.local" {
            addressText = app.name
            wv.loadHTMLString(InternalPages.html(pageID), baseURL: startURL ?? app.url)
        } else {
            let first = startURL ?? app.url
            addressText = first.absoluteString
            wv.load(URLRequest(url: first))
        }
    }

    /// Liga os indicadores da janela (título, endereço, voltar...) à aba atual.
    private func bindCurrentTab() {
        currentBag.removeAll()
        let wv = webView

        wv.publisher(for: \.title)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                guard let self = self else { return }
                if let value = value, !value.isEmpty { self.title = value }
            }
            .store(in: &currentBag)

        wv.publisher(for: \.url)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in
                guard let self = self, let url = url, !self.isEditingAddress else { return }
                if url.host == "wfdesk.local" {
                    self.addressText = self.app.name
                } else if url.isFileURL {
                    self.addressText = url.lastPathComponent
                } else {
                    self.addressText = url.absoluteString
                }
            }
            .store(in: &currentBag)

        wv.publisher(for: \.canGoBack)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoBack = value }
            .store(in: &currentBag)

        wv.publisher(for: \.canGoForward)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoForward = value }
            .store(in: &currentBag)

        wv.publisher(for: \.isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.isLoading = value }
            .store(in: &currentBag)
    }

    // MARK: Abas

    func tabTitle(_ i: Int) -> String {
        guard i < tabs.count else { return "" }
        let wv = tabs[i]
        if let t = wv.title, !t.isEmpty { return t }
        return wv.url?.host ?? "Nova aba"
    }

    func newTab(_ url: URL? = nil) {
        guard supportsTabs else { return }
        let wv = makeWebView()
        tabs.append(wv)
        selectedTab = tabs.count - 1
        bindCurrentTab()
        wv.load(URLRequest(url: url ?? URL(string: "https://www.google.com")!))
    }

    func selectTab(_ i: Int) {
        guard i >= 0, i < tabs.count, i != selectedTab else { return }
        selectedTab = i
        bindCurrentTab()
        title = tabTitle(i)
        addressText = webView.url?.absoluteString ?? ""
    }

    /// Fecha a aba. Retorna true quando era a última (a janela deve fechar).
    @discardableResult
    func closeTab(_ i: Int) -> Bool {
        guard i >= 0, i < tabs.count else { return false }
        if tabs.count == 1 { return true }
        let wv = tabs[i]
        tear(wv)
        tabs.remove(at: i)
        if selectedTab >= tabs.count { selectedTab = tabs.count - 1 } else if i < selectedTab { selectedTab -= 1 }
        bindCurrentTab()
        title = tabTitle(selectedTab)
        return false
    }

    func restoreTabs(_ urls: [URL], selected: Int) {
        guard supportsTabs, urls.count > 1 else { return }
        for url in urls.dropFirst() {
            let wv = makeWebView()
            tabs.append(wv)
            wv.load(URLRequest(url: url))
        }
        selectedTab = min(max(0, selected), tabs.count - 1)
        bindCurrentTab()
    }

    var displayAddress: String {
        if showingInternalPage { return app.name }
        if let url = webView.url {
            if url.isFileURL { return url.lastPathComponent }
            if let host = url.host { return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host }
        }
        return addressText
    }

    /// Endereço digitado → URL; texto solto → pesquisa no Google.
    func navigate(to input: String) {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        var url: URL?
        if text.hasPrefix("http://") || text.hasPrefix("https://") {
            url = URL(string: text)
        } else if text.contains(" ") || !text.contains(".") {
            var components = URLComponents(string: "https://www.google.com/search")!
            components.queryItems = [URLQueryItem(name: "q", value: text)]
            url = components.url
        } else {
            url = URL(string: "https://" + text)
        }
        if let url = url {
            addressText = url.absoluteString
            webView.load(URLRequest(url: url))
        }
    }

    func reloadPage() {
        if showingInternalPage, case .page(let pageID) = app.kind {
            webView.loadHTMLString(InternalPages.html(pageID), baseURL: webView.url ?? app.url)
        } else {
            webView.reload()
        }
    }

    /// Alterna entre a versão para computador e a versão para celular do site.
    func setDesktopMode(_ desktop: Bool) {
        guard desktop != desktopMode else { return }
        desktopMode = desktop
        for wv in tabs { wv.customUserAgent = desktop ? UserAgents.desktop : UserAgents.mobile }
        reloadPage()
    }

    func zoom(by delta: CGFloat) {
        webView.pageZoom = min(3, max(0.5, webView.pageZoom + delta))
    }

    func resetZoom() {
        webView.pageZoom = 1
    }

    private func tear(_ wv: WKWebView) {
        titleWatchers[ObjectIdentifier(wv)] = nil
        wv.stopLoading()
        wv.loadHTMLString("", baseURL: nil)
        wv.navigationDelegate = nil
        wv.uiDelegate = nil
        wv.configuration.userContentController.removeScriptMessageHandler(forName: "wf")
    }

    func teardown() {
        currentBag.removeAll()
        tabs.forEach { tear($0) }
    }

    /// Envia a resposta a uma chamada WF.call(...) da página interna.
    func reply(_ id: Int, ok: Bool, _ data: Any) {
        let json: String
        if let d = try? JSONSerialization.data(withJSONObject: data, options: [.fragmentsAllowed]),
           let s = String(data: d, encoding: .utf8) {
            json = s
        } else {
            json = "null"
        }
        webView.evaluateJavaScript("WF._reply(\(id),\(ok ? "true" : "false"),\(json));")
    }

    // MARK: Navegação

    // Versão do site (computador/celular) e downloads.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences,
                 decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        preferences.preferredContentMode = desktopMode ? .desktop : .mobile
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download, preferences)
        } else {
            decisionHandler(.allow, preferences)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.canShowMIMEType || !navigationResponse.isForMainFrame {
            decisionHandler(.allow)
        } else {
            decisionHandler(.download)
        }
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // Câmera e microfone do iPhone para videochamadas (Meet, Zoom, Teams...).
    static let callHosts = ["meet.google.com", "zoom.us", "teams.microsoft.com", "teams.live.com",
                            "web.whatsapp.com", "meet.jit.si", "whereby.com", "discord.com", "app.slack.com",
                            "web.skype.com", "messenger.com", "facebook.com", "instagram.com"]

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let host = origin.host.lowercased()
        let allowed = WindowModel.callHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        if allowed {
            decisionHandler(.grant)
        } else {
            decisionHandler(.deny)
            DesktopState.shared.showToast("\(host) pediu a câmera/microfone. Só sites de videochamada conhecidos têm acesso.")
        }
    }

    // Links que abririam nova janela abrem numa nova aba.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            if supportsTabs, let url = navigationAction.request.url {
                newTab(url)
            } else {
                webView.load(navigationAction.request)
            }
        }
        return nil
    }

    // MARK: Downloads → pasta Downloads

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        FileService.ensureFolders()
        let dest = FileService.uniqueURL(FileService.root.appendingPathComponent("Downloads")
            .appendingPathComponent(suggestedFilename))
        DesktopState.shared.showToast("Baixando \(dest.lastPathComponent)…")
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        DesktopState.shared.showToast("Download concluído — veja em Arquivos › Downloads")
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        DesktopState.shared.showToast("Falha no download")
    }
}
