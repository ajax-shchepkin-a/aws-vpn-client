#!/bin/bash
# Apply the AWS patch (long SAML password support) to the OpenVPN core inside ics-openvpn.
# Safe to run twice: it skips the patch when it is already applied.
DIR="$(cd "$(dirname "$0")/.." && pwd)"
CORE="$DIR/ics-openvpn/main/src/main/cpp/openvpn"
PATCH="$DIR/patches/aws-2.8.patch"

if git -C "$CORE" apply --check "$PATCH" 2>/dev/null; then
  git -C "$CORE" apply "$PATCH" && echo "AWS patch applied."
elif git -C "$CORE" apply --check --reverse "$PATCH" 2>/dev/null; then
  echo "AWS patch is already applied."
else
  echo "ERROR: the patch does not fit this version of the core." >&2
  exit 1
fi
