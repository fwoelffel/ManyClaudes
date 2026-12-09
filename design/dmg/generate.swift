// Draws the disk image window background: an arrow from the app to Applications.
// Run `swift design/dmg/generate.swift`; it writes Resources/dmg/background.png and background@2x.png.
// The icon positions in scripts/dmg/settings.py must match iconY, appX and applicationsX below.
import AppKit

let width: CGFloat = 560, height: CGFloat = 340
let iconY: CGFloat = 150            // icon centres, from the top
let appX: CGFloat = 140, applicationsX: CGFloat = 420

let accent = NSColor(srgbRed: 0x7C / 255, green: 0x83 / 255, blue: 0xF7 / 255, alpha: 1)  // front avatar
let caption = NSColor(srgbRed: 0x33 / 255, green: 0x36 / 255, blue: 0x5A / 255, alpha: 0.75)

func render(scale: CGFloat, to url: URL) throws {
  let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  rep.size = NSSize(width: width, height: height)  // 72 dpi at 1x, 144 dpi at 2x

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  defer { NSGraphicsContext.restoreGraphicsState() }

  // Flip so y runs down, like Finder's icon positions.
  let transform = NSAffineTransform()
  transform.translateX(by: 0, yBy: height)
  transform.scaleX(by: 1, yBy: -1)
  transform.concat()

  NSGradient(
    starting: NSColor(srgbRed: 0.98, green: 0.98, blue: 1.0, alpha: 1),
    ending: NSColor(srgbRed: 0.93, green: 0.93, blue: 0.97, alpha: 1))!
    .draw(in: NSRect(x: 0, y: 0, width: width, height: height), angle: 90)

  // A gentle arc between the icons, clear of their 128 px squares.
  let start = NSPoint(x: appX + 84, y: iconY), end = NSPoint(x: applicationsX - 92, y: iconY)
  let arc = NSBezierPath()
  arc.move(to: start)
  arc.curve(to: end, controlPoint1: NSPoint(x: start.x + 30, y: iconY - 26),
            controlPoint2: NSPoint(x: end.x - 30, y: iconY - 26))
  arc.lineWidth = 5
  arc.lineCapStyle = .round
  accent.setStroke()
  arc.stroke()

  // Arrowhead along the arc's final tangent (pointing down-right toward `end`).
  let angle = atan2(26.0, 30.0)
  let head = NSBezierPath()
  for side: CGFloat in [-1, 1] {
    let a = angle + side * .pi / 5
    head.move(to: end)
    head.line(to: NSPoint(x: end.x - 16 * cos(a), y: end.y - 16 * sin(a)))
  }
  head.lineWidth = 5
  head.lineCapStyle = .round
  head.lineJoinStyle = .round
  head.stroke()

  let paragraph = NSMutableParagraphStyle()
  paragraph.alignment = .center
  let text = "Drag ManyClaudes to Applications to install it" as NSString
  let attributes: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 13, weight: .medium),
    .foregroundColor: caption,
    .paragraphStyle: paragraph,
  ]
  // Flipped context: draw the text in a flipped image so it is not upside down.
  NSGraphicsContext.current!.saveGraphicsState()
  let flipBack = NSAffineTransform()
  flipBack.translateX(by: 0, yBy: height - 40)
  flipBack.scaleX(by: 1, yBy: -1)
  flipBack.concat()
  text.draw(in: NSRect(x: 0, y: -18, width: width, height: 20), withAttributes: attributes)
  NSGraphicsContext.current!.restoreGraphicsState()

  try rep.representation(using: .png, properties: [:])!.write(to: url)
}

let out = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
  .appendingPathComponent("../../Resources/dmg").standardized
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
try render(scale: 1, to: out.appendingPathComponent("background.png"))
try render(scale: 2, to: out.appendingPathComponent("background@2x.png"))
print("Wrote \(out.path)/background.png and background@2x.png")
