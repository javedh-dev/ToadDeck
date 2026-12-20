import SwiftUI
import AppKit

/// The app icon, drawn in code (like ScaleBar), so there are no image assets to keep in sync.
/// Used for the .icns at build time (`ToadDeck --make-iconset <dir>`) and for the logo in the sidebar.
enum AppIcon {
    static func image(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in draw(in: rect); return true }
    }

    static func draw(in r: NSRect) {
        let s = r.width
        // Tile: teal gradient squircle.
        let tile = r.insetBy(dx: s * 0.06, dy: s * 0.06)
        let path = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow(); sh.shadowColor = NSColor.black.withAlphaComponent(0.28); sh.shadowBlurRadius = s * 0.03; sh.shadowOffset = NSSize(width: 0, height: -s * 0.012)
        sh.set()
        NSColor(red: 0.07, green: 0.55, blue: 0.62, alpha: 1).setFill(); path.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors: [NSColor(red: 0.20, green: 0.78, blue: 0.72, alpha: 1), NSColor(red: 0.05, green: 0.42, blue: 0.60, alpha: 1)])!.draw(in: path, angle: -60)
        // Soft highlight on the upper half.
        NSGraphicsContext.saveGraphicsState(); path.addClip()
        NSGradient(colors: [NSColor.white.withAlphaComponent(0.22), NSColor.white.withAlphaComponent(0)])!
            .draw(in: NSRect(x: tile.minX, y: tile.midY, width: tile.width, height: tile.height / 2), angle: -90)
        NSGraphicsContext.restoreGraphicsState()

        // Mouse, top-down, leaning a little.
        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform(); t.translateX(by: s / 2, yBy: s / 2 - s * 0.01); t.rotate(byDegrees: -12); t.concat()
        let mw = s * 0.34, mh = s * 0.54
        let body = NSRect(x: -mw / 2, y: -mh / 2, width: mw, height: mh)
        let mouse = NSBezierPath(roundedRect: body, xRadius: mw * 0.5, yRadius: mw * 0.5)
        let sh2 = NSShadow(); sh2.shadowColor = NSColor.black.withAlphaComponent(0.35); sh2.shadowBlurRadius = s * 0.035; sh2.shadowOffset = NSSize(width: 0, height: -s * 0.018)
        NSGraphicsContext.saveGraphicsState(); sh2.set(); NSColor.white.setFill(); mouse.fill(); NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors: [NSColor.white, NSColor(white: 0.90, alpha: 1)])!.draw(in: mouse, angle: -90)

        let seam = NSColor(red: 0.04, green: 0.30, blue: 0.40, alpha: 0.35)
        seam.setStroke()
        let line = NSBezierPath(); line.lineWidth = max(1, s * 0.008)
        line.move(to: NSPoint(x: 0, y: mh / 2 - mw * 0.02)); line.line(to: NSPoint(x: 0, y: mh * 0.02)); line.stroke()
        let cross = NSBezierPath(); cross.lineWidth = max(1, s * 0.008)
        cross.move(to: NSPoint(x: -mw / 2 + mw * 0.02, y: mh * 0.02)); cross.line(to: NSPoint(x: mw / 2 - mw * 0.02, y: mh * 0.02)); cross.stroke()
        // Wheel.
        let ww = mw * 0.10, wh = mw * 0.26
        let wheel = NSBezierPath(roundedRect: NSRect(x: -ww / 2, y: mh * 0.20, width: ww, height: wh), xRadius: ww / 2, yRadius: ww / 2)
        NSColor(red: 0.05, green: 0.42, blue: 0.60, alpha: 1).setFill(); wheel.fill()
        // Thumb buttons on the left edge.
        for (i, y) in [mh * 0.06, -mh * 0.10].enumerated() {
            let p = NSBezierPath(roundedRect: NSRect(x: -mw / 2 - mw * 0.05, y: y - mh * 0.07, width: mw * 0.10, height: mh * 0.14), xRadius: mw * 0.05, yRadius: mw * 0.05)
            (i == 0 ? NSColor(red: 0.20, green: 0.78, blue: 0.72, alpha: 1) : NSColor(white: 0.82, alpha: 1)).setFill(); p.fill()
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    /// Writes the 10 PNGs `iconutil` needs.
    static func writeIconset(to dir: String) {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let specs: [(String, Int)] = [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128), ("128x128@2x", 256),
                                      ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)]
        for (name, px) in specs {
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                             isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { continue }
            rep.size = NSSize(width: px, height: px)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            draw(in: NSRect(x: 0, y: 0, width: px, height: px))
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/icon_\(name).png"))
        }
    }
}

enum AppSettings {
    /// Closing the window keeps ToadDeck running in the menu bar (and hides the Dock icon). Off = closing the window quits.
    static var closeToMenuBar: Bool {
        get { UserDefaults.standard.object(forKey: "closeToMenuBar") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "closeToMenuBar") }
    }
}
