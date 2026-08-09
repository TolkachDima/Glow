#!/bin/bash
set -euo pipefail

IPA_PATH="${1:?usage: validate-facebook-ipa.sh IPA [VERSION] [BUILD]}"
EXPECTED_VERSION="${2:-536.0.0}"
EXPECTED_BUILD="${3:-810658357}"
EXPECTED_MAIN_SHA256="2d191f2e49c38e0a68e36e4e1688235f8fd9e101afaaa43f230ff25fa49cfcf4"
EXPECTED_SHARED_SHA256="825460c99d5b71dafd5a57ca7e82f405ce33088e908d55b36c4427c502374e4b"
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

unzip -tq "$IPA_PATH" >/dev/null
INFO_ENTRY="$(zipinfo -1 "$IPA_PATH" | awk '
  $0 ~ "^Payload/[^/]+\\.app/Info\\.plist$" && !found { print; found = 1 }
')"
if [[ -z "$INFO_ENTRY" ]]; then
  echo "error: IPA has no top-level app Info.plist" >&2
  exit 1
fi

unzip -p "$IPA_PATH" "$INFO_ENTRY" > "$TEMP_DIR/Info.plist"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$TEMP_DIR/Info.plist")"
BUILD="$(plutil -extract CFBundleVersion raw "$TEMP_DIR/Info.plist")"
BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$TEMP_DIR/Info.plist")"
EXECUTABLE="$(plutil -extract CFBundleExecutable raw "$TEMP_DIR/Info.plist")"

if [[ "$VERSION" != "$EXPECTED_VERSION" || "$BUILD" != "$EXPECTED_BUILD" ]]; then
  echo "error: unsupported Facebook $VERSION ($BUILD); expected $EXPECTED_VERSION ($EXPECTED_BUILD)" >&2
  exit 1
fi
if [[ "$BUNDLE_ID" != "com.facebook.Facebook" ]]; then
  echo "error: unexpected source bundle ID: $BUNDLE_ID" >&2
  exit 1
fi

APP_ENTRY="${INFO_ENTRY%/Info.plist}"
unzip -p "$IPA_PATH" "$APP_ENTRY/$EXECUTABLE" > "$TEMP_DIR/$EXECUTABLE"
unzip -p "$IPA_PATH" \
  "$APP_ENTRY/Frameworks/FBSharedFramework.framework/FBSharedFramework" \
  > "$TEMP_DIR/FBSharedFramework"
ARCHS="$(lipo -archs "$TEMP_DIR/$EXECUTABLE")"
MAIN_SHA256="$(shasum -a 256 "$TEMP_DIR/$EXECUTABLE" | awk '{ print $1 }')"
SHARED_SHA256="$(shasum -a 256 "$TEMP_DIR/FBSharedFramework" | awk '{ print $1 }')"
CRYPTID="$(otool -l "$TEMP_DIR/$EXECUTABLE" | awk '
  /cmd LC_ENCRYPTION_INFO/ { in_encryption = 1; next }
  in_encryption && $1 == "cryptid" { print $2; exit }
')"

if [[ "$ARCHS" != "arm64" ]]; then
  echo "error: expected a thin arm64 executable, found: $ARCHS" >&2
  exit 1
fi
if [[ "$CRYPTID" != "0" ]]; then
  echo "error: source executable is encrypted (cryptid=$CRYPTID)" >&2
  exit 1
fi
if [[ "$MAIN_SHA256" != "$EXPECTED_MAIN_SHA256" || "$SHARED_SHA256" != "$EXPECTED_SHARED_SHA256" ]]; then
  echo "error: Facebook binaries do not match the analyzed 536.0.0 build" >&2
  exit 1
fi

echo "FB_VERSION=$VERSION"
echo "FB_BUILD=$BUILD"
echo "FB_BUNDLE_ID=$BUNDLE_ID"
echo "FB_ARCHS=$ARCHS"
echo "FB_CRYPTID=$CRYPTID"
echo "FB_MAIN_SHA256=$MAIN_SHA256"
echo "FB_SHARED_SHA256=$SHARED_SHA256"
