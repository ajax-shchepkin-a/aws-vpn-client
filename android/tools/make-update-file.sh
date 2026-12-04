#!/bin/bash
# Writes the version file for an APK: the app reads it to tell the user about a new version.
# Usage: tools/make-update-file.sh <version> <download-url> [notes] > version.json
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${1:?version, for example 1.1.0}"
URL="${2:?https download address of the APK}"
NOTES="${3:-}"
case "$URL" in https://*) ;; *) echo "The address must start with https://" >&2; exit 1;; esac
SHA="$("$DIR/tools/sha256.sh" "$DIR/dist/aws-vpn-client.apk" | cut -d" " -f1)"
# JSON text: escape backslash and quote, write line breaks as \n.
ESCAPED="$(printf '%s' "$NOTES" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk 'BEGIN{ORS="\\n"} {print}' | sed 's/\\n$//')"
printf '{\n  "version": "%s",\n  "url": "%s",\n  "sha256": "%s",\n  "notes": "%s"\n}\n' "$VERSION" "$URL" "$SHA" "$ESCAPED"
