import SwiftUI
import WebKit
import AppKit
import UniformTypeIdentifiers

@MainActor
final class AppState: ObservableObject {

    // MARK: Navigation / page

    @Published var urlString: String = ""
    @Published var pageTitle: String = ""
    @Published var canGoBack = false
    @Published var canGoForward = false

    // MARK: Selection / picking

    @Published var selected: ElementPayload?
    @Published var picking = false

    // MARK: Edits

    @Published private(set) var rules: [CSSRule] = []
    @Published private(set) var undoStack: [EditOp] = []

    // MARK: UI

    @Published var showInspector = true
    @Published var showDrawer = false
    @Published var banner: String?

    weak var webView: WKWebView?
    private var bannerTask: Task<Void, Never>?

    var hasEdits: Bool { !rules.isEmpty }
    var canUndo: Bool { !undoStack.isEmpty }
    var editCount: Int { rules.reduce(0) { $0 + $1.properties.count } }

    // MARK: - Navigation

    func loadURLString() {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if trimmed.hasPrefix("/") || trimmed.hasPrefix("~") {
            loadFile(URL(fileURLWithPath: NSString(string: trimmed).expandingTildeInPath))
            return
        }
        var s = trimmed
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s) else {
            showBanner("Not a loadable URL: \(trimmed)")
            return
        }
        webView?.load(URLRequest(url: url))
    }

    func loadFile(_ url: URL) {
        urlString = url.path
        webView?.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    func openFilePanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.html]
        panel.allowsMultipleSelection = false
        panel.message = "Choose an HTML file to open in Plumb"
        if panel.runModal() == .OK, let url = panel.url {
            loadFile(url)
        }
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }

    /// Called on every committed main-frame navigation: edits are per-load.
    func pageWillChange() {
        let hadEdits = hasEdits
        rules.removeAll()
        undoStack.removeAll()
        selected = nil
        picking = false
        if hadEdits {
            showBanner("Page navigated — style edits cleared (they live per page load)")
        }
    }

    func syncNavigationState() {
        guard let web = webView else { return }
        canGoBack = web.canGoBack
        canGoForward = web.canGoForward
        pageTitle = web.title ?? ""
        if let url = web.url, url.absoluteString != "about:blank" {
            urlString = url.isFileURL ? url.path : url.absoluteString
        } else {
            urlString = ""
        }
    }

    // MARK: - Pick mode

    func togglePick() { setPicking(!picking) }

    func setPicking(_ on: Bool) {
        picking = on
        eval("window.__plumb && window.__plumb.setPicking(\(on ? "true" : "false"))")
    }

    func selectAncestor(_ selector: String) {
        eval("window.__plumb && window.__plumb.selectBySelector(\(Self.jsLiteral(selector)))")
    }

    // MARK: - Edit store

    func value(for selector: String, _ prop: String) -> String? {
        rules.first(where: { $0.selector == selector })?
            .properties.first(where: { $0.name == prop })?.value
    }

    func rule(for selector: String) -> CSSRule? {
        rules.first(where: { $0.selector == selector })
    }

    func setProperty(_ prop: String, to value: String, for selector: String) {
        setProperties([(prop, value)], coalesceKey: "\(selector)|\(prop)", for: selector)
    }

    /// Set several properties as one undoable operation (used by the linked
    /// margin/padding editor). Consecutive ops with the same coalesce key merge,
    /// so a color-well drag or a typed value is a single undo step.
    func setProperties(_ pairs: [(String, String)], coalesceKey: String?, for selector: String) {
        var changes: [EditChange] = []
        for (prop, value) in pairs {
            let old = self.value(for: selector, prop)
            if old == value { continue }
            applyChange(selector: selector, prop: prop, value: value)
            changes.append(EditChange(selector: selector, property: prop, old: old, new: value))
        }
        guard !changes.isEmpty else { return }
        if let key = coalesceKey, var last = undoStack.last, last.key == key {
            for ch in changes {
                if let i = last.changes.firstIndex(where: {
                    $0.selector == ch.selector && $0.property == ch.property
                }) {
                    last.changes[i].new = ch.new   // keep the original `old`
                } else {
                    last.changes.append(ch)
                }
            }
            undoStack[undoStack.count - 1] = last
        } else {
            undoStack.append(EditOp(key: coalesceKey, changes: changes))
        }
        pushSheet()
    }

    func removeProperty(_ prop: String, from selector: String) {
        guard let old = value(for: selector, prop) else { return }
        applyChange(selector: selector, prop: prop, value: nil)
        undoStack.append(EditOp(key: nil, changes: [
            EditChange(selector: selector, property: prop, old: old, new: nil),
        ]))
        pushSheet()
    }

    private func applyChange(selector: String, prop: String, value: String?) {
        if let idx = rules.firstIndex(where: { $0.selector == selector }) {
            if let value {
                if let p = rules[idx].properties.firstIndex(where: { $0.name == prop }) {
                    rules[idx].properties[p].value = value
                } else {
                    rules[idx].properties.append(CSSProperty(name: prop, value: value))
                }
            } else {
                rules[idx].properties.removeAll { $0.name == prop }
                if rules[idx].properties.isEmpty { rules.remove(at: idx) }
            }
        } else if let value {
            rules.append(CSSRule(selector: selector,
                                 properties: [CSSProperty(name: prop, value: value)]))
        }
    }

    func undo() {
        guard let op = undoStack.popLast() else { return }
        for ch in op.changes.reversed() {
            applyChange(selector: ch.selector, prop: ch.property, value: ch.old)
        }
        pushSheet()
    }

    func resetElement(_ selector: String) {
        guard let rule = rules.first(where: { $0.selector == selector }) else { return }
        let changes = rule.properties.map {
            EditChange(selector: selector, property: $0.name, old: $0.value, new: nil)
        }
        rules.removeAll { $0.selector == selector }
        undoStack.append(EditOp(key: nil, changes: changes))
        pushSheet()
    }

    func resetAll() {
        guard hasEdits else { return }
        var changes: [EditChange] = []
        for rule in rules {
            for p in rule.properties {
                changes.append(EditChange(selector: rule.selector, property: p.name,
                                          old: p.value, new: nil))
            }
        }
        rules.removeAll()
        undoStack.append(EditOp(key: nil, changes: changes))
        pushSheet()
    }

    // MARK: - CSS output

    func cssText(important: Bool = false) -> String {
        rules.map { $0.cssText(important: important) }.joined(separator: "\n\n")
    }

    func copyAllCSS() {
        guard hasEdits else { return }
        copyToClipboard(cssText())
        showBanner("Copied \(rules.count) rule\(rules.count == 1 ? "" : "s") to the clipboard")
    }

    func copyRule(_ rule: CSSRule) {
        copyToClipboard(rule.cssText(important: false))
        showBanner("Copied rule for \(rule.selector)")
    }

    func copyToClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    private func pushSheet() {
        eval("window.__plumb && window.__plumb.applyCSS(\(Self.jsLiteral(cssText(important: true))))")
    }

    // MARK: - Bridge

    func handleScriptMessage(_ body: Any) {
        guard let str = body as? String,
              let data = str.data(using: .utf8),
              let msg = try? JSONDecoder().decode(PlumbMessage.self, from: data)
        else { return }
        switch msg.type {
        case "selected":
            if let payload = msg.payload {
                selected = payload
                if !showInspector { showInspector = true }
            }
        case "pickState":
            if let on = msg.picking { picking = on }
        default:
            break
        }
    }

    private func eval(_ js: String) {
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    nonisolated static func jsLiteral(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{2028}": out += "\\u2028"
            case "\u{2029}": out += "\\u2029"
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }

    // MARK: - Banner

    func showBanner(_ text: String) {
        bannerTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { banner = text }
        bannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { self?.banner = nil }
        }
    }
}
