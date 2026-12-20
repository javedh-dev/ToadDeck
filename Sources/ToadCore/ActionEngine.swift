import AppKit
import CoreAudio
import AudioToolbox

/// Carries out actions. Callers only pass ones that need full access when it has been granted. Use on the main thread.
public final class ActionEngine {
    public var onError: ((String) -> Void)?
    private var recent: [NSRunningApplication] = []          // newest first, for "Last app"
    private var observer: NSObjectProtocol?

    public init() {}

    /// Remembers which apps were in front.
    public func trackApps() {
        recent = [NSWorkspace.shared.frontmostApplication].compactMap { $0 }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            guard let self, let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self.recent = Array(([app] + self.recent.filter { $0 != app }).prefix(4))
        }
    }

    public func perform(_ action: Action) {
        switch action {
        case .system(let name): if let a = SystemAction(rawValue: name) { perform(a) }
        case .media(let name): if let m = MediaAction(rawValue: name) { perform(m) }
        case .shortcut(let s): post(key: s.keyCode, flags: Self.flags(s.modifiers))
        case .open(let target): open(target)
        case .passthrough, .disabled, .click: break       // the interceptor handles these
        }
    }

    private func perform(_ action: SystemAction) {
        if case .key(let code, let modifiers, let fn) = action.effect {
            post(key: code, flags: Self.flags(modifiers).union(fn ? .maskSecondaryFn : []))
            return
        }
        let front = NSWorkspace.shared.frontmostApplication
        switch action {
        case .minimize: if !FrontWindow.minimize() { onError?("Couldn't minimise this window.") }
        case .maximize: if !FrontWindow.maximize() { onError?("Couldn't maximise this window.") }
        case .missionControl: openApp(["Mission Control"])
        case .showDesktop: openApp(["Mission Control"], arguments: ["1"])
        case .appExpose: openApp(["Mission Control"], arguments: ["2"])
        case .launchpad: openApp(["Apps", "Launchpad"])
        case .screenshot: openApp(["Screenshot"])
        case .screenSaver: openApp(["ScreenSaverEngine"])
        case .switchApp:
            if let url = recent.first(where: { $0 != front && !$0.isTerminated })?.bundleURL {
                NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
            }
        case .hideApp: front?.hide()
        case .quitApp: if front?.bundleIdentifier != "com.apple.finder" { front?.terminate() }
        case .sleepDisplay: run("/usr/bin/pmset", ["displaysleepnow"], name: action.title)
        case .lockScreen: lockScreen()
        default: break                                  // keystrokes, handled above
        }
    }

    private func openApp(_ names: [String], arguments: [String] = []) {
        let folders = ["/System/Applications", "/System/Applications/Utilities", "/System/Library/CoreServices"]
        let found = names.lazy.flatMap { n in folders.map { "\($0)/\(n).app" } }
            .first { FileManager.default.fileExists(atPath: $0) }
        guard let path = found else { onError?("Couldn't find \(names[0])"); return }
        run("/usr/bin/open", (arguments.isEmpty ? [path] : ["-n", path, "--args"] + arguments), name: names[0])
    }

    /// macOS has no public call for this; this private one has long been stable but could vanish in an update.
    private func lockScreen() {
        typealias Lock = @convention(c) () -> Int32
        guard let lib = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
              let symbol = dlsym(lib, "SACLockScreenImmediate") else {
            onError?("Lock screen isn't available on this version of macOS."); return
        }
        _ = unsafeBitCast(symbol, to: Lock.self)()
    }

    private func perform(_ media: MediaAction) {
        switch media {
        case .volumeUp, .volumeDown, .mute: change(media)          // no permission needed
        case .brightnessUp: postMediaKey(2)
        case .brightnessDown: postMediaKey(3)
        case .playPause: postMediaKey(16)
        case .next: postMediaKey(17)
        case .previous: postMediaKey(18)
        }
    }

    static func flags(_ modifiers: [KeyShortcut.Modifier]) -> CGEventFlags {
        modifiers.reduce(into: CGEventFlags()) { flags, m in
            switch m {
            case .command: flags.insert(.maskCommand)
            case .option: flags.insert(.maskAlternate)
            case .control: flags.insert(.maskControl)
            case .shift: flags.insert(.maskShift)
            }
        }
    }

    private func post(key: UInt16, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Media and brightness keys (NX_SYSDEFINED, subtype 8).
    private func postMediaKey(_ key: Int) {
        for down in [true, false] {
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero,
                                           modifierFlags: NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00),
                                           timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
                                           data1: (key << 16) | ((down ? 0xA : 0xB) << 8), data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    private func change(_ action: MediaAction) {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var output = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &output, 0, nil, &size, &device) == noErr else { return }

        var ok = false
        if action == .mute {
            var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                                     mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            var muted: UInt32 = 0
            var n = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &n, &muted) == noErr {
                muted = muted == 0 ? 1 : 0
                ok = AudioObjectSetPropertyData(device, &address, 0, nil, n, &muted) == noErr
            }
        } else {
            var address = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                                     mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            var volume: Float32 = 0
            var n = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(device, &address, 0, nil, &n, &volume) == noErr {
                volume = min(max(volume + (action == .volumeUp ? 0.0625 : -0.0625), 0), 1)
                ok = AudioObjectSetPropertyData(device, &address, 0, nil, n, &volume) == noErr
            }
        }
        if !ok { onError?("This audio output doesn't allow its volume to be changed.") }
    }

    private func open(_ target: String) {
        guard !target.isEmpty else { return }
        let url: URL
        if let u = URL(string: target), u.scheme != nil { url = u }
        else { url = URL(fileURLWithPath: (target as NSString).expandingTildeInPath) }
        if !NSWorkspace.shared.open(url) { onError?("Couldn't open \(target)") }
    }

    private func run(_ path: String, _ args: [String], name: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path); p.arguments = args
        p.terminationHandler = { [weak self] p in
            if p.terminationStatus != 0 { DispatchQueue.main.async { self?.onError?("Couldn't run \(name)") } }
        }
        do { try p.run() } catch { onError?("Couldn't run \(name): \(error.localizedDescription)") }
    }
}
