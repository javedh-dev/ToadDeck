import Testing
import Foundation
import CoreGraphics
@testable import ToadCore

@Suite struct ConfigTests {
    @Test func defaults() {
        let c = AppConfig()
        #expect(c.action(for: .back, frontmost: nil) == .system(SystemAction.missionControl.rawValue))
        #expect(c.action(for: .forward, frontmost: nil) == .system(SystemAction.showDesktop.rawValue))
        #expect(c.action(for: .middle, frontmost: nil) == .passthrough)
    }

    @Test func leftAndRightCannotBeRemapped() {
        #expect(MouseButton(number: 0) == nil)
        #expect(MouseButton(number: 1) == nil)
        #expect(MouseButton(key: "left") == nil)
    }

    @Test func buttonKeysRoundTrip() {
        for n in 2...31 {
            let b = MouseButton(number: n)!
            #expect(MouseButton(key: b.key) == b)
        }
    }

    @Test func appOverrideThenGlobal() {
        var c = AppConfig()
        c.addApp(name: "Safari", bundleID: "s")
        c.set(.media("mute"), for: .back, bundleID: "s")
        #expect(c.action(for: .back, frontmost: "s") == .media("mute"))
        #expect(c.action(for: .forward, frontmost: "s") == .system(SystemAction.showDesktop.rawValue))
        c.set(nil, for: .back, bundleID: "s")
        #expect(c.action(for: .back, frontmost: "s") == .system(SystemAction.missionControl.rawValue))
        c.removeApp(bundleID: "s")
        #expect(c.appProfiles.isEmpty)
        c.remappingEnabled = false
        #expect(c.action(for: .back, frontmost: nil) == .passthrough)
    }

    @Test func readsVersion1FilesAndSkipsUnsupportedBindings() throws {
        let json = """
        {"schemaVersion":1,"remappingEnabled":true,"profiles":[{"id":"C5211FDD-7049-453B-9986-B76EFBA37D00","name":"Global",
         "bindings":{"back":{"shortcut":{"_0":{"keyCode":49,"modifiers":["command"]}}},
                     "forward":{"system":{"_0":"missionControl"}},
                     "middle":{"script":{"_0":"shell","_1":"echo"}}}}]}
        """
        let c = try JSONDecoder().decode(AppConfig.self, from: Data(json.utf8))
        #expect(c.action(for: .back, frontmost: nil) == .shortcut(KeyShortcut(keyCode: 49, modifiers: [.command])))
        #expect(c.action(for: .forward, frontmost: nil) == .system(SystemAction.missionControl.rawValue))
        #expect(c.action(for: .middle, frontmost: nil) == .passthrough)
    }

    @Test func storeRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = ConfigStore(directory: dir)
        var c = AppConfig()
        c.set(.click("middle"), for: .back, bundleID: nil)
        try store.save(c)
        #expect(try store.load() == c)
    }

    @Test func knowsWhatNeedsFullAccess() {
        for free in ["missionControl", "lockScreen", "hideApp"] { #expect(!Action.system(free).needsFullAccess) }
        for full in ["spaceLeft", "spaceRight", "minimize", "maximize", "copy"] { #expect(Action.system(full).needsFullAccess) }
        #expect(!Action.media("volumeUp").needsFullAccess)
        #expect(Action.media("playPause").needsFullAccess)
        #expect(Action.shortcut(KeyShortcut(keyCode: 49)).needsFullAccess)
    }

    @Test func doubleClickBindingsAreSeparate() {
        var c = AppConfig()
        c.set(.system("lockScreen"), for: .back, .double, bundleID: nil)
        #expect(c.action(for: .back, frontmost: nil) == .system("missionControl"))
        #expect(c.action(for: .back, .double, frontmost: nil) == .system("lockScreen"))
    }

    @Test func recognisesSingleAndDoubleClicks() {
        var waiting: [DispatchWorkItem] = []
        var done: [Action] = []
        let r = GestureRecognizer { waiting.append($1) }
        let one = Action.system("missionControl"), two = Action.system("lockScreen")
        func press(double: Action) { r.press(.back, interval: 1, click: one, double: double) { done.append($0) } }

        press(double: .passthrough)                    // no double action: immediate
        #expect(done == [one])
        press(double: two); press(double: two)         // two quick presses
        waiting.forEach { $0.perform() }               // the held-back click was cancelled
        #expect(done == [one, two])
        press(double: two); waiting.last?.perform()    // one press, then the interval passes
        #expect(done == [one, two, one])
    }

    @Test func shortcutDisplay() {
        #expect(KeyShortcut(keyCode: 40, modifiers: [.command, .shift]).display == "⇧⌘K")
    }
}

@Suite struct InterceptorTests {
    private func event(_ type: CGEventType, button: Int) -> CGEvent {
        let e = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: .center)!
        e.setIntegerValueField(.mouseEventButtonNumber, value: Int64(button))
        return e
    }

    @Test func releaseFollowsThePress() {
        let i = EventInterceptor()
        i.onPress = { _ in .swallow }
        #expect(i.handle(.otherMouseDown, event(.otherMouseDown, button: 3)) == nil)
        i.onPress = { _ in .pass }
        #expect(i.handle(.otherMouseUp, event(.otherMouseUp, button: 3)) == nil)
    }

    @Test func passesOrRewrites() {
        let i = EventInterceptor()
        let e = event(.otherMouseDown, button: 3)
        #expect(i.handle(.otherMouseDown, e) != nil)
        i.onPress = { _ in .actAs(.middle) }
        _ = i.handle(.otherMouseDown, e)
        #expect(e.getIntegerValueField(.mouseEventButtonNumber) == 2)
    }
}

@Suite struct MouseTests {
    private func bytes(_ hex: String) -> [UInt8] { hex.split(separator: " ").map { UInt8($0, radix: 16)! } }

    @Test func namesReceiversSensibly() {
        let toad = ConnectedMouse(id: "13652:64512:2.4G Receiver", name: "2.4G Receiver", transport: "USB", buttonCount: 5)
        #expect(toad.suggestedName == "Toad mouse")
        #expect(toad.connection == "2.4 GHz receiver")
        let other = ConnectedMouse(id: "1:2:USB Receiver", name: "USB Receiver", transport: "USB", buttonCount: 5)
        #expect(other.suggestedName == "Wireless mouse")
        let ble = ConnectedMouse(id: "9639:64162:Toad Ergo 4", name: "Toad Ergo 4", transport: "Bluetooth Low Energy", buttonCount: 5)
        #expect(ble.suggestedName == "Toad Ergo 4")
        #expect(ble.connection == "Bluetooth")
    }

    @Test func countsButtonsInMouseCollections() {
        // Read from an Apple internal trackpad: three buttons.
        let trackpad = bytes("05 01 09 02 A1 01 09 01 A1 00 05 09 19 01 29 03 15 00 25 01 85 02 95 03 75 01 81 02 C0 C0")
        #expect(ConnectedMouse.buttonCount(inDescriptor: trackpad) == 3)
        // A keyboard collection followed by a five-button mouse, as composite Bluetooth mice declare it.
        let composite = bytes("05 01 09 06 A1 01 05 07 19 E0 29 E7 81 02 C0 05 01 09 02 A1 01 05 09 19 01 29 05 81 02 C0")
        #expect(ConnectedMouse.buttonCount(inDescriptor: composite) == 5)
        let keyboard = bytes("05 01 09 06 A1 01 05 07 19 E0 29 E7 81 02 C0")
        #expect(ConnectedMouse.buttonCount(inDescriptor: keyboard) == nil)
        #expect(ConnectedMouse(id: "a", name: "a", transport: "USB", buttonCount: 5).buttons == [.middle, .back, .forward])
        #expect(ConnectedMouse(id: "b", name: "b", transport: "USB", buttonCount: 2).buttons.isEmpty)
    }
}
