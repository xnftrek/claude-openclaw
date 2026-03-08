#!/usr/bin/env bash
# fix-permissions-restart.sh — Fix security issues and restart gateway
# Run on monero01: bash ~/Spike/souls/fix-permissions-restart.sh

set -e

echo "=== Fix Permissions & Restart Gateway ==="
echo ""

# --- Step 1: Fix file permissions (security criticals) ---
echo "[1/3] Fixing file permissions..."

chmod 700 ~/.openclaw/credentials 2>/dev/null && echo "  ✓ credentials dir" || echo "  - credentials dir (skipped)"

for agent in spike gamalt senith ragna theela menora nerea; do
  AUTH_FILE="$HOME/.openclaw/agents/$agent/agent/auth-profiles.json"
  if [ -f "$AUTH_FILE" ]; then
    chmod 600 "$AUTH_FILE"
    echo "  ✓ $agent auth-profiles.json"
  fi
done

echo ""

# --- Step 2: Restart gateway ---
echo "[2/3] Restarting gateway..."

# Try systemd first (since status showed it's installed)
if systemctl --user is-active openclaw-gateway.service &>/dev/null 2>&1; then
  systemctl --user restart openclaw-gateway.service
  echo "  ✓ Restarted via systemd (user)"
elif systemctl is-active openclaw-gateway.service &>/dev/null 2>&1; then
  sudo systemctl restart openclaw-gateway.service
  echo "  ✓ Restarted via systemd (system)"
elif systemctl --user is-active openclaw.service &>/dev/null 2>&1; then
  systemctl --user restart openclaw.service
  echo "  ✓ Restarted via systemd (openclaw.service)"
else
  echo "  Trying openclaw gateway restart..."
  openclaw gateway restart 2>/dev/null || openclaw gateway stop 2>/dev/null; sleep 2; openclaw gateway &
  echo "  ✓ Restarted gateway"
fi

echo ""
echo "  Waiting 10s for gateway to come up..."
sleep 10

# --- Step 3: Verify ---
echo "[3/3] Verifying..."
echo ""

openclaw status 2>/dev/null | head -30 || echo "  (status check failed — gateway may still be starting)"

echo ""
echo "Done! Next steps:"
echo "  1. Check: openclaw status"
echo "  2. Test:  openclaw gateway call sessions.list --params '{}'"
echo "  3. Test agent discovery: message Spike on WhatsApp and ask him to run agents_list"
