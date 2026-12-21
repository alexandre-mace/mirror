import AppKit

/// Miroir à main tracé dans un carré de 18 pt, au trait comme les bibliothèques d'icônes :
/// un ovale, un manche, et le reflet en deux traits obliques parallèles, un court près du bord
/// et un long au milieu, séparés (la convention de l'icône « mirror-round » de Lucide).
public enum HandMirror {
    public static func draw(in rect: NSRect, color: NSColor, lineWidth: CGFloat = 1.5) {
        let s = rect.width / 18
        func p(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        func line(_ a: NSPoint, _ b: NSPoint, _ width: CGFloat) {
            let path = NSBezierPath()
            path.move(to: a)
            path.line(to: b)
            path.lineWidth = width * s
            path.lineCapStyle = .round
            path.stroke()
        }
        color.set()
        let oval = NSBezierPath(ovalIn: NSRect(x: rect.minX + 4 * s, y: rect.minY + 6 * s, width: 10 * s, height: 11 * s))
        oval.lineWidth = lineWidth * s
        oval.stroke()
        line(p(9, 5.2), p(9, 1.4), lineWidth * 1.35)
        line(p(7.8, 13.6), p(6.8, 12.6), lineWidth * 0.85)
        line(p(10.9, 13.1), p(7.2, 9.4), lineWidth * 0.85)
    }
}
