import SwiftUI
import WebKit
import UIKit

@main
struct VozgramApp: App {
    var body: some Scene {
        WindowGroup { ChatWindow().ignoresSafeArea(.keyboard, edges: .bottom) }
    }
}

private struct ChatWindow: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ChatController { ChatController() }
    func updateUIViewController(_ controller: ChatController, context: Context) {}
}

private final class ChatController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private let home = URL(string: "https://vozgram.xyz/")!
    private let web = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
    private let retry = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: safe.topAnchor),
            web.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor)
        ])
        retry.setTitle("Повторить подключение", for: .normal)
        retry.addTarget(self, action: #selector(openHome), for: .touchUpInside)
        retry.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(retry)
        NSLayoutConstraint.activate([
            retry.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            retry.centerYAnchor.constraint(equalTo: safe.centerYAnchor)
        ])
        if let file = Bundle.main.url(forResource: "mobile-adaptive", withExtension: "css"),
           let css = try? String(contentsOf: file, encoding: .utf8),
           let data = try? JSONEncoder().encode(css),
           let literal = String(data: data, encoding: .utf8) {
            let script = """
            if(location.origin === 'https://vozgram.xyz') {
                const style = document.createElement('style');
                style.textContent = \(literal);
                document.head.append(style);
            }
            """
            web.configuration.userContentController.addUserScript(WKUserScript(
                source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        openHome()
    }

    @objc private func openHome() {
        retry.isHidden = true
        web.isHidden = false
        web.load(URLRequest(url: home))
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { decisionHandler(.cancel); return }
        if action.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
        let trusted = url.scheme == "https" && url.host == home.host && (url.port ?? 443) == 443
        if trusted, action.targetFrame != nil { decisionHandler(.allow); return }
        decisionHandler(.cancel)
        if trusted { webView.load(action.request) }
        else if action.navigationType == .linkActivated, ["http","https","mailto","tel"].contains(url.scheme ?? "") {
            UIApplication.shared.open(url)
        }
    }

    private func showRetry(_ error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        web.isHidden = true
        retry.isHidden = false
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { showRetry(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { showRetry(error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        web.isHidden = true
        retry.isHidden = false
    }
}
