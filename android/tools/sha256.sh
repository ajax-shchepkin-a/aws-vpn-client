#!/bin/bash
# Prints the SHA-256 of a file (macOS: shasum, Linux: sha256sum). Usage: tools/sha256.sh file
if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi
