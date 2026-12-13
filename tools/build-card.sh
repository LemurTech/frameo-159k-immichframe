#!/usr/bin/env bash
# Lay out a Frameo SD card from a mounted card, your ADB public key, and a built payload APK.
#
#   ./build-card.sh <card-mount> <adbkey.pub> <payload.apk> [--force]
#
# --force allows writing over an existing payload on the card. Without it the
# script refuses, because a stale adb_setup at the card root silently wins over
# a new one (the payload finds itself with find -maxdepth 2, first match).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FORCE=0
ARGS=()

for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    *) ARGS+=("$arg") ;;
  esac
done

if [ "${#ARGS[@]}" -ne 3 ]; then
  echo "usage: $0 <card-mount> <adbkey.pub> <payload.apk> [--force]" >&2
  exit 2
fi

CARD="${ARGS[0]}"
PUB="${ARGS[1]}"
APK="${ARGS[2]}"

NAME_FILE="$ROOT/payload/payload-apk-name.txt"
SETUP="$ROOT/payload/adb_setup"
CONFIG_SRC="$ROOT/payload/frameo_utilities.config"

[ -d "$CARD" ]        || { echo "error: card mount not found: $CARD" >&2; exit 1; }
[ -w "$CARD" ]        || { echo "error: card mount not writable: $CARD" >&2; exit 1; }
[ -f "$PUB" ]         || { echo "error: public key not found: $PUB" >&2; exit 1; }
[ -f "$APK" ]         || { echo "error: payload APK not found: $APK" >&2; exit 1; }
[ -f "$SETUP" ]       || { echo "error: missing $SETUP" >&2; exit 1; }
[ -f "$CONFIG_SRC" ]  || { echo "error: missing $CONFIG_SRC" >&2; exit 1; }
[ -f "$NAME_FILE" ]   || { echo "error: missing $NAME_FILE" >&2; exit 1; }

APK_NAME="$(tr -d '\r\n' < "$NAME_FILE")"
[ -n "$APK_NAME" ]    || { echo "error: payload APK name file is empty" >&2; exit 1; }

# Refuse to shadow an existing payload unless explicitly told to replace it.
if [ "$FORCE" -eq 0 ]; then
  for existing in "$CARD/adb_setup" "$CARD/Frameo_utilities/$APK_NAME"; do
    if [ -e "$existing" ]; then
      echo "error: already present: $existing" >&2
      echo "       wipe the card, or re-run with --force to replace." >&2
      exit 1
    fi
  done
fi

# The key must be a single line; a trailing newline is fine, extra lines are not.
KEY_LINES="$(grep -cve '^[[:space:]]*$' "$PUB" || true)"
[ "$KEY_LINES" = "1" ] || { echo "error: $PUB must contain exactly one key line (found $KEY_LINES)" >&2; exit 1; }

mkdir -p "$CARD/Frameo_utilities"

printf 'auto_run=action_update_version\n' > "$CARD/Frameo_utilities/frameo_utilities.config"
grep -ve '^[[:space:]]*$' "$PUB" > "$CARD/adbkey"
cp "$SETUP" "$CARD/adb_setup"
cp "$APK"   "$CARD/Frameo_utilities/$APK_NAME"
chmod 755 "$CARD/adb_setup"

# The payload must not carry CRLF, or /system/bin/sh refuses it.
if grep -q $'\r' "$CARD/adb_setup"; then
  echo 'error: adb_setup has CRLF line endings; convert to LF' >&2
  exit 1
fi

sync

echo "card ready at $CARD"
echo
echo "  adb_setup                $(wc -c < "$CARD/adb_setup") bytes  sha256 $(sha256sum "$CARD/adb_setup" | cut -d' ' -f1)"
echo "  adbkey                   $(wc -c < "$CARD/adbkey") bytes"
echo "  frameo_utilities.config  $(wc -c < "$CARD/Frameo_utilities/frameo_utilities.config") bytes"
echo "  payload APK              $(wc -c < "$CARD/Frameo_utilities/$APK_NAME") bytes"
echo
echo "Insert the card with the frame running, wait 5-10 seconds, then look for"
echo "'APK successfully installed' and read result.txt at the card root."
