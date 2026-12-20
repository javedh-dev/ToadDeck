import AppKit

/// Notices presses of the extra mouse buttons while other apps are in front. Needs no permission.
/// It can only observe: the app under the pointer still receives the click.
public final class ButtonWatcher {
    private var monitor: Any?
    public init() {}

    public func start(_ pressed: @escaping (MouseButton) -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .otherMouseDown) { e in
            if let button = MouseButton(number: e.buttonNumber) { pressed(button) }
        }
    }
}
