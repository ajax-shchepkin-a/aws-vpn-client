#!/bin/bash
# Security check, run it after a connection (smoke-connect.sh) on the phone.
# It looks for SSO secrets in logcat and in all app storage and prints only COUNTS, never the content.
# Secrets: SAML response (base64 of "<saml"), "SAMLResponse", a CRV1 login string, the SSO state and any https address.
PKG="app.awsvpn.client"
APKMF="$(dirname "$0")/../ics-openvpn/main/build/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml"
PAT='PHNhbWw|SAMLResponse|CRV1::[^<]|CRV1:R:[^<]|https://'
FLAG=$(mktemp); trap 'rm -f "$FLAG"' EXIT

count() { # $1 = label, stdin = data
  local n; n=$(grep -a -c -E "$PAT")
  printf '%-34s %s\n' "$1" "$n"
  [ "$n" != "0" ] && echo 1 > "$FLAG"
}

echo "== Secrets (0 is the goal) =="
UID_APP=$(adb shell pm list packages -U $PKG | tr -d '\r' | grep -o 'uid:[0-9]*' | cut -d: -f2)
adb logcat -d -v uid | awk -v u="$UID_APP" '$3 == u' | count "logcat (lines of this app)"
for dir in files cache shared_prefs databases no_backup code_cache; do
  # run-as works only for a debug build; tar keeps binary files like logdata.bin in the check
  adb exec-out "run-as $PKG sh -c 'tar -c $dir 2>/dev/null'" | count "app dir: $dir"
done
adb exec-out "run-as $PKG sh -c 'tar -c files/logs 2>/dev/null'" | count "saved log files"

echo "== Crashes =="
n=$(adb logcat -d -v uid | awk -v u="$UID_APP" '$3 == u' | grep -a -c "FATAL EXCEPTION")
echo "crashes of this app in logcat: $n"; [ "$n" != "0" ] && echo 1 > "$FLAG"
echo "== Backup =="
adb shell dumpsys package $PKG | grep -m1 -o "ALLOW_BACKUP" >/dev/null && { echo "allowBackup is ON"; echo 1 > "$FLAG"; } || echo "allowBackup is off"

echo "== Exported components (declared in the merged manifest) =="
python3 -I - "$APKMF" <<'PY'
import re, sys
s = open(sys.argv[1]).read()
for tag in ("activity", "activity-alias", "service", "receiver", "provider"):
    for m in re.finditer(r'<%s\b(.*?)>' % tag, s, re.S):
        a = m.group(1)
        n = re.search(r'android:name="([^"]+)"', a)
        e = re.search(r'android:exported="([^"]+)"', a)
        p = re.search(r'android:permission="([^"]+)"', a)
        if e and e.group(1) == "true":
            print("  %s %s%s" % (tag, n.group(1), "  (needs " + p.group(1) + ")" if p else ""))
print("== Permissions ==")
for m in re.finditer(r'<uses-permission[^>]*android:name="([^"]+)"', s):
    print("  " + m.group(1))
PY
[ ! -s "$FLAG" ] && echo "RESULT: OK, no secrets found" || { echo "RESULT: PROBLEM, see counts above"; exit 1; }
