#!/bin/bash
# Прави „Готово/Светлина - Екрани.app“ от release сглобяването (първо: сглоби.sh release). Не се слага в Applications и не се пуска само.
# Отваря „Готово/Библиотека“ до себе си. При първо пускане звукът е изключен, а екраните нямат изход, докато човек не ги включи.
# направи-приложение.sh [папка с двоичните файлове]
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="$HERE/наша версия/churchfront-screens"; BIN="${1:-$HERE/сглобено/release}"; OUT="$HERE/Готово"; APP="$OUT/Светлина - Екрани.app"; LIB="$OUT/Библиотека"
[ -x "$BIN/CueScreens" ] && [ -x "$BIN/cuescreens-mcp" ] || { echo "няма release сглобяване"; exit 2; }
if pgrep -f "$APP/Contents/MacOS/CueScreens" > /dev/null; then echo "приложението е отворено – затвори го първо"; exit 1; fi
[ -f "$LIB/show.json" ] || { echo "няма библиотека в $LIB"; exit 2; }
R="$APP/Contents/Resources"; mkdir -p "$APP/Contents/MacOS" "$R"
cp "$BIN/CueScreens" "$APP/Contents/MacOS/CueScreens"; cp "$SRC/Resources/Info.plist" "$APP/Contents/Info.plist"; cp "$SRC/Resources/AppIcon.icns" "$R/"
for d in Bibles Fonts Locales; do rsync -a --delete "$SRC/Resources/$d" "$R/"; done
cp "$SRC/LICENSE" "$R/LICENSE.txt"; cp "$SRC/NOTICE" "$R/NOTICE.txt"; cp "$SRC/CHANGES-SCREENS.md" "$R/"; cp "$SRC/Sources/SyphonBridge/Syphon/License.txt" "$R/Syphon-LICENSE.txt"
# Връзката с Claude (разширение за Claude Desktop) с нашето име и икона.
S="$(mktemp -d)"; mkdir "$S/server"; cp "$BIN/cuescreens-mcp" "$S/server/"; cp "$SRC/Connector/catalog.json" "$S/server/"; codesign --force --sign - "$S/server/cuescreens-mcp" 2>/dev/null
cp "$SRC/Resources/икона-1024.png" "$S/icon.png"; sips -Z 512 "$S/icon.png" > /dev/null; cp "$SRC/Connector/manifest.json" "$S/"; cp "$SRC/LICENSE" "$SRC/NOTICE" "$S/"
(cd "$S" && zip -qr -X "$S/Screens.mcpb" manifest.json icon.png server LICENSE NOTICE); cp "$S/Screens.mcpb" "$R/Screens.mcpb"; rm -f "$R/CueScreens.mcpb" "$R/Ekrani.mcpb" "$R/CHANGES-EKRANI.md"
B=/usr/libexec/PlistBuddy; I="$APP/Contents/Info.plist"
$B -c "Set :CFBundleVersion $(date +%Y%m%d.%H%M%S)" -c "Add :LSEnvironment dict" -c "Add :LSEnvironment:CUESCREENS_LIBRARY string $LIB" "$I"
codesign --force --deep --sign - "$APP"; codesign --verify --deep --strict "$APP"; echo "ГОТОВО: $APP"
