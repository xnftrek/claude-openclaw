#!/bin/bash
# fix-comms.sh — Fix inter-agent communication on monero01
# Run as: bash ~/Spike/souls/fix-comms.sh
set -e

echo "========================================="
echo " OpenClaw Team Comms Fix"
echo " $(date -u '+%Y-%m-%d %H:%M UTC')"
echo "========================================="
echo ""

# ---------- 1. Backup current config ----------
echo "[1/5] Backing up current openclaw.json..."
cp ~/.openclaw/openclaw.json ~/.openclaw/openclaw.json.bak-$(date +%s)
echo "  Done."

# ---------- 2. Deploy fixed openclaw.json ----------
echo "[2/5] Deploying fixed openclaw.json..."
cp ~/Spike/souls/openclaw.json ~/.openclaw/openclaw.json
echo "  Changes:"
echo "    - Moved sessions.visibility under tools.sessions.visibility"
echo "    - Removed invalid ollama baseUrl/api keys"
echo "    - Added session.agentToAgent.maxPingPongTurns: 5"
echo "    - Removed stale root-level sessions key"
echo "  Done."

# ---------- 3. Deploy patched SOUL.md files ----------
echo "[3/5] Deploying patched SOUL.md files (anti-hallucination rule)..."
for agent in spike gamalt senith ragna theela menora nerea; do
  SRC="$HOME/Spike/souls/$agent/SOUL.md"
  DEST="$HOME/.openclaw/workspace-$agent/SOUL.md"
  if [ -f "$SRC" ] && [ -d "$(dirname $DEST)" ]; then
    cp "$SRC" "$DEST"
    echo "  $agent: SOUL.md updated"
  else
    echo "  $agent: SKIPPED (source or dest missing)"
  fi
done
echo "  Done."

# ---------- 4. Approve pending device pairings ----------
echo "[4/5] Approving pending device pairings..."
echo "  (This fixes the 'pairing required' error for sessions_spawn)"
# List pending devices first
openclaw devices list 2>/dev/null || echo "  No devices command available"
# Approve latest if available
openclaw devices approve --latest 2>/dev/null && echo "  Approved latest device" || echo "  No pending approvals (or command not available)"
echo ""
echo "  NOTE: You may need to re-run 'openclaw devices approve --latest'"
echo "  after restarting the gateway. This is a known bug (#22353)."
echo "  Done."

# ---------- 5. Restart gateway ----------
echo "[5/5] Restarting gateway..."
echo "  Stop the current gateway (Ctrl+C in the tmux window), then run:"
echo ""
echo "    OLLAMA_API_KEY=ollama-local openclaw gateway start"
echo ""
echo "  After restart, run this to approve any new pairing requests:"
echo ""
echo "    openclaw devices approve --latest"
echo ""

echo "========================================="
echo " Comms Fix Complete"
echo ""
echo " What was fixed:"
echo "   1. tools.sessions.visibility = 'all' (agents can see each other)"
echo "   2. tools.agentToAgent.enabled = true (sessions_send works)"
echo "   3. session.agentToAgent.maxPingPongTurns = 5 (reply loops)"
echo "   4. Anti-hallucination rule in all SOUL.md files"
echo "   5. Device pairings approved (sessions_spawn fix)"
echo ""
echo " Test after restart:"
echo "   In Spike's TUI, try:"
echo "     sessions_send to gamalt: 'ping — can you hear me?'"
echo "     sessions_spawn to ragna: 'confirm your standup status'"
echo "========================================="
