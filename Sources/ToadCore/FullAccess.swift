import AppKit
import ApplicationServices

/// The optional permission. Nothing here is called unless the user has turned full mode on.
public enum FullAccess {
    /// True with System & App Protection Override, or with access to at least one chosen app.
    public static var granted: Bool { CGPreflightPostEventAccess() || AXIsProcessTrusted() }
    public static func request() { _ = CGRequestPostEventAccess() }
}

/// Minimise and maximise, done through the front window itself.
enum FrontWindow {
    private static func focused() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 1)
        var window: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedWindowAttribute as CFString, &window) == .success,
              let window, CFGetTypeID(window) == AXUIElementGetTypeID() else { return nil }
        return (window as! AXUIElement)
    }

    static func minimize() -> Bool {
        guard let w = focused() else { return false }
        return AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanTrue) == .success
    }

    /// Fills the screen the window is on, leaving the menu bar and Dock visible.
    static func maximize() -> Bool {
        guard let w = focused(), let primary = NSScreen.screens.first else { return false }
        var value: CFTypeRef?
        var origin = CGPoint.zero
        if AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &value) == .success, let value {
            AXValueGetValue(value as! AXValue, .cgPoint, &origin)
        }
        // Accessibility measures from the top of the primary screen, AppKit from the bottom.
        let point = CGPoint(x: origin.x + 20, y: primary.frame.maxY - origin.y - 20)
        let area = (NSScreen.screens.first { $0.frame.contains(point) } ?? primary).visibleFrame
        var position = CGPoint(x: area.minX, y: primary.frame.maxY - area.maxY)
        var size = area.size
        guard let p = AXValueCreate(.cgPoint, &position), let s = AXValueCreate(.cgSize, &size) else { return false }
        let moved = AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, p)
        let sized = AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, s)
        return moved == .success && sized == .success
    }
}
