import SwiftUI
import AppKit
import ToadCore

struct SettingsPage: View {
    @ObservedObject var model: AppModel
    @StateObject private var confirmReset = Var(false)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("General") {
                    row("Button actions", "Turn off to pause ToadDeck: every button behaves as normal and your setup is kept. "
                        + "Also in the menu bar.") {
                        toggle(model.config.remappingEnabled) { model.setEnabled($0) }
                    }
                    Divider()
                    row("Open at login", "Start ToadDeck when you sign in.") {
                        toggle(model.opensAtLogin) { model.opensAtLogin = $0 }
                    }
                    Divider()
                    row("Keep running when the window closes", "ToadDeck stays in the menu bar so your buttons keep working.") {
                        toggle(model.closesToMenuBar) { model.closesToMenuBar = $0 }
                    }
                }

                section("Double click") {
                    row("Double click speed", "How quickly the second press must follow. A button with a double-click action "
                        + "waits this long before doing its single-click action.") {
                        Text(String(format: "%.2f s", model.doubleClickInterval))
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    }
                    HStack(spacing: 10) {
                        Text("Faster").font(.caption).foregroundStyle(.secondary)
                        Slider(value: Binding(get: { model.doubleClickInterval }, set: { model.doubleClickInterval = ($0 * 20).rounded() / 20 }),
                               in: AppModel.doubleClickRange)
                        Text("Slower").font(.caption).foregroundStyle(.secondary)
                        Button("Use macOS setting") { model.useSystemDoubleClick() }.disabled(model.followsSystemDoubleClick)
                    }
                }

                section("Full mode") {
                    row("Full mode", "Adds keyboard shortcuts, workspaces and minimise/maximise, and replaces the button's normal click. "
                        + "It needs a permission that can give ToadDeck full control of your Mac.") {
                        toggle(model.fullMode) { model.setFullMode($0) }
                    }
                    if model.fullMode {
                        Divider()
                        row(model.blocksClicks ? "Permission allowed" : model.granted ? "Limited access" : "Permission needed",
                            "Managed in System Settings under Privacy & Security.") {
                            HStack {
                                Button("Show app") { model.showInFinder() }
                                Button("Restart") { model.relaunch() }
                                Button("Open Settings") { model.requestPermission() }
                            }
                        }
                    }
                }

                section("Connected mice") {
                    if model.mice.isEmpty {
                        row("No external mouse found", "Connect one by cable, receiver or Bluetooth.") { EmptyView() }
                    }
                    ForEach(model.mice) { mouse in
                        row(model.name(of: mouse), "Reports \(mouse.buttonCount) buttons · identifies as “\(mouse.name)”",
                            badge: mouse.connectionBadge) {
                            TextField("Name", text: Binding(get: { model.name(of: mouse) }, set: { model.rename(mouse, to: $0) }))
                                .textFieldStyle(.roundedBorder).frame(width: 180)
                        }
                    }
                }

                section("Your setup") {
                    row("Settings file", model.fileURL.path) {
                        HStack {
                            Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.fileURL]) }
                            Button("Reset…", role: .destructive) { confirmReset.value = true }
                        }
                    }
                }
            }
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .confirmationDialog("Reset every button and app override to the defaults?", isPresented: $confirmReset.value, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { model.reset() }
        } message: { Text("A copy of the current file is kept as config.backup.json.") }
    }

    private func section<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(title)
            VStack(alignment: .leading, spacing: 14) { content() }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
        }
    }

    private func row<T: View>(_ title: String, _ detail: String, badge: String? = nil, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    if let badge { ConnectionBadge(text: badge) }
                }
                Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            trailing()
        }
    }

    private func toggle(_ on: Bool, _ set: @escaping (Bool) -> Void) -> some View {
        Toggle("", isOn: Binding(get: { on }, set: set)).toggleStyle(.switch).labelsHidden()
    }
}
