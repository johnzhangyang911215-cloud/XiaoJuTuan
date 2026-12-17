#!/bin/bash
# Generate media with the Mac renderer. FFmpeg needs the libwebp_anim encoder.
set -euo pipefail
cd "$(dirname "$0")/.."
build="${XJT_BUILD_DIR:-$PWD/.build}"
out="${1:-$PWD/docs/media}"
ffmpeg="${FFMPEG:-ffmpeg}"
mkdir -p "$build" "$out"
stage="$(mktemp -d "$build/media.XXXXXXXX")"
drawing=(mac/{Language,Status,Rehearsal,SisterFeed,CodeSignal,ChatSignal,Appearance,Renderer,Journal,SoftRobot,Mochi}.swift)
/usr/bin/swiftc -O -swift-version 5 -module-cache-path "$build/ModuleCache" -framework AppKit \
  "${drawing[@]}" tools/RenderDemo.swift -o "$stage/render"
echo "Native frames in $stage"
"$stage/render" mac/Art "$stage" "$out"
encode() { "$ffmpeg" -hide_banner -loglevel error -y "$@"; }
encode -framerate 12 -i "$stage/readme-%03d.png" -filter_complex \
  'split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle' \
  -loop 0 "$out/preview.gif"
for state in idle running input approval done failed interrupted offline unknown; do
    encode -framerate 15 -i "$stage/$state/%03d.png" -vf 'fps=12,scale=512:512:flags=lanczos' \
        -c:v libwebp_anim -quality 79 -compression_level 5 -loop 0 -pix_fmt yuva420p "$out/$state.webp"
    encode -i "$stage/$state/poster.png" -c:v libwebp -quality 88 -pix_fmt yuva420p "$out/$state-still.webp"
done
du -sh "$out"
