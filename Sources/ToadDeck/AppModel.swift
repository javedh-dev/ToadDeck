import AppKit
import ServiceManagement
import ToadCore

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published private(set) var config = AppConfig()
    @Published var selected: MouseButton = .back
    @Published var gesture = Gesture.click             // which press is being edited
    @Published var editingApp: String?                 // bundle ID; nil = all apps
    @Published var message = ""

    /// Off by default. While off, ToadDeck never asks about or uses any permission.
    @Published private(set) var fullMode = UserDefaults.standard.bool(forKey: "fullMode")
    @Published private(set) var granted = false
    /// True when actions replace the click (full mode, with the event tap running).
    @Published private(set) var blocksClicks = false
    /// True while the pointer is over the capture pad, so a mapped button reaches the pad.
    var capturing = false

    @Published private(set) var mice: [ConnectedMouse] = []
    @Published var mouseID: String? { didSet { keepSelectionListed() } }
    /// Buttons actually pressed in the window, which some mice don't declare.
    @Published private var pressed: Set<MouseButton> = []
    @Published var showingSettings = false
    private var mouseTimer: Timer?

    private let interceptor = EventInterceptor()
    private var timer: Timer?
    private let store = ConfigStore()
    private let engine = ActionEngine()
    private let watcher = ButtonWatcher()
    private let gestures = GestureRecognizer()
    private var started = false

    var mouse: ConnectedMouse? { mice.first { $0.id == mouseID } ?? mice.first }
    var fileURL: URL { store.fileURL }

    private var mouseNames: [String: String] {
        UserDefaults.standard.dictionary(forKey: "mouseNames") as? [String: String] ?? [:]
    }

    func name(of mouse: ConnectedMouse) -> String { mouseNames[mouse.id] ?? mouse.suggestedName }

    /// An empty name goes back to the suggested one.
    func rename(_ mouse: ConnectedMouse, to name: String) {
        var names = mouseNames
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        names[mouse.id] = trimmed.isEmpty || trimmed == mouse.suggestedName ? nil : trimmed
        UserDefaults.standard.set(names, forKey: "mouseNames")
        objectWillChange.send()
    }

    /// There is something to configure: a mouse with extra buttons was found, or one has been pressed in the window.
    var hasMouse: Bool { !pressed.isEmpty || mice.contains { !$0.buttons.isEmpty } }

    func refreshMice() {
        let now = ConnectedMouse.connected()
        guard now != mice else { return }
        mice = now
        pressed = []
        keepSelectionListed()
    }

    private func keepSelectionListed() {
        if !buttons.contains(selected), let first = buttons.first { selected = first }
    }

    /// A button was pressed in the capture space.
    func capture(_ button: MouseButton) {
        pressed.insert(button)
        selected = button
    }

    func reset() {
        store.backUp()
        edit { $0 = AppConfig() }
        editingApp = nil
    }

    func load() {
        defer { refreshMice() }
        do { config = try store.load() }
        catch { store.backUp(); message = "Couldn't read your settings, so defaults are in use. A copy is in config.backup.json." }
    }

    func start() {
        guard !started else { return }
        started = true
        load()
        engine.onError = { [weak self] in self?.message = $0 }
        engine.trackApps()
        mouseTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshMice() }
        }
        watcher.start { [weak self] button in
            MainActor.assumeIsolated {
                guard let self, !self.interceptor.isRunning else { return }     // otherwise the tap handles it
                _ = self.handle(button)
            }
        }
        interceptor.onPress = { [weak self] button in
            MainActor.assumeIsolated {
                guard let self, !self.capturing else { return .pass }
                return self.handle(button)
            }
        }
        if fullMode { watchPermission() }
    }

    private var available: Bool { fullMode && granted }

    /// Runs the actions for a press and says what should happen to the click itself.
    private func handle(_ button: MouseButton) -> EventInterceptor.Verdict {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        func action(_ gesture: Gesture) -> Action {
            let a = config.action(for: button, gesture, frontmost: front)
            return a.needsFullAccess && !available ? .passthrough : a
        }
        let click = action(.click)
        gestures.press(button, interval: doubleClickInterval, click: click, double: action(.double)) { [weak self] a in
            // Next turn of the run loop, so the event tap is never kept waiting.
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.engine.perform(a) } }
        }
        if case .click(let key) = click, let target = MouseButton(key: key) { return .actAs(target) }
        return click == .passthrough ? .pass : .swallow
    }

    // MARK: Double click

    static let doubleClickRange = 0.15...0.8

    /// The longest gap between two presses that counts as a double click. Follows macOS until changed here.
    var doubleClickInterval: Double {
        get {
            let chosen = UserDefaults.standard.object(forKey: "doubleClickInterval") as? Double ?? NSEvent.doubleClickInterval
            return min(max(chosen, Self.doubleClickRange.lowerBound), Self.doubleClickRange.upperBound)
        }
        set { UserDefaults.standard.set(newValue, forKey: "doubleClickInterval"); objectWillChange.send() }
    }

    var followsSystemDoubleClick: Bool { UserDefaults.standard.object(forKey: "doubleClickInterval") == nil }

    func useSystemDoubleClick() {
        UserDefaults.standard.removeObject(forKey: "doubleClickInterval")
        objectWillChange.send()
    }

    // MARK: Full mode

    func setFullMode(_ on: Bool) {
        fullMode = on
        UserDefaults.standard.set(on, forKey: "fullMode")
        if on { watchPermission(); if !granted { requestPermission() } }
        else {
            timer?.invalidate(); timer = nil
            interceptor.stop(); granted = false; blocksClicks = false
            message = "Full mode is off. To withdraw the permission too, remove ToadDeck in System Settings."
        }
    }

    /// macOS doesn't announce permission changes, so check once a second while full mode is on.
    private func watchPermission() {
        checkPermission()
        timer = timer ?? Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkPermission() }
        }
    }

    private func checkPermission() {
        let now = FullAccess.granted
        if now { interceptor.start() } else { interceptor.stop() }
        if now != granted { granted = now }
        if interceptor.isRunning != blocksClicks { blocksClicks = interceptor.isRunning }
    }

    func requestPermission() {
        FullAccess.request()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }

    /// Quit and start a fresh copy, in case macOS only applies the permission to a new process.
    func relaunch() {
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: cfg) { _, _ in
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
    }

    // MARK: Editing

    /// The action stored for `button` in the setup being edited (nil = nothing set there).
    func binding(_ button: MouseButton, _ gesture: Gesture) -> Action? {
        (editingApp == nil ? config.global : config.profile(bundleID: editingApp))?.bindings[AppConfig.key(button, gesture)]
    }

    /// What `button` will actually do in the setup being edited.
    func effective(_ button: MouseButton, _ gesture: Gesture) -> Action {
        binding(button, gesture) ?? config.global.bindings[AppConfig.key(button, gesture)] ?? .passthrough
    }

    /// The selected mouse's buttons. With no mouse found, the usual three plus anything already set up.
    var buttons: [MouseButton] {
        var set = pressed
        if let mouse { set.formUnion(mouse.buttons) }
        else {
            set.formUnion(MouseButton.common)
            set.formUnion(config.profiles.flatMap { $0.bindings.keys }
                .compactMap { MouseButton(key: String($0.prefix { $0 != "." })) })
        }
        return set.sorted()
    }

    func assign(_ action: Action?) { edit { $0.set(action, for: selected, gesture, bundleID: editingApp) } }
    /// Runs a permission-free action right away, from the "Try it" button.
    func tryOut(_ action: Action) { if !action.needsFullAccess { engine.perform(action) } }

    func setEnabled(_ on: Bool) { edit { $0.remappingEnabled = on } }

    func addApp(name: String, bundleID: String) {
        edit { $0.addApp(name: name, bundleID: bundleID) }
        editingApp = bundleID
    }

    func removeEditingApp() {
        guard let id = editingApp else { return }
        editingApp = nil
        edit { $0.removeApp(bundleID: id) }
    }

    private func edit(_ change: (inout AppConfig) -> Void) {
        change(&config)
        message = ""
        do { try store.save(config) } catch { message = "Couldn't save: \(error.localizedDescription)" }
    }

    // MARK: Settings (no permission needed for any of these)

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
            catch { message = error.localizedDescription }
            objectWillChange.send()
        }
    }

    var closesToMenuBar: Bool {
        get { AppSettings.closeToMenuBar }
        set { AppSettings.closeToMenuBar = newValue; objectWillChange.send() }
    }
}
