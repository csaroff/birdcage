import AppKit

enum MenuBarIcon {
    static func image(isBlocked: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            if !isBlocked {
                if let bird = NSImage(systemSymbolName: "bird", accessibilityDescription: "Birdcage unlocked") {
                    let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular)
                    let configured = bird.withSymbolConfiguration(config) ?? bird
                    let symbolRect = NSRect(x: 1, y: 1, width: 16, height: 16)
                    configured.draw(in: symbolRect)
                    return true
                }
                return false
            }

            // Locked: draw a crisp domed cage with vertical bars and a bird silhouette inside.
            NSColor.black.setStroke()
            NSColor.black.setFill()

            // Subtle bird silhouette inside the cage
            if let bird = NSImage(systemSymbolName: "bird.fill", accessibilityDescription: "Birdcage locked") {
                let config = NSImage.SymbolConfiguration(pointSize: 9.5, weight: .semibold)
                let configured = bird.withSymbolConfiguration(config) ?? bird
                configured.draw(
                    in: NSRect(x: 4.2, y: 2.8, width: 9.6, height: 9.6),
                    from: .zero,
                    operation: .sourceOver,
                    fraction: 0.72
                )
            }

            // Cage arch & base
            let cage = NSBezierPath()
            cage.lineWidth = 1.4
            cage.lineCapStyle = .round
            cage.lineJoinStyle = .round

            // Left wall -> top dome -> right wall -> bottom base
            cage.move(to: NSPoint(x: 2.5, y: 2.2))
            cage.line(to: NSPoint(x: 2.5, y: 9.5))
            cage.appendArc(
                withCenter: NSPoint(x: 9.0, y: 9.5),
                radius: 6.5,
                startAngle: 180,
                endAngle: 0,
                clockwise: true
            )
            cage.line(to: NSPoint(x: 15.5, y: 2.2))
            cage.close()
            cage.stroke()

            // Top hanging ring
            let ring = NSBezierPath(ovalIn: NSRect(x: 7.7, y: 15.6, width: 2.6, height: 2.0))
            ring.lineWidth = 1.1
            ring.stroke()

            // Three vertical cage bars
            ctx.setLineWidth(1.1)
            let bars: [(x: CGFloat, topY: CGFloat)] = [
                (6.0, 15.2),
                (9.0, 16.0),
                (12.0, 15.2),
            ]
            for bar in bars {
                let line = NSBezierPath()
                line.lineWidth = 1.1
                line.move(to: NSPoint(x: bar.x, y: 2.2))
                line.line(to: NSPoint(x: bar.x, y: bar.topY))
                line.stroke()
            }

            return true
        }
        img.isTemplate = true
        return img
    }
}
