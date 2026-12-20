import SwiftUI
import AppKit

/// `ToadDeck --snapshot-ui <dir>`: renders the window offscreen to PNG, light and dark. Reads settings, never writes them.
@MainActor
func snapshotUI(to dir: String) {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    let model = AppModel.shared
    model.load()
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    for (name, appearance, settings) in [("empty", NSAppearance.Name.aqua, false), ("light", .aqua, false), ("dark", .darkAqua, false), ("settings", .aqua, true)] {
        model.showingSettings = settings
        if name == "light" { model.capture(.back) }        // unlock, as a press would
        let host = NSHostingView(rootView: MainView(model: model))
        let size = NSSize(width: 1160, height: 800)
        let win = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .fullSizeContentView], backing: .buffered, defer: false)
        win.appearance = NSAppearance(named: appearance)
        win.titlebarAppearsTransparent = true
        win.contentView = host
        win.setContentSize(size)
        win.orderFrontRegardless()
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        host.layoutSubtreeIfNeeded()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { continue }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/ui-\(name).png"))
        win.orderOut(nil)
    }
}
