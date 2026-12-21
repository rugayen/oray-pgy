#!/bin/sh
# Watchdog for the oray-tunnel-input rule.
#
# Why this exists: fw4 regenerates its whole ruleset on every firewall
# restart/reload, which wipes any rule inserted manually with
# "nft insert rule inet fw4 input ...". A rule inserted by the init script
# at boot (START=70) is therefore lost whenever fw4 reloads afterwards
# (network service triggers a reload right after the boot sequence).
#
# This daemon watches the fw4 input chain and re-inserts the rule whenever
# it disappears, so the tunnel always keeps ingress access to local services.

INTERVAL="${ORAY_INPUT_CHECK_INTERVAL:-10}"

while true; do
    if ! nft list chain inet fw4 input 2>/dev/null | grep -q 'oray-tunnel-input'; then
        nft insert rule inet fw4 input iifname "oray_vnc" counter accept \
            comment "oray-tunnel-input" 2>/dev/null && \
            logger -t oray-input "re-inserted fw4 input accept rule for oray_vnc"
    fi
    sleep "$INTERVAL"
done
