#!/bin/zsh
# Compile et signe "Jauge Utilisation.app" dans le dossier donné
# (par défaut, celui de ce script) : ./build.sh [dossier]
set -e
SRC="${0:A:h}"
OUT="${1:-$SRC}"
NAME="Jauge Utilisation.app"

# La signature refuse les métadonnées que macOS ajoute dans certains dossiers
# (Documents, Bureau, iCloud) : tout se fait dans un dossier temporaire.
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/$NAME"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -X "$SRC/Info.plist" "$APP/Contents/Info.plist"
cp -X "$SRC/Icon/AppIcon.icns" "$APP/Contents/Resources/"
xcrun swiftc -O -swift-version 5 "$SRC"/Sources/*.swift -o "$APP/Contents/MacOS/JaugeUtilisation"
xattr -cr "$APP"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"

mkdir -p "$OUT"
rm -rf "$OUT/$NAME"
ditto "$APP" "$OUT/$NAME"
echo "OK : $OUT/$NAME"
