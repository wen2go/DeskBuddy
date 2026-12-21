#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/ports
flags=(-parse-as-library -module-cache-path "$PWD/.build/ModuleCache" -swift-version 5 -target "$(uname -m)-apple-macos13.0")
swiftc "${flags[@]}" Sources/{Reminders,Practice,Dragon}.swift Tools/ExportDesktop.swift -o .build/ports/export
.build/ports/export
swiftc "${flags[@]}" Sources/{Reminders,Practice,Dragon}.swift Tools/Icon.swift -o .build/ports/icon
.build/ports/icon
cp .build/Buddy.iconset/icon_512x512.png HarmonyOS/AppScope/resources/base/media/icon.png
# ICO supports PNG entries, including the 256 px icon used by Explorer.
python3 - <<'PY'
from pathlib import Path
from struct import pack
icons = [(s, Path('.build/Buddy.iconset/icon_%dx%d.png' % (s, s)).read_bytes()) for s in (16,32,128,256)]
offset = 6 + len(icons)*16
with open('Windows/DeskBuddy.ico','wb') as f:
    f.write(pack('<HHH', 0, 1, len(icons)))
    for s,data in icons:
        f.write(pack('<BBBBHHII', s%256, s%256, 0, 0, 1, 32, len(data), offset))
        offset += len(data)
    for _,data in icons: f.write(data)
PY
