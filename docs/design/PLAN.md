# ToadDeck — macOS companion app for the Portronics Toad Ergo U mouse

Target device: **Portronics Toad Ergo U** — dual-mode (2.4 GHz USB receiver + Bluetooth).

A Logitech Options+–style Mac app: a 3D model of the mouse, click a button on the model, pick what it does. Remapping happens on the Mac (phase 1–3). Onboard firmware config is a separate, gated research track (phase 4).

> Handoff doc for Claude Code. Everything under "Known hardware facts" was measured on the target machine on 2026-12-15 (`toad-mouse/probe-output.txt`).

---

## 1. Known hardware facts

- Measured so far in **2.4 GHz mode only**. Bluetooth mode has not been probed yet; it will have its own VID/PID and report descriptor (see Phase 1).
- **Receiver:** "2.4G Receiver", manufacturer `Compx`, **VID `0x3554` (13652), PID `0xFC00` (64512)**, USB.
- Two HID interfaces:
  - Interface A — Keyboard (usage 1/6), standard 8-byte boot keyboard report. Ignore except for diagnostics.
  - Interface B — Mouse + vendor collections, report descriptor below.
- **Interface B report map**

  | ID | Usage page | Direction | Layout |
  |---|---|---|---|
  | `0x01` | Generic Desktop / Mouse | Input | byte1: buttons 1–5 (bits 0–4); X int16 LE; Y int16 LE; wheel int8; AC Pan int8 |
  | `0x02` | `0xFF01` vendor | Input | 7 bytes, unknown |
  | `0x03` | System Control | Input | 3 bits (power/sleep/wake) |
  | `0x04` | `0xFFBC` vendor | Input | 1 byte, unknown |
  | `0x05` | Consumer | Input | 16-bit usage (media keys) |
  | `0x06` | `0xFF02` vendor | **Feature (R/W)** | 7 bytes — probable config channel |

- Raw descriptor (interface B):
  `05010902a10185010901a1000509190129051500250195057501810295017503810105010930093116008026ff7f75109502810609381581257f750895018106050c0a380295018106c0c00601ff0900a10185020900150026ff00750895078102c0050c0901a101850526140519002a1405751095018100c005010980a1018503198129832501950375018102950175058101c006bcff0988a1018504750826ff0019002aff008100c00602ff0902a101850609029507b102c0`
- **6 physical buttons, 5 reported.** The 6th is almost certainly the DPI button, handled in firmware and invisible to macOS. Confirm in phase 1 using the diagnostics view.
- Portronics ships no driver/software for Toad mice, so there is no official config tool whose traffic can be captured.
- Machine: macOS 27.2.1. The user also has a Magic Mouse; the app must only affect the Toad.

---

## 2. Product scope

### Must have (v1)
1. **3D mouse view** — rotatable model; each button is a named, hoverable, clickable node; selected button highlights; live press feedback (the button on the model lights up when physically pressed).
2. **Per-button action editor** for buttons 3, 4, 5 (and 1/2 with a safety guard so the user can't lose left-click):
   - Default (pass through)
   - Keyboard shortcut (recorder control)
   - System action: Mission Control, App Exposé, Launchpad/Apps, Show Desktop, switch Space left/right, Look Up, screenshot, lock screen
   - Media: play/pause, next/prev, volume up/down/mute
   - Open app / file / URL
   - Remap to another mouse button
   - **Custom code**: run a shell script, AppleScript, or JavaScript-for-Automation snippet (inline editor with syntax highlighting + "Test" button). This is the "change the code" feature.
   - Disabled
3. **Gestures on a button** (stretch for v1): hold button + move mouse → up/down/left/right actions (like Logitech's gesture button).
4. **Per-app profiles** — global profile plus overrides keyed by frontmost app bundle ID.
5. **Menu-bar item** — current profile, enable/disable remapping, open app.
6. **Launch at login** via a background agent; settings persist across reboots.
7. **Diagnostics view** — live hex dump of every input report (IDs 1–5) from the Toad, decoded button/axis state, and a read-only "Read feature report 0x06" button. This is both a debugging tool and the instrument for phase 4.

### Out of scope (unless phase 4 succeeds)
DPI levels, polling rate, onboard button mapping, battery level.

---

## 3. Architecture

```
ToadDeck.app  (SwiftUI, AppKit where needed)
├── UI process
│   ├── MouseSceneView        RealityKit (or SceneKit) view of Toad.usdz
│   ├── ButtonInspector       action picker / shortcut recorder / code editor
│   ├── ProfilesView          per-app overrides
│   └── DiagnosticsView       raw HID stream + feature-report reader
│
├── ToadAgent  (login item, SMAppService.agent; also hosts menu-bar extra)
│   ├── HIDMonitor            IOHIDManager matched on the 2.4G receiver (VID 0x3554 / PID 0xFC00)
│   │                         AND the Ergo U's Bluetooth identity (TBD in phase 1)
│   ├── EventInterceptor      CGEventTap (otherMouseDown/Up, scroll)
│   ├── DeviceAttribution     decides whether a CG mouse event came from the Toad
│   ├── ActionEngine          executes actions (CGEvent posting, NSWorkspace,
│   │                         NSAppleScript/OSAKit, Process for shell)
│   └── ProfileResolver       frontmost-app → profile
│
└── Shared (Swift package)
    ├── Models                Profile, ButtonID, Action (Codable)
    ├── ConfigStore           JSON in ~/Library/Application Support/ToadDeck/
    └── IPC                   XPC (or distributed notifications + file watch for v1)
```

### Device attribution (the hard part)
`CGEventTap` does not tell you which physical mouse an event came from. Options, in order of preference:

1. **Timestamp correlation (default).** HIDMonitor receives the Toad's report `0x01` button transitions via `IOHIDManagerRegisterInputValueCallback`. When the event tap sees `otherMouseDown` for button N, it checks whether the Toad reported button N going down within a few ms. If yes → apply the mapping and swallow the event; if no → pass through (it came from the Magic Mouse/trackpad). Keep a tiny ring buffer; measure real latency in diagnostics and tune the window.
2. **Fallback: `kCGMouseEventSubtype` / source state ID / `kCGEventSourceUserData`** — check empirically whether any CGEvent field differs between devices on this macOS version; record findings in `docs/attribution.md`.
3. **Last resort: seize the device** (`kIOHIDOptionsTypeSeizeDevice`) and re-post all motion/scroll/buttons through a virtual source. Full control, but the agent must handle all pointer traffic with no added latency. Only if 1 and 2 fail.

### Permissions & distribution
- Needs **Input Monitoring** (IOHID) and **Accessibility** (event tap that modifies events, posting events). Onboarding screen with deep links to each System Settings pane and live status checks.
- Not sandboxed → not Mac App Store. Sign with Developer ID (or ad-hoc for personal use). Hardened runtime on; Apple Events entitlement for AppleScript actions.
- Custom-code actions run as the user. Show a clear warning in the editor; never execute code from imported profiles without confirmation.

---

## 4. 3D model plan

Need `ToadErgoU.usdz` (vertical ergonomic shell) with **separately named meshes**: `body`, `btn_left`, `btn_right`, `wheel`, `btn_dpi`, `btn_back`, `btn_forward`.

Options (pick one in phase 2):
- **A. Photogrammetry (best likeness):** shoot 40–80 photos of the mouse on a turntable with an iPhone (Reality Composer app's Object Capture, or photos → `PhotogrammetrySession` on the Mac via a small CLI target in this repo). Then split the button meshes in Blender and export USDZ.
- **B. Hand-modelled (cleanest result):** model in Blender from reference photos + caliper measurements; materials matched to the real colour.
- **C. Placeholder:** procedural low-poly shape built in code so phases 1–3 aren't blocked; swap in the real model later. **Start here.**

The scene code must load nodes by name only, so the model can be replaced without code changes. Interaction: orbit/zoom, hover outline, click to select, pulse when the physical button is pressed (driven by HIDMonitor).

---

## 5. Phases & acceptance criteria

**Phase 0 — Scaffold**
- Xcode project (XcodeGen `project.yml` so it builds headless with `xcodebuild`), app + agent + shared package + tests.
- ✅ `xcodebuild` builds both targets; agent registers as login item.

**Phase 1 — HID + diagnostics**
- HIDMonitor attaches/detaches on hot-plug, parses report `0x01`, shows the hex stream.
- **Bluetooth mode:** pair the Ergo U over Bluetooth, rerun `probe.sh`, and record its VID/PID, transport and report descriptor. Add a `DeviceProfile` per transport (match rules + report parser). Check whether the vendor collections (`0xFF01/0xFF02/0xFFBC`) also exist over BLE.
- HIDMonitor matches **both** transports, so the app works whichever mode is active and handles mode switches while running.
- Read-only `IOHIDDeviceGetReport(kIOHIDReportTypeFeature, 0x06)`; display bytes. **No SetReport in this phase.**
- ✅ Works in both 2.4 GHz and Bluetooth mode; switching modes while running is detected.
- ✅ Pressing each of the 6 buttons is logged; confirm which ones produce reports (expect 5) and whether the DPI button produces anything on report `0x02`/`0x04`.

**Phase 2 — Interception & actions**
- Event tap + device attribution (approach 1), ActionEngine with all v1 action types, JSON config.
- ✅ Back button → Mission Control on the Toad only; Magic Mouse is unaffected; added latency < 5 ms; nothing sticks if the agent crashes (a watchdog disables the tap).

**Phase 3 — UI**
- 3D view (placeholder model), inspector, shortcut recorder, code editor with Test, per-app profiles, menu bar, onboarding for permissions.
- ✅ The user can remap any button end-to-end without touching JSON.

**Phase 4 — Onboard protocol research (optional, gated)**
- Map feature report `0x06` with **reads only**: record values across DPI-button presses, after replugging, and in different modes, and diff them.
- Look for other Compx `0x3554` devices with public web/Windows configurators (some gaming-mouse brands use this vendor ID); if one exists, capture its traffic (USBPcap + Wireshark on Windows) and compare command shapes.
- **Writes only after** the command format is understood, the user explicitly approves, and a "restore defaults" path has been verified.
- ✅ A documented protocol (`docs/protocol.md`) — or a documented conclusion that it isn't safely reachable.

**Phase 5 — Polish**
- Real 3D model, gestures, profile import/export, app icon, notarized build.

---

## 6. Tools the user needs to install / provide

| Needed for | Tool | Required? |
|---|---|---|
| Building | **Xcode** (latest, full app, not just CLT) + `xcode-select -s` | Yes |
| Headless project gen | `brew install xcodegen` (and Homebrew itself) | Yes |
| Signing | Apple ID in Xcode (free personal team is enough for local use); paid Developer ID only for sharing/notarizing | Yes (free) |
| 3D model | **Blender** (free) | Phase 2+ |
| Photogrammetry | iPhone with LiDAR/Object Capture *or* just good photos | Optional |
| Protocol research | Windows PC/VM with USB passthrough, **USBPcap + Wireshark** | Phase 4 only |
| Testing | Keep the Toad dongle plugged in during dev; grant Input Monitoring + Accessibility to the built app and to the terminal/agent running tests | Yes |

Claude Code also needs permission to run `xcodebuild` and to read `toad-mouse/probe-output.txt`.

---

## 7. Open decisions for the user
1. App name (placeholder: ToadDeck).
2. 3D model route: A, B, or C-then-A.
3. Default mappings to ship (suggestion: back = Mission Control, forward = Show Desktop, middle = middle-click).
4. Whether phase 4 is worth the time, given there's no official driver to learn from.

## 8. Risks
- **Attribution accuracy:** timestamp correlation could misfire if both mice are used at once. Mitigation: tight window and the diagnostics view to verify it.
- **macOS permission churn:** every rebuild with a changing signature can reset TCC grants. Use a stable signing identity from day one.
- **Bluetooth latency/attribution:** BLE reports can arrive later than the CGEvent, so the attribution window may need to be set per transport.
- **Firmware writes (phase 4):** could leave the mouse misconfigured. Gated as described above.
