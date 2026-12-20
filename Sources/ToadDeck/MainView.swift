import SwiftUI
import AppKit
import ToadCore

struct MainView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            if model.showingSettings {
                SettingsPage(model: model)
            } else {
                VStack(alignment: .leading, spacing: 24) {
                    ScopeBar(model: model)
                    if !model.config.remappingEnabled { pausedBanner }
                    if model.fullMode && !model.blocksClicks && model.hasMouse { permissionBanner }
                    if !model.message.isEmpty {
                        Label(model.message, systemImage: "exclamationmark.triangle.fill").font(.callout).foregroundStyle(Theme.warn)
                    }
                    HStack(alignment: .top, spacing: 24) {
                        VStack(spacing: 16) {
                            CapturePad(model: model)
                            buttonList
                            Text(model.blocksClicks ? "An action replaces the button's normal click."
                                                    : "A button's normal click still happens too.")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        .frame(width: 340)
                        ActionLibrary(model: model)
                    }
                }
                .disabled(!model.hasMouse)
                .opacity(model.hasMouse ? 1 : 0.25)
                .blur(radius: model.hasMouse ? 0 : 3)
                .overlay { if !model.hasMouse { noMouse } }
            }
        }
        .padding(.horizontal, 32).padding(.top, 36).padding(.bottom, 32)
        .frame(minWidth: 980, minHeight: 700)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(.container, edges: .top)          // content runs under the transparent title bar
        .background(WindowChrome())
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 16) {
            Image(nsImage: AppIcon.image(size: 128)).resizable().frame(width: 48, height: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.showingSettings ? "Settings" : "ToadDeck").font(.system(size: 26, weight: .bold, design: .rounded))
                Text(model.fullMode ? "Full mode · shortcuts, workspaces and window control"
                                    : "Extra jobs for your mouse buttons · no permissions needed").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            if model.showingSettings {
                Button { model.showingSettings = false } label: { Label("Back", systemImage: "chevron.left") }
                    .controlSize(.large).keyboardShortcut(.cancelAction)
            } else {
                Button { model.showingSettings = true } label: { Label("Settings", systemImage: "gearshape") }
                    .controlSize(.large).keyboardShortcut(",")
            }
        }
    }

    // MARK: States

    private var noMouse: some View {
        VStack(spacing: 14) {
            Image(systemName: "computermouse").font(.system(size: 40)).foregroundStyle(Theme.accent)
            Text("Connect a mouse to set it up").font(.system(size: 22, weight: .bold, design: .rounded))
            Text("ToadDeck needs a mouse with a wheel click or side buttons. It will appear here on its own.\n"
                 + "Already connected? Point here and press one of those buttons.")
                .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: 480)
        .card()
        .overlay(ClickCatcher(onHover: { model.capturing = $0 },
                              onPress: { if let b = MouseButton(number: $0) { model.capture(b) } }))
    }

    private var pausedBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "pause.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.warn)
            VStack(alignment: .leading, spacing: 2) {
                Text("Paused").font(.headline)
                Text("Your buttons behave as normal. Your setup is kept.").font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Resume") { model.setEnabled(true) }.buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.warn.opacity(0.12)))
    }

    // MARK: Permission (full mode only)

    private var permissionBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.raised.fill").font(.system(size: 22)).foregroundStyle(Theme.warn)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.granted ? "Limited access" : "Full mode needs your permission").font(.headline)
                Text(model.granted
                     ? "Some actions may only work in the apps you chose, and the normal click still happens."
                     : "Add ToadDeck in Privacy & Security under \(permissionName). Override gives it full control of your Mac.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Show app") { model.showInFinder() }
            Button("Restart") { model.relaunch() }
            Button("Open Settings") { model.requestPermission() }.buttonStyle(.borderedProminent)
        }
        .controlSize(.large)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.warn.opacity(0.12)))
    }

    private var permissionName: String {
        if #available(macOS 27.3, *) { return "System & App Protection Override" }
        return "Accessibility"
    }

    // MARK: Buttons

    private func summary(_ b: MouseButton) -> String {
        let click = label(model.effective(b, .click))
        let double = model.effective(b, .double)
        return double == .passthrough ? click : "\(click)  ·  Double: \(label(double))"
    }

    private var buttonList: some View {
        VStack(alignment: .leading, spacing: 0) {
            mousePicker.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
            ScrollView {
                VStack(spacing: 2) {
                    if model.buttons.isEmpty {
                        Text("This mouse reports no extra buttons. Press one in the space above if it has any.")
                            .font(.callout).foregroundStyle(.secondary).padding(12)
                    }
                    ForEach(model.buttons, id: \.self) { row($0) }
                }
                .padding(8)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card()
    }

    @ViewBuilder private var mousePicker: some View {
        if let mouse = model.mouse {
            HStack(spacing: 10) {
                Image(systemName: "computermouse").font(.system(size: 18)).foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(model.name(of: mouse)).font(.system(size: 13.5, weight: .bold)).lineLimit(1)
                        ConnectionBadge(text: mouse.connectionBadge)
                    }
                    Text("\(mouse.buttonCount) buttons").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if model.mice.count > 1 {
                    Menu("Change") {
                        ForEach(model.mice) { m in Button("\(model.name(of: m)) (\(m.connection))") { model.mouseID = m.id } }
                    }
                    .fixedSize()
                }
            }
        } else {
            Label("No external mouse found", systemImage: "computermouse").font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func row(_ b: MouseButton) -> some View {
        if b == model.selected {
            VStack(alignment: .leading, spacing: 4) {
                Text(b.title).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 10).padding(.top, 4)
                gestureLine(b, .click, "Click")
                gestureLine(b, .double, "Double click")
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
        } else {
            Button { model.selected = b; model.gesture = .click } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(b.title).font(.system(size: 13, weight: .semibold))
                    Text(summary(b)).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func gestureLine(_ b: MouseButton, _ gesture: ToadCore.Gesture, _ name: String) -> some View {
        let on = model.gesture == gesture
        let action = model.effective(b, gesture)
        return Button { model.gesture = gesture } label: {
            HStack(spacing: 8) {
                Text(name).font(.system(size: 12)).foregroundStyle(on ? Color.white.opacity(0.85) : .secondary)
                Spacer(minLength: 8)
                Text(label(action)).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .foregroundStyle(on ? Color.white : Color.primary)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(on ? Theme.accent : Color.primary.opacity(0.04)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func label(_ action: Action) -> String {
        action.needsFullAccess && !model.fullMode ? "\(action.title) (needs full mode)" : action.title
    }
}
