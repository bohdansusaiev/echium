#!/bin/bash
# Signs the releases' checksums (dist/*.zip.sha256) with the release key, for the updater to check. The key's private
# half comes in RELEASE_SIGNING_KEY: on GitHub a secret, seen by this step alone. Without a public half in
# Updater-Info.plist there's no updater in the app, and nothing to sign.
set -euo pipefail
cd "$(dirname "$0")/.."
public="$(/usr/libexec/PlistBuddy -c 'Print :EchiumReleaseKey' Packaging/Updater-Info.plist)"
[ -n "$public" ] || { echo "No release key in Updater-Info.plist: nothing to sign"; exit 0; }
[ -n "${RELEASE_SIGNING_KEY:-}" ] || { echo "RELEASE_SIGNING_KEY is missing: this release couldn't be installed" >&2; exit 1; }
folder="$(mktemp -d)"
trap 'rm -rf "$folder"' EXIT
(umask 077; printf '%s' "$RELEASE_SIGNING_KEY" > "$folder/key")
unset RELEASE_SIGNING_KEY
[ "$(swift scripts/release-key.swift public "$folder/key")" = "$public" ] ||
    { echo "The signing key isn't the one in Updater-Info.plist: no Echium would accept this release" >&2; exit 1; }
for sum in dist/Echium.zip.sha256 dist/Echium-intel.zip.sha256; do
    swift scripts/release-key.swift sign "$folder/key" "$sum"
done
