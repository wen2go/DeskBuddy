#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="工位搭子.app"
mkdir -p .build "$app/Contents/MacOS" "$app/Contents/Resources"
flags=(-parse-as-library -module-cache-path "$PWD/.build/ModuleCache" -swift-version 5)
swiftc "${flags[@]}" Sources/Reminders.swift Sources/Practice.swift Sources/PetLayout.swift Tests/Checks.swift -o .build/checks
.build/checks
icon="$app/Contents/Resources/Buddy.icns"
if [[ ! -s "$icon" || Assets/Nailoong.png -nt "$icon" || Tools/Icon.swift -nt "$icon" ]]; then
    swiftc "${flags[@]}" -target "$(uname -m)-apple-macos13.0" Sources/Reminders.swift Sources/Practice.swift Sources/Dragon.swift Tools/Icon.swift -o .build/icon
    .build/icon
    iconutil -c icns .build/Buddy.iconset -o "$icon"
fi
plutil -lint Info.plist
cp Info.plist "$app/Contents/Info.plist"
cp Assets/Nailoong.png "$app/Contents/Resources/Nailoong.png"
for arch in arm64 x86_64; do
    swiftc "${flags[@]}" -target "$arch-apple-macos13.0" -O Sources/*.swift -o ".build/DeskBuddy-$arch"
done
lipo -create .build/DeskBuddy-arm64 .build/DeskBuddy-x86_64 -output "$app/Contents/MacOS/DeskBuddy"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
lipo -archs "$app/Contents/MacOS/DeskBuddy"
