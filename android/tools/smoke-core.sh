#!/bin/bash
# Core smoke test: the patched OpenVPN core (built by ics-openvpn) accepts a ~21 KB SAML password
# and reaches PUSH_REPLY. The core runs on the phone via adb; the SSO login (browser + listener
# on 127.0.0.1:35001) runs on this Mac, like the AWS desktop client.
# The core runs as the debug app user (run-as app.awsvpn.client): the shell user cannot create
# unix sockets, and the Android core needs a management socket. The tunnel is not opened
# (--dev null): this test only checks the handshake and the long password.
# Usage: AWSVPN_PROFILE=file.ovpn AWSVPN_HOST=cvpn-endpoint-....amazonaws.com ./smoke-core.sh
#   (the phone must be connected with adb, mobile data on, Wi-Fi off)
# Output is also written to ../logs/smoke-core-<timestamp>.log

DIR="$(cd "$(dirname "$0")/.." && pwd)"
CONF="${AWSVPN_PROFILE:-}"
HOST="${AWSVPN_HOST:-}"
PORT=443
SAML_PORT=35001
APK="$DIR/ics-openvpn/main/build/intermediates/apk/debug/main-debug.apk"
PKG="app.awsvpn.client"
REMOTE="files/t"   # relative to the app data directory
LOG_DIR="$DIR/logs"
LOG="$LOG_DIR/smoke-core-$(date '+%Y%m%d-%H%M%S').log"
RESP="$(mktemp)"
AUTH="$(mktemp)"
LISTENER_PID=""

mkdir -p "$LOG_DIR"
chmod 700 "$LOG_DIR"
: > "$LOG"
chmod 600 "$LOG"
chmod 600 "$RESP" "$AUTH"
exec > >(tee -a "$LOG") 2>&1

# Print a message with a timestamp.
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

# Hide the SSO URL and the session id so they never end up in the log.
redact() {
  sed -E -e 's#https://[^ ]+#<url redacted>#g' -e 's#CRV1:R:[^:]+:#CRV1:R:<state redacted>:#g'
}

# Remove all secrets from the Mac and from the phone, stop the listener.
cleanup() {
  rm -f "$RESP" "$AUTH"
  adb shell "run-as $PKG rm -f $REMOTE/auth.txt" 2>/dev/null
  [ -n "$LISTENER_PID" ] && kill "$LISTENER_PID" 2>/dev/null
  log "Log saved: $LOG"
}
trap cleanup EXIT

fail() { log "ERROR: $1"; exit 1; }

[ -f "$CONF" ] || fail "set AWSVPN_PROFILE to the .ovpn file exported from AWS"
[ -n "$HOST" ] || fail "set AWSVPN_HOST to the endpoint address (cvpn-endpoint-....amazonaws.com)"
[ -f "$APK" ] || fail "the APK is not built ($APK)"
adb get-state >/dev/null 2>&1 || fail "the phone is not connected through adb"
command -v python3 >/dev/null || fail "python3 not found"

log "Start. Log: $LOG"
log "Phone: $(adb shell getprop ro.product.model | tr -d '\r'), Android $(adb shell getprop ro.build.version.release | tr -d '\r')"

# Step 1: install the debug app (if needed) and copy the profile and the helper into its folder.
log "1/5 Preparing the app and the core on the phone..."
adb install -r -t "$APK" >/dev/null || fail "could not install the APK"
LIBDIR="$(adb shell pm path $PKG | tr -d '\r' | sed 's#package:##; s#/base.apk#/lib/arm64#')"
# Android blocks the network for background apps, so keep the app in the foreground (unlock the phone).
adb shell "input keyevent KEYCODE_WAKEUP; monkey -p $PKG -c android.intent.category.LAUNCHER 1" >/dev/null 2>&1
adb shell "run-as $PKG sh -c 'mkdir -p $REMOTE'" || fail "run-as does not work (is the app a debug build?)"
adb shell "run-as $PKG sh -c 'cat > $REMOTE/vpn.conf'" < "$CONF" || fail "could not copy the profile"
adb shell "run-as $PKG sh -c 'cat > $REMOTE/mgmt_client.sh'" < "$DIR/tools/mgmt_client.sh" || fail "could not copy the helper"
log "Core: $(adb shell "run-as $PKG sh -c 'LD_LIBRARY_PATH=$LIBDIR $LIBDIR/libovpnexec.so --version' 2>&1 | head -1" | tr -d '\r')"

# Step 2: resolve the server address once (random prefix avoids DNS caching).
IP="$(dig +short "$(openssl rand -hex 12).$HOST" | head -1)"
[ -n "$IP" ] || fail "DNS did not return the server address"
log "Server address: $IP"

# Runs the core on the phone with common options. Extra arguments are added at the end.
# A small management client on the phone answers the "protect socket" requests of the core.
run_core() {
  adb shell "run-as $PKG sh -c 'cd $REMOTE && rm -f mgmt.sock && sh mgmt_client.sh mgmt.sock $(($1 + 5))'" >/dev/null 2>&1 &
  local client=$!
  adb shell "run-as $PKG sh -c 'cd $REMOTE && LD_LIBRARY_PATH=$LIBDIR timeout $1 $LIBDIR/libovpnexec.so --config vpn.conf --proto udp --remote $IP $PORT --tmp-dir . --dev null --route-noexec --ifconfig-noexec --script-security 0 --management mgmt.sock unix --management-hold --verb 3 ${*:2}'" 2>&1
  kill "$client" 2>/dev/null
  adb shell "run-as $PKG sh -c 'rm -f $REMOTE/mgmt.sock $REMOTE/mgmt.sock.in'" 2>/dev/null
}

# Step 3: first connection from the phone. The server answers AUTH_FAILED,CRV1.
log "2/5 First connection from the phone (getting the sign-in address)..."
printf 'N/A\nACS::%s\n' "$SAML_PORT" | adb shell "run-as $PKG sh -c 'cat > $REMOTE/auth.txt && chmod 600 $REMOTE/auth.txt'"
FULL="$(run_core 30 --auth-user-pass auth.txt)"
printf '%s\n' "$FULL" | redact
OUT="$(printf '%s\n' "$FULL" | tr -d '\r' | grep 'AUTH_FAILED,CRV1' | head -1)"
[ -n "$OUT" ] || fail "the server did not return AUTH_FAILED,CRV1"
REST="${OUT#*AUTH_FAILED,CRV1:}"
STATE="$(printf '%s' "$REST" | cut -d: -f2)"
URL="https://${REST#*:https://}"
[ -n "$STATE" ] || fail "could not read the session id"
log "Session id and sign-in address read"

# Step 4: listener for the SAML response on the Mac and the browser.
log "3/5 Starting the SSO response listener on 127.0.0.1:$SAML_PORT..."
python3 -I - "$RESP" "$SAML_PORT" <<'PY' &
import http.server, os, sys, time, urllib.parse

out, port = sys.argv[1], int(sys.argv[2])
done = False

class Handler(http.server.BaseHTTPRequestHandler):
    def _reply(self, text):
        data = text.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        self._reply("OK")

    def do_POST(self):
        global done
        length = int(self.headers.get("Content-Length", 0))
        body = self.rfile.read(length).decode()
        value = urllib.parse.parse_qs(body).get("SAMLResponse", [""])[0]
        if value:
            fd = os.open(out, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
            with os.fdopen(fd, "w") as f:
                f.write(value)
            done = True
            self._reply("Signed in. You can close this tab.")
        else:
            self._reply("SSO response not found.")

    def log_message(self, *args):
        pass  # keep the response out of any log

server = http.server.HTTPServer(("127.0.0.1", port), Handler)
server.timeout = 1
deadline = time.time() + 180
while not done and time.time() < deadline:
    server.handle_request()
PY
LISTENER_PID=$!
sleep 1
: > "$RESP"
log "4/5 Opening the browser. Sign in through SSO (3 minutes)..."
open "$URL"
for _ in $(seq 1 180); do
  [ -s "$RESP" ] && break
  sleep 1
done
[ -s "$RESP" ] || fail "no SSO response within 3 minutes"
log "SSO response received, size: $(wc -c < "$RESP" | tr -d ' ') bytes"

# Step 5: second connection from the phone with the long password.
printf '%s\n%s\n' 'N/A' "CRV1::$STATE::$(cat "$RESP")" > "$AUTH"
rm -f "$RESP"
log "Password length for the connection: $(sed -n '2p' "$AUTH" | wc -c | tr -d ' ') bytes"
adb shell "run-as $PKG sh -c 'cat > $REMOTE/auth.txt && chmod 600 $REMOTE/auth.txt'" < "$AUTH" || fail "could not send the password"
rm -f "$AUTH"
log "5/5 Second connection from the phone (40 seconds)..."
SECOND="$(run_core 40 --auth-nocache --auth-user-pass auth.txt)"
adb shell "run-as $PKG rm -f $REMOTE/auth.txt"
printf '%s\n' "$SECOND" | redact | grep -vE 'PUSH: Received control message' | grep -vE '^\s*$'
if printf '%s\n' "$SECOND" | grep -q 'PUSH_REPLY'; then
  log "RESULT: OK, the server sent PUSH_REPLY"
  printf '%s\n' "$SECOND" | tr -d '\r' | grep -o "dhcp-option DNS [0-9.]*" | head -1
  log "Routes in PUSH_REPLY: $(printf '%s\n' "$SECOND" | tr -d '\r' | grep -o 'route [0-9.]* [0-9.]*' | wc -l | tr -d ' ')"
else
  log "RESULT: PUSH_REPLY not received"
fi
