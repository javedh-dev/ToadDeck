import SwiftUI
import AppKit
import ToadCore

/// Click, then press a key combination. Esc cancels.
struct ShortcutRecorder: View {
    let shortcut: KeyShortcut?
    let onRecord: (KeyShortcut) -> Void
    @StateObject private var rec = Var(false)
    @StateObject private var mon = Var<Any?>(nil)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let active = rec.value || shortcut != nil
        Button { rec.value ? stop() : start() } label: {
            HStack(spacing: 12) {
                Image(systemName: "keyboard").font(.system(size: 18))
                Text(rec.value ? "Press a key combination…" : shortcut?.display ?? "Record a keyboard shortcut")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                Spacer()
                Text(rec.value ? "Esc to cancel" : shortcut == nil ? "" : "Click to change").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 54)
            .background(shape.fill(active ? Theme.accent.opacity(0.14) : Color.primary.opacity(0.045)))
            .overlay(shape.strokeBorder(active ? Theme.accent : .clear, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onDisappear { stop() }
    }

    private func start() {
        rec.value = true
        mon.value = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
            if e.keyCode != 53 {          // Esc only cancels
                let all: [(NSEvent.ModifierFlags, KeyShortcut.Modifier)] =
                    [(.command, .command), (.option, .option), (.control, .control), (.shift, .shift)]
                onRecord(KeyShortcut(keyCode: e.keyCode, modifiers: all.filter { e.modifierFlags.contains($0.0) }.map(\.1)))
            }
            stop()
            return nil
        }
    }

    private func stop() {
        rec.value = false
        if let m = mon.value { NSEvent.removeMonitor(m); mon.value = nil }
    }
}
