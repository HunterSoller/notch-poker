#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="NotchDeck"
if [ -d "/Applications/Xcode.app/Contents/Developer" ]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi
APP_BUNDLE="$PROJECT_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "Building $APP_NAME (release)..."
cd "$PROJECT_DIR"
swift build -c release
BUILD_DIR="$(swift build -c release --show-bin-path)"

echo "Bundling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BUILD_DIR/$APP_NAME" "$MACOS_DIR/$APP_NAME"
chmod +x "$MACOS_DIR/$APP_NAME"

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>NotchDeck</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.notchdeck.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>NotchDeck</string>
    <key>CFBundleDisplayName</key>
    <string>NotchDeck</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSCameraUsageDescription</key>
    <string>Notch Casino uses your camera locally to count 10 real push-ups when you run out of money. No video is ever saved or uploaded.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
EOF

# Generate a simple, crisp retro-casino notch app icon via Swift + CoreGraphics
ICONSET_DIR="$PROJECT_DIR/.build/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" << 'SWIFT'
import AppKit

let outDir = CommandLine.arguments[1]

func renderIcon(size: Int, filename: String) {
    let s = CGFloat(size)
    let img = NSImage(size: NSSize(width: s, height: s))
    img.lockFocus()
    let rect = NSRect(x: 0, y: 0, width: s, height: s)
    let inset = s * 0.08
    let bgRect = rect.insetBy(dx: inset, dy: inset)
    let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: s * 0.22, yRadius: s * 0.22)

    // Deep Apple charcoal rounded squircle background
    let grad = NSGradient(colors: [
        NSColor(calibratedRed: 0.16, green: 0.17, blue: 0.20, alpha: 1.0),
        NSColor(calibratedRed: 0.08, green: 0.08, blue: 0.10, alpha: 1.0)
    ])!
    grad.draw(in: bgPath, angle: -90)

    NSColor.white.withAlphaComponent(0.16).setStroke()
    bgPath.lineWidth = max(1, s * 0.015)
    bgPath.stroke()

    let ctx = NSGraphicsContext.current!.cgContext

    // Back tilted cream playing card (navy spade)
    ctx.saveGState()
    ctx.translateBy(x: s * 0.41, y: s * 0.46)
    ctx.rotate(by: -0.20)
    let cW = s * 0.34
    let cH = s * 0.44
    let backRect = NSRect(x: -cW/2, y: -cH/2, width: cW, height: cH)
    let backPath = NSBezierPath(roundedRect: backRect, xRadius: s * 0.06, yRadius: s * 0.06)
    NSColor(calibratedRed: 0.94, green: 0.92, blue: 0.89, alpha: 1.0).setFill()
    backPath.fill()
    NSColor(calibratedRed: 0.16, green: 0.19, blue: 0.29, alpha: 1.0).setFill()
    let sDot = NSBezierPath(ovalIn: NSRect(x: -cW*0.18, y: -cH*0.10, width: cW*0.36, height: cW*0.36))
    sDot.fill()
    ctx.restoreGState()

    // Front tilted cream playing card (coral heart)
    ctx.saveGState()
    ctx.translateBy(x: s * 0.59, y: s * 0.49)
    ctx.rotate(by: 0.15)
    let frontRect = NSRect(x: -cW/2, y: -cH/2, width: cW, height: cH)
    let frontLip = NSBezierPath(roundedRect: frontRect.offsetBy(dx: 0, dy: -s*0.02), xRadius: s * 0.06, yRadius: s * 0.06)
    NSColor(calibratedRed: 0.80, green: 0.78, blue: 0.74, alpha: 1.0).setFill()
    frontLip.fill()
    let frontPath = NSBezierPath(roundedRect: frontRect, xRadius: s * 0.06, yRadius: s * 0.06)
    NSColor(calibratedRed: 0.995, green: 0.985, blue: 0.96, alpha: 1.0).setFill()
    frontPath.fill()
    NSColor(calibratedRed: 0.96, green: 0.27, blue: 0.36, alpha: 1.0).setFill()
    let r = cW * 0.16
    let h1 = NSBezierPath(ovalIn: NSRect(x: -r*1.55, y: -r*0.2, width: r*1.75, height: r*1.75))
    let h2 = NSBezierPath(ovalIn: NSRect(x: -r*0.2, y: -r*0.2, width: r*1.75, height: r*1.75))
    h1.fill(); h2.fill()
    let tri = NSBezierPath()
    tri.move(to: NSPoint(x: -r*1.45, y: r*0.35))
    tri.line(to: NSPoint(x: r*1.45, y: r*0.35))
    tri.line(to: NSPoint(x: 0, y: -r*1.55))
    tri.close()
    tri.fill()
    ctx.restoreGState()

    // Top notch pill emblem
    let notchW = s * 0.34
    let notchH = s * 0.09
    let notchRect = NSRect(x: (s - notchW)/2, y: bgRect.maxY - notchH, width: notchW, height: notchH)
    let notchPath = NSBezierPath(roundedRect: notchRect, xRadius: notchH/2, yRadius: notchH/2)
    NSColor.black.setFill()
    notchPath.fill()

    img.unlockFocus()

    guard let tiff = img.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to render icon")
    }
    try! png.write(to: URL(fileURLWithPath: "\(outDir)/\(filename)"))
}

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]
for (sz, name) in sizes {
    renderIcon(size: sz, filename: name)
}
SWIFT

iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "Signing $APP_BUNDLE (ad-hoc with camera entitlement)..."
ENTITLEMENTS_PLIST="$PROJECT_DIR/.build/NotchDeck.entitlements"
cat > "$ENTITLEMENTS_PLIST" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.camera</key>
    <true/>
</dict>
</plist>
EOF
codesign --force --deep --entitlements "$ENTITLEMENTS_PLIST" --sign - "$APP_BUNDLE"

echo "Done! Built $APP_BUNDLE"
