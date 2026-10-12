import Foundation
import WebKit
import Combine

enum UserAgents {
    static let desktop = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"
    static let mobile = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"
}

/// Uma janela aberta na área de trabalho (um navegador dedicado a um app).
final class WindowModel: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let app: DeskApp
    let webView: WKWebView

    @Published var frame: CGRect
    @Published var isMaximized: Bool
    @Published var isMinimized = false
    @Published var title: String
    @Published var addressText = ""
    @Published var isEditingAddress = false
    @Published var addressReplaceOnType = false
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false

    var restoreFrame: CGRect
    /// Endereço atual, para salvar a sessão.
    var currentURLString: String {
        if let url = webView.url, url.scheme == "http" || url.scheme == "https" { return url.absoluteString }
        return addressText.hasPrefix("http") ? addressText : app.url.absoluteString
    }
    private var bag = Set<AnyCancellable>()

    init(app: DeskApp, frame: CGRect, maximized: Bool, url startURL: URL? = nil) {
        self.app = app
        self.frame = frame
        self.restoreFrame = frame
        self.isMaximized = maximized
        self.title = app.name

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default() // mantém logins entre janelas e aberturas
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let prefs = WKWebpagePreferences()
        prefs.preferredContentMode = app.orientation == .landscape ? .desktop : .mobile
        config.defaultWebpagePreferences = prefs

        let webView = WKWebView(frame: CGRect(origin: .zero, size: frame.size), configuration: config)
        webView.customUserAgent = app.orientation == .landscape ? UserAgents.desktop : UserAgents.mobile
        webView.allowsBackForwardNavigationGestures = false
        self.webView = webView

        super.init()

        webView.navigationDelegate = self
        webView.uiDelegate = self
        let first = startURL ?? app.url
        addressText = first.absoluteString
        observeWebView()
        webView.load(URLRequest(url: first))
    }

    private func observeWebView() {
        webView.publisher(for: \.title)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                guard let self = self else { return }
                if let value = value, !value.isEmpty { self.title = value }
            }
            .store(in: &bag)

        webView.publisher(for: \.url)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in
                guard let self = self, let url = url, !self.isEditingAddress else { return }
                self.addressText = url.absoluteString
            }
            .store(in: &bag)

        webView.publisher(for: \.canGoBack)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoBack = value }
            .store(in: &bag)

        webView.publisher(for: \.canGoForward)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.canGoForward = value }
            .store(in: &bag)

        webView.publisher(for: \.isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in self?.isLoading = value }
            .store(in: &bag)
    }

    var displayAddress: String {
        if let host = webView.url?.host {
            return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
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

    func teardown() {
        bag.removeAll()
        webView.stopLoading()
        webView.loadHTMLString("", baseURL: nil)
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
    }

    // Links que abririam nova aba (target=_blank) abrem na própria janela.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}
