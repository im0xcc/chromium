#!/usr/bin/env swift
// Generates and replaces all Chromium Lite Client icons for macOS from a single
// 1024x1024 full-bleed master PNG/JPG image (zero third-party dependencies).
//
// Usage:
//   swift tools/lite_client/update_icons.swift [path/to/master_fullbleed.png]

import AppKit
import CoreGraphics
import CoreText
import Foundation

let args = CommandLine.arguments
let srcRoot = FileManager.default.currentDirectoryPath
let masterPath = args.count > 1
    ? args[1]
    : "\(srcRoot)/tools/lite_client/icon_source/master_fullbleed.png"

func readBrandShortName() -> String {
    let brandingPath = "\(srcRoot)/chrome/app/theme/chromium/BRANDING"
    if let content = try? String(contentsOfFile: brandingPath, encoding: .utf8) {
        for line in content.split(separator: "\n") {
            if line.hasPrefix("PRODUCT_SHORTNAME=") {
                return String(line.dropFirst("PRODUCT_SHORTNAME=".count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
    }
    return "Chromium"
}
let brandName = args.count > 2 ? args[2] : readBrandShortName()

guard let nsImage = NSImage(contentsOfFile: masterPath),
      let masterCG = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fputs("ERROR: Failed to load master image at \(masterPath)\n", stderr)
    exit(1)
}

func makeContext(width: Int, height: Int) -> CGContext {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(
        data: nil,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: bitmapInfo
    ) else {
        fputs("ERROR: Failed to create CGContext \(width)x\(height)\n", stderr)
        exit(1)
    }
    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    return ctx
}

func savePNG(_ image: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path)
    let dir = url.deletingLastPathComponent()
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
        fputs("ERROR: Cannot create PNG destination at \(path)\n", stderr)
        exit(1)
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        fputs("ERROR: Failed to finalize PNG at \(path)\n", stderr)
        exit(1)
    }
}

/// Builds a smooth Apple-style superellipse (squircle) path inside `rect`.
func squirclePath(in rect: CGRect, exponent n: CGFloat = 4.6) -> CGPath {
    let path = CGMutablePath()
    let cx = rect.midX
    let cy = rect.midY
    let rx = rect.width / 2.0
    let ry = rect.height / 2.0
    let steps = 360
    for i in 0...steps {
        let theta = CGFloat(i) * 2.0 * .pi / CGFloat(steps)
        let cosT = cos(theta)
        let sinT = sin(theta)
        let x = cx + rx * (cosT >= 0 ? 1 : -1) * pow(abs(cosT), 2.0 / n)
        let y = cy + ry * (sinT >= 0 ? 1 : -1) * pow(abs(sinT), 2.0 / n)
        if i == 0 {
            path.move(to: CGPoint(x: x, y: y))
        } else {
            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
    path.closeSubpath()
    return path
}

/// Renders a 1024x1024 macOS app icon with standard ~10% outer canvas padding,
/// Apple squircle silhouette, subtle drop shadow, and subtle inner rim light.
func renderMacSquircleMaster(from source: CGImage) -> CGImage {
    let size = 1024
    let ctx = makeContext(width: size, height: size)
    let pad: CGFloat = 100.0
    let iconRect = CGRect(x: pad, y: pad, width: CGFloat(size) - 2 * pad, height: CGFloat(size) - 2 * pad)
    let shape = squirclePath(in: iconRect)

    // 1. Soft macOS drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -14),
        blur: 28,
        color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.34)
    )
    ctx.setFillColor(CGColor(red: 0.04, green: 0.08, blue: 0.18, alpha: 1.0))
    ctx.addPath(shape)
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Clipped full-bleed artwork
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    ctx.draw(source, in: iconRect)

    // 3. Subtle specular inner border highlight
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(4.0)
    ctx.addPath(shape)
    ctx.strokePath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

/// Renders a full-bleed squircle (minimal 2% margin) for crisp small UI icons & favicons.
func renderUIIconMaster(from source: CGImage) -> CGImage {
    let size = 1024
    let ctx = makeContext(width: size, height: size)
    let pad: CGFloat = 20.0
    let iconRect = CGRect(x: pad, y: pad, width: CGFloat(size) - 2 * pad, height: CGFloat(size) - 2 * pad)
    let shape = squirclePath(in: iconRect)

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    ctx.draw(source, in: iconRect)
    ctx.restoreGState()

    return ctx.makeImage()!
}

func resize(_ image: CGImage, width: Int, height: Int) -> CGImage {
    let ctx = makeContext(width: width, height: height)
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return ctx.makeImage()!
}

/// Renders monochrome black-on-transparent ring + 45-degree compass needle for macOS status bar.
func renderMonoStatusIcon(size: Int) -> CGImage {
    let ctx = makeContext(width: size, height: size)
    let s = CGFloat(size)
    let cx = s / 2.0
    let cy = s / 2.0

    // Outer ring (donut via even-odd fill)
    let outerR = s * 0.43
    let innerR = s * 0.29
    let ring = CGMutablePath()
    ring.addEllipse(in: CGRect(x: cx - outerR, y: cy - outerR, width: outerR * 2, height: outerR * 2))
    ring.addEllipse(in: CGRect(x: cx - innerR, y: cy - innerR, width: innerR * 2, height: innerR * 2))
    ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    ctx.addPath(ring)
    ctx.fillPath(using: .evenOdd)

    // 45-degree compass diamond needle
    let tip = s * 0.23
    let side = s * 0.085
    let needle = CGMutablePath()
    needle.move(to: CGPoint(x: cx + tip, y: cy + tip))
    needle.addLine(to: CGPoint(x: cx - side, y: cy + side))
    needle.addLine(to: CGPoint(x: cx - tip, y: cy - tip))
    needle.addLine(to: CGPoint(x: cx + side, y: cy - side))
    needle.closeSubpath()
    ctx.addPath(needle)
    ctx.fillPath()

    return ctx.makeImage()!
}

/// Renders horizontal `[Icon] Chromium` wordmark PNG for chrome://version and headers.
func renderWordmark(icon: CGImage, width: Int, height: Int, whiteText: Bool) -> CGImage {
    let ctx = makeContext(width: width, height: height)
    let w = CGFloat(width)
    let h = CGFloat(height)

    // Draw icon on the left
    let iconSize = h * 0.88
    let iconY = (h - iconSize) / 2.0
    ctx.draw(icon, in: CGRect(x: 0, y: iconY, width: iconSize, height: iconSize))

    // Draw crisp wordmark text using CoreText
    let fontSize = h * 0.56
    let font = CTFontCreateWithName("SFProDisplay-Medium" as CFString, fontSize, nil)
    let textColor = whiteText
        ? NSColor(white: 1.0, alpha: 0.96).cgColor
        : NSColor(red: 0.12, green: 0.16, blue: 0.24, alpha: 1.0).cgColor

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: textColor,
        .kern: -0.3 * (h / 32.0)
    ]
    let attrStr = NSAttributedString(string: brandName, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    var leading: CGFloat = 0
    let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

    let gap = h * 0.24
    let textX = min(iconSize + gap, max(iconSize + 2, w - textWidth))
    let textY = (h - (ascent - descent)) / 2.0

    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: textX, y: textY)
    CTLineDraw(line, ctx)

    return ctx.makeImage()!
}

func runProcess(_ launchPath: String, _ arguments: [String]) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: launchPath)
    p.arguments = arguments
    try! p.run()
    p.waitUntilExit()
    if p.terminationStatus != 0 {
        fputs("ERROR: Command failed: \(launchPath) \(arguments.joined(separator: " "))\n", stderr)
        exit(1)
    }
}

print("==> Rendering master icon variants from \(masterPath)")
let macSquircle = renderMacSquircleMaster(from: masterCG)
let uiMaster = renderUIIconMaster(from: masterCG)

// 1. Build macOS app.icns
print("==> Generating chrome/app/theme/chromium/mac/app.icns")
let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("lite_iconset_\(ProcessInfo.processInfo.processIdentifier)")
let iconsetDir = tmpDir.appendingPathComponent("app.iconset")
try! FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: tmpDir) }

let icnsSizes: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]
for (name, px) in icnsSizes {
    savePNG(resize(macSquircle, width: px, height: px), to: iconsetDir.appendingPathComponent(name).path)
}
let macThemeDir = "\(srcRoot)/chrome/app/theme/chromium/mac"
runProcess("/usr/bin/iconutil", ["-c", "icns", iconsetDir.path, "-o", "\(macThemeDir)/app.icns"])

// 2. Populate Assets.xcassets and compile Assets.car via actool
print("==> Updating Assets.xcassets & compiling Assets.car")
let xcassetsDir = "\(macThemeDir)/Assets.xcassets"
let appIconSetDir = "\(xcassetsDir)/AppIcon.appiconset"
let legacyIconSetDir = "\(xcassetsDir)/Icon.iconset"

for px in [16, 32, 64, 128, 256, 512, 1024] {
    savePNG(resize(macSquircle, width: px, height: px), to: "\(appIconSetDir)/appicon_\(px).png")
}
savePNG(resize(macSquircle, width: 256, height: 256), to: "\(legacyIconSetDir)/icon_256x256.png")
savePNG(resize(macSquircle, width: 512, height: 512), to: "\(legacyIconSetDir)/icon_256x256@2x.png")

let appIconContentsJSON = """
{
  "images" : [
    { "filename" : "appicon_16.png",   "idiom" : "mac", "scale" : "1x", "size" : "16x16" },
    { "filename" : "appicon_32.png",   "idiom" : "mac", "scale" : "2x", "size" : "16x16" },
    { "filename" : "appicon_32.png",   "idiom" : "mac", "scale" : "1x", "size" : "32x32" },
    { "filename" : "appicon_64.png",   "idiom" : "mac", "scale" : "2x", "size" : "32x32" },
    { "filename" : "appicon_128.png",  "idiom" : "mac", "scale" : "1x", "size" : "128x128" },
    { "filename" : "appicon_256.png",  "idiom" : "mac", "scale" : "2x", "size" : "128x128" },
    { "filename" : "appicon_256.png",  "idiom" : "mac", "scale" : "1x", "size" : "256x256" },
    { "filename" : "appicon_512.png",  "idiom" : "mac", "scale" : "2x", "size" : "256x256" },
    { "filename" : "appicon_512.png",  "idiom" : "mac", "scale" : "1x", "size" : "512x512" },
    { "filename" : "appicon_1024.png", "idiom" : "mac", "scale" : "2x", "size" : "512x512" }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
"""
try! appIconContentsJSON.write(toFile: "\(appIconSetDir)/Contents.json", atomically: true, encoding: .utf8)

let actoolOutDir = tmpDir.appendingPathComponent("actool_out")
try! FileManager.default.createDirectory(at: actoolOutDir, withIntermediateDirectories: true)
runProcess("/usr/bin/xcrun", [
    "actool",
    xcassetsDir,
    "--compile", actoolOutDir.path,
    "--platform", "macosx",
    "--minimum-deployment-target", "13.0",
    "--app-icon", "AppIcon",
    "--output-partial-info-plist", tmpDir.appendingPathComponent("partial.plist").path,
    "--warnings", "--errors"
])
let compiledCar = actoolOutDir.appendingPathComponent("Assets.car").path
let destCar = "\(macThemeDir)/Assets.car"
try? FileManager.default.removeItem(atPath: destCar)
try! FileManager.default.copyItem(atPath: compiledCar, toPath: destCar)

// 3. Unscaled product logos + mono status bar icon
print("==> Updating chrome/app/theme/chromium/ unscaled PNGs")
for px in [16, 24, 48, 64, 128, 256] {
    savePNG(resize(uiMaster, width: px, height: px), to: "\(srcRoot)/chrome/app/theme/chromium/product_logo_\(px).png")
}
savePNG(renderMonoStatusIcon(size: 22), to: "\(srcRoot)/chrome/app/theme/chromium/product_logo_22_mono.png")

// 4. Scaled 100% / 200% product logos & wordmarks in chrome/app/theme/
print("==> Updating chrome/app/theme/default_{100,200}_percent/chromium/")
savePNG(resize(uiMaster, width: 16, height: 16), to: "\(srcRoot)/chrome/app/theme/default_100_percent/chromium/product_logo_16.png")
savePNG(resize(uiMaster, width: 32, height: 32), to: "\(srcRoot)/chrome/app/theme/default_100_percent/chromium/product_logo_32.png")
savePNG(resize(uiMaster, width: 32, height: 32), to: "\(srcRoot)/chrome/app/theme/default_200_percent/chromium/product_logo_16.png")
savePNG(resize(uiMaster, width: 64, height: 64), to: "\(srcRoot)/chrome/app/theme/default_200_percent/chromium/product_logo_32.png")

savePNG(renderWordmark(icon: uiMaster, width: 97, height: 22, whiteText: false), to: "\(srcRoot)/chrome/app/theme/default_100_percent/chromium/product_logo_name_22.png")
savePNG(renderWordmark(icon: uiMaster, width: 97, height: 22, whiteText: true),  to: "\(srcRoot)/chrome/app/theme/default_100_percent/chromium/product_logo_name_22_white.png")
savePNG(renderWordmark(icon: uiMaster, width: 194, height: 44, whiteText: false), to: "\(srcRoot)/chrome/app/theme/default_200_percent/chromium/product_logo_name_22.png")
savePNG(renderWordmark(icon: uiMaster, width: 194, height: 44, whiteText: true),  to: "\(srcRoot)/chrome/app/theme/default_200_percent/chromium/product_logo_name_22_white.png")

// 5. components/resources/ built-in page favicons & chrome://version logos
print("==> Updating components/resources/default_{100,200}_percent/chromium/")
savePNG(resize(uiMaster, width: 16, height: 16), to: "\(srcRoot)/components/resources/default_100_percent/chromium/favicon_product.png")
savePNG(resize(uiMaster, width: 32, height: 32), to: "\(srcRoot)/components/resources/default_200_percent/chromium/favicon_product.png")
savePNG(renderWordmark(icon: uiMaster, width: 171, height: 32, whiteText: false), to: "\(srcRoot)/components/resources/default_100_percent/chromium/product_logo.png")
savePNG(renderWordmark(icon: uiMaster, width: 171, height: 32, whiteText: true),  to: "\(srcRoot)/components/resources/default_100_percent/chromium/product_logo_white.png")
savePNG(renderWordmark(icon: uiMaster, width: 342, height: 64, whiteText: false), to: "\(srcRoot)/components/resources/default_200_percent/chromium/product_logo.png")
savePNG(renderWordmark(icon: uiMaster, width: 342, height: 64, whiteText: true),  to: "\(srcRoot)/components/resources/default_200_percent/chromium/product_logo_white.png")

// Save preview of masked squircle for quick inspection
savePNG(macSquircle, to: "\(srcRoot)/tools/lite_client/icon_source/app_icon_squircle_1024.png")

print("==> Done! All bitmap, .icns, and Assets.car icons updated cleanly.")
