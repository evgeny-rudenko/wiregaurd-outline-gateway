#!/bin/sh
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUTLINE_FILE="$ROOT_DIR/outline_config.md"
OUT_DIR="$ROOT_DIR/ss-config"
OUT_FILE="$OUT_DIR/sslocal.json"

if [ ! -f "$OUTLINE_FILE" ]; then
  echo "outline_config.md not found at $OUTLINE_FILE" >&2
  exit 1
fi

key="$(tr -d '\r\n' < "$OUTLINE_FILE" | sed 's/^ss:\/\///')"
if [ -z "$key" ]; then
  echo "outline_config.md is empty or invalid" >&2
  exit 1
fi

base64_part="$(printf '%s' "$key" | cut -d'@' -f1)"
server_part="$(printf '%s' "$key" | cut -d'@' -f2-)"
server_host="$(printf '%s' "$server_part" | cut -d':' -f1)"
server_port="$(printf '%s' "$server_part" | cut -d':' -f2 | cut -d'/' -f1)"

decode_base64() {
  printf '%s' "$1" | base64 -d 2>/dev/null && return 0
  printf '%s' "$1" | base64 -D 2>/dev/null
}

decoded="$(decode_base64 "$base64_part")"
method="$(printf '%s' "$decoded" | cut -d':' -f1)"
password="$(printf '%s' "$decoded" | cut -d':' -f2-)"

if [ -z "$method" ] || [ -z "$password" ] || [ -z "$server_host" ] || [ -z "$server_port" ]; then
  echo "failed to parse outline_config.md" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
cat > "$OUT_FILE" <<EOF
{
  "server": "$server_host",
  "server_port": $server_port,
  "password": "$password",
  "method": "$method",
  "local_address": "0.0.0.0",
  "local_port": 1080,
  "timeout": 300,
  "mode": "tcp_only"
}
EOF

echo "wrote $OUT_FILE"
