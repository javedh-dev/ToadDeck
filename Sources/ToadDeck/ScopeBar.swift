import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ToadCore

/// Chooses whose setup is being edited: all apps, or one app's overrides.
struct ScopeBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                pill("All apps", selected: model.editingApp == nil) { model.editingApp = nil } icon: {
                    Image(systemName: "globe").font(.system(size: 15, weight: .medium))
                }
                ForEach(model.config.appProfiles) { p in
                    let on = p.bundleID == model.editingApp
                    HStack(spacing: 0) {
                        pill(p.name, selected: on) { model.editingApp = p.bundleID } icon: {
                            Image(nsImage: icon(p.bundleID)).resizable().frame(width: 20, height: 20)
                        }
                        if on {
                            Button { model.removeEditingApp() } label: {
                                Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain).padding(.leading, 6).help("Remove the overrides for \(p.name)")
                        }
                    }
                }
                addMenu
            }
            .padding(2)
        }
    }

    private func pill<I: View>(_ title: String, selected: Bool, action: @escaping () -> Void, @ViewBuilder icon: () -> I) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon()
                Text(title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
            }
            .padding(.horizontal, 16).frame(height: 38)
            .foregroundStyle(selected ? Color.white : Color.primary)
            .background(Capsule().fill(selected ? Theme.accent : Color.primary.opacity(0.06)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var addMenu: some View {
        Menu {
            ForEach(runningApps, id: \.bundleIdentifier) { app in
                Button(app.localizedName ?? app.bundleIdentifier!) {
                    model.addApp(name: app.localizedName ?? app.bundleIdentifier!, bundleID: app.bundleIdentifier!)
                }
            }
            Divider()
            Button("Choose any app…") { chooseApp() }
        } label: {
            HStack(spacing: 6) { Image(systemName: "plus"); Text("Add app") }
                .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.accent)
                .padding(.horizontal, 16).frame(height: 38)
                .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
                .contentShape(Capsule())
        }
        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }

    private func chooseApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        model.addApp(name: url.deletingPathExtension().lastPathComponent, bundleID: id)
    }

    private var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private func icon(_ bundleID: String?) -> NSImage {
        if let id = bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
    }
}
