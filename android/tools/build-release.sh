#!/bin/bash
# Builds the release APK for all ABIs, signed with the release key, and copies it to dist/.
# The key is read from $AWSVPN_SIGNING (default ~/.awsvpn-release/signing.properties), a file with
# keystoreFile, keystorePassword, keystoreAliasPassword and keystoreAlias. See docs/RELEASE.md.
# Usage: tools/build-release.sh
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROPS="${AWSVPN_SIGNING:-$HOME/.awsvpn-release/signing.properties}"
[ -f "$PROPS" ] || { echo "No signing file: $PROPS (see docs/RELEASE.md)"; exit 1; }
export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then JAVA_HOME="$(/usr/libexec/java_home -v 17)"; fi
export JAVA_HOME

ARGS=()
while IFS= read -r line; do [ -n "$line" ] && ARGS+=("-P$line"); done < "$PROPS"

cd "$DIR/ics-openvpn"
./gradlew --no-daemon -q :main:assembleRelease "${ARGS[@]}" -Dorg.gradle.jvmargs=-Xmx4g
APK="main/build/outputs/apk/release/main-release.apk"
SIGNER="$(ls -d "$ANDROID_HOME"/build-tools/*/ | tail -1)apksigner"
"$SIGNER" verify --print-certs "$APK" 2>&1 | grep -E 'Signer #1 certificate (DN|SHA-256)|DN:|SHA-256 digest'
mkdir -p "$DIR/dist"
cp "$APK" "$DIR/dist/aws-vpn-client.apk"
"$DIR/tools/sha256.sh" "$DIR/dist/aws-vpn-client.apk"
