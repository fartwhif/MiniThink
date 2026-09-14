#!/bin/bash
set -e

if [ -f /app/.env ]; then
  # overlayfs blocks rename() — use cat > to overwrite in-place
  # If read-only mount, just clean in memory via env vars
  if [ -w /app/.env ]; then
    sed 's/ *=[ ]*/=/g' /app/.env > /tmp/.env.clean && cat /tmp/.env.clean > /app/.env && rm -f /tmp/.env.clean
  fi
  set -a
  source /app/.env
  set +a
fi

# ── WireGuard tunnel ───────────────────────────────────────────────
if [ -n "$WG_PRIVATE_KEY" ] && [ -n "$WG_PEER_PUBLIC_KEY" ] && [ -n "$WG_PEER_ENDPOINT" ]; then
  echo "🔒 Bringing up WireGuard tunnel..."

  sed \
    -e "s|__WG_PRIVATE_KEY__|${WG_PRIVATE_KEY}|g" \
    -e "s|__WG_ADDRESS__|${WG_ADDRESS:-192.168.0.236/32}|g" \
    -e "s|__WG_PEER_PUBLIC_KEY__|${WG_PEER_PUBLIC_KEY}|g" \
    -e "s|__WG_PEER_ALLOWEDIPS__|${WG_PEER_ALLOWEDIPS:-192.168.0.0/20}|g" \
    -e "s|__WG_PEER_ENDPOINT__|${WG_PEER_ENDPOINT}|g" \
    -e "s|__WG_PEER_PERSISTENT_KEEPALIVE__|${WG_PEER_PERSISTENT_KEEPALIVE:-25}|g" \
    /etc/wireguard/wg0.conf.template > /etc/wireguard/wg0.conf

  wg-quick up wg0
  echo "✅ WireGuard tunnel established"
  wg show
else
  echo "⚠️  WireGuard env vars not set — skipping tunnel"
fi

# ── Start llama-server ─────────────────────────────────────────────
echo "🚀 Starting llama-server..."

# Inject --api-key if set
if [ -n "$API_KEY" ]; then
  set -- "--api-key" "$API_KEY" "$@"
  echo "🔑 API key authentication enabled"
fi

exec /app/llama-server "$@"
