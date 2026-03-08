#!/bin/bash
# fix-comms-v2.sh — Fix inter-agent communication on monero01
# Adds subagents.allowAgents per agent + openclaw doctor --fix
# Run as: bash ~/Spike/souls/fix-comms-v2.sh
set -e

echo "========================================="
echo " OpenClaw Team Comms Fix v2"
echo " $(date -u '+%Y-%m-%d %H:%M UTC')"
echo "========================================="
echo ""

# ---------- 1. Backup current config ----------
echo "[1/6] Backing up current openclaw.json..."
cp ~/.openclaw/openclaw.json ~/.openclaw/openclaw.json.bak-$(date +%s)
echo "  Done."

# ---------- 2. Deploy fixed openclaw.json ----------
echo "[2/6] Deploying fixed openclaw.json..."
cp ~/Spike/souls/openclaw.json ~/.openclaw/openclaw.json
echo "  Changes (v2):"
echo "    - Added subagents.allowAgents to EACH agent in agents.list"
echo "      (This is what enables sessions_spawn with agentId targeting)"
echo "    - tools.sessions.visibility = 'all'"
echo "    - tools.agentToAgent.enabled = true + allow list"
echo "    - session.agentToAgent.maxPingPongTurns = 5"
echo "  Done."

# ---------- 3. Deploy patched SOUL.md files ----------
echo "[3/6] Deploying patched SOUL.md files..."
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

# ---------- 4. Run openclaw doctor --fix ----------
echo "[4/6] Running openclaw doctor --fix (scope + token refresh)..."
echo "  This fixes pairing/scope-upgrade issues on loopback gateway."
openclaw doctor --fix 2>&1 || echo "  WARNING: doctor --fix failed or not available"
echo "  Done."

# ---------- 5. Approve pending device pairings ----------
echo "[5/6] Approving pending device pairings..."
openclaw devices list 2>/dev/null || echo "  No devices command available"
openclaw devices approve --latest 2>/dev/null && echo "  Approved latest device" || echo "  No pending approvals (or command not available)"
echo "  Done."

# ---------- 6. Restart instructions ----------
echo ""
echo "[6/6] Restart gateway to apply changes..."
echo ""
echo "  Step 1: Stop current gateway (Ctrl+C in tmux)"
echo ""
echo "  Step 2: Start gateway:"
echo "    OLLAMA_API_KEY=ollama-local openclaw gateway start"
echo ""
echo "  Step 3: After gateway is up, approve new pairings:"
echo "    openclaw devices approve --latest"
echo ""

echo "========================================="
echo " Comms Fix v2 Complete"
echo ""
echo " What changed from v1:"
echo "   NEW: subagents.allowAgents per agent"
echo "        (spike can spawn gamalt, senith, etc.)"
echo "   NEW: openclaw doctor --fix"
echo "        (rotates tokens with full scope set)"
echo ""
echo " Test after restart:"
echo "   1. sessions_send test (direct messaging):"
echo "      sessions_send to gamalt: 'ping — can you hear me?'"
echo ""
echo "   2. sessions_spawn test (task delegation):"
echo "      sessions_spawn agentId=gamalt: 'report your status'"
echo ""
echo " Watch gateway logs for:"
echo "   session:agent:gamalt:main  (NOT spike:subagent)"
echo "========================================="
