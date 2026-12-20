import Foundation
import IOKit

/// An external mouse, as described by the system registry. Reading the registry opens no device and needs no permission.
public struct ConnectedMouse: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let transport: String
    public let buttonCount: Int           // as the mouse declares it, including left and right

    public init(id: String, name: String, transport: String, buttonCount: Int) {
        self.id = id; self.name = name; self.transport = transport; self.buttonCount = buttonCount
    }

    /// A receiver reports its own name, not the mouse paired with it.
    public var isReceiver: Bool {
        let n = name.lowercased()
        return n.contains("receiver") || n.contains("dongle") || n.hasPrefix("2.4g")
    }

    /// What to call the mouse until the user renames it.
    public var suggestedName: String {
        if id.hasPrefix("13652:64512:") { return "Toad mouse" }      // 0x3554:0xFC00, the Toad's receiver
        return isReceiver ? "Wireless mouse" : name
    }

    public var connection: String {
        if isReceiver { return "2.4 GHz receiver" }
        return transport.hasPrefix("Bluetooth") ? "Bluetooth" : transport
    }

    /// Short form for a badge.
    public var connectionBadge: String { isReceiver ? "2.4 GHz" : connection }

    /// The buttons that can be given actions.
    public var buttons: [MouseButton] { (2..<max(2, min(buttonCount, 32))).compactMap(MouseButton.init(number:)) }

    public static func connected() -> [ConnectedMouse] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOHIDDevice"), &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }
        var found: [String: ConnectedMouse] = [:]
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, nil, 0)?.takeRetainedValue()
            }
            guard property("Built-In") as? Bool != true,                  // the trackpad
                  let descriptor = property("ReportDescriptor") as? Data,
                  let count = buttonCount(inDescriptor: [UInt8](descriptor)) else { continue }
            let name = property("Product") as? String ?? "Mouse"
            let id = "\(property("VendorID") as? Int ?? 0):\(property("ProductID") as? Int ?? 0):\(name)"
            if count > found[id]?.buttonCount ?? -1 {
                found[id] = ConnectedMouse(id: id, name: name, transport: property("Transport") as? String ?? "", buttonCount: count)
            }
        }
        return found.values.sorted { ($0.buttonCount, $1.name) > ($1.buttonCount, $0.name) }
    }

    /// Highest button number declared inside a mouse or pointer collection; nil if the device has neither.
    static func buttonCount(inDescriptor bytes: [UInt8]) -> Int? {
        var i = 0, page = 0, depth = 0
        var usages: [Int] = []
        var mouseDepth: Int?
        var best: Int?
        while i < bytes.count {
            let prefix = bytes[i]
            if prefix == 0xFE {                                          // long item
                i += 3 + (i + 1 < bytes.count ? Int(bytes[i + 1]) : 0); continue
            }
            let size = [0, 1, 2, 4][Int(prefix & 3)]
            guard i + 1 + size <= bytes.count else { break }
            let value = (0..<size).reduce(0) { $0 | Int(bytes[i + 1 + $1]) << (8 * $1) }
            switch prefix & 0xFC {
            case 0x04: page = value
            case 0x08:                                                   // Usage
                usages.append(value)
                if mouseDepth != nil, page == 9 { best = max(best ?? 0, value) }
            case 0x28: if mouseDepth != nil, page == 9 { best = max(best ?? 0, value) }   // Usage Maximum
            case 0xA0:                                                   // Collection
                depth += 1
                if mouseDepth == nil, value == 1, page == 1, usages.last == 2 || usages.last == 1 {
                    mouseDepth = depth
                    best = best ?? 0
                }
                usages = []
            case 0xC0:                                                   // End Collection
                if mouseDepth == depth { mouseDepth = nil }
                depth -= 1
                usages = []
            case 0x80, 0x90, 0xB0: usages = []                           // Input, Output, Feature
            default: break
            }
            i += 1 + size
        }
        return best
    }
}
