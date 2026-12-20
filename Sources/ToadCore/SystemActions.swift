import Foundation

/// Built-in actions. Some work without any permission; the rest need full mode.
public enum SystemAction: String, CaseIterable, Sendable {
    // Windows, apps and workspaces
    case missionControl, appExpose, showDesktop, launchpad, spaceLeft, spaceRight
    case minimize, maximize, fullScreen, closeWindow, nextWindow, switchApp, hideApp, quitApp
    // Browsing
    case goBack, goForward, newTab, closedTab, previousTab, nextTab, reload, zoomIn, zoomOut, actualSize, pageUp, pageDown
    // Editing
    case copy, paste, cut, undo, redo, selectAll, save, find, enter, escape
    // Mac
    case spotlight, screenshot, screenshotArea, screenshotFull, lookUp, emoji, forceQuit, lockScreen, sleepDisplay, screenSaver

    public enum Category: String, CaseIterable, Sendable {
        case windows = "Windows & workspaces", browsing = "Browsing", editing = "Editing", mac = "Mac"
    }

    public enum Effect: Equatable, Sendable {
        case builtIn                                            // no permission needed
        case minimizeWindow, maximizeWindow                     // moves another app's window
        case key(UInt16, [KeyShortcut.Modifier], fn: Bool = false)
    }

    private typealias Spec = (title: String, symbol: String, category: Category, effect: Effect)

    private var spec: Spec {
        switch self {
        case .missionControl: return ("Mission Control", "rectangle.3.group", .windows, .builtIn)
        case .appExpose: return ("App Exposé", "square.on.square", .windows, .builtIn)
        case .showDesktop: return ("Show Desktop", "menubar.dock.rectangle", .windows, .builtIn)
        case .launchpad: return ("Launchpad / Apps", "square.grid.3x3", .windows, .builtIn)
        case .spaceLeft: return ("Previous workspace", "arrow.left.square", .windows, .key(123, [.control], fn: true))
        case .spaceRight: return ("Next workspace", "arrow.right.square", .windows, .key(124, [.control], fn: true))
        case .minimize: return ("Minimise", "minus.square", .windows, .minimizeWindow)
        case .maximize: return ("Maximise", "plus.square.on.square", .windows, .maximizeWindow)
        case .fullScreen: return ("Full screen", "arrow.up.left.and.arrow.down.right", .windows, .key(3, [.control, .command]))
        case .closeWindow: return ("Close window", "xmark.square", .windows, .key(13, [.command]))
        case .nextWindow: return ("Next window", "macwindow.on.rectangle", .windows, .key(50, [.command]))
        case .switchApp: return ("Last app", "arrow.left.arrow.right.square", .windows, .builtIn)
        case .hideApp: return ("Hide app", "eye.slash", .windows, .builtIn)
        case .quitApp: return ("Quit app", "power", .windows, .builtIn)

        case .goBack: return ("Back", "chevron.backward", .browsing, .key(33, [.command]))
        case .goForward: return ("Forward", "chevron.forward", .browsing, .key(30, [.command]))
        case .newTab: return ("New tab", "plus.square", .browsing, .key(17, [.command]))
        case .closedTab: return ("Reopen tab", "arrow.uturn.backward.square", .browsing, .key(17, [.command, .shift]))
        case .previousTab: return ("Previous tab", "arrow.left.to.line", .browsing, .key(48, [.control, .shift]))
        case .nextTab: return ("Next tab", "arrow.right.to.line", .browsing, .key(48, [.control]))
        case .reload: return ("Reload", "arrow.clockwise", .browsing, .key(15, [.command]))
        case .zoomIn: return ("Zoom in", "plus.magnifyingglass", .browsing, .key(24, [.command]))
        case .zoomOut: return ("Zoom out", "minus.magnifyingglass", .browsing, .key(27, [.command]))
        case .actualSize: return ("Actual size", "1.magnifyingglass", .browsing, .key(29, [.command]))
        case .pageUp: return ("Page up", "arrow.up.doc", .browsing, .key(116, [], fn: true))
        case .pageDown: return ("Page down", "arrow.down.doc", .browsing, .key(121, [], fn: true))

        case .copy: return ("Copy", "doc.on.doc", .editing, .key(8, [.command]))
        case .paste: return ("Paste", "doc.on.clipboard", .editing, .key(9, [.command]))
        case .cut: return ("Cut", "scissors", .editing, .key(7, [.command]))
        case .undo: return ("Undo", "arrow.uturn.backward", .editing, .key(6, [.command]))
        case .redo: return ("Redo", "arrow.uturn.forward", .editing, .key(6, [.command, .shift]))
        case .selectAll: return ("Select all", "selection.pin.in.out", .editing, .key(0, [.command]))
        case .save: return ("Save", "square.and.arrow.down", .editing, .key(1, [.command]))
        case .find: return ("Find", "magnifyingglass", .editing, .key(3, [.command]))
        case .enter: return ("Return", "return", .editing, .key(36, []))
        case .escape: return ("Escape", "escape", .editing, .key(53, []))

        case .spotlight: return ("Spotlight", "sparkle.magnifyingglass", .mac, .key(49, [.command]))
        case .screenshot: return ("Screenshot tools", "camera.viewfinder", .mac, .builtIn)
        case .screenshotArea: return ("Copy an area", "crop", .mac, .key(21, [.command, .control, .shift]))
        case .screenshotFull: return ("Capture screen", "camera", .mac, .key(20, [.command, .shift]))
        case .lookUp: return ("Look Up", "text.magnifyingglass", .mac, .key(2, [.control, .command]))
        case .emoji: return ("Emoji & symbols", "face.smiling", .mac, .key(49, [.control, .command]))
        case .forceQuit: return ("Force Quit", "exclamationmark.octagon", .mac, .key(53, [.command, .option]))
        case .lockScreen: return ("Lock screen", "lock", .mac, .builtIn)
        case .sleepDisplay: return ("Sleep display", "moon", .mac, .builtIn)
        case .screenSaver: return ("Screen saver", "sparkles.tv", .mac, .builtIn)
        }
    }

    public var title: String { spec.title }
    public var symbol: String { spec.symbol }
    public var category: Category { spec.category }
    public var effect: Effect { spec.effect }
    public var needsFullAccess: Bool { effect != .builtIn }
}

public enum MediaAction: String, CaseIterable, Sendable {
    case volumeUp, volumeDown, mute, playPause, next, previous, brightnessUp, brightnessDown
    public var needsFullAccess: Bool { ![.volumeUp, .volumeDown, .mute].contains(self) }
}
