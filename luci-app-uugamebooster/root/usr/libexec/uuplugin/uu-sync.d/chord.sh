#!/bin/sh
# OpenWrt Chord backend for uu-sync. Sourced by the engine, never run.
#
# OpenWrt Chord (alexzhong233/openwrt-chord) drives the Concord proxy core and
# generates its entire netfilter layout from /etc/config/chord through
# /usr/lib/chord/firewall.uc into its own table: inet chord.
#
# WHERE CHORD ACTUALLY INTERCEPTS
# -------------------------------
# Depending on chord.proxy.tcp_mode / udp_mode and chord.dns.access_mode,
# LAN traffic is intercepted in up to three prerouting chains inside inet chord:
#
#   prerouting         - When tcp_mode=redirect (or DNS-only): nat prerouting
#                        at priority dstnat+1, handling LAN :53 DNS hijack and
#                        TCP redirect.
#                      - When tcp_mode!=redirect and tproxy is active: filter
#                        prerouting at priority mangle, handling TCP/UDP TPROXY.
#
#   tproxy_prerouting  - Hybrid mode (tcp_mode=redirect + udp_mode=tproxy):
#                        filter prerouting at priority mangle, handling LAN UDP
#                        TPROXY while `prerouting` handles TCP redirect + DNS.
#
#   dns_nat            - Pure TPROXY mode (tcp_mode!=redirect + tproxy active):
#                        nat prerouting at priority dstnat+1, handling LAN :53
#                        DNS hijack separately from the mangle chain.
#
# Exempting whichever of those chains exist covers every Chord mode cleanly:
# pure redirect, pure TPROXY, mixed redirect+TPROXY, and DNS-only.
#
# DNS is exempted alongside UU's destination prefixes. UU routes a boosted
# device's port 53 through its own tunnel; letting Chord hijack it into its
# local DNS tap / Fake-IP resolver would hand the device addresses UU does not
# route and break the boost.
#
# Chord rebuilds `table inet chord` atomically on every start/reload, taking
# our sets and rules with it; uu-sync detects the missing sets/tags and
# restores them automatically on the next poll.

NAME=chord
LABEL="Chord"
CONFIG=/etc/config/chord

sync_family() { echo inet; }
sync_table()  { echo chord; }

sync_chains() {
	local c
	for c in prerouting tproxy_prerouting dns_nat; do
		nft list chain inet chord "$c" >/dev/null 2>&1 && echo "$c"
	done
}

sync_extra_rules() {
	echo "${TAG_PREFIX}dns|ip saddr @$SET_SRC meta l4proto { tcp, udp } th dport 53"
}
