#!/bin/bash
# Connection smoke test: the app imports the profile, finds the server, opens the SSO page in the phone
# browser, receives the SAML response on 127.0.0.1:35001 and starts the second connection.
# Usage: AWSVPN_PROFILE=file.ovpn AWSVPN_HOST=cvpn-endpoint-....amazonaws.com ./smoke-connect.sh
#   (phone connected with adb, unlocked, mobile data on, Wi-Fi off)
# You sign in through the SSO page on the phone. Output is also written to ../logs/smoke-connect-<time>.log

DIR="$(cd "$(dirname "$0")/.." && pwd)"
APK="$DIR/ics-openvpn/main/build/intermediates/apk/debug/main-debug.apk"
PKG="app.awsvpn.client"
CONF="${AWSVPN_PROFILE:-}"
HOST="${AWSVPN_HOST:-}"
LOG_DIR="$DIR/logs"
LOG="$LOG_DIR/smoke-connect-$(date '+%Y%m%d-%H%M%S').log"
RAW="$(mktemp)"

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"
: > "$LOG"
chmod 600 "$LOG"
exec > >(tee -a "$LOG") 2>&1

log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
fail() { log "ERROR: $1"; exit 1; }
trap 'rm -f "$RAW"; log "Log saved: $LOG"' EXIT

[ -f "$CONF" ] || fail "set AWSVPN_PROFILE to the .ovpn file exported from AWS"
[ -n "$HOST" ] || fail "set AWSVPN_HOST to the endpoint address (cvpn-endpoint-....amazonaws.com)"
adb get-state >/dev/null 2>&1 || fail "the phone is not connected through adb"
[ -f "$APK" ] || fail "the APK is not built"

log "1/4 Installing the app and granting permissions..."
adb install -r -t "$APK" >/dev/null || fail "could not install the APK"
adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS 2>/dev/null
adb shell cmd appops set $PKG ACTIVATE_VPN allow 2>/dev/null

log "2/4 Sending the profile (file from the Mac + remote line)..."
{ cat "$CONF"; echo "remote $HOST 443"; } \
  | adb shell "run-as $PKG sh -c 'mkdir -p files && cat > files/test.ovpn'" || fail "could not send the profile"

log "3/4 Starting the connection. Sign in through SSO in the phone browser (3 minutes)."
adb logcat -c
adb shell input keyevent KEYCODE_WAKEUP
adb shell am force-stop $PKG
adb shell am start -n $PKG/app.awsvpn.client.MainScreen --es import_path test.ovpn --ez auto_connect true >/dev/null

# Wait for the end of the run: connected, failed, or 4 minutes.
for _ in $(seq 1 240); do
  sleep 1
  adb logcat -d -v time 2>/dev/null | grep -v 's ago\]' > "$RAW"
  grep -qE 'Initialization Sequence Completed|Sign-in not completed|Sign-in error|Authentication failed|Options error' "$RAW" && break
done
sleep 3
# The app replays older log lines marked "[N s ago]"; they belong to earlier runs.
adb logcat -d -v time 2>/dev/null | grep -v 's ago\]' > "$RAW"

log "4/4 Summary (secrets hidden)"
# Show only the useful lines; redact addresses and session ids once more as a safety net.
grep -E 'OpenVPN|app.awsvpn|SsoSession|Browser opened|SSO response|Password length|PUSH|Initialization|AUTH|VERIFY X509|Peer Connection|tun|route|DNS|Connected|MANAGEMENT' "$RAW" \
  | sed -E -e 's#https?://[^ ]+#<url hidden>#g' -e 's#CRV1:R:[^:]+:#CRV1:R:<hidden>:#g' -e 's#CRV1::[^ ]+#CRV1::<hidden>#g' \
  | cut -c1-220 | tail -60

if grep -q 'Initialization Sequence Completed' "$RAW"; then
  log "RESULT: OK, the second connection reached Initialization Sequence Completed"
else
  log "RESULT: the tunnel is not up"
fi
