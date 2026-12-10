#!/bin/sh
# Builds AppGroups.app (menu bar app, no Dock icon). Run: ./build.sh && open AppGroups.app
set -e
swift build -c release
APP=AppGroups.app
rm -rf $APP && mkdir -p $APP/Contents/MacOS
cp .build/release/AppGroups $APP/Contents/MacOS/
cat > $APP/Contents/Info.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.jaredforth.appgroups</string>
<key>CFBundleExecutable</key><string>AppGroups</string>
<key>CFBundleName</key><string>AppGroups</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign -s - --force $APP
