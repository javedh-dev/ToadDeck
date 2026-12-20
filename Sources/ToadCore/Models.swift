import Foundation

/// A mouse button that can be remapped, identified by its CGEvent button number.
/// Left (0) and right (1) are deliberately not representable.
public struct MouseButton: Hashable, Comparable, Sendable {
    public let number: Int

    public init?(number: Int) {
        guard (2...31).contains(number) else { return nil }
        self.number = number
    }

    public static let middle = MouseButton(number: 2)!
    public static let back = MouseButton(number: 3)!
    public static let forward = MouseButton(number: 4)!
    /// The buttons nearly every mouse has; the UI always lists them.
    public static let common: [MouseButton] = [.middle, .back, .forward]

    /// Name used in the config file.
    public var key: String {
        switch number {
        case 2: return "middle"
        case 3: return "back"
        case 4: return "forward"
        default: return "button\(number + 1)"
        }
    }

    public init?(key: String) {
        switch key {
        case "middle": self = .middle
        case "back": self = .back
        case "forward": self = .forward
        default:
            guard key.hasPrefix("button"), let n = Int(key.dropFirst(6)) else { return nil }
            self.init(number: n - 1)
        }
    }

    public var title: String {
        switch number {
        case 2: return "Wheel click"
        case 3: return "Back button"
        case 4: return "Forward button"
        default: return "Button \(number + 1)"
        }
    }

    public static func < (a: MouseButton, b: MouseButton) -> Bool { a.number < b.number }
}

public struct KeyShortcut: Codable, Equatable, Sendable {
    public var keyCode: UInt16
    public var modifiers: [Modifier]
    public enum Modifier: String, Codable, Sendable { case command, option, control, shift }
    public init(keyCode: UInt16, modifiers: [Modifier] = []) {
        self.keyCode = keyCode; self.modifiers = modifiers
    }
}

/// What a button does. Names are stored as text so that settings this version can't carry out are kept, not erased.
public enum Action: Codable, Equatable, Sendable {
    case passthrough                  // nothing extra
    case disabled
    case shortcut(KeyShortcut)
    case system(String)               // `SystemAction.rawValue`
    case media(String)                // `MediaAction.rawValue`
    case open(String)                 // app path, file path or URL
    case click(String)

    /// True for things that control the Mac (keystrokes, other apps' windows, replacing a click).
    public var needsFullAccess: Bool {
        switch self {
        case .passthrough, .open: return false
        case .system(let n): return SystemAction(rawValue: n)?.needsFullAccess ?? false
        case .media(let n): return MediaAction(rawValue: n)?.needsFullAccess ?? false
        case .disabled, .shortcut, .click: return true
        }
    }
}

/// A set of bindings. `bundleID == nil` applies everywhere; otherwise it overrides for that app.
public struct Profile: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var bundleID: String?
    public var bindings: [String: Action]      // keyed by `MouseButton.key`

    public init(id: UUID = UUID(), name: String, bundleID: String? = nil, bindings: [MouseButton: Action] = [:]) {
        self.id = id; self.name = name; self.bundleID = bundleID
        self.bindings = Dictionary(uniqueKeysWithValues: bindings.map { ($0.key.key, $0.value) })
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        bundleID = try c.decodeIfPresent(String.self, forKey: .bundleID)
        // A binding this version doesn't support is skipped, not fatal to the whole file.
        bindings = try c.decode([String: Lenient].self, forKey: .bindings).compactMapValues(\.action)
    }

    private struct Lenient: Decodable {
        let action: Action?
        init(from decoder: Decoder) { action = try? Action(from: decoder) }
    }
}

public struct AppConfig: Codable, Equatable, Sendable {
    public var schemaVersion = 1
    public var remappingEnabled = true
    public var profiles: [Profile] = [
        Profile(name: "Global", bindings: [.back: .system(SystemAction.missionControl.rawValue), .forward: .system(SystemAction.showDesktop.rawValue)])
    ]
    public init() {}

    public var global: Profile { profiles.first { $0.bundleID == nil } ?? AppConfig().profiles[0] }
    public var appProfiles: [Profile] { profiles.filter { $0.bundleID != nil } }
    public func profile(bundleID: String?) -> Profile? {
        bundleID.flatMap { id in profiles.first { $0.bundleID == id } }
    }

    /// Where a binding is stored in a profile.
    public static func key(_ button: MouseButton, _ gesture: Gesture) -> String {
        gesture == .click ? button.key : button.key + ".double"
    }

    /// What `button` does while `frontmost` is the active app.
    public func action(for button: MouseButton, _ gesture: Gesture = .click, frontmost: String?) -> Action {
        guard remappingEnabled else { return .passthrough }
        let key = Self.key(button, gesture)
        return profile(bundleID: frontmost)?.bindings[key] ?? global.bindings[key] ?? .passthrough
    }

    /// Sets a binding for an app (`nil` = all apps). A `nil` action removes it.
    public mutating func set(_ action: Action?, for button: MouseButton, _ gesture: Gesture = .click, bundleID: String?) {
        if !profiles.contains(where: { $0.bundleID == nil }) { profiles.insert(global, at: 0) }
        guard let i = profiles.firstIndex(where: { $0.bundleID == bundleID }) else { return }
        profiles[i].bindings[Self.key(button, gesture)] = action
    }

    public mutating func addApp(name: String, bundleID: String) {
        if profile(bundleID: bundleID) == nil { profiles.append(Profile(name: name, bundleID: bundleID)) }
    }

    public mutating func removeApp(bundleID: String) {
        profiles.removeAll { $0.bundleID == bundleID }
    }
}

public enum KeyNames {
    static let table: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E",
        15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-",
        28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K",
        41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Space", 50: "`", 51: "⌫", 53: "⎋",
        115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
    public static func name(_ code: UInt16) -> String { table[code] ?? "Key \(code)" }
}

public extension KeyShortcut {
    /// e.g. "⌃⌥⇧⌘K"
    var display: String {
        let order: [(Modifier, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return order.filter { modifiers.contains($0.0) }.map(\.1).joined() + KeyNames.name(keyCode)
    }
}
