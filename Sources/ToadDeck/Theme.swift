import SwiftUI
import AppKit

enum Theme {
    static let accent = Color(nsColor: .systemBlue)
    static let warn = Color(nsColor: .systemOrange)
}

extension View {
    func card() -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return background(Color(nsColor: .controlBackgroundColor))
            .clipShape(shape)                          // keeps scrolling content inside the rounded corners
            .overlay(shape.strokeBorder(Color.primary.opacity(0.08)))
    }
}

struct SectionLabel: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text.uppercased()).font(.system(size: 11, weight: .semibold)).tracking(0.8).foregroundStyle(.secondary)
    }
}

/// How a mouse is connected.
struct ConnectionBadge: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Theme.accent).lineLimit(1).fixedSize()
            .padding(.horizontal, 7).padding(.vertical, 2)
            .background(Capsule().fill(Theme.accent.opacity(0.13)))
    }
}

/// One choosable action.
struct Tile: View {
    let title: String
    let symbol: String
    let selected: Bool
    let action: () -> Void
    @StateObject private var hover = Var(false)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium)).frame(width: 18)
                Text(title).font(.system(size: 12, weight: .medium)).lineLimit(2).minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 36)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(shape.fill(selected ? Theme.accent : Color.primary.opacity(hover.value ? 0.10 : 0.045)))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hover.value = $0 }
        .animation(.easeOut(duration: 0.12), value: hover.value)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Transparent title bar with content under the traffic lights. Also implements "close to menu bar".
struct WindowChrome: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ChromeView() }
    func updateNSView(_ v: NSView, context: Context) {}
    final class ChromeView: NSView {
        private var observer: NSObjectProtocol?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let w = window else { return }
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.titlebarSeparatorStyle = .none
            w.isMovableByWindowBackground = true
            w.styleMask.formUnion([.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView])
            if let o = observer { NotificationCenter.default.removeObserver(o) }
            observer = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { _ in
                if AppSettings.closeToMenuBar {
                    DispatchQueue.main.async { NSApp.setActivationPolicy(.accessory) }
                } else {
                    NSApp.terminate(nil)
                }
            }
        }
        deinit { if let o = observer { NotificationCenter.default.removeObserver(o) } }
    }
}
