#!/bin/bash
# ============================================
# Spike Team — Multi-Agent Setup Script
# Run this on the Linux machine (monero01)
# ============================================
# WHAT THIS DOES:
# 1. Backs up current openclaw.json and workspace
# 2. Creates workspace directories for all 7 agents
# 3. Creates agent state directories
# 4. Initializes each workspace with SOUL.md, IDENTITY.md, USER.md, AGENTS.md
# 5. Creates shared team-vault directory
# 6. Migrates Spike from 'main' agent to 'spike'
#
# DOES NOT:
# - Overwrite openclaw.json (you review and replace manually)
# - Delete the old workspace or main agent
# - Touch ClawVault or hooks config
# ============================================

set -e

echo "=== Spike Team Setup ==="
echo ""

# --- Backup current config ---
BACKUP_DIR="$HOME/.openclaw/backup-$(date +%Y%m%d-%H%M%S)"
echo "Backing up current config to $BACKUP_DIR"
mkdir -p "$BACKUP_DIR"
cp "$HOME/.openclaw/openclaw.json" "$BACKUP_DIR/"
cp -r "$HOME/.openclaw/workspace" "$BACKUP_DIR/"
cp -r "$HOME/.openclaw/agents" "$BACKUP_DIR/"
echo "  ✓ Backup complete"
echo ""

# --- Agent list ---
AGENTS=("spike" "gamalt" "senith" "ragna" "theela" "menora" "nerea")

# --- Create workspace directories ---
echo "Creating workspace directories..."
for agent in "${AGENTS[@]}"; do
  ws="$HOME/.openclaw/workspace-${agent}"
  mkdir -p "$ws/memory"
  mkdir -p "$ws/.openclaw"
  mkdir -p "$ws/.pi"
  echo "  ✓ $ws"
done
echo ""

# --- Create agent state directories ---
echo "Creating agent state directories..."
for agent in "${AGENTS[@]}"; do
  agentdir="$HOME/.openclaw/agents/${agent}/agent"
  sessdir="$HOME/.openclaw/agents/${agent}/sessions"
  mkdir -p "$agentdir"
  mkdir -p "$sessdir"
  echo "  ✓ ~/.openclaw/agents/${agent}/"
done
echo ""

# --- Migrate Spike from 'main' ---
echo "Migrating Spike from 'main' agent..."
if [ -d "$HOME/.openclaw/agents/main/agent" ]; then
  # Copy auth files from main to spike
  cp -n "$HOME/.openclaw/agents/main/agent/"* "$HOME/.openclaw/agents/spike/agent/" 2>/dev/null || true
  echo "  ✓ Auth files copied from main → spike"
fi

# Copy existing workspace content to spike's workspace
if [ -d "$HOME/.openclaw/workspace" ]; then
  # Copy memory files
  cp -rn "$HOME/.openclaw/workspace/memory/"* "$HOME/.openclaw/workspace-spike/memory/" 2>/dev/null || true
  # Copy HEARTBEAT.md and TOOLS.md if they exist
  [ -f "$HOME/.openclaw/workspace/HEARTBEAT.md" ] && cp -n "$HOME/.openclaw/workspace/HEARTBEAT.md" "$HOME/.openclaw/workspace-spike/"
  [ -f "$HOME/.openclaw/workspace/TOOLS.md" ] && cp -n "$HOME/.openclaw/workspace/TOOLS.md" "$HOME/.openclaw/workspace-spike/"
  [ -f "$HOME/.openclaw/workspace/BOOTSTRAP.md" ] && cp -n "$HOME/.openclaw/workspace/BOOTSTRAP.md" "$HOME/.openclaw/workspace-spike/"
  echo "  ✓ Existing workspace content migrated to spike"
fi
echo ""

# --- Create shared team vault ---
echo "Creating shared team vault..."
mkdir -p "$HOME/team-vault"
cat > "$HOME/team-vault/README.md" << 'TEAMVAULT'
# Team Vault — Shared Knowledge

This directory holds shared team state that all agents can read and write.

## Contents

- `deployments/` — Registry of deployed Solana programs (address, version, audit status)
- `trades/` — Trade journal (thesis, execution, outcome, lessons)
- `incidents/` — Incident log (what happened, root cause, resolution)
- `decisions/` — Team decisions log (who proposed, outcome, rationale)

## Rules

- Every entry has a date and the agent who wrote it.
- Don't delete entries. Append corrections if something was wrong.
- Keep entries factual and brief.
TEAMVAULT

mkdir -p "$HOME/team-vault/deployments"
mkdir -p "$HOME/team-vault/trades"
mkdir -p "$HOME/team-vault/incidents"
mkdir -p "$HOME/team-vault/decisions"
echo "  ✓ ~/team-vault/ created with subdirectories"
echo ""

# --- Initialize git in each workspace ---
echo "Initializing git in workspaces..."
for agent in "${AGENTS[@]}"; do
  ws="$HOME/.openclaw/workspace-${agent}"
  if [ ! -d "$ws/.git" ]; then
    cd "$ws" && git init -q && cd -
    echo "  ✓ git init: workspace-${agent}"
  else
    echo "  - git already initialized: workspace-${agent}"
  fi
done
echo ""

echo "=== Directory structure ready ==="
echo ""
echo "NEXT STEPS:"
echo "1. Copy SOUL.md and IDENTITY.md files into each workspace"
echo "   (the script below will do this — run it after transferring the files)"
echo "2. Review and replace ~/.openclaw/openclaw.json"
echo "3. Restart the gateway: openclaw gateway restart"
echo ""
echo "Your backup is at: $BACKUP_DIR"
