# Running alongside OpenWrt Chord

[OpenWrt Chord](https://github.com/alexzhong233/openwrt-chord) is an OpenWrt LuCI and packaging suite for the Concord proxy core. Like [nikki](nikki.md), it creates its own nftables table (`inet chord`) to intercept LAN TCP/UDP and DNS traffic.

Coexistence lives in `uu-sync.d/chord.sh` and runs inside the shared [`uu-sync`](coexistence.md) engine.

## How Chord grabs traffic

Chord generates its entire firewall table from `/etc/config/chord` via `/usr/lib/chord/firewall.uc`. Depending on `chord.proxy.tcp_mode`, `chord.proxy.udp_mode`, and `chord.dns.access_mode`, LAN traffic is intercepted in up to three prerouting chains inside `inet chord`:

| Chord mode | Chains created in `inet chord` | Hook / Priority |
|---|---|---|
| Pure `redirect` (or DNS-only) | `prerouting` | `nat prerouting` (`dstnat + 1`) |
| Hybrid (`tcp=redirect`, `udp=tproxy`) | `prerouting`, `tproxy_prerouting` | `dstnat + 1` (TCP + DNS), `mangle` (UDP) |
| Pure `tproxy` | `prerouting`, `dns_nat` | `mangle` (TCP/UDP), `dstnat + 1` (DNS) |

## What gets exempted

`uu-sync.d/chord.sh` checks which of `prerouting`, `tproxy_prerouting`, and `dns_nat` exist in `inet chord`, creates `@uu_boosted` and `@uu_dev_dests` inside `inet chord`, and inserts `return` rules tagged `uu-sync-*` at the head of each live chain:

- **Split the traffic (`cooperative`, default)**: exempts `(boosted device, UU-routed destination)` pairs plus port-53 TCP/UDP DNS queries from boosted devices.
- **Take whole devices off (`bypass`)**: inserts `ip saddr @uu_boosted return`, so boosted devices bypass Chord completely (TCP, UDP, and DNS).

Whenever Chord restarts or reloads (`firewall.uc` recreates `table inet chord` atomically), `uu-sync` detects the missing sets/rules and restores them on the next poll without restarting Chord.

## Recommended Chord settings

1. **DNS mode (`redir-host` vs `fake-ip`)**: In split (`cooperative`) mode, `redir-host` is recommended so non-UU and UU lookups resolve to real IPs cleanly. If Chord is running in `fake-ip` mode and a boosted game fails to route into UU, switch Chord coexistence to **Take whole devices off (`bypass`)** (or add the console/PC to Chord's Device Access Control bypass list).
2. **Router local proxy (`bypass_cgroup`)**: If `chord.proxy.router_proxy` is enabled, consider adding `services/uuplugin` to Chord's **Proxy -> Router & Bypass -> Bypass Local Service cgroups** so UU's own control/tunnel traffic from the router never passes through Concord.
3. **Keep `china_ip_bypass` enabled** (Chord's default is `1`) so domestic destinations bypass the proxy directly.

[← back to the README](../README.md)
