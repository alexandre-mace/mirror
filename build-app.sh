#!/bin/zsh
# Assemble Mirror.app à partir de Sources/main.swift, signée en local (ad hoc).
# --install la copie dans /Applications et la relance.
set -e
cd -- "${0:A:h}"
APP="build/Mirror.app"
CONTENTS="$APP/Contents"

rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
swift build -c release --product Mirror
cp .build/release/Mirror "$CONTENTS/MacOS/Mirror"
rm -rf build/AppIcon.iconset
# Le générateur partage le dessin du miroir avec l'app, d'où une compilation plutôt que `swift`.
swiftc -swift-version 5 -o build/make-icon Tools/make-icon/main.swift Sources/MirrorKit/HandMirror.swift
build/make-icon build/AppIcon.iconset
iconutil -c icns -o "$CONTENTS/Resources/AppIcon.icns" build/AppIcon.iconset

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Mirror</string>
<key>CFBundleDisplayName</key><string>Mirror</string>
<key>CFBundleIdentifier</key><string>local.mirror</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleExecutable</key><string>Mirror</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
<key>NSCameraUsageDescription</key><string>Mirror affiche l'image de la caméra pour te voir avant une réunion. Rien n'est enregistré.</string>
<key>LSMinimumSystemVersion</key><string>14.4</string>
</dict></plist>
PLIST

# Exigence fixée sur l'identifiant : l'accès caméra survit aux recompilations.
codesign --force --sign - --identifier local.mirror -r='designated => identifier "local.mirror"' "$APP"
echo "$APP prête"

if [[ "$1" == "--install" ]]; then
  pkill -x Mirror && sleep 1 || true
  rm -rf /Applications/Mirror.app
  cp -R "$APP" /Applications/
  open /Applications/Mirror.app
  echo "Installée dans /Applications et lancée"
fi
