#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build/tests"
TEST_BINARY="$BUILD_DIR/FollowingOnlyClassifierTests"

mkdir -p "$BUILD_DIR"

xcrun --sdk macosx clang \
  -fobjc-arc \
  -fblocks \
  -Wall \
  -Wextra \
  -Werror \
  -framework Foundation \
  -I "$ROOT_DIR/FollowingOnly" \
  "$ROOT_DIR/FollowingOnly/FollowingOnlyClassifier.m" \
  "$ROOT_DIR/FollowingOnly/Tests/ClassifierTests.m" \
  -o "$TEST_BINARY"

"$TEST_BINARY"
