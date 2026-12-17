#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"
APP_NAME="MeowSprite"
APP_VERSION="1.0.0"
if [[ -f "${PROJECT_DIR}/VERSION" ]]; then
    APP_VERSION="$(tr -d '[:space:]' < "${PROJECT_DIR}/VERSION")"
fi
BUILD_NUMBER="${BUILD_NUMBER:-1}"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

cd "${PROJECT_DIR}"

echo "🐾 Building ${APP_NAME} (release)..."
swift build -c release

BIN_PATH="${PROJECT_DIR}/.build/release/MeowSpriteApp"
if [[ ! -f "${BIN_PATH}" ]]; then
    echo "❌ Release binary not found at ${BIN_PATH}"
    exit 1
fi

echo "📦 Assembling ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

cat > "${CONTENTS_DIR}/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>id</string>
    <key>CFBundleExecutable</key>
    <string>MeowSprite</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.heripurwanto.meowsprite</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>MeowSprite</string>
    <key>CFBundleDisplayName</key>
    <string>MeowSprite</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSCalendarsFullAccessUsageDescription</key>
    <string>MeowSprite membaca jadwal kalender untuk mengingatkan meeting melalui animasi kucing lucu di layar.</string>
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>MeowSprite secara opsional menggunakan lokasi untuk menampilkan animasi cuaca lokal yang akurat.</string>
    <key>NSLocalNetworkUsageDescription</key>
    <string>MeowSprite menggunakan jaringan Wi-Fi lokal untuk fitur Poke Friends agar kucing teman dapat berkunjung ke layar.</string>
    <key>NSBonjourServices</key>
    <array>
        <string>_meowsprite._tcp</string>
    </array>
</dict>
</plist>
EOF

echo "🎨 Generating AppIcon.icns..."
ICON_TMP="$(mktemp -d)"
ICONSET_DIR="${ICON_TMP}/AppIcon.iconset"
mkdir -p "${ICONSET_DIR}"

cat > "${ICON_TMP}/make_icon.swift" << 'SWIFT'
import AppKit
import CoreGraphics

let outputPath = CommandLine.arguments[1]
let size: CGFloat = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// Soft pastel rounded-squircle backdrop
let bgRect = CGRect(x: 44, y: 44, width: size - 88, height: size - 88)
let bgPath = CGPath(roundedRect: bgRect, cornerWidth: 210, cornerHeight: 210, transform: nil)
cg.saveGState()
cg.addPath(bgPath)
cg.clip()
let colors = [
    NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.88, alpha: 1.0).cgColor,
    NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.65, alpha: 1.0).cgColor
] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0])!
cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])
cg.restoreGState()

// Cute chibi orange/white cat face silhouette
let outlineColor = NSColor(calibratedRed: 0.43, green: 0.23, blue: 0.09, alpha: 1.0).cgColor
let coatColor = NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.26, alpha: 1.0).cgColor
let innerEarColor = NSColor(calibratedRed: 1.0, green: 0.71, blue: 0.77, alpha: 1.0).cgColor
let creamColor = NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.90, alpha: 1.0).cgColor

cg.setLineWidth(26)
cg.setLineJoin(.round)
cg.setLineCap(.round)
cg.setStrokeColor(outlineColor)
cg.setFillColor(coatColor)

// Left ear
let leftEar = CGMutablePath()
leftEar.move(to: CGPoint(x: 240, y: 560))
leftEar.addLine(to: CGPoint(x: 225, y: 830))
leftEar.addLine(to: CGPoint(x: 430, y: 710))
leftEar.closeSubpath()
cg.addPath(leftEar)
cg.drawPath(using: .fillStroke)

// Right ear
let rightEar = CGMutablePath()
rightEar.move(to: CGPoint(x: 784, y: 560))
rightEar.addLine(to: CGPoint(x: 799, y: 830))
rightEar.addLine(to: CGPoint(x: 594, y: 710))
rightEar.closeSubpath()
cg.addPath(rightEar)
cg.drawPath(using: .fillStroke)

// Inner ears
cg.setFillColor(innerEarColor)
let lInner = CGMutablePath()
lInner.move(to: CGPoint(x: 268, y: 605))
lInner.addLine(to: CGPoint(x: 260, y: 765))
lInner.addLine(to: CGPoint(x: 385, y: 690))
lInner.closeSubpath()
cg.addPath(lInner)
cg.fillPath()

let rInner = CGMutablePath()
rInner.move(to: CGPoint(x: 756, y: 605))
rInner.addLine(to: CGPoint(x: 764, y: 765))
rInner.addLine(to: CGPoint(x: 639, y: 690))
rInner.closeSubpath()
cg.addPath(rInner)
cg.fillPath()

// Head oval
let headRect = CGRect(x: 200, y: 210, width: 624, height: 530)
cg.setFillColor(coatColor)
cg.addEllipse(in: headRect)
cg.drawPath(using: .fillStroke)

// Cream muzzle
cg.setFillColor(creamColor)
cg.addEllipse(in: CGRect(x: 355, y: 250, width: 314, height: 190))
cg.fillPath()

// Tabby forehead stripes
cg.setStrokeColor(NSColor(calibratedRed: 0.83, green: 0.33, blue: 0.0, alpha: 1.0).cgColor)
cg.setLineWidth(24)
for dx in [-62.0, 0.0, 62.0] {
    cg.move(to: CGPoint(x: 512 + dx, y: 720))
    cg.addLine(to: CGPoint(x: 512 + dx * 0.7, y: 625))
    cg.strokePath()
}

// Eyes
cg.setFillColor(NSColor(calibratedRed: 0.16, green: 0.14, blue: 0.14, alpha: 1.0).cgColor)
cg.fillEllipse(in: CGRect(x: 325, y: 440, width: 88, height: 96))
cg.fillEllipse(in: CGRect(x: 611, y: 440, width: 88, height: 96))

// Eye catchlights
cg.setFillColor(NSColor.white.cgColor)
cg.fillEllipse(in: CGRect(x: 344, y: 492, width: 32, height: 32))
cg.fillEllipse(in: CGRect(x: 630, y: 492, width: 32, height: 32))

// Blush
cg.setFillColor(NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.55, alpha: 0.45).cgColor)
cg.fillEllipse(in: CGRect(x: 255, y: 375, width: 85, height: 50))
cg.fillEllipse(in: CGRect(x: 684, y: 375, width: 85, height: 50))

// Nose & w-mouth
cg.setFillColor(innerEarColor)
cg.fillEllipse(in: CGRect(x: 486, y: 392, width: 52, height: 36))

cg.setStrokeColor(outlineColor)
cg.setLineWidth(18)
let mouth = CGMutablePath()
mouth.move(to: CGPoint(x: 455, y: 356))
mouth.addQuadCurve(to: CGPoint(x: 512, y: 372), control: CGPoint(x: 484, y: 322))
mouth.addQuadCurve(to: CGPoint(x: 569, y: 356), control: CGPoint(x: 540, y: 322))
cg.addPath(mouth)
cg.strokePath()

NSGraphicsContext.restoreGraphicsState()

let png = rep.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: outputPath))
SWIFT

swift "${ICON_TMP}/make_icon.swift" "${ICON_TMP}/icon_1024.png"

for sz in 16 32 128 256 512; do
    sz2=$((sz * 2))
    sips -z "${sz}" "${sz}" "${ICON_TMP}/icon_1024.png" --out "${ICONSET_DIR}/icon_${sz}x${sz}.png" >/dev/null
    sips -z "${sz2}" "${sz2}" "${ICON_TMP}/icon_1024.png" --out "${ICONSET_DIR}/icon_${sz}x${sz}@2x.png" >/dev/null
done

iconutil -c icns "${ICONSET_DIR}" -o "${RESOURCES_DIR}/AppIcon.icns"
rm -rf "${ICON_TMP}"

echo "🔐 Signing ${APP_BUNDLE} (ad-hoc local signature)..."
codesign --force --deep --sign - "${APP_BUNDLE}"

RELEASE_DIR="${PROJECT_DIR}/releases/v${APP_VERSION}"
mkdir -p "${RELEASE_DIR}"
VERSIONED_APP="${RELEASE_DIR}/${APP_NAME}-v${APP_VERSION}.app"
VERSIONED_ZIP="${RELEASE_DIR}/${APP_NAME}-v${APP_VERSION}-macOS.zip"
rm -rf "${VERSIONED_APP}" "${VERSIONED_ZIP}"
ditto "${APP_BUNDLE}" "${VERSIONED_APP}"
ditto -c -k --sequesterRsrc --keepParent "${VERSIONED_APP}" "${VERSIONED_ZIP}"

echo "✅ Built successfully: ${APP_BUNDLE} (v${APP_VERSION})"
echo "📦 Archived release: ${VERSIONED_APP}"
echo "🗜️ GitHub Release zip: ${VERSIONED_ZIP}"
