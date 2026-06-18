#!/usr/bin/env bash
# check-adb.sh — verify the host can reach the router over ADB (pre-flight check).
# ADB-only; contains no device keys or secrets (safe to commit).
#
#   ./check-adb.sh            # connect + verify root shell on the default device
#   DEVICE=ip:port ./check-adb.sh
set -euo pipefail
DEVICE="${DEVICE:-192.168.70.1:5555}"

command -v adb >/dev/null 2>&1 || { echo "[check-adb][ERR] adb not found in PATH"; exit 1; }

echo "[check-adb] adb connect $DEVICE"
adb connect "$DEVICE" >/dev/null 2>&1 || true

if adb -s "$DEVICE" shell 'echo ok' 2>/dev/null | grep -q ok; then
  ID="$(adb -s "$DEVICE" shell id 2>/dev/null | tr -d '\r')"
  echo "[check-adb] OK — $DEVICE reachable ($ID)"
  echo "[check-adb] you can now run: ./deploy.sh"
else
  cat <<EOF
[check-adb] device not reachable over adb.
  The router's adbd must be listening on tcp:${DEVICE##*:}.
  Start it on the device (any root channel), e.g.:
      adbd -P ${DEVICE##*:} &
  then re-run this script.
EOF
  exit 1
fi
