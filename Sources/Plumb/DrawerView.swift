import SwiftUI

/// Bottom drawer: the payoff. Every edit accumulates here as clean CSS,
/// merged per selector, ready to paste back into a codebase.
struct DrawerView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Label("CSS Changes", systemImage: "curlybraces")
                    .font(.headline)
                if state.hasEdits {
                    Text("\(state.rules.count) rule\(state.rules.count == 1 ? "" : "s") · \(state.editCount) propert\(state.editCount == 1 ? "y" : "ies")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Copy All") {
                    state.copyAllCSS()
                }
                .disabled(!state.hasEdits)
                .help("Copy every rule (⇧⌘C)")
                Button("Reset All", role: .destructive) {
                    state.resetAll()
                }
                .disabled(!state.hasEdits)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            if state.rules.isEmpty {
                VStack(spacing: 6) {
                    Text("No edits yet")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text("Pick an element and change something — the CSS diff collects here.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(state.rules) { rule in
                            RuleCard(rule: rule)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .background(Color(nsColor: .underPageBackgroundColor))
    }
}

struct RuleCard: View {
    @EnvironmentObject var state: AppState
    let rule: CSSRule

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(rule.cssText(important: false))
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            VStack(spacing: 6) {
                Button {
                    state.copyRule(rule)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help("Copy this rule")
                Button {
                    state.resetElement(rule.selector)
                } label: {
                    Image(systemName: "trash")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .help("Discard this rule (reverts the element)")
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(nsColor: .textBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary))
        )
    }
}
