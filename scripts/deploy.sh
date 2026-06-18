#!/usr/bin/env bash
# deploy.sh — push the torvpn bundle to the ZLT X28 and start it. ADB ONLY.
# (ADB must already be enabled on the device, listening on :5555.)
#
#   ./deploy.sh                 # deploy + start (LAN VPN)
#   ./deploy.sh start|stop|status|test|router-on   # run a torvpn command remotely
#
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
BUNDLE="$ROOT/bundle"

DEVICE="${DEVICE:-192.168.70.1:5555}"
REMOTE_DIR="/tmp/torvpn"

adb connect "$DEVICE" >/dev/null 2>&1 || true
A(){ adb -s "$DEVICE" "$@"; }

# sanity: is the device reachable over adb?
if ! A shell 'echo ok' 2>/dev/null | grep -q ok; then
  echo "[deploy][ERR] device $DEVICE not reachable over adb."
  echo "              enable adb first, then retry."
  exit 1
fi

CMD="${1:-deploy}"
if [ "$CMD" = "deploy" ]; then
  echo "[deploy] mkdir $REMOTE_DIR"; A shell "mkdir -p $REMOTE_DIR"
  echo "[deploy] pushing tor (8M) ...";          A push "$BUNDLE/tor"           "$REMOTE_DIR/tor"          >/dev/null
  echo "[deploy] pushing lyrebird (15M) ...";     A push "$BUNDLE/lyrebird"      "$REMOTE_DIR/lyrebird"     >/dev/null
  echo "[deploy] pushing bridges ...";            A push "$BUNDLE/bridges.obfs4" "$REMOTE_DIR/bridges.obfs4" >/dev/null
  echo "[deploy] pushing torvpn ...";             A push "$BUNDLE/torvpn"        "$REMOTE_DIR/torvpn"       >/dev/null
  A shell "chmod 755 $REMOTE_DIR/tor $REMOTE_DIR/lyrebird $REMOTE_DIR/torvpn"
  echo "[deploy] starting torvpn ..."
  A shell "$REMOTE_DIR/torvpn start"
else
  A shell "$REMOTE_DIR/torvpn $CMD"
fi
