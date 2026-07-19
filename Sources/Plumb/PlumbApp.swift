import SwiftUI

@main
struct PlumbApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
        }
        .commands {
            PlumbCommands(state: state)
        }
    }
}

struct PlumbCommands: Commands {
    @ObservedObject var state: AppState

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Open HTML File…") {
                state.openFilePanel()
            }
            .keyboardShortcut("o")
        }

        CommandGroup(replacing: .undoRedo) {
            Button("Undo Style Edit") {
                state.undo()
            }
            .keyboardShortcut("z")
            .disabled(!state.canUndo)
        }

        CommandMenu("Element") {
            Button(state.picking ? "Stop Picking" : "Pick Element") {
                state.togglePick()
            }
            .keyboardShortcut("p")

            Button("Exit Pick Mode") {
                state.setPicking(false)
            }
            .keyboardShortcut(.escape, modifiers: [])
            .disabled(!state.picking)

            Divider()

            Button("Copy All CSS") {
                state.copyAllCSS()
            }
            .keyboardShortcut("c", modifiers: [.command, .shift])
            .disabled(!state.hasEdits)

            Button("Reset Element") {
                if let selector = state.selected?.selector {
                    state.resetElement(selector)
                }
            }
            .disabled(state.selected.map { state.rule(for: $0.selector) == nil } ?? true)

            Button("Reset All Edits") {
                state.resetAll()
            }
            .disabled(!state.hasEdits)

            Divider()

            Button(state.showInspector ? "Hide Inspector" : "Show Inspector") {
                state.showInspector.toggle()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])

            Button(state.showDrawer ? "Hide CSS Drawer" : "Show CSS Drawer") {
                state.showDrawer.toggle()
            }
            .keyboardShortcut("j")

            Divider()

            Button("Reload Page") {
                state.reload()
            }
            .keyboardShortcut("r")

            Button("Back") {
                state.goBack()
            }
            .keyboardShortcut("[")
            .disabled(!state.canGoBack)

            Button("Forward") {
                state.goForward()
            }
            .keyboardShortcut("]")
            .disabled(!state.canGoForward)
        }
    }
}
