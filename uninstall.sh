#!/bin/zsh
# Retire l'application, son lancement automatique et les derniers relevés.
# Le mod et la connexion de Claude Code se retirent à part (voir README.md).
LABEL="local.jauge-utilisation"
DEST="/Applications/Jauge Utilisation.app"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
pkill -x JaugeUtilisation
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
if [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null)" == "$LABEL" ]]; then
  rm -rf "$DEST"
fi
rm -f "$HOME/Library/Application Support/JaugeUtilisation/"{reading,direct}.json
rmdir "$HOME/Library/Application Support/JaugeUtilisation" 2>/dev/null
echo "Application désinstallée."
