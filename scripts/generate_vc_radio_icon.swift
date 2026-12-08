#!/usr/bin/env swift

import CoreGraphics
import Foundation

// 1. Load Apple's CoreGlyphs catalog via CoreUI to extract the exact vector CGPath of `radio.fill`.
guard dlopen("/System/Library/PrivateFrameworks/CoreUI.framework/CoreUI", RTLD_NOW) != nil else {
    fputs("ERROR: Failed to load CoreUI framework\n", stderr)
    exit(1)
}

guard let catalogClass: AnyClass = NSClassFromString("CUICatalog") else {
    fputs("ERROR: CUICatalog class unavailable\n", stderr)
    exit(1)
}

let coreGlyphsURL = URL(fileURLWithPath: "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/Assets.car")
typealias CatalogInitFn = @convention(c) (AnyObject, Selector, NSURL, AutoreleasingUnsafeMutablePointer<NSError?>?) -> AnyObject?
let allocObj = (catalogClass as! NSObject.Type).perform(NSSelectorFromString("alloc")).takeUnretainedValue()
let initSel = NSSelectorFromString("initWithURL:error:")
let initImp = class_getMethodImplementation(catalogClass, initSel)!
let initFn = unsafeBitCast(initImp, to: CatalogInitFn.self)

var loadError: NSError?
guard let catalog = initFn(allocObj, initSel, coreGlyphsURL as NSURL, &loadError) else {
    fputs("ERROR: Could not open CoreGlyphs Assets.car: \(loadError?.localizedDescription ?? "unknown")\n", stderr)
    exit(1)
}

typealias GlyphLookupFn = @convention(c) (AnyObject, Selector, NSString, CGFloat, Int, Int, Int, Int, CGFloat, NSString?) -> AnyObject?
let lookupSel = NSSelectorFromString("namedVectorGlyphWithName:scaleFactor:deviceIdiom:layoutDirection:glyphSize:glyphWeight:glyphPointSize:appearanceName:")
let lookupImp = class_getMethodImplementation(catalogClass, lookupSel)!
let lookupFn = unsafeBitCast(lookupImp, to: GlyphLookupFn.self)

// glyphSize: 2 (medium), glyphWeight: 5 (medium), pointSize: 512
guard let glyph = lookupFn(catalog, lookupSel, "radio.fill", 2.0, 0, 0, 2, 5, 512.0, nil) else {
    fputs("ERROR: SF Symbol 'radio.fill' not found\n", stderr)
    exit(1)
}

let glyphClass: AnyClass = object_getClass(glyph)!
let pathSel = NSSelectorFromString("CGPath")
typealias PathGetterFn = @convention(c) (AnyObject, Selector) -> Unmanaged<CGPath>?
guard let pathImp = class_getMethodImplementation(glyphClass, pathSel),
      let cgPath = unsafeBitCast(pathImp, to: PathGetterFn.self)(glyph, pathSel)?.takeUnretainedValue() else {
    fputs("ERROR: Could not read CGPath for 'radio.fill'\n", stderr)
    exit(1)
}

// 2. Transform CGPath into SVG path data inside 1024x1024 viewBox (flipping Y from CG Y-up to SVG Y-down).
let bbox = cgPath.boundingBoxOfPath
let targetBoxSize: CGFloat = 640.0
let scale = min(targetBoxSize / max(bbox.width, 1), targetBoxSize / max(bbox.height, 1))
let scaledWidth = bbox.width * scale
let scaledHeight = bbox.height * scale
let offsetX = (1024.0 - scaledWidth) / 2.0
let offsetY = (1024.0 - scaledHeight) / 2.0

func mapPoint(_ pt: CGPoint) -> String {
    let sx = offsetX + (pt.x - bbox.minX) * scale
    let sy = offsetY + (pt.y - bbox.minY) * scale
    return String(format: "%.2f %.2f", sx, sy)
}

var commands: [String] = []
cgPath.applyWithBlock { elementPtr in
    let el = elementPtr.pointee
    switch el.type {
    case .moveToPoint:
        commands.append("M\(mapPoint(el.points[0]))")
    case .addLineToPoint:
        commands.append("L\(mapPoint(el.points[0]))")
    case .addQuadCurveToPoint:
        commands.append("Q\(mapPoint(el.points[0])) \(mapPoint(el.points[1]))")
    case .addCurveToPoint:
        commands.append("C\(mapPoint(el.points[0])) \(mapPoint(el.points[1])) \(mapPoint(el.points[2]))")
    case .closeSubpath:
        commands.append("Z")
    @unknown default:
        break
    }
}

let pathData = commands.joined(separator: " ")

let svg = """
<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs>
    <linearGradient id="gta6-gradient" x1="12%" y1="8%" x2="88%" y2="92%">
      <stop offset="0%" stop-color="#35D6FF"/>
      <stop offset="48%" stop-color="#9B6BFF"/>
      <stop offset="100%" stop-color="#FF57A8"/>
    </linearGradient>
  </defs>
  <path d="\(pathData)" fill="url(#gta6-gradient)" fill-rule="nonzero"/>
</svg>
"""

let iconDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
    .appendingPathComponent("App/macOS/Resources/AppIcon.icon", isDirectory: true)
let assetsDir = iconDir.appendingPathComponent("Assets", isDirectory: true)
try FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)

let svgURL = assetsDir.appendingPathComponent("radio-fill.svg")
try svg.write(to: svgURL, atomically: true, encoding: .utf8)

// 3. Write Apple Icon Composer icon.json referencing radio-fill.svg.
let iconJSON = """
{
  "fill" : {
    "linear-gradient" : [
      "extended-srgb:0.09412,0.09020,0.14902,1.00000",
      "extended-srgb:0.04314,0.04314,0.07451,1.00000"
    ]
  },
  "groups" : [
    {
      "layers" : [
        {
          "glass" : true,
          "image-name" : "radio-fill.svg",
          "name" : "radio.fill"
        }
      ],
      "shadow" : {
        "kind" : "layer-color",
        "opacity" : 0.45
      },
      "specular" : true,
      "translucency" : {
        "enabled" : true,
        "value" : 0.2
      }
    }
  ],
  "supported-platforms" : {
    "squares" : "shared"
  }
}
"""

let jsonURL = iconDir.appendingPathComponent("icon.json")
try (iconJSON + "\n").write(to: jsonURL, atomically: true, encoding: .utf8)

print("Generated SVG: \(svgURL.path) (\(commands.count) path commands)")
print("Generated Icon Composer document: \(iconDir.path)")
