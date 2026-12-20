import Foundation

public enum Gesture: CaseIterable, Sendable { case click, double }

/// Tells a single press from a double press. A click is only held back when the button has a double-click action.
public final class GestureRecognizer {
    public typealias Scheduler = (TimeInterval, DispatchWorkItem) -> Void

    private var pending: [MouseButton: DispatchWorkItem] = [:]
    private let schedule: Scheduler

    public init(schedule: @escaping Scheduler = { DispatchQueue.main.asyncAfter(deadline: .now() + $0, execute: $1) }) {
        self.schedule = schedule
    }

    public func press(_ button: MouseButton, interval: TimeInterval, click: Action, double: Action,
                      perform: @escaping (Action) -> Void) {
        let waiting = pending.removeValue(forKey: button)
        waiting?.cancel()
        guard double != .passthrough else { perform(click); return }
        if waiting != nil { perform(double); return }
        let work = DispatchWorkItem { [weak self] in
            self?.pending[button] = nil
            perform(click)
        }
        pending[button] = work
        schedule(interval, work)
    }
}
