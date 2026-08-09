#!/bin/bash
set -euo pipefail

IPA_PATH="${1:?usage: verify-injected-ipa.sh IPA}"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

unzip -tq "$IPA_PATH" >/dev/null
unzip -q "$IPA_PATH" -d "$TEMP_DIR"
APP_PATH="$(find "$TEMP_DIR/Payload" -maxdepth 1 -type d -name '*.app' -print -quit)"
if [[ -z "$APP_PATH" ]]; then
  echo "error: injected IPA contains no top-level app" >&2
  exit 1
fi

EXECUTABLE="$(plutil -extract CFBundleExecutable raw "$APP_PATH/Info.plist")"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP_PATH/Info.plist")"
BUILD="$(plutil -extract CFBundleVersion raw "$APP_PATH/Info.plist")"
BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$APP_PATH/Info.plist")"
MAIN_BINARY="$APP_PATH/$EXECUTABLE"

[[ "$VERSION" == "536.0.0" ]]
[[ "$BUILD" == "810658357" ]]
[[ "$BUNDLE_ID" == "com.facebook.Facebook" ]]
test -f "$APP_PATH/Frameworks/Glow.dylib"
test -f "$APP_PATH/Frameworks/FollowingOnly.dylib"
test -f "$APP_PATH/Frameworks/CydiaSubstrate.framework/CydiaSubstrate"
test -d "$APP_PATH/Glow.bundle"
test ! -d "$APP_PATH/PlugIns"
test "$(lipo -archs "$APP_PATH/Frameworks/FollowingOnly.dylib")" = "arm64"

otool -L "$MAIN_BINARY" | grep -F '@rpath/Glow.dylib' | grep -F 'weak' >/dev/null
otool -L "$MAIN_BINARY" | grep -F '@rpath/FollowingOnly.dylib' | grep -F 'weak' >/dev/null
otool -L "$APP_PATH/Frameworks/Glow.dylib" \
  | grep -F '@rpath/CydiaSubstrate.framework/CydiaSubstrate' >/dev/null
otool -L "$APP_PATH/Frameworks/FollowingOnly.dylib" \
  | grep -F '@rpath/CydiaSubstrate.framework/CydiaSubstrate' >/dev/null
otool -l "$MAIN_BINARY" \
  | grep -A2 'LC_RPATH' \
  | grep -F '@executable_path/Frameworks' >/dev/null
strings "$APP_PATH/Frameworks/FollowingOnly.dylib" \
  | grep -F 'Facebook 536.0.0 (810658357)' >/dev/null
strings "$APP_PATH/Frameworks/FollowingOnly.dylib" \
  | grep -F -- '-<FBNewsFeedQueryCheckoutController queryConfigurationForSession:feedName:>' >/dev/null
for marker in \
  'NewsFeedMostRecent' \
  'FBNavigationItemSubnavController' \
  'FBRootIntentHandler' \
  'initialTab' \
  '-<FBNavigationItemSubnavController setItems:newSelectedIndex:invokeAction:>' \
  '-<FBAppSectionManager hideTab:>'
do
  strings "$APP_PATH/Frameworks/FollowingOnly.dylib" | grep -F -- "$marker" >/dev/null
done
nm -gU "$APP_PATH/Frameworks/CydiaSubstrate.framework/CydiaSubstrate" \
  | grep -F '_MSHookFunction' >/dev/null

ldid -h "$MAIN_BINARY" 2>&1 | grep -F 'CDHash=' >/dev/null
ldid -h "$APP_PATH/Frameworks/Glow.dylib" 2>&1 | grep -F 'CDHash=' >/dev/null
ldid -h "$APP_PATH/Frameworks/FollowingOnly.dylib" 2>&1 | grep -F 'CDHash=' >/dev/null

echo "Verified injected Facebook $VERSION ($BUILD) IPA"
