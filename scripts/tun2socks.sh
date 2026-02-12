#!/bin/sh
set -eu

TUN_DEVICE="${TUN_DEVICE:-tun0}"
TUN_MTU="${TUN_MTU:-1380}"
SOCKS_ADDR="${SOCKS_ADDR:-127.0.0.1}"
SOCKS_PORT="${SOCKS_PORT:-1080}"
WG_TABLE="${WG_TABLE:-100}"

wait_for_link() {
  link_name="$1"
  i=0
  while [ "$i" -lt 60 ]; do
    if ip link show "$link_name" >/dev/null 2>&1; then
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  return 1
}

if ! wait_for_link wg0; then
  echo "wg0 not found after 60s" >&2
  exit 1
fi

tun2socks -device "$TUN_DEVICE" -proxy "socks5://$SOCKS_ADDR:$SOCKS_PORT" -mtu "$TUN_MTU" &
TUN2SOCKS_PID=$!

if ! wait_for_link "$TUN_DEVICE"; then
  echo "$TUN_DEVICE not found after 60s" >&2
  kill "$TUN2SOCKS_PID" || true
  exit 1
fi

ip link set "$TUN_DEVICE" up || true

if ! ip -4 rule show | grep -q "iif wg0 lookup $WG_TABLE"; then
  ip -4 rule add iif wg0 table "$WG_TABLE"
fi

ip -4 route replace default dev "$TUN_DEVICE" table "$WG_TABLE"

wait "$TUN2SOCKS_PID"
