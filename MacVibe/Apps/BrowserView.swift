import SwiftUI
import WebKit

final class BrowserModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    static let macUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    let webView: WKWebView
    @Published var addressText = ""
    @Published var progress = 0.0
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var banner: String?
    var editing = false

    private var observers: [NSKeyValueObservation] = []
    private var destinations: [ObjectIdentifier: URL] = [:]

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let prefs = WKWebpagePreferences()
        prefs.preferredContentMode = .desktop
        config.defaultWebpagePreferences = prefs
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.customUserAgent = Self.macUserAgent

        observers = [
            webView.observe(\.estimatedProgress) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.progress = wv.estimatedProgress }
            },
            webView.observe(\.canGoBack) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoForward = wv.canGoForward }
            },
            webView.observe(\.isLoading) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.isLoading = wv.isLoading }
            },
            webView.observe(\.url) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    guard let self, !self.editing, let u = wv.url?.absoluteString else { return }
                    self.addressText = u
                }
            }
        ]
        go("https://www.google.com")
    }

    func go(_ input: String) {
        let t = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let urlString: String
        if t.contains("://") {
            urlString = t
        } else if !t.contains(" "), t.contains(".") || t.hasPrefix("localhost") {
            urlString = "https://" + t
        } else {
            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "&+=#")
            urlString = "https://www.google.com/search?q=" + (t.addingPercentEncoding(withAllowedCharacters: allowed) ?? t)
        }
        if let u = URL(string: urlString) { webView.load(URLRequest(url: u)) }
    }

    private func show(_ text: String, clearAfter seconds: Double = 0) {
        DispatchQueue.main.async {
            self.banner = text
            if seconds > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { self.banner = nil }
            }
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        decisionHandler(navigationResponse.canShowMIMEType ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    // MARK: WKUIDelegate

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }

    // MARK: WKDownloadDelegate

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        try? FileManager.default.createDirectory(at: FileStore.downloads, withIntermediateDirectories: true)
        let dest = FileStore.uniqueURL(in: FileStore.downloads, name: suggestedFilename)
        destinations[ObjectIdentifier(download)] = dest
        show("Downloading \(dest.lastPathComponent)…")
        completionHandler(dest)
    }

    func downloadDidFinish(_ download: WKDownload) {
        let name = destinations.removeValue(forKey: ObjectIdentifier(download))?.lastPathComponent ?? "file"
        show("Saved to Files/Downloads: \(name)", clearAfter: 4)
        FileStore.notifyChanged()
    }

    func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
        destinations.removeValue(forKey: ObjectIdentifier(download))
        show("Download failed: \(error.localizedDescription)", clearAfter: 5)
    }
}

struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct BrowserView: View {
    let opener: Opener
    @StateObject private var model = BrowserModel()
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button { model.webView.goBack() } label: { Image(systemName: "chevron.left") }.disabled(!model.canGoBack)
                Button { model.webView.goForward() } label: { Image(systemName: "chevron.right") }.disabled(!model.canGoForward)
                Button {
                    if model.isLoading { model.webView.stopLoading() } else { model.webView.reload() }
                } label: { Image(systemName: model.isLoading ? "xmark" : "arrow.clockwise") }

                TextField("Search Google or enter address", text: $model.addressText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.webSearch)
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit { model.go(model.addressText); focused = false }
                    .onChange(of: focused) { _, now in model.editing = now }
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Color(.tertiarySystemFill), in: Capsule())

                Menu {
                    Button("Google") { model.go("https://www.google.com") }
                    Button("YouTube") { model.go("https://www.youtube.com") }
                    Button("GitHub") { model.go("https://github.com") }
                    Button("Wikipedia") { model.go("https://www.wikipedia.org") }
                } label: { Image(systemName: "star") }

                Button { opener(.finder, FileStore.downloads) } label: { Image(systemName: "arrow.down.circle") }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(.bar)

            ProgressView(value: model.progress)
                .progressViewStyle(.linear)
                .opacity(model.isLoading ? 1 : 0)

            ZStack(alignment: .bottom) {
                WebViewHost(webView: model.webView)
                if let b = model.banner {
                    Text(b)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .vibeGlass(in: Capsule())
                        .padding(.bottom, 12)
                }
            }
        }
    }
}
