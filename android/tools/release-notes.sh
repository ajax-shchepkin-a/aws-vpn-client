#!/bin/bash
# Prints the notes of one version from CHANGELOG.md (the lines under "## <version>").
# Usage: tools/release-notes.sh <version>   Exits with an error when the section is empty.
set -eu
DIR="$(cd "$(dirname "$0")/.." && pwd)"
NOTES="$(awk -v v="${1:?version}" '$0 == "## " v {f=1; next} /^## / {f=0} f' "$DIR/CHANGELOG.md" | sed '/^[[:space:]]*$/d')"
[ -n "$NOTES" ] || { echo "CHANGELOG.md has no notes for version $1" >&2; exit 1; }
printf '%s\n' "$NOTES"
