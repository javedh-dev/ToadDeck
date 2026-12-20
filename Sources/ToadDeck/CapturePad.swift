import SwiftUI
import AppKit
import ToadCore

/// The space you click in: whichever mouse button you press there becomes the one being remapped.
struct CapturePad: View {
    @ObservedObject var model: AppModel
    @StateObject private var hover = Var(false)
    @StateObject private var refused = Var(false)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        VStack(spacing: 10) {
            Image(systemName: "computermouse.fill")
                .font(.system(size: 24))
                .foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(Theme.accent.gradient))
                .shadow(color: Theme.accent.opacity(0.35), radius: hover.value ? 18 : 8, y: 6)
            VStack(spacing: 6) {
                Text(model.selected.title).font(.system(size: 22, weight: .bold, design: .rounded))
                Text(model.effective(model.selected, model.gesture).title)
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.accent).lineLimit(1)
            }
            Text(refused.value ? "Left and right clicks can't have actions."
                               : "Click in this space with the mouse button you want to change.")
                .font(.callout).foregroundStyle(refused.value ? Theme.warn : .secondary)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 190)
        .background(shape.fill(Theme.accent.opacity(hover.value ? 0.10 : 0.05)))
        .overlay(shape.strokeBorder(Theme.accent.opacity(hover.value ? 0.9 : 0.4), style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])))
        .overlay(ClickCatcher(
            onHover: { hover.value = $0; model.capturing = $0; if !$0 { refused.value = false } },
            onPress: { number in
                if let b = MouseButton(number: number) { model.capture(b); refused.value = false }
                else { refused.value = true }
            }))
        .animation(.easeOut(duration: 0.15), value: hover.value)
    }
}

/// Reports presses of any mouse button. These are ordinary window events.
struct ClickCatcher: NSViewRepresentable {
    let onHover: (Bool) -> Void
    let onPress: (Int) -> Void

    func makeNSView(context: Context) -> Catcher { Catcher() }
    func updateNSView(_ v: Catcher, context: Context) { v.onHover = onHover; v.onPress = onPress }

    final class Catcher: NSView {
        var onHover: (Bool) -> Void = { _ in }
        var onPress: (Int) -> Void = { _ in }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
                                           owner: self))
        }

        // Never leave actions paused because the window went away under the pointer.
        override func viewWillMove(toWindow w: NSWindow?) {
            super.viewWillMove(toWindow: w)
            NotificationCenter.default.removeObserver(self)
            guard let w else { onHover(false); return }
            for name in [NSWindow.willCloseNotification, NSWindow.didMiniaturizeNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(gone), name: name, object: w)
            }
            NotificationCenter.default.addObserver(self, selector: #selector(gone), name: NSApplication.didHideNotification, object: nil)
        }
        @objc private func gone() { onHover(false) }

        override func mouseEntered(with e: NSEvent) { onHover(true) }
        override func mouseMoved(with e: NSEvent) { onHover(true) }
        override func mouseExited(with e: NSEvent) { onHover(false) }
        override func mouseDown(with e: NSEvent) { onPress(e.buttonNumber) }
        override func rightMouseDown(with e: NSEvent) { onPress(e.buttonNumber) }
        override func otherMouseDown(with e: NSEvent) { onPress(e.buttonNumber) }
    }
}
