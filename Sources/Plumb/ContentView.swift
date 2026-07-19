import SwiftUI

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            navigationBar
            Divider()
            HSplitView {
                VStack(spacing: 0) {
                    ZStack(alignment: .top) {
                        WebView(state: state)
                        if let banner = state.banner {
                            BannerView(text: banner)
                        }
                    }
                    if state.showDrawer {
                        Divider()
                        DrawerView()
                            .frame(minHeight: 140, idealHeight: 210, maxHeight: 320)
                    }
                }
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)

                if state.showInspector {
                    InspectorView()
                        .frame(minWidth: 270, idealWidth: 310, maxWidth: 420)
                }
            }
        }
        .frame(minWidth: 920, minHeight: 620)
        .navigationTitle(state.pageTitle.isEmpty ? "Plumb" : state.pageTitle)
    }

    private var navigationBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 2) {
                Button {
                    state.goBack()
                } label: {
                    Image(systemName: "chevron.left")
                }
                .disabled(!state.canGoBack)
                .help("Back (⌘[)")

                Button {
                    state.goForward()
                } label: {
                    Image(systemName: "chevron.right")
                }
                .disabled(!state.canGoForward)
                .help("Forward (⌘])")
            }
            .buttonStyle(.borderless)

            TextField("Enter a URL, or drop an .html file anywhere", text: $state.urlString)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .onSubmit { state.loadURLString() }

            Button {
                state.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("Reload (⌘R)")

            Divider().frame(height: 16)

            Toggle(isOn: Binding(
                get: { state.picking },
                set: { state.setPicking($0) }
            )) {
                Label("Pick", systemImage: "scope")
            }
            .toggleStyle(.button)
            .help("Pick an element (⌘P) — Esc to cancel")

            Button {
                state.showDrawer.toggle()
            } label: {
                Label {
                    Text("CSS")
                } icon: {
                    Image(systemName: "curlybraces")
                }
                .overlay(alignment: .topTrailing) {
                    if state.hasEdits {
                        Text("\(state.rules.count)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.accentColor))
                            .offset(x: 12, y: -8)
                    }
                }
            }
            .buttonStyle(.borderless)
            .help("Toggle the CSS drawer (⌘J)")

            Button {
                withAnimation { state.showInspector.toggle() }
            } label: {
                Image(systemName: "sidebar.right")
            }
            .buttonStyle(.borderless)
            .help("Toggle the inspector (⌥⌘I)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.bar)
    }
}

struct BannerView: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(.secondary)
            Text(text)
                .font(.callout)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.quaternary))
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
        .padding(.top, 12)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}
