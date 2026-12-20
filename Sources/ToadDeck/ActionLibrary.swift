import SwiftUI
import AppKit
import ToadCore

extension MediaAction {
    var title: String {
        switch self {
        case .volumeUp: return "Volume up"
        case .volumeDown: return "Volume down"
        case .mute: return "Mute"
        case .playPause: return "Play / Pause"
        case .next: return "Next track"
        case .previous: return "Previous track"
        case .brightnessUp: return "Brighter"
        case .brightnessDown: return "Dimmer"
        }
    }
    var symbol: String {
        switch self {
        case .volumeUp: return "speaker.wave.3"
        case .volumeDown: return "speaker.wave.1"
        case .mute: return "speaker.slash"
        case .playPause: return "playpause"
        case .next: return "forward.end"
        case .previous: return "backward.end"
        case .brightnessUp: return "sun.max"
        case .brightnessDown: return "sun.min"
        }
    }
}

extension Action {
    var title: String {
        switch self {
        case .passthrough: return "Nothing extra"
        case .disabled: return "Does nothing"
        case .shortcut(let s): return s.display
        case .system(let n): return SystemAction(rawValue: n)?.title ?? "Unknown action"
        case .media(let n): return MediaAction(rawValue: n)?.title ?? "Unknown action"
        case .click(let key): return "Acts as \(MouseButton(key: key)?.title.lowercased() ?? key)"
        case .open(let t):
            if let name = ShortcutLink.name(from: t) { return "Shortcut: \(name)" }
            if t.contains("://") { return t }
            return "Open " + URL(fileURLWithPath: t).deletingPathExtension().lastPathComponent
        }
    }
}

private struct Item: Identifiable {
    let title: String
    let symbol: String
    let action: Action?
    var id: String { "\(title)|\(String(describing: action))" }
}

/// Everything a button can do.
struct ActionLibrary: View {
    @ObservedObject var model: AppModel
    @StateObject private var search = Var("")
    @StateObject private var tab = Var(LibraryTab.actions)
    @ObservedObject private var catalog = Catalog.shared

    private let columns = [GridItem(.adaptive(minimum: 148), spacing: 8)]

    private var tabs: [LibraryTab] { LibraryTab.allCases.filter { $0 != .keys || model.fullMode } }
    private var shown: LibraryTab { tabs.contains(tab.value) ? tab.value : .actions }
    private func follow() { tab.value = .showing(model.binding(model.selected, model.gesture)) }

    private var sections: [(String, [Item])] {
        var basics = [Item(title: "Nothing extra", symbol: "cursorarrow.click", action: .passthrough)]
        if model.fullMode { basics.append(Item(title: "Do nothing", symbol: "nosign", action: .disabled)) }
        if model.editingApp != nil { basics.insert(Item(title: "Same as all apps", symbol: "arrow.triangle.branch", action: nil), at: 0) }

        var all = [("Basics", basics)]
        for c in SystemAction.Category.allCases {
            all.append((c.rawValue, SystemAction.allCases.filter { $0.category == c }
                .filter { model.fullMode || !$0.needsFullAccess }
                .map { Item(title: $0.title, symbol: $0.symbol, action: .system($0.rawValue)) }))
        }
        all.append(("Media & sound", MediaAction.allCases.filter { model.fullMode || !$0.needsFullAccess }
            .map { Item(title: $0.title, symbol: $0.symbol, action: .media($0.rawValue)) }))
        if model.fullMode {
            all.append(("Act as another button", MouseButton.common.filter { $0 != model.selected }
                .map { Item(title: $0.title, symbol: "computermouse", action: .click($0.key)) }))
        }
        all.removeAll { $0.1.isEmpty }

        let q = search.value.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return all }
        all.append(("Apps", catalog.apps.map { Item(title: $0.name, symbol: "app", action: .open($0.id)) }))
        all.append(("Shortcuts", catalog.shortcuts.map { Item(title: $0, symbol: "square.stack.3d.up", action: .open(ShortcutLink.url(for: $0))) }))
        return all.compactMap { name, items in
            let hits = name.localizedCaseInsensitiveContains(q) ? items : items.filter { $0.title.localizedCaseInsensitiveContains(q) }
            return hits.isEmpty ? nil : (name, hits)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // One header row: what kind of thing, and search.
            HStack(spacing: 4) {
                ForEach(tabs, id: \.self) { t in
                    let on = t == shown && search.value.isEmpty
                    Button { tab.value = t; search.value = "" } label: {
                        Text(t.rawValue).font(.system(size: 13, weight: on ? .semibold : .medium)).lineLimit(1).fixedSize()
                            .foregroundStyle(on ? Theme.accent : Color.secondary)
                            .padding(.horizontal, 11).padding(.vertical, 6)
                            .background(Capsule().fill(on ? Theme.accent.opacity(0.13) : .clear))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search", text: $search.value).textFieldStyle(.plain)
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .frame(maxWidth: 190)
                .background(Capsule().fill(Color.primary.opacity(0.06)))
            }
            .padding(.horizontal, 16).padding(.vertical, 14)

            Divider().padding(.bottom, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if search.value.isEmpty && shown != .actions {
                        YourOwn(model: model, tab: shown).id("\(model.selected.key)-\(model.gesture)")
                    } else {
                    ForEach(sections, id: \.0) { name, items in
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(name)
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(items) { item in
                                    // In the all-apps setup "nothing stored" and "normal click" are the same thing.
                                    let current = model.binding(model.selected, model.gesture) ?? (model.editingApp == nil ? .passthrough : nil)
                                    Tile(title: item.title, symbol: item.symbol, selected: current == item.action) {
                                        model.assign(item.action)
                                    }
                                }
                            }
                        }
                    }
                    if sections.isEmpty { Text("No action matches “\(search.value)”.").foregroundStyle(.secondary) }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
            }
        }
        .card()
        .onAppear { follow(); catalog.refresh() }
        .onChange(of: model.selected) { follow() }
        .onChange(of: model.gesture) { follow() }
        .onChange(of: model.editingApp) { follow() }
    }
}
