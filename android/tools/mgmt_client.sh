#!/system/bin/sh
# Minimal OpenVPN management client for smoke-core.sh, runs on the phone as the app user.
# The Android build of the core asks its host app to protect every socket (NEED-OK PROTECTFD)
# and waits for the answer. This script plays the app: it releases the hold and answers "ok".
# It never sees the password: the test passes it in a file.
# Usage: mgmt_client.sh <socket path> <seconds>

SOCK="$1"
SECONDS_MAX="$2"
FIFO="$SOCK.in"
END=$(( $(date +%s) + SECONDS_MAX ))

rm -f "$FIFO"
mkfifo "$FIFO" || exit 1
# Keep the fifo open for reading and writing so that the pipeline below never blocks on it.
exec 3<>"$FIFO"

# Wait until the core has created its management socket.
while [ ! -S "$SOCK" ]; do
  [ "$(date +%s)" -ge "$END" ] && { rm -f "$FIFO"; exit 1; }
  sleep 0.2
done

timeout $(( END - $(date +%s) )) nc -U "$SOCK" <&3 | while IFS= read -r line; do
  case "$line" in
    '>HOLD:'*) echo 'hold release' >&3 ;;
    '>NEED-OK:Need '*)
      kind="${line#*Need \'}"
      kind="${kind%%\'*}"
      echo "needok $kind ok" >&3
      ;;
  esac
done
rm -f "$FIFO"
