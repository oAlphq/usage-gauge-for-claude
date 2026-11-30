#!/bin/zsh
# Compile l'application, l'installe dans /Applications et la lance à
# l'ouverture de session. Ne demande ni sudo ni connexion Internet.
set -e
cd "${0:A:h}"
NAME="Jauge Utilisation.app"
DEST="/Applications/$NAME"
LABEL="local.jauge-utilisation"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Il manque les outils de développement d'Apple. Lance : xcode-select --install"
  exit 1
fi
if [[ -e "$DEST" ]] &&
  [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null)" != "$LABEL" ]]; then
  echo "Une autre application s'appelle déjà « $NAME » dans /Applications. Rien n'a été changé."
  exit 1
fi

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
./app/build.sh "$BUILD"
codesign --verify --strict "$BUILD/$NAME"

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
pkill -x JaugeUtilisation || true
sleep 1
rm -rf "$DEST"
ditto "$BUILD/$NAME" "$DEST"

mkdir -p "$HOME/Library/LaunchAgents"
cat > "$PLIST" <<PLIST_END
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>$DEST/Contents/MacOS/JaugeUtilisation</string></array>
  <key>RunAtLoad</key><true/>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
PLIST_END
launchctl bootstrap "$DOMAIN" "$PLIST"
echo "Installée. La jauge est dans la barre des menus."
