#!/usr/bin/env bash
# refresh-bridges.sh — pull fresh obfs4 bridges from Tor's moat API and update
# the bundle (and optionally the live device). obfs4 bridges get blocked over
# time on censored networks; re-run this when the router stops bootstrapping.
#
# Needs a working Tor SOCKS on the Mac (Tor Browser running) to reach moat.
#   SOCKS default 127.0.0.1:9150 (Tor Browser).  Override with SOCKS=host:port
#
#   ./refresh-bridges.sh            # update bundle/bridges.obfs4
#   ./refresh-bridges.sh --deploy   # also push to device + restart torvpn
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
OUT="$ROOT/bundle/bridges.obfs4"
SOCKS="${SOCKS:-127.0.0.1:9150}"

echo "[refresh] fetching obfs4 bridges via moat (through Tor SOCKS $SOCKS) ..."
JSON="$(curl -s -m 30 --socks5-hostname "$SOCKS" -X POST \
  https://bridges.torproject.org/moat/circumvention/builtin 2>/dev/null || true)"
[ -n "$JSON" ] || { echo "[refresh][ERR] moat fetch failed (is Tor Browser running?)"; exit 1; }

echo "$JSON" | python3 -c "import sys,json;[print('Bridge',b) for b in json.load(sys.stdin)['obfs4']]" > "$OUT"
N=$(grep -c '^Bridge' "$OUT" || echo 0)
echo "[refresh] wrote $N obfs4 bridges -> $OUT"
head -2 "$OUT"

if [ "${1:-}" = "--deploy" ]; then
  echo "[refresh] deploying to device + restarting ..."
  "$HERE/deploy.sh" stop  || true
  "$HERE/deploy.sh"       # redeploy + start picks up new bridges
fi
