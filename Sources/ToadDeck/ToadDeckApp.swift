import SwiftUI
import ToadCore

@main
struct ToadDeckApp: App {
    @ObservedObject private var model = AppModel.shared

    init() {
        if let i = CommandLine.arguments.firstIndex(of: "--make-iconset"), i + 1 < CommandLine.arguments.count {
            _ = NSApplication.shared; AppIcon.writeIconset(to: CommandLine.arguments[i + 1]); exit(0)
        }
        if let i = CommandLine.arguments.firstIndex(of: "--snapshot-ui"), i + 1 < CommandLine.arguments.count {
            MainActor.assumeIsolated { snapshotUI(to: CommandLine.arguments[i + 1]) }; exit(0)
        }
        // Start at launch even if the window is never opened (e.g. launched at login).
        DispatchQueue.main.async { AppModel.shared.start() }
    }

    var body: some Scene {
        Window("ToadDeck", id: "main") {
            MainView(model: model)
        }
        .windowStyle(.hiddenTitleBar)                  // one surface: no separate strip above the content
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1160, height: 800)

        MenuBarExtra("ToadDeck", systemImage: "computermouse") {
            MenuBarContent(model: model)
        }
    }
}

struct MenuBarContent: View {
    @ObservedObject var model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button(model.config.remappingEnabled ? "Pause button actions" : "Resume button actions") { model.setEnabled(!model.config.remappingEnabled) }
        Button("Open ToadDeck") { NSApp.setActivationPolicy(.regular); openWindow(id: "main"); NSApp.activate(ignoringOtherApps: true) }
        Divider()
        Button("Quit") { NSApp.terminate(nil) }
    }
}
