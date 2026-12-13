// Draws the gallery's icon: four tiles, each a control (bars, a ring, a
// switch, a list), on a rounded square in a blue to indigo gradient. It
// writes examples/gallery/icon.png (512 points across, for the Dock and
// GTK) and examples/gallery/icon.ico (16, 32, 48 and 256, as PNG frames,
// for Windows' title bar and taskbar). Run from the repository's root:
//
//     swift tools/gallery-icon.swift
import AppKit

/// The icon drawn `size` pixels across.
func draw(_ size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    // Drawn on a 1024 grid, y up.
    let k = CGFloat(size) / 1024
    ctx.scaleBy(x: k, y: k)

    // The body: a rounded square, inset as a Mac's icons are, with a shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.3).cgColor)
    ctx.addPath(bodyPath)
    ctx.setFillColor(NSColor.black.cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(bodyPath)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
        NSColor(srgbRed: 0.24, green: 0.53, blue: 0.98, alpha: 1).cgColor,
        NSColor(srgbRed: 0.29, green: 0.24, blue: 0.80, alpha: 1).cgColor,
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    ctx.restoreGState()

    let white = NSColor.white
    func fill(_ r: CGRect, _ radius: CGFloat, _ alpha: CGFloat) {
        ctx.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
        ctx.setFillColor(white.withAlphaComponent(alpha).cgColor)
        ctx.fillPath()
    }

    // Four tiles, 300 across with a gap of 44, centered.
    let tile: CGFloat = 300
    let gap: CGFloat = 44
    let x0 = 512 - tile - gap / 2
    let y0 = 512 - tile - gap / 2
    let tiles = [
        CGRect(x: x0, y: y0 + tile + gap, width: tile, height: tile), // top left
        CGRect(x: x0 + tile + gap, y: y0 + tile + gap, width: tile, height: tile), // top right
        CGRect(x: x0, y: y0, width: tile, height: tile), // bottom left
        CGRect(x: x0 + tile + gap, y: y0, width: tile, height: tile), // bottom right
    ]
    for t in tiles { fill(t, 64, 0.16) }

    // Bars, rising.
    let b = tiles[0]
    for (i, h) in [0.45, 0.75, 0.6].enumerated() {
        let w: CGFloat = 48
        let x = b.minX + 66 + CGFloat(i) * (w + 30)
        fill(CGRect(x: x, y: b.minY + 70, width: w, height: CGFloat(h) * 170), 14, 1)
    }

    // A ring, two thirds round.
    let r = tiles[1]
    let center = CGPoint(x: r.midX, y: r.midY)
    ctx.setLineWidth(40)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(white.withAlphaComponent(0.35).cgColor)
    ctx.addArc(center: center, radius: 88, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.setStrokeColor(white.cgColor)
    ctx.addArc(center: center, radius: 88, startAngle: .pi / 2, endAngle: .pi / 2 - .pi * 4 / 3, clockwise: true)
    ctx.strokePath()

    // A switch, on.
    let s = tiles[2]
    let track = CGRect(x: s.midX - 96, y: s.midY - 52, width: 192, height: 104)
    fill(track, 52, 1)
    ctx.addEllipse(in: CGRect(x: track.maxX - 96, y: track.minY + 8, width: 88, height: 88))
    ctx.setFillColor(NSColor(srgbRed: 0.27, green: 0.38, blue: 0.89, alpha: 1).cgColor)
    ctx.fillPath()

    // A list: a lit row and two more.
    let l = tiles[3]
    fill(CGRect(x: l.minX + 46, y: l.minY + 176, width: 208, height: 56), 18, 1)
    fill(CGRect(x: l.minX + 46, y: l.minY + 112, width: 168, height: 28), 14, 0.6)
    fill(CGRect(x: l.minX + 46, y: l.minY + 64, width: 188, height: 28), 14, 0.6)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

/// An ICO holding `frames`, each a PNG `size` pixels across.
func ico(_ frames: [(Int, Data)]) -> Data {
    var out = Data()
    func u16(_ v: Int) { out.append(contentsOf: [UInt8(v & 0xff), UInt8(v >> 8 & 0xff)]) }
    func u32(_ v: Int) { u16(v & 0xffff); u16(v >> 16) }
    u16(0); u16(1); u16(frames.count)
    var offset = 6 + 16 * frames.count
    for (size, png) in frames {
        out.append(UInt8(size >= 256 ? 0 : size))
        out.append(UInt8(size >= 256 ? 0 : size))
        out.append(contentsOf: [0, 0])
        u16(1); u16(32)
        u32(png.count); u32(offset)
        offset += png.count
    }
    for (_, png) in frames { out.append(png) }
    return out
}

let dir = URL(fileURLWithPath: "examples/gallery")
try! draw(512).write(to: dir.appendingPathComponent("icon.png"))
try! ico([16, 32, 48, 256].map { ($0, draw($0)) }).write(to: dir.appendingPathComponent("icon.ico"))
