#!/bin/bash
# Build locally. No network, service, installer, or developer account needed.
set -euo pipefail
cd "$(dirname "$0")/.."
export COPYFILE_DISABLE=1
build="${XJT_BUILD_DIR:-$PWD/.build}"
out="${1:-$PWD/dist}"
app=XiaoJuTuan.app
mkdir -p "$build" "$out"
if [[ -e "$out/$app" || -L "$out/$app" ]]; then
    echo "Use a new output directory to preserve the existing app." >&2
    exit 1
fi
stage="$(mktemp -d "$build/build.XXXXXXXX")"
contents="$stage/$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources/Art"
for look in . gel plush mochi; do
    mkdir -p "$contents/Resources/Art/$look"
    cp mac/Art/"$look"/{feet,hand,journal,shell}.png "$contents/Resources/Art/$look/"
done
cp mac/Art/mochi/sleeve.png "$contents/Resources/Art/mochi/"
cp mac/Info.plist "$contents/"
plutil -lint "$contents/Info.plist"
swift=(/usr/bin/swiftc -swift-version 5 -module-cache-path "$build/ModuleCache" -framework AppKit)
drawing=(mac/{Language,Status,Rehearsal,SisterFeed,CodeSignal,ChatSignal,Appearance,Renderer,Journal,SoftRobot,Mochi}.swift)
"${swift[@]}" "${drawing[@]}" tools/ClaudeSisterIcon.swift -o "$stage/icon"
"$stage/icon" "$contents/Resources/Art" "$contents/Resources/XiaoJuTuan.icns"

for arch in arm64 x86_64; do
    "${swift[@]}" -O -whole-module-optimization -target "$arch-apple-macosx13.0" \
        -module-name XiaoJuTuan -file-prefix-map "$PWD=." -debug-prefix-map "$PWD=." \
        "${drawing[@]}" mac/{HostUsage,ClaudeDesktop,CodeRegistry,DesktopCode,DesktopChat,SisterWindow,main}.swift \
        -framework Security -o "$stage/$arch"
done
bin="$contents/MacOS/XiaoJuTuan"
xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$bin"
for arch in arm64 x86_64; do
    xcrun lipo -archs "$bin" | tr ' ' '\n' | grep -qx "$arch"
done
codesign --force --sign - --timestamp=none "$stage/$app"
codesign --verify --deep --strict --all-architectures "$stage/$app"
mv -n "$stage/$app" "$out/"
test ! -e "$stage/$app"
echo "$out/$app"
