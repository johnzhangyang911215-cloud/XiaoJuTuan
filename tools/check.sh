#!/bin/bash
set -euo pipefail
if [[ $# -gt 1 || ( $# -eq 1 && "$1" != --desktop && "$1" != --require-local && "$1" != --require-chat ) ]]; then
  echo "Usage: tools/check.sh [--desktop | --require-local | --require-chat]" >&2
  exit 2
fi
cd "$(dirname "$0")/.."
build="${XJT_BUILD_DIR:-$PWD/.build}"
src=mac
mkdir -p "$build"
check="$(mktemp -d "$build/test.XXXXXXXX")"
mkdir -p "$check/frames" "$check/desktop"
core=("$src"/{Language,Status,Rehearsal,SisterFeed,CodeSignal,ChatSignal}.swift)
local=("$src"/{ClaudeDesktop,CodeRegistry,DesktopCode,DesktopChat}.swift -framework Security -framework AppKit)
paint=("${core[@]}" "$src"/{Appearance,Renderer,Journal,SoftRobot,Mochi}.swift -framework AppKit)
swift=(/usr/bin/swiftc -swift-version 5 -target "${XJT_ARCH:-$(uname -m)}-apple-macosx13.0" -module-cache-path "$build/ModuleCache")
"${swift[@]}" "${core[@]}" tests/ClaudeSisterCheck.swift -o "$check/state"
"$check/state"
"${swift[@]}" "${core[@]}" mac/HostUsage.swift tests/ClaudeSisterLocal.swift -o "$check/local"
"$check/local"
"${swift[@]}" "${core[@]}" "$src/CodeRegistry.swift" tests/ClaudeSisterCode.swift -o "$check/code"
"$check/code"
"${swift[@]}" "${core[@]}" tests/ClaudeSisterChat.swift -o "$check/chat"
"$check/chat"
"${swift[@]}" "${core[@]}" "${local[@]}" tests/ClaudeSisterComposer.swift -o "$check/composer"
if [[ "${1:-}" == --require-chat ]]; then
  "$check/composer" --local
else
  "$check/composer"
fi
"${swift[@]}" "${core[@]}" "${local[@]}" tests/ClaudeSisterProcesses.swift -o "$check/process"
if [[ "${1:-}" == --require-local ]]; then
  "$check/process" --require-local
else
  "$check/process"
fi
"${swift[@]}" -O "${paint[@]}" tests/ClaudeSisterRender.swift -o "$check/render"
"$check/render" "$src/Art" "$check/frames"
"${swift[@]}" "${paint[@]}" "${local[@]}" mac/HostUsage.swift "$src/SisterWindow.swift" tests/ClaudeSisterPanel.swift -o "$check/panel"
"${swift[@]}" "${paint[@]}" "${local[@]}" mac/HostUsage.swift "$src/SisterWindow.swift" tests/ClaudeSisterChatPanel.swift -o "$check/chat-panel"
"$check/chat-panel" "$src/Art" "$check/desktop"
if [[ "${1:-}" == --desktop ]]; then
  "$check/panel" "$src/Art" "$check/desktop"
fi
echo "Test artifacts: $check"
