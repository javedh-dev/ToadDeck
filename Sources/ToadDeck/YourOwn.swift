import SwiftUI
import AppKit
import ToadCore

/// Installed apps and the user's macOS Shortcuts. Listing either needs no permission.
@MainActor
final class Catalog: ObservableObject {
    static let shared = Catalog()
    struct App: Identifiable { let id: String; let name: String; let icon: NSImage }
    @Published private(set) var apps: [App] = []          // id = path
    @Published private(set) var shortcuts: [String] = []
    private var loading = false

    func refresh() {
        guard !loading else { return }
        loading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let paths = Self.appPaths()
            let names = Self.shortcutNames()
            DispatchQueue.main.async {
                self.apps = paths.map { path in
                    App(id: path, name: URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent,
                        icon: NSWorkspace.shared.icon(forFile: path))
                }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                self.shortcuts = names
                self.loading = false
            }
        }
    }

    /// Apps in the usual folders and one level below them.
    private nonisolated static func appPaths() -> [String] {
        let files = FileManager.default
        func list(_ folder: String, deeper: Bool) -> [String] {
            ((try? files.contentsOfDirectory(atPath: folder)) ?? []).flatMap { name -> [String] in
                let path = "\(folder)/\(name)"
                if name.hasSuffix(".app") { return [path] }
                return deeper && !name.hasPrefix(".") ? list(path, deeper: false) : []
            }
        }
        return ["/Applications", "/System/Applications", NSHomeDirectory() + "/Applications"].flatMap { list($0, deeper: true) }
    }

    private nonisolated static func shortcutNames() -> [String] {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
        process.arguments = ["list"]
        process.standardOutput = pipe; process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return [] }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10) { if process.isRunning { process.terminate() } }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}

enum ShortcutLink {
    private static let prefix = "shortcuts://run-shortcut?name="
    static func url(for name: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return prefix + (name.addingPercentEncoding(withAllowedCharacters: allowed) ?? name)
    }
    static func name(from target: String) -> String? {
        target.hasPrefix(prefix) ? String(target.dropFirst(prefix.count)).removingPercentEncoding : nil
    }
}

enum LibraryTab: String, CaseIterable {
    case actions = "Actions", apps = "Apps", shortcuts = "Shortcuts", keys = "Keys", link = "Links"

    /// The tab that shows what a button is currently set to.
    static func showing(_ action: Action?) -> LibraryTab {
        switch action {
        case .shortcut: return .keys
        case .open(let t): return ShortcutLink.name(from: t) != nil ? .shortcuts : t.hasSuffix(".app") ? .apps : .link
        default: return .actions
        }
    }
}

/// Your own action: an app, a macOS Shortcut, a key combination (full mode) or a link or file.
struct YourOwn: View {
    @ObservedObject var model: AppModel
    let tab: LibraryTab
    @ObservedObject private var catalog = Catalog.shared
    @StateObject private var filter = Var("")
    @StateObject private var link = Var("")

    private var current: Action? { model.binding(model.selected, model.gesture) }
    private var target: String? { if case .open(let t)? = current { return t }; return nil }
    private var keys: KeyShortcut? { if case .shortcut(let s)? = current { return s }; return nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let target {
                HStack {
                    Text(current?.title ?? "").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent).lineLimit(1)
                    Spacer()
                    Button("Try it") { model.tryOut(.open(target)) }
                }
            }
            switch tab {
            case .apps: appGrid
            case .shortcuts: shortcutList
            case .keys: keyRecorder
            case .link: linkEditor
            case .actions: EmptyView()
            }
        }
        .onAppear { catalog.refresh() }
    }

    private var appGrid: some View {
        VStack(spacing: 8) {
            TextField("Find an app", text: $filter.value).textFieldStyle(.roundedBorder)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 6)], spacing: 6) {
                ForEach(catalog.apps.filter { filter.value.isEmpty || $0.name.localizedCaseInsensitiveContains(filter.value) }) { app in
                    let on = target == app.id
                    Button { model.assign(.open(app.id)) } label: {
                        VStack(spacing: 4) {
                            Image(nsImage: app.icon).resizable().frame(width: 34, height: 34)
                            Text(app.name).font(.system(size: 11)).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8).padding(.horizontal, 4)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Theme.accent.opacity(0.22) : .clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(app.name)
                }
            }
        }
    }

    @ViewBuilder private var shortcutList: some View {
        if catalog.shortcuts.isEmpty {
            HStack {
                Text("No Shortcuts found. Make one in the Shortcuts app, then come back.").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("Open Shortcuts") { model.tryOut(.open("shortcuts://")) }
                Button("Refresh") { catalog.refresh() }
            }
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 8)], spacing: 8) {
                ForEach(catalog.shortcuts, id: \.self) { name in
                    let url = ShortcutLink.url(for: name)
                    Tile(title: name, symbol: "square.stack.3d.up", selected: target == url) { model.assign(.open(url)) }
                }
            }
        }
    }

    private var keyRecorder: some View {
        HStack(spacing: 8) {
            ShortcutRecorder(shortcut: keys) { model.assign(.shortcut($0)) }
                .id("\(model.selected.key)-\(model.gesture)")
            if keys != nil {
                Button("Clear") { model.assign(model.editingApp == nil ? .passthrough : nil) }.controlSize(.large)
            }
        }
    }

    private var linkEditor: some View {
        HStack(spacing: 8) {
            TextField("https://… or any app link", text: $link.value)
                .textFieldStyle(.roundedBorder).controlSize(.large).onSubmit(useLink)
            Button("Use link", action: useLink).controlSize(.large).disabled(link.value.isEmpty)
            Button("Choose file…") {
                let panel = NSOpenPanel(); panel.canChooseDirectories = true
                if panel.runModal() == .OK, let url = panel.url { model.assign(.open(url.path)) }
            }.controlSize(.large)
        }
    }

    private func useLink() {
        var t = link.value.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        if !t.contains(":") { t = "https://" + t }
        model.assign(.open(t))
        link.value = ""
    }
}
