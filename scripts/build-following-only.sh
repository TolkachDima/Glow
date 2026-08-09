#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
OUTPUT_PATH="${1:-$ROOT_DIR/build/FollowingOnly.dylib}"
OUTPUT_DIR="$(dirname "$OUTPUT_PATH")"
SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"

mkdir -p "$OUTPUT_DIR"

xcrun --sdk iphoneos clang \
  -arch arm64 \
  -isysroot "$SDK_PATH" \
  -miphoneos-version-min=15.1 \
  -fobjc-arc \
  -fblocks \
  -fvisibility=hidden \
  -Wall \
  -Wextra \
  -Werror \
  -dynamiclib \
  -install_name '@rpath/FollowingOnly.dylib' \
  -F "$ROOT_DIR/FollowingOnly/Stubs" \
  -framework Foundation \
  -framework CydiaSubstrate \
  "$ROOT_DIR/FollowingOnly/FollowingOnly.m" \
  "$ROOT_DIR/FollowingOnly/FollowingOnlyClassifier.m" \
  -o "$OUTPUT_PATH"

test "$(lipo -archs "$OUTPUT_PATH")" = "arm64"
otool -D "$OUTPUT_PATH" | grep -F '@rpath/FollowingOnly.dylib' >/dev/null
otool -L "$OUTPUT_PATH" \
  | grep -F '@rpath/CydiaSubstrate.framework/CydiaSubstrate (compatibility version 0.0.0' >/dev/null
strings "$OUTPUT_PATH" | grep -F 'Facebook 536.0.0 (810658357)' >/dev/null
xcrun dyld_info -inits "$OUTPUT_PATH" | grep -F '_FBFOInitialize' >/dev/null

echo "Built $OUTPUT_PATH"
