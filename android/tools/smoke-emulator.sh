#!/bin/bash
# Start-up smoke test for an emulator or a phone, with no sign-in and no network needed.
# Usage: tools/smoke-emulator.sh <debug|release> <apk>
#   debug:   installs the APK, imports tools/testdata/sample.ovpn through the debug hooks, checks that the
#            profile is listed, restarts the app and checks that the profile is read back, runs the update job.
#   release: installs the APK, starts the app and checks that it runs without a crash and that the signature is valid.
set -u
MODE="${1:?debug or release}"
APK="${2:?path of the APK}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
PKG="app.awsvpn.client"
PROFILE_NAME="Smoke"
FAILED=0

step() { printf '== %s\n' "$*"; }
fail() { printf 'FAIL: %s\n' "$*"; FAILED=1; }
screen_text() { adb shell uiautomator dump /sdcard/window.xml >/dev/null 2>&1; adb shell cat /sdcard/window.xml | grep -o 'text="[^"]*"'; }
crashed() { adb logcat -d -b crash 2>/dev/null | grep -q "FATAL EXCEPTION"; }
focus_is_app() { adb shell dumpsys window | grep mCurrentFocus | grep -q "$PKG"; }
launch() {
  adb shell am force-stop "$PKG"
  adb shell am start -n "$PKG/.MainScreen" ${@+"$@"} >/dev/null
  for _ in $(seq 1 20); do focus_is_app && break; sleep 1; done
  sleep 2
}

adb get-state >/dev/null 2>&1 || { echo "No emulator or phone is connected"; exit 1; }
adb logcat -c

step "install"
adb install -r -t "$APK" >/dev/null || { echo "Install failed"; exit 1; }
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS 2>/dev/null

if [ "$MODE" = "release" ]; then
  step "signature"
  SIGNER="$(ls -d "$ANDROID_HOME"/build-tools/*/ | tail -1)apksigner"
  "$SIGNER" verify "$APK" >/dev/null 2>&1 || fail "the signature is not valid"
  step "start"
  launch
  focus_is_app || fail "the app screen is not in front"
  screen_text | grep -q "AWS" || fail "the main screen did not show"
else
  step "import the sample profile"
  adb shell "run-as $PKG sh -c 'mkdir -p files && cat > files/sample.ovpn'" < "$DIR/tools/testdata/sample.ovpn" || fail "could not send the profile"
  launch --es import_path sample.ovpn --es import_name "$PROFILE_NAME"
  focus_is_app || fail "the app screen is not in front"
  screen_text | grep -q "\"$PROFILE_NAME\"" || fail "the profile is not listed after the import"

  step "restart and read the profile back"
  launch
  screen_text | grep -q "\"$PROFILE_NAME\"" || fail "the profile is not listed after a restart"

  step "update job"
  adb shell cmd jobscheduler run -f "$PKG" 7002 >/dev/null 2>&1
  sleep 5
fi

step "crash log"
crashed && { adb logcat -d -b crash | head -30; fail "the app crashed"; }
adb shell rm -f /sdcard/window.xml

[ "$FAILED" -eq 0 ] && echo "SMOKE OK ($MODE)" || { echo "SMOKE FAILED ($MODE)"; exit 1; }
