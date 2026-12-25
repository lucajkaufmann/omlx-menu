import Cocoa

/// Menu bar item artwork. Every item is drawn as one template image of constant width, so the items
/// neither jitter when numbers change nor depend on how AppKit lays out an image next to a title.
enum MenuBarImage {
    enum Glyph {
        case none
        case text(String)
        case icon(String)
        /// Small filled triangle; dimmed while `active` is false.
        case triangle(pointingUp: Bool, active: Bool)
    }

    struct Row {
        let glyph: Glyph
        let text: String
    }

    private static let height: CGFloat = 22
    private static let leadingIconSize: CGFloat = 16
    private static let leadingIconGap: CGFloat = 4

    private static func drawTriangle(pointingUp: Bool, active: Bool, in rect: NSRect) {
        let path = NSBezierPath()
        if pointingUp {
            path.move(to: NSPoint(x: rect.minX, y: rect.minY))
            path.line(to: NSPoint(x: rect.maxX, y: rect.minY))
            path.line(to: NSPoint(x: rect.midX, y: rect.maxY))
        } else {
            path.move(to: NSPoint(x: rect.minX, y: rect.maxY))
            path.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
            path.line(to: NSPoint(x: rect.midX, y: rect.minY))
        }
        path.close()
        NSColor.black.withAlphaComponent(active ? 1 : 0.4).setFill()
        path.fill()
    }

    static func percent(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? "–"
    }

    /// - Parameters:
    ///   - leadingIcon: Lucide icon drawn at full height on the left, if any.
    ///   - glyphWidth: width reserved in front of each row's text for its arrow or mini icon.
    ///   - textWidth: width reserved for the text column (left-aligned, right next to the icon); sized for the longest expected string.
    static func make(leadingIcon: String?, rows: [Row], glyphWidth: CGFloat, textWidth: CGFloat, fontSize: CGFloat) -> NSImage {
        let gap: CGFloat = 3
        let rowsX = leadingIcon == nil ? 0 : leadingIconSize + leadingIconGap
        let size = NSSize(width: rowsX + glyphWidth + gap + textWidth, height: height)
        let font = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let lineHeight = ceil(font.ascender - font.descender)

        let image = NSImage(size: size, flipped: false) { _ in
            if let leadingIcon {
                LucideIcon.image(leadingIcon, pointSize: leadingIconSize)?
                    .draw(in: NSRect(x: 0, y: (height - leadingIconSize) / 2, width: leadingIconSize, height: leadingIconSize))
            }
            for (index, row) in rows.enumerated() {
                let y: CGFloat
                if rows.count == 1 {
                    y = (height - lineHeight) / 2
                } else {
                    y = height / 2 * CGFloat(rows.count - 1 - index) + 0.5
                }
                switch row.glyph {
                case .none: break
                case .text(let glyph):
                    NSAttributedString(string: glyph, attributes: attributes).draw(at: NSPoint(x: rowsX, y: y))
                case .triangle(let pointingUp, let active):
                    drawTriangle(pointingUp: pointingUp, active: active, in: NSRect(x: rowsX, y: y + (lineHeight - 7) / 2, width: 7, height: 7))
                case .icon(let icon):
                    let iconSize = lineHeight - 2
                    LucideIcon.image(icon, pointSize: iconSize)?
                        .draw(in: NSRect(x: rowsX, y: y + 1, width: iconSize, height: iconSize))
                }
                let text = NSAttributedString(string: row.text, attributes: attributes)
                text.draw(at: NSPoint(x: rowsX + glyphWidth + gap, y: y))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
