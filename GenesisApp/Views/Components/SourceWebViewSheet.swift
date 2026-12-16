import GenesisCore
import SwiftUI
@preconcurrency import WebKit

@MainActor
public struct WebVerificationRequest: Identifiable {
    public let id = UUID()
    public let url: URL
    public let sourceName: String
    public let isVerificationPrompt: Bool
    public let onComplete: (@MainActor () -> Void)?

    public init(
        url: URL,
        sourceName: String,
        isVerificationPrompt: Bool = false,
        onComplete: (@MainActor () -> Void)? = nil
    ) {
        self.url = url
        self.sourceName = sourceName
        self.isVerificationPrompt = isVerificationPrompt
        self.onComplete = onComplete
    }
}

public enum WebSessionCookieBridge {
    @MainActor
    public static func syncCookiesToSharedStorage(from webView: WKWebView) async {
        if let ua = try? await webView.evaluateJavaScript("navigator.userAgent") as? String,
           !ua.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            SourceWebSession.shared.userAgent = ua
        }
        HTTPCookieStorage.shared.cookieAcceptPolicy = .always
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
        for cookie in cookies {
            HTTPCookieStorage.shared.setCookie(cookie)
        }
    }
}

@Observable
@MainActor
private final class SourceWebViewModel {
    let webView: WKWebView
    var currentURL: URL
    var pageTitle: String
    var isLoading: Bool = true
    var canGoBack: Bool = false
    var canGoForward: Bool = false
    var hasLoadedInitialURL: Bool = false

    init(initialURL: URL, initialTitle: String) {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.allowsBackForwardNavigationGestures = true
        self.webView = view
        self.currentURL = initialURL
        self.pageTitle = initialTitle
    }

    func syncNavigationState() {
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        if let url = webView.url {
            currentURL = url
        }
        if let title = webView.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            pageTitle = title
        }
    }
}

@MainActor
private struct GenesisWKWebView: UIViewRepresentable {
    let model: SourceWebViewModel
    let initialURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let wv = model.webView
        wv.navigationDelegate = context.coordinator
        if !model.hasLoadedInitialURL {
            model.hasLoadedInitialURL = true
            wv.load(URLRequest(url: initialURL))
        }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if uiView.navigationDelegate !== context.coordinator {
            uiView.navigationDelegate = context.coordinator
        }
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        private let model: SourceWebViewModel

        init(model: SourceWebViewModel) {
            self.model = model
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            model.isLoading = true
            model.syncNavigationState()
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            model.syncNavigationState()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.isLoading = false
            model.syncNavigationState()
            Task { @MainActor in
                await WebSessionCookieBridge.syncCookiesToSharedStorage(from: webView)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
            model.syncNavigationState()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
            model.syncNavigationState()
        }
    }
}

public struct SourceWebViewSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let request: WebVerificationRequest

    @State private var model: SourceWebViewModel

    public init(request: WebVerificationRequest) {
        self.request = request
        self._model = State(
            initialValue: SourceWebViewModel(
                initialURL: request.url,
                initialTitle: request.sourceName
            )
        )
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if request.isVerificationPrompt {
                    HStack(spacing: 8) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                        Text("Complete verification on \(request.sourceName), then tap Done to reload.")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.orange.opacity(0.14))
                }

                if model.isLoading {
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(.accentColor)
                }

                GenesisWKWebView(model: model, initialURL: request.url)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Divider()

                HStack(spacing: 18) {
                    Button {
                        model.webView.goBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: 32, height: 32)
                    }
                    .disabled(!model.canGoBack)

                    Button {
                        model.webView.goForward()
                    } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: 32, height: 32)
                    }
                    .disabled(!model.canGoForward)

                    Spacer()

                    Text(model.currentURL.host ?? model.currentURL.absoluteString)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer()

                    Button {
                        model.webView.reload()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .frame(width: 32, height: 32)
                    }

                    Button {
                        UIApplication.shared.open(model.currentURL)
                    } label: {
                        Image(systemName: "safari")
                            .frame(width: 32, height: 32)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(.bar)
            }
            .navigationTitle(request.sourceName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Task { @MainActor in
                            await WebSessionCookieBridge.syncCookiesToSharedStorage(from: model.webView)
                            dismiss()
                            request.onComplete?()
                        }
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("webview-done-btn")
                }
            }
        }
    }
}
