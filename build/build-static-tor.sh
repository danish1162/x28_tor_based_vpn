#!/bin/sh
# Build a FULLY STATIC aarch64/musl tor binary inside arm64 Alpine.
# Runs inside the container; output copied to /out (bind mount).
set -e

TOR_VER="${TOR_VER:-0.4.8.13}"

echo "[*] installing build deps..."
apk add --no-cache \
  build-base automake autoconf libtool pkgconf \
  openssl-dev openssl-libs-static \
  libevent-dev libevent-static \
  zlib-dev zlib-static \
  zstd-dev zstd-static \
  xz-dev xz-static \
  linux-headers wget tar xz >/dev/null

cd /tmp
echo "[*] fetching tor ${TOR_VER}..."
wget -q "https://dist.torproject.org/tor-${TOR_VER}.tar.gz" -O tor.tar.gz
tar xf tor.tar.gz
cd "tor-${TOR_VER}"

# Alpine puts libz.a in /lib, but tor expects it under the zlib dir -> symlink
[ -f /usr/lib/libz.a ] || ln -sf /lib/libz.a /usr/lib/libz.a

echo "[*] configuring (fully static)..."
./configure \
  --disable-asciidoc \
  --disable-manpage --disable-html-manual \
  --disable-systemd \
  --enable-static-tor \
  --with-libevent-dir=/usr/lib \
  --with-openssl-dir=/usr/lib \
  --with-zlib-dir=/usr/lib \
  CFLAGS="-O2" \
  LDFLAGS="-static" \
  >/tmp/cfg.log 2>&1 || { echo "[!] configure failed"; tail -30 /tmp/cfg.log; exit 1; }

echo "[*] compiling tor daemon only (skip tests/tools)..."
make -j"$(nproc)" src/app/tor >/tmp/make.log 2>&1 || { echo "[!] make failed"; tail -40 /tmp/make.log; exit 1; }

echo "[*] build done. verifying static-ness:"
BIN=src/app/tor
[ -f "$BIN" ] || BIN=src/or/tor
file "$BIN" 2>/dev/null || true
echo "--- ldd (should say 'not a dynamic executable') ---"
ldd "$BIN" 2>&1 || true
strip "$BIN" || true
ls -lh "$BIN"
cp "$BIN" /out/tor
echo "[*] copied -> /out/tor"
