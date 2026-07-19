import SwiftUI
import WebKit

/// WKWebView subclass that accepts dropped .html files.
@MainActor
final class PlumbWebView: WKWebView {
    var onFileDrop: ((URL) -> Void)?

    private func htmlFileURL(from info: NSDraggingInfo) -> URL? {
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]
        return urls?.first { ["html", "htm", "xhtml"].contains($0.pathExtension.lowercased()) }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if htmlFileURL(from: sender) != nil { return .copy }
        return super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        if htmlFileURL(from: sender) != nil { return .copy }
        return super.draggingUpdated(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let url = htmlFileURL(from: sender) {
            onFileDrop?(url)
            return true
        }
        return super.performDragOperation(sender)
    }
}

struct WebView: NSViewRepresentable {
    @ObservedObject var state: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeNSView(context: Context) -> PlumbWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.add(context.coordinator, name: "plumb")
        config.userContentController.addUserScript(WKUserScript(
            source: plumbPickScript,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))

        let web = PlumbWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.uiDelegate = context.coordinator
        web.allowsBackForwardNavigationGestures = true
        web.allowsMagnification = true
        web.onFileDrop = { [weak state] url in
            state?.loadFile(url)
        }
        state.webView = web
        web.loadHTMLString(welcomeHTML, baseURL: nil)
        return web
    }

    func updateNSView(_ nsView: PlumbWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let state: AppState

        init(state: AppState) {
            self.state = state
        }

        // MARK: WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            state.handleScriptMessage(message.body)
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            state.pageWillChange()
            state.syncNavigationState()
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            state.syncNavigationState()
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            reportIfInteresting(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            reportIfInteresting(error)
        }

        private func reportIfInteresting(_ error: Error) {
            let ns = error as NSError
            guard ns.code != NSURLErrorCancelled else { return }
            state.showBanner("Couldn't load page: \(ns.localizedDescription)")
        }

        // MARK: WKUIDelegate — open target=_blank links in the same view

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction,
                     windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }
    }
}
