#!/bin/bash
# Always package a fresh, allowlisted build. No uploads or distribution credentials.
set -euo pipefail
cd "$(dirname "$0")/.."
export COPYFILE_DISABLE=1
build="${XJT_BUILD_DIR:-$PWD/.build}"
out="${1:-$PWD/dist}"
mkdir -p "$build" "$out"
stage="$(mktemp -d "$build/archive.XXXXXXXX")"
version="$(/usr/bin/plutil -extract XJTRelease raw mac/Info.plist)"
archive="XiaoJuTuan-macOS-$version.zip"
for item in "$archive" SHA256SUMS; do
    if [[ -e "$out/$item" || -L "$out/$item" ]]; then
        echo "Refusing to overwrite $out/$item" >&2
        exit 1
    fi
done
tools/build.sh "$stage"
ditto -c -k --norsrc --noextattr --noacl --keepParent "$stage/XiaoJuTuan.app" "$stage/$archive"
unzip -tq "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/extracted"
app="$stage/extracted/XiaoJuTuan.app"
diff -rq "$stage/XiaoJuTuan.app" "$app"
codesign --verify --deep --strict --all-architectures "$app"
for arch in arm64 x86_64; do
    xcrun lipo -archs "$app/Contents/MacOS/XiaoJuTuan" | tr ' ' '\n' | grep -qx "$arch"
done
(cd "$stage" && shasum -a 256 "$archive" > SHA256SUMS)
mv -n "$stage/$archive" "$stage/SHA256SUMS" "$out/"
(cd "$out" && shasum -a 256 -c SHA256SUMS)
echo "$out/$archive"
