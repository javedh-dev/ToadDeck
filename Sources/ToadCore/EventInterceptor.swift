import Foundation
import CoreGraphics

/// Full mode only: an event tap for the extra mouse buttons, so an action can replace the click.
/// Left and right clicks are never seen. Lives on the main run loop.
public final class EventInterceptor {
    public enum Verdict: Equatable { case pass, swallow, actAs(MouseButton) }

    /// Called once per press; the release is treated the same way.
    public var onPress: (MouseButton) -> Verdict = { _ in .pass }

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var held: [MouseButton: Verdict] = [:]

    public init() {}

    public var isRunning: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    public func start() {
        guard tap == nil else { return }
        let mask = CGEventMask(1 << CGEventType.otherMouseDown.rawValue | 1 << CGEventType.otherMouseUp.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                           eventsOfInterest: mask, callback: { _, type, event, ctx in
            Unmanaged<EventInterceptor>.fromOpaque(ctx!).takeUnretainedValue().handle(type, event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = port
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    public func stop() {
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil; source = nil; held = [:]
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        let pass = Unmanaged.passUnretained(event)
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return pass
        }
        guard let button = MouseButton(number: Int(event.getIntegerValueField(.mouseEventButtonNumber))) else { return pass }

        let verdict: Verdict
        if type == .otherMouseDown {
            verdict = onPress(button)
            held[button] = verdict
        } else {
            verdict = held.removeValue(forKey: button) ?? .pass
        }
        switch verdict {
        case .pass: return pass
        case .swallow: return nil
        case .actAs(let target):
            event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(target.number))
            return pass
        }
    }
}
