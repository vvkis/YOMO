#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/YOMO.app"

echo "🔨 Building YOMO (release)..."
source "$SCRIPT_DIR/swift-build.sh"
if [[ "${YOMO_UNIVERSAL:-0}" == "1" ]]; then
    yomo_build universal --arch arm64 --arch x86_64
    BIN_PATH="$(yomo_build universal --arch arm64 --arch x86_64 --show-bin-path)/YOMO"
    ARCHES=" $(lipo -archs "$BIN_PATH") "
    [[ "$ARCHES" == *" arm64 "* && "$ARCHES" == *" x86_64 "* ]] || {
        echo "Missing required architecture in $ARCHES" >&2
        exit 1
    }
else
    yomo_build build
    BIN_PATH="$(yomo_build build --show-bin-path)/YOMO"
fi

echo "📦 Packaging YOMO.app..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/YOMO"
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
if [ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

codesign --force --sign - "$APP_BUNDLE"
codesign --verify --strict --deep "$APP_BUNDLE"

echo "✅ Built: $APP_BUNDLE"
