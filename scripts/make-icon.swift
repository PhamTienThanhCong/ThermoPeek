// Draws the ThermoPeek icon.
//   swift scripts/make-icon.swift
// Writes Resources/AppIcon.icns and docs/images/icon.png. To change the design, replace `drawIcon`.
import AppKit

let space = CGColorSpace(name: CGColorSpace.sRGB)!

// MARK: The design

/// One white mark on one flat colour: a thermometer with the mercury cut out of it. Nothing else, so it stays crisp at 16 points.
/// The canvas is 1024 points, origin at the bottom left. The standard macOS tile is 824 wide, with a margin for its shadow.
func drawIcon(_ pixels: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) / 1024
    ctx.scaleBy(x: scale, y: scale)

    ctx.setShadow(offset: CGSize(width: 0, height: -10 * scale), blur: 24 * scale, color: color(0x000000, 0.25))
    ctx.addPath(CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185,
                       transform: nil))
    ctx.setFillColor(color(0xFF5A1F))
    ctx.fillPath()

    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    let glass = thermometer(base: 194, height: 636, tube: 174, bulb: 300)
    let mercury = thermometer(base: 244, height: 402, tube: 74, bulb: 200)
    ctx.addPath(glass.subtracting(mercury))
    ctx.setFillColor(color(0xFFFFFF))
    ctx.fillPath()
    return ctx.makeImage()!
}

/// A round-topped tube standing in a disc, centred on the canvas. `base` is the lowest point, `tube` and `bulb` are widths.
func thermometer(base: CGFloat, height: CGFloat, tube: CGFloat, bulb: CGFloat) -> CGPath {
    let middle = base + bulb / 2
    let stem = CGPath(roundedRect: CGRect(x: 512 - tube / 2, y: middle - tube / 2, width: tube, height: base + height - middle + tube / 2),
                      cornerWidth: tube / 2, cornerHeight: tube / 2, transform: nil)
    return stem.union(CGPath(ellipseIn: CGRect(x: 512 - bulb / 2, y: base, width: bulb, height: bulb), transform: nil))
}

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

// MARK: Files

func writePNG(_ pixels: Int, to url: URL) throws {
    try NSBitmapImageRep(cgImage: drawIcon(pixels)).representation(using: .png, properties: [:])!.write(to: url)
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("ThermoPeek-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }
// No 16 or 32-pixel images: macOS 26 puts a grey plate behind icons that contain them.
try writePNG(64, to: iconset.appendingPathComponent("icon_32x32@2x.png"))
for points in [128, 256, 512] {
    try writePNG(points, to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try writePNG(points * 2, to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }

let images = root.appendingPathComponent("docs/images")
try FileManager.default.createDirectory(at: images, withIntermediateDirectories: true)
try writePNG(256, to: images.appendingPathComponent("icon.png"))
print("Wrote Resources/AppIcon.icns and docs/images/icon.png")
