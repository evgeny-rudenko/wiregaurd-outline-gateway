#!/bin/sh
set -eu

if ! command -v qrencode >/dev/null 2>&1; then
  echo "qrencode not found; skipping WireGuard QR output"
  exit 0
fi

for conf in /config/peer*/peer*.conf; do
  [ -f "$conf" ] || continue
  echo "WireGuard QR: $conf"
  qrencode -t ansiutf8 < "$conf"
done
