# x28_tor_based_vpn

Turn the **ZLT X28** (OpenWrt, aarch64/musl 4G CPE) into a **Tor "VPN" gateway**:
every device behind the router has its TCP + DNS traffic routed through Tor,
using **obfs4** so it works even on a cellular ISP that DPI-blocks plain Tor.

> ### 🙏 Thanks to [@ValdikSS](https://github.com/ValdikSS)
> The **core concept is his.** This project is built on / inspired by his work:
> - **[ValdikSS/tor-relay-scanner](https://github.com/ValdikSS/tor-relay-scanner)** — find reachable Tor relays to use as bridges in censored networks
> - **[ValdikSS/tor-onionoo-mirror](https://github.com/ValdikSS/tor-onionoo-mirror)** — censorship-resistant mirror of the Tor relay list
>
> This repo just carries that idea onto the router itself (a static on-device
> Tor + obfs4 transparent-proxy gateway for the whole LAN).

## Why obfs4 (not the relay-scanner's vanilla bridges)
This device's 4G carrier injects TCP-RST on the Tor TLS handshake — vanilla
relays (incl. the ValdikSS scanner output) get killed at 10% bootstrap. **obfs4**
disguises the traffic as random bytes, so it sails through. Proven on-device:
`Bootstrapped 100% (done)`, exit verified `IsTor:true`.

## What's inside
```
x28_tor_based_vpn/
├── bundle/                 # <- this whole dir is deployed to the router /tmp/torvpn
│   ├── tor                 # static aarch64/musl tor 0.4.8.13 (no deps)
│   ├── lyrebird            # static aarch64 obfs4 pluggable transport (Go)
│   ├── bridges.obfs4       # current obfs4 bridge lines (from Tor moat)
│   └── torvpn             # on-device control script (start/stop/status/test)
├── scripts/
│   ├── check-adb.sh        # verify the router is reachable over ADB (no keys/secrets)
│   ├── deploy.sh           # adb push bundle to device + start (ADB only)
│   └── refresh-bridges.sh  # pull fresh obfs4 bridges when they get blocked
├── build/
│   └── build-static-tor.sh # how the static tor was built (arm64 Alpine)
└── docs/
```

## Quick start (ADB only — no SSH, no keys)
```bash
cd x28_tor_based_vpn/scripts
./check-adb.sh              # verify the router is reachable over ADB (tcp:5555)
./deploy.sh                 # adb push bundle + start the LAN Tor-VPN
./deploy.sh status          # tor + bootstrap + rules
./deploy.sh stop            # LAN back to normal
```
Then on **any** device connected to the X28 — any LAN cable or any Wi-Fi SSID
(2.4 or 5 GHz) — open <https://check.torproject.org> → it should say
*"Congratulations… configured to use Tor."* No per-device setup: every client
bridged into `br0` is routed through Tor automatically.

## On-device commands (`/tmp/torvpn/torvpn …`)
| cmd          | effect |
|--------------|--------|
| `start`      | start tor(+obfs4) and install LAN transparent-proxy rules |
| `stop`       | remove rules + stop tor |
| `status`     | process / bootstrap / listeners / nat rules |
| `test`       | router's own Tor exit IP (needs curl/wget on device) |
| `router-on`  | ALSO route the router's *own* traffic through Tor |

## Important notes
- **TCP + DNS only.** Tor can't carry UDP/QUIC/VoIP/game/torrent traffic — that
  traffic is dropped by design. Most apps fall back to TCP and work.
- **`/tmp` is RAM** (the router's overlay has ~2.5 MB free). The bundle lives in
  `/tmp/torvpn` and is wiped on reboot → re-run `deploy.sh` after a reboot, or
  move the bundle to persistent storage if available.
- **Bridges expire.** When `status` stops reaching 100%, run
  `./refresh-bridges.sh --deploy` (needs Tor Browser running on the Mac).
- **Management stays up:** ADB:5555, the WebUI, and all LAN-to-LAN traffic are
  excluded from redirection (the rules only touch traffic leaving via the WAN),
  so you can't lock yourself out.
- Speed: Tor is ~3 hops + obfs4 — fine for browsing, slow for big downloads.

## Device facts (auto-detected)
- LAN bridge `br0` / `192.168.70.0/24`  ·  WAN `ccmni1` (4G)  ·  root  ·  iptables 1.8.7 + xt_owner
- `br0` members: `eth0.1 eth0.2 eth0.3 eth1` (LAN) + `ra0–ra3` (Wi-Fi 2.4G) + `rai0–rai3` (Wi-Fi 5G)
  → every wired/wireless client is covered.

## Credits / upstream sources
This project bundles and orchestrates the following open-source software. All
heavy lifting (the actual Tor + obfs4 implementations) is theirs:

| Component | Upstream | Notes |
|-----------|----------|-------|
| **Tor** (the `tor` daemon) | <https://gitlab.torproject.org/tpo/core/tor> | built static for aarch64/musl (v0.4.8.13) |
| **lyrebird** (obfs4 pluggable transport) | <https://gitlab.torproject.org/tpo/anti-censorship/pluggable-transports/lyrebird> | built static for aarch64 (Go) |
| **obfs4 bridges + moat API** | <https://bridges.torproject.org> | bridge lines fetched from Tor's circumvention API |
| **tor-relay-scanner** | <https://github.com/ValdikSS/tor-relay-scanner> | by ValdikSS — vanilla-relay scanner (used in the desktop/Android variants) |
| **tor-onionoo-mirror** | <https://github.com/ValdikSS/tor-onionoo-mirror> | by ValdikSS — censorship-resistant relay-list mirror |
| **Alpine Linux** | <https://alpinelinux.org> | musl build environment for the static `tor` |

The `tor` and `lyrebird` binaries are unmodified upstream builds, statically
linked. See `build/build-static-tor.sh` for the exact reproducible build.
Tor, lyrebird and obfs4 are distributed under their respective licenses
(Tor: 3-clause BSD; lyrebird/obfs4: BSD-2-Clause).
