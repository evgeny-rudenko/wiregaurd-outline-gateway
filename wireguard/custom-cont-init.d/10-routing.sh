#!/bin/sh
set -eu

# Remove any NAT rules created by default WG init.
if command -v iptables >/dev/null 2>&1; then
  iptables -t nat -S POSTROUTING | grep MASQUERADE | while read -r rule; do
    iptables -t nat ${rule/-A/-D} || true
  done
fi
