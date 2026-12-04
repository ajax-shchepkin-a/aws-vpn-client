#!/bin/bash
# Checks that need no phone: unit tests, debug build, exported components, forbidden texts.
# Usage: tools/ci-check.sh
set -u
DIR="$(cd "$(dirname "$0")/.." && pwd)"
export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
if [ -z "${JAVA_HOME:-}" ] && [ -x /usr/libexec/java_home ]; then JAVA_HOME="$(/usr/libexec/java_home -v 17)"; fi
export JAVA_HOME
FAILED=0
step() { printf '== %s\n' "$*"; }
bad() { printf 'FAIL: %s\n' "$*"; FAILED=1; }

cd "$DIR/ics-openvpn" || exit 1

step "unit tests"
./gradlew --no-daemon --build-cache -q :aws-sso:test :updates:test :main:testDebugUnitTest >/dev/null 2>&1 || bad "unit tests"

step "debug build"
# The pipeline builds the app in the emulator job; set AWSVPN_SKIP_DEBUG_BUILD there to build it once.
if [ -z "${AWSVPN_SKIP_DEBUG_BUILD:-}" ]; then
  ./gradlew --no-daemon --build-cache -q :main:assembleDebug -Pandroid.injected.build.abi=arm64-v8a >/dev/null 2>&1 || bad "build"
fi

step "exported components"
EXPORTED=$(grep -c 'android:exported="true"' main/src/main/AndroidManifest.xml)
[ "$EXPORTED" -le 3 ] || bad "manifest has $EXPORTED exported components, expected at most 3"

step "forbidden texts"
cd "$DIR" || exit 1
PATTERN='co-authored-by|anthropic|claude|ajax|cvpn-endpoint-[0-9a-f]{8,}|stage ?[0-9]|\bPOC\b|\bremoved\b|no longer|previously|instead of'
FILES=(README.md SECURITY.md docs tools/apply-aws-patch.sh tools/mgmt_client.sh tools/security-check.sh tools/smoke-core.sh tools/smoke-connect.sh
  ics-openvpn/aws-sso/src ics-openvpn/main/src/main/java/app ics-openvpn/main/src/debug ics-openvpn/main/src/release
  ics-openvpn/main/src/main/res/values/app_strings.xml ics-openvpn/main/src/main/java/de/blinkt/openvpn/core/AppHooks.java
  ics-openvpn/main/src/main/AndroidManifest.xml)
HITS=$(grep -rIniE "$PATTERN" "${FILES[@]}" 2>/dev/null; grep -rInE '[A-Z]+-PATCH' "${FILES[@]}" 2>/dev/null)
[ -z "$HITS" ] || { printf '%s\n' "$HITS"; bad "forbidden words found"; }

step "secrets and private files"
TRACKED=$( { git -C "$DIR" ls-files; git -C "$DIR/ics-openvpn" ls-files | sed 's#^#ics-openvpn/#'; } | sort -u )
BADFILES=$(printf '%s\n' "$TRACKED" | grep -iE '\.(ovpn|pem|key|crt|jks|keystore|p12)$' | grep -v '^tools/testdata/')
[ -z "$BADFILES" ] || { printf '%s\n' "$BADFILES"; bad "key or profile files are tracked"; }
LEAKS=$(cd "$DIR" && printf '%s\n' "$TRACKED" | while read -r f; do [ -f "$f" ] && grep -InE '^[[:space:]]*-----BEGIN [A-Z ]*PRIVATE KEY-----[[:space:]]*$|cvpn-endpoint-[0-9a-f]{8,}' "$f" /dev/null; done)
[ -z "$LEAKS" ] || { printf '%s\n' "$LEAKS"; bad "key material or a real endpoint name found"; }

[ "$FAILED" -eq 0 ] && echo "ALL OK" || { echo "CHECK FAILED"; exit 1; }
