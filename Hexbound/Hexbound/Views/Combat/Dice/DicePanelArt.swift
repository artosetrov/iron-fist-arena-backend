//
//  DicePanelArt.swift
//  Hexbound
//
//  The inner panel of a die face, drawn in code so attack and guard read the
//  same on every frame skin:
//    • attack — deep crimson, crossed swords watermark
//    • guard  — steel blue, shield watermark
//  One renderer for both the 3D face textures (DiceFaceArt) and the 2D die
//  (DiceDieView), so the two never drift apart. No glow is baked in; rune
//  highlights stay where they were (emissive in 3D, shadow in 2D).
//

import UIKit

@MainActor
enum DicePanelArt {
    private static var cache: [String: UIImage] = [:]

    /// Panel image `side` pixels square (scale 1). Cached per kind and size.
    static func image(kind: DiceKind, side: CGFloat) -> UIImage {
        let px = max(8, side.rounded())
        let key = "\(kind.rawValue)|\(Int(px))"
        if let hit = cache[key] { return hit }
        let image = render(kind: kind, side: px)
        cache[key] = image
        return image
    }

    // MARK: - Drawing

    private static func colors(_ kind: DiceKind) -> (centre: UIColor, edge: UIColor) {
        kind == .attack
            ? (UIColor(red: 0.59, green: 0.13, blue: 0.12, alpha: 1), UIColor(red: 0.19, green: 0.04, blue: 0.05, alpha: 1))
            : (UIColor(red: 0.18, green: 0.36, blue: 0.55, alpha: 1), UIColor(red: 0.05, green: 0.09, blue: 0.16, alpha: 1))
    }

    private static func render(kind: DiceKind, side: CGFloat) -> UIImage {
        let size = CGSize(width: side, height: side)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let clip = UIBezierPath(roundedRect: rect, cornerRadius: side * 0.07)
            clip.addClip()

            // Radial fill, lighter in the middle where the emblem sits.
            let (centre, edge) = colors(kind)
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: [centre.cgColor, edge.cgColor] as CFArray,
                                         locations: [0, 1]) {
                let mid = CGPoint(x: side / 2, y: side / 2)
                cg.drawRadialGradient(gradient, startCenter: mid, startRadius: 0,
                                      endCenter: mid, endRadius: side * 0.72,
                                      options: [.drawsAfterEndLocation])
            }

            // Watermark: bone fill, ink outline, both faint.
            let fill = UIColor(red: 1, green: 0.92, blue: 0.78, alpha: 0.24)
            let ink = UIColor(white: 0, alpha: 0.35)
            let line = max(1, side * 0.012)
            if kind == .attack {
                for angle in [CGFloat.pi / 4.5, -CGFloat.pi / 4.5] {
                    let path = swordPath(length: side * 0.95)
                    path.apply(CGAffineTransform(rotationAngle: angle))
                    path.apply(CGAffineTransform(translationX: side / 2, y: side / 2))
                    fill.setFill(); path.fill()
                    ink.setStroke(); path.lineWidth = line; path.stroke()
                }
            } else {
                let path = shieldPath(side: side * 0.92)
                path.apply(CGAffineTransform(translationX: side / 2, y: side / 2 - side * 0.02))
                fill.setFill(); path.fill()
                ink.setStroke(); path.lineWidth = line; path.stroke()
                let cross = UIBezierPath()
                cross.move(to: CGPoint(x: side / 2, y: side * 0.08))
                cross.addLine(to: CGPoint(x: side / 2, y: side * 0.94))
                cross.move(to: CGPoint(x: side * 0.12, y: side * 0.40))
                cross.addLine(to: CGPoint(x: side * 0.88, y: side * 0.40))
                cross.lineWidth = line
                ink.setStroke(); cross.stroke()
            }

            // Inner shadow along the rim so the panel sits inside the frame.
            cg.saveGState()
            let rim = UIBezierPath(rect: rect.insetBy(dx: -side, dy: -side))
            rim.append(UIBezierPath(roundedRect: rect, cornerRadius: side * 0.07))
            rim.usesEvenOddFillRule = true
            cg.setShadow(offset: .zero, blur: side * 0.08, color: UIColor(white: 0, alpha: 0.75).cgColor)
            UIColor.black.setFill()
            rim.fill()
            cg.restoreGState()
        }
    }

    /// A straight sword pointing up, centred on the origin.
    private static func swordPath(length l: CGFloat) -> UIBezierPath {
        let w = l * 0.06
        let path = UIBezierPath()
        path.move(to: CGPoint(x: -w, y: -l * 0.50))          // blade
        path.addLine(to: CGPoint(x: 0, y: -l * 0.62))
        path.addLine(to: CGPoint(x: w, y: -l * 0.50))
        path.addLine(to: CGPoint(x: w, y: l * 0.18))
        path.addLine(to: CGPoint(x: -w, y: l * 0.18))
        path.close()
        path.append(UIBezierPath(rect: CGRect(x: -l * 0.20, y: l * 0.18, width: l * 0.40, height: l * 0.06)))   // guard
        path.append(UIBezierPath(rect: CGRect(x: -w * 0.7, y: l * 0.24, width: w * 1.4, height: l * 0.18)))     // grip
        path.append(UIBezierPath(ovalIn: CGRect(x: -l * 0.05, y: l * 0.42, width: l * 0.10, height: l * 0.10))) // pommel
        return path
    }

    /// A heater shield, centred on the origin.
    private static func shieldPath(side s: CGFloat) -> UIBezierPath {
        let half = s * 0.42
        let top = -s * 0.45, shoulder = s * 0.02, tip = s * 0.52
        let path = UIBezierPath()
        path.move(to: CGPoint(x: -half, y: top))
        path.addLine(to: CGPoint(x: half, y: top))
        path.addLine(to: CGPoint(x: half, y: shoulder))
        path.addQuadCurve(to: CGPoint(x: 0, y: tip), controlPoint: CGPoint(x: half, y: tip * 0.85))
        path.addQuadCurve(to: CGPoint(x: -half, y: shoulder), controlPoint: CGPoint(x: -half, y: tip * 0.85))
        path.close()
        return path
    }
}
