#!/bin/bash
# Сглобява Churchfront Screens направо с компилатора на Apple (без SwiftPM: на този Мак той е повреден) и с по-старите
# Command Line Tools 16.2. Нищо не инсталира и не пуска програмата.
# Употреба: сглоби.sh [debug|release|release-test]  → „сглобено/<вид>/CueScreens“, „…/cuescreens-mcp“; debug и release-test носят и вградените тестове.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="$HERE/наша версия/churchfront-screens"; K="${1:-debug}"; OUT="$HERE/сглобено/$K"; O="$OUT/междинни"
T=/Library/Developer/CommandLineTools; SDK="$T/SDKs/MacOSX15.2.sdk"; TARGET=arm64-apple-macosx14.0; J="${J:-6}"
[ -x "$T/usr/bin/swiftc" ] && [ -d "$SDK" ] || { echo "липсват Command Line Tools"; exit 2; }
# На този Мак е останал стар usr/include/swift/module.modulemap (2023), който се повтаря с bridging.modulemap (2024) и чупи
# всеки „import Foundation“. Системният файл не се пипа: компилаторът вижда празен файл на негово място само тук.
MC="$HERE/сглобено/кеш"; V="$HERE/сглобено/vfs"; mkdir -p "$MC" "$V"; echo '// празно нарочно, виж сглоби.sh' > "$V/empty.modulemap"
printf '{"version":0,"case-sensitive":"false","roots":[{"type":"directory","name":"%s","contents":[{"type":"file","name":"module.modulemap","external-contents":"%s"}]}]}\n' "$T/usr/include/swift" "$V/empty.modulemap" > "$V/vfs.yaml"
SWC=("$T/usr/bin/swiftc" -sdk "$SDK" -target $TARGET -swift-version 5 -module-cache-path "$MC" -vfsoverlay "$V/vfs.yaml")
mkdir -p "$O/NDIBridge" "$O/DeckLinkBridge" "$O/SyphonBridge" "$O/app" "$O/mcp"
if [ "$K" = release ]; then SW=(-O -whole-module-optimization -num-threads "$J"); CC=(-O2); elif [ "$K" = release-test ]; then SW=(-O -whole-module-optimization -num-threads "$J" -D DEBUG); CC=(-O2); else SW=(-Onone -g -D DEBUG -enable-batch-mode -j "$J" -enable-testing); CC=(-O0 -g); fi
for m in NDIBridge DeckLinkBridge; do
  h="$(cd "$SRC/Sources/$m/include" && ls *.h | head -1)"; printf 'module %s {\n  header "%s"\n  export *\n}\n' "$m" "$SRC/Sources/$m/include/$h" > "$O/$m/module.modulemap"
  for f in "$SRC/Sources/$m"/*.{c,cpp,m,mm}; do [ -e "$f" ] || continue
    X=(); case "$f" in *.cpp|*.mm) X=(-std=c++17);; esac
    "$T/usr/bin/clang" -target $TARGET -isysroot "$SDK" "${CC[@]}" "${X[@]}" -I "$SRC/Sources/$m/include" -I "$SRC/Vendor/DeckLinkSDK/include" -c "$f" -o "$O/$m/$(basename "$f").o"; done
done
# Syphon (картина към друга програма на същия Mac): нужните части от рамката на Syphon, непроменени, и нашият мост към тях.
M=SyphonBridge; printf 'module %s {\n  header "%s"\n  export *\n}\n' "$M" "$SRC/Sources/$M/include/$M.h" > "$O/$M/module.modulemap"
for f in "$SRC/Sources/$M"/*.m "$SRC/Sources/$M/Syphon"/*.{m,c}; do
  X=(-fobjc-arc -include "$SRC/Sources/$M/Syphon/Syphon_Prefix.pch"); case "$f" in *.c) X=();; esac
  "$T/usr/bin/clang" -target $TARGET -isysroot "$SDK" -O2 -w "${X[@]}" -I "$SRC/Sources/$M" -c "$f" -o "$O/$M/$(basename "$f").o"; done
# Името на програмата (ScreensIdentity) е отделен малък модул, общ за програмата и връзката с Claude.
mkdir -p "$O/id"; "${SWC[@]}" -module-name ScreensIdentity -parse-as-library -emit-module -emit-module-path "$O/id/ScreensIdentity.swiftmodule" -emit-object -o "$O/id/id.o" "$SRC"/Sources/ScreensIdentity/*.swift
cd "$O/app"; find "$SRC/Sources/CueScreens" -name '*.swift' | sort | sed 's/.*/"&"/' > ../files.txt
python3 -I - "$SRC" "$O" "$K" <<'P'
import json,os,sys
src,o,k=sys.argv[1:4]; fs=[l.strip().strip('"') for l in open(o+'/files.txt',encoding='utf8')]; m={"":{"swift-dependencies":o+"/app/main.swiftdeps"}}
for f in fs:
    b=o+"/app/"+os.path.relpath(f,src+"/Sources/CueScreens").replace("/","_")[:-6]
    m[f]={"object":b+".o","swift-dependencies":b+".swiftdeps","dependencies":b+".d"}
json.dump(m,open(o+'/map.json','w',encoding='utf8'),ensure_ascii=False)
P
"${SWC[@]}" -module-name CueScreens -parse-as-library "${SW[@]}" $([ "$K" = debug ] && echo -incremental) \
  -I "$O/NDIBridge" -I "$O/DeckLinkBridge" -I "$O/SyphonBridge" -I "$O/id" -output-file-map ../map.json -c @../files.txt
# Свързването е отделно: с „-g“ старият ld не приема модула за дебъг.
"${SWC[@]}" -emit-executable -o "$OUT/CueScreens" "$O"/app/*.o "$O/id/id.o" "$O"/NDIBridge/*.o "$O"/DeckLinkBridge/*.o "$O"/SyphonBridge/*.o -lc++ -framework Cocoa -framework IOSurface -framework CoreMIDI -framework AVFoundation -framework Network -framework CoreFoundation
cd "$O/mcp"; "${SWC[@]}" -module-name CueScreensMCP -O -I "$O/id" "$SRC"/Sources/CueScreensMCP/*.swift "$O/id/id.o" -o "$OUT/cuescreens-mcp"
echo "ГОТОВО: $OUT"
