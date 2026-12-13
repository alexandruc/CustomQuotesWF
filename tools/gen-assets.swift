// Generates the Stoic-layout bitmap assets:
//   ring_white.png / ring_black.png  chapter ring (24h numerals + odd-hour dots)
//   arclabels.png                    red "NO-FLY TIME ·" + cyan "ALT TZ" arc labels
//   *_w.png / *_b.png                white/black 24px metric icons for API 4+
//   resources-legacy/*_16.png        the same icons at 16px for pre-API-4 devices
// and /tmp/stoic_preview.png at the fr970 size for eyeballing proportions.
//
// Run from the project root:  swift tools/gen-assets.swift
// Uses Roboto Condensed (OFL) from tools/fonts/, registered at runtime only.

import AppKit
import CoreText

let outDir = "resources/drawables"
let canvas = 1024.0          // ring/label design space (scaled at runtime)
let iconSize = 24.0
let fontURL = URL(fileURLWithPath: "tools/fonts/RobotoCondensed[wght].ttf")
CTFontManagerRegisterFontsForURL(fontURL as CFURL, .process, nil)
let bold = NSFont(name: "RobotoCondensed-Bold", size: 88)!
let boldSmall = NSFont(name: "RobotoCondensed-Bold", size: 36)!

let white = NSColor.white
let black = NSColor.black
let red = NSColor(calibratedRed: 1, green: 0, blue: 0, alpha: 1)
let cyan = NSColor(calibratedRed: 0, green: 1, blue: 1, alpha: 1)

func makeRep(_ w: Double, _ h: Double) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w), pixelsHigh: Int(h),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: w, height: h)
    return rep
}

// Renders with a y-up (AppKit) context so text stays upright.
func render(_ w: Double, _ h: Double, _ path: String, _ draw: (NSGraphicsContext) -> Void) -> NSBitmapImageRep {
    let rep = makeRep(w, h)
    let g = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = g
    draw(g)
    NSGraphicsContext.restoreGraphicsState()
    if !path.isEmpty {
        let data = rep.representation(using: .png, properties: [:])!
        try! data.write(to: URL(fileURLWithPath: path))
    }
    return rep
}

func textSize(_ s: String, _ f: NSFont, _ tracking: CGFloat = 0) -> NSSize {
    let attrs: [NSAttributedString.Key: Any] = [.font: f, .kern: tracking]
    return (s as NSString).size(withAttributes: attrs)
}

func drawText(_ g: NSGraphicsContext, _ s: String, _ f: NSFont, _ color: NSColor,
              _ cx: CGFloat, _ cy: CGFloat, _ rotation: CGFloat, _ tracking: CGFloat = 0) {
    let attrs: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: color, .kern: tracking]
    let sz = textSize(s, f, tracking)
    let cg = g.cgContext
    cg.saveGState()
    cg.translateBy(x: cx, y: cy)
    cg.rotate(by: rotation)
    (s as NSString).draw(at: NSPoint(x: -sz.width / 2, y: -sz.height / 2), withAttributes: attrs)
    cg.restoreGState()
}

// ---- chapter ring -------------------------------------------------------
let numerals = [24, 22, 20, 18, 16, 14, 12, 10, 8, 6, 4]   // 02 replaced by the status arc
let numeralRadius = 445.0
let dotRadius = 460.0
let labelRadius = 481.0
let labelStart = 8.0 * Double.pi / 180.0

func renderRing(_ color: NSColor, _ path: String) -> NSBitmapImageRep {
    render(canvas, canvas, path) { g in
        let c = canvas / 2
        for h in numerals {
            let a = Double(h % 24) * 15.0 * Double.pi / 180.0
            let x = c + numeralRadius * sin(a)
            let y = c + numeralRadius * cos(a)
            drawText(g, String(format: "%02d", h), bold, color, x, y, -a)
        }
        // small squares at the odd hours, except where the status arc sits
        for h in stride(from: 1, to: 24, by: 2) {
            let deg = Double(h) * 15.0
            if deg > 0 && deg < 60 { continue }
            let a = deg * Double.pi / 180.0
            let s = 7.0
            let x = c + dotRadius * sin(a) - s / 2
            let y = c + dotRadius * cos(a) - s / 2
            color.setFill()
            NSBezierPath(rect: NSRect(x: x, y: y, width: s, height: s)).fill()
        }
    }
}

// ---- arc labels ---------------------------------------------------------
func renderArcLabels(_ path: String) -> NSBitmapImageRep {
    let segments: [(String, NSColor)] = [("NO-FLY TIME ·", red), (" ALT TZ", cyan)]
    let tracking: CGFloat = 1.2
    return render(canvas, canvas, path) { g in
        let c = canvas / 2
        var cum = 0.0   // arc length (px at labelRadius)
        for (s, color) in segments {
            for ch in s {
                let w = textSize(String(ch), boldSmall, tracking).width
                let a = labelStart + (cum + Double(w) / 2) / labelRadius
                let x = c + labelRadius * sin(a)
                let y = c + labelRadius * cos(a)
                drawText(g, String(ch), boldSmall, color, x, y, -a, tracking)
                cum += Double(w)
            }
        }
        print("arc labels span: 8.0° .. \(8.0 + cum / labelRadius * 180 / Double.pi)°")
    }
}

// ---- icons --------------------------------------------------------------
func renderIcon(_ file: String, _ color: NSColor, _ px: Double, _ draw: (CGContext) -> Void) {
    render(px, px, file) { g in
        let cg = g.cgContext
        cg.translateBy(x: 0, y: px)
        cg.scaleBy(x: px / 96.0, y: -px / 96.0)   // y-down, 96px design space
        color.setFill()
        color.setStroke()
        draw(cg)
    }
}

func circle(_ cg: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    cg.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
}

func roundedLine(_ cg: CGContext, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ w: CGFloat) {
    cg.setLineWidth(w)
    cg.setLineCap(.round)
    cg.move(to: CGPoint(x: x1, y: y1))
    cg.addLine(to: CGPoint(x: x2, y: y2))
    cg.strokePath()
}

func cloudPath(_ cg: CGContext, _ dx: CGFloat, _ dy: CGFloat) {
    // solid cloud: three lobes over a flat base
    circle(cg, 38 + dx, 46 + dy, 15)
    circle(cg, 57 + dx, 40 + dy, 19)
    circle(cg, 74 + dx, 49 + dy, 12)
    cg.fill(CGRect(x: 23 + dx, y: 49 + dy, width: 63, height: 15))
}

func sunPath(_ cg: CGContext, _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
    circle(cg, cx, cy, r)
    for i in 0..<8 {
        let a = CGFloat(i) * CGFloat.pi / 4
        roundedLine(cg, cx + (r + 3) * cos(a), cy + (r + 3) * sin(a),
                    cx + (r + 9) * cos(a), cy + (r + 9) * sin(a), 4.5)
    }
}

func moonPath(_ cg: CGContext, _ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
    // crescent via even-odd: outer disc minus an offset disc
    let outer = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil)
    let inner = CGPath(ellipseIn: CGRect(x: cx - r + 0.55 * r, y: cy - r - 0.10 * r,
                                         width: 2 * r, height: 2 * r), transform: nil)
    let m = CGMutablePath()
    m.addPath(outer)
    m.addPath(inner)
    cg.addPath(m)
    cg.fillPath(using: .evenOdd)
}

func boltPath(_ cg: CGContext, _ cx: CGFloat, _ cy: CGFloat, _ s: CGFloat) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: cx + 0.10 * s, y: cy - 0.55 * s))
    p.addLine(to: CGPoint(x: cx - 0.38 * s, y: cy + 0.10 * s))
    p.addLine(to: CGPoint(x: cx - 0.02 * s, y: cy + 0.10 * s))
    p.addLine(to: CGPoint(x: cx - 0.16 * s, y: cy + 0.58 * s))
    p.addLine(to: CGPoint(x: cx + 0.40 * s, y: cy - 0.12 * s))
    p.addLine(to: CGPoint(x: cx + 0.04 * s, y: cy - 0.12 * s))
    p.closeSubpath()
    cg.addPath(p)
    cg.fillPath()
}

func footprintPath(_ cg: CGContext) {
    // sole + heel of a bare footprint
    let sole = CGRect(x: 30, y: 14, width: 30, height: 44)
    cg.fillEllipse(in: sole)
    cg.fillEllipse(in: CGRect(x: 35, y: 58, width: 22, height: 26))
    // toes
    circle(cg, 33, 12, 4.2)
    circle(cg, 44, 9, 4.6)
    circle(cg, 55, 11, 4.0)
}

func drawWeather(_ kind: String, _ cg: CGContext) {
    switch kind {
    case "sun": sunPath(cg, 48, 48, 20)
    case "moon": moonPath(cg, 52, 47, 26)
    case "cloud": cloudPath(cg, 0, 6)
    case "partly_day":
        sunPath(cg, 38, 33, 15)
        cloudPath(cg, 4, 14)
    case "partly_night":
        moonPath(cg, 34, 28, 17)
        cloudPath(cg, 4, 14)
    case "rain":
        cloudPath(cg, 0, 0)
        for x in [34.0, 48.0, 62.0] {
            roundedLine(cg, CGFloat(x), 70, CGFloat(x) - 3, 80, 4.5)
        }
    case "snow":
        cloudPath(cg, 0, 0)
        for x in [34.0, 48.0, 62.0] { circle(cg, CGFloat(x), 75, 4) }
    case "storm":
        cloudPath(cg, 0, -4)
        boltPath(cg, 50, 70, 20)
    case "fog":
        for (i, y) in [38.0, 50.0, 62.0].enumerated() {
            roundedLine(cg, CGFloat(18 + i * 4), CGFloat(y), CGFloat(78 - i * 4), CGFloat(y), 6)
        }
    case "wind":
        roundedLine(cg, 16, 40, 62, 40, 6)
        roundedLine(cg, 24, 52, 78, 52, 6)
        roundedLine(cg, 16, 64, 54, 64, 6)
    default: break
    }
}

// ---- generate -----------------------------------------------------------
try! FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
_ = renderRing(white, "\(outDir)/ring_white.png")
_ = renderRing(black, "\(outDir)/ring_black.png")
_ = renderArcLabels("\(outDir)/arclabels.png")

let legacyDir = "resources-legacy"
try! FileManager.default.createDirectory(atPath: legacyDir, withIntermediateDirectories: true)

func suf(_ c: NSColor) -> String { c == white ? "w" : "b" }

for (kind, color) in [("steps", white), ("steps", black), ("bolt", white), ("bolt", black)] {
    let draw: (CGContext) -> Void = { cg in
        if kind == "steps" { footprintPath(cg) } else { boltPath(cg, 48, 48, 30) }
    }
    renderIcon("\(outDir)/\(kind)_\(suf(color)).png", color, iconSize, draw)
    renderIcon("\(legacyDir)/\(kind)_\(suf(color))_16.png", color, 16, draw)
}
for kind in ["sun", "moon", "cloud", "partly_day", "partly_night", "rain", "snow", "storm", "fog", "wind"] {
    for color in [white, black] {
        let draw: (CGContext) -> Void = { cg in drawWeather(kind, cg) }
        renderIcon("\(outDir)/wx_\(kind)_\(suf(color)).png", color, iconSize, draw)
        renderIcon("\(legacyDir)/wx_\(kind)_\(suf(color))_16.png", color, 16, draw)
    }
}

// ---- preview at fr970 size ---------------------------------------------
// Mirrors the planned view proportions so the ring/label geometry can be
// checked before the Monkey C side exists.
let W = 454.0
let preview = render(W, W, "/tmp/stoic_preview.png") { g in
    NSColor.black.setFill()
    g.cgContext.fill(CGRect(x: 0, y: 0, width: W, height: W))
    if let ring = NSImage(contentsOfFile: "\(outDir)/ring_white.png") {
        g.cgContext.draw(ring.cgImage(forProposedRect: nil, context: nil, hints: nil)!,
                         in: CGRect(x: 0, y: 0, width: W, height: W))
    }
    if let labels = NSImage(contentsOfFile: "\(outDir)/arclabels.png") {
        g.cgContext.draw(labels.cgImage(forProposedRect: nil, context: nil, hints: nil)!,
                         in: CGRect(x: 0, y: 0, width: W, height: W))
    }
    let dateFont = NSFont(name: "RobotoCondensed-Bold", size: 29)!
    drawText(g, "THU 8 JAN", dateFont, white, W / 2, W - 66, 0, 1.5)
    let timeFont = NSFont(name: "RobotoCondensed-Bold", size: 118)!
    drawText(g, "20:40", timeFont, white, W / 2, W - 124, 0, 2)
    white.setFill()
    for y in [176.0, 214.0] {
        g.cgContext.fill(CGRect(x: W * 0.13, y: W - y, width: W * 0.74, height: 1.2))
    }
    let valueFont = NSFont(name: "RobotoCondensed-Bold", size: 24)!
    drawText(g, "12°", valueFont, white, W * 0.25 + 12, W - 195, 0)
    drawText(g, "7,420", valueFont, white, W * 0.5 + 12, W - 195, 0)
    drawText(g, "100%", valueFont, white, W * 0.75 + 12, W - 195, 0)
    if let icon = NSImage(contentsOfFile: "\(outDir)/wx_partly_night_w.png") {
        g.cgContext.draw(icon.cgImage(forProposedRect: nil, context: nil, hints: nil)!,
                         in: CGRect(x: W * 0.25 - 26, y: W - 205, width: 24, height: 24))
    }
    if let icon = NSImage(contentsOfFile: "\(outDir)/steps_w.png") {
        g.cgContext.draw(icon.cgImage(forProposedRect: nil, context: nil, hints: nil)!,
                         in: CGRect(x: W * 0.5 - 26, y: W - 205, width: 24, height: 24))
    }
    if let icon = NSImage(contentsOfFile: "\(outDir)/bolt_w.png") {
        g.cgContext.draw(icon.cgImage(forProposedRect: nil, context: nil, hints: nil)!,
                         in: CGRect(x: W * 0.75 - 26, y: W - 205, width: 24, height: 24))
    }
    let quoteFont = NSFont(name: "RobotoCondensed-Regular", size: 24)!
    let lines = ["Man is disturbed not by", "things, but by the views he", "takes of them."]
    for (i, line) in lines.enumerated() {
        drawText(g, line, quoteFont, white, W / 2, W - (254 + Double(i) * 25), 0)
    }
}
print("assets written to \(outDir); preview at /tmp/stoic_preview.png")
