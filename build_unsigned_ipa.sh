#!/usr/bin/env bash
# Build an unsigned, arm64e IPA ready to be re-signed with 全能签 / ESign.
# Requires macOS with Xcode (iOS 27 SDK).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
OUT="${1:-$ROOT/Fluidity-iPhone17-unsigned.ipa}"
DERIVED="$ROOT/build/DerivedData"

if ! command -v xcodebuild >/dev/null 2>&1; then
    echo "错误：需要 macOS + Xcode（iOS 27 SDK）才能编译此 IPA。" >&2
    exit 1
fi

SDK_VERSION="$(xcrun --sdk iphoneos --show-sdk-version)"
SDK_MAJOR="${SDK_VERSION%%.*}"
if [ "$SDK_MAJOR" -ge 27 ]; then
    DEPLOYMENT_TARGET=27.0
elif [ "$SDK_MAJOR" -ge 26 ]; then
    DEPLOYMENT_TARGET=26.0
else
    DEPLOYMENT_TARGET="$SDK_VERSION"
fi
echo "iOS SDK: ${SDK_VERSION}, deployment target: ${DEPLOYMENT_TARGET}"

xcodebuild \
    -project "$ROOT/Fluidity.xcodeproj" \
    -target Fluidity \
    -configuration Release \
    -sdk iphoneos \
    -arch arm64e \
    CONFIGURATION_BUILD_DIR="$DERIVED/Build/Products/Release-iphoneos" \
    ARCHS=arm64e \
    ONLY_ACTIVE_ARCH=NO \
    IPHONEOS_DEPLOYMENT_TARGET="$DEPLOYMENT_TARGET" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    DEVELOPMENT_TEAM="" \
    PROVISIONING_PROFILE_SPECIFIER="" \
    VALIDATE_PRODUCT=NO \
    build 2>&1 | tee build.log

APP="$DERIVED/Build/Products/Release-iphoneos/Fluidity.app"
test -f "$APP/Fluidity" || { echo "错误：未找到编译产物 Fluidity.app/Fluidity" >&2; exit 1; }

# Strip any signing artifacts so 全能签 / ESign can re-sign cleanly.
rm -rf "$APP/_CodeSignature" "$APP/CodeSignature" "$APP/CodeResources" "$APP/embedded.mobileprovision"
/usr/bin/plutil -lint "$APP/Info.plist" >/dev/null
file "$APP/Fluidity" | grep -q "arm64e" || { echo "错误：产物不是 arm64e 架构" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/Payload"
cp -R "$APP" "$TMP/Payload/Fluidity.app"
(cd "$TMP" && zip -qry "$OUT" Payload)

echo "已生成未签名 IPA：$OUT"
unzip -l "$OUT"
