#!/bin/bash
# ============================================================
# xNFTrek GitHub Repository Setup Script
# ============================================================
# This script will:
#   1. Check/install prerequisites (git, gh)
#   2. Authenticate with GitHub as xnftrek
#   3. Organize your files into a clean repo structure
#   4. Create the GitHub repo and push everything
#
# HOW TO RUN:
#   cd ~/xNFTrek/Spike
#   chmod +x github-setup/setup-github-repo.sh
#   ./github-setup/setup-github-repo.sh
# ============================================================

set -e  # Stop on any error

# Colors for readability
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

SPIKE_DIR="$HOME/xNFTrek/Spike"
REPO_NAME="claude-openclaw"

echo ""
echo -e "${BLUE}============================================${NC}"
echo -e "${BLUE}  xNFTrek GitHub Repo Setup${NC}"
echo -e "${BLUE}============================================${NC}"
echo ""

# ----------------------------------------------------------
# STEP 1: Check prerequisites
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 1: Checking prerequisites...${NC}"

# Check git
if ! command -v git &> /dev/null; then
    echo -e "${RED}Git is not installed.${NC}"
    echo "Install it with: brew install git"
    exit 1
fi
echo -e "  ${GREEN}✓ git is installed${NC}"

# Check gh (GitHub CLI)
if ! command -v gh &> /dev/null; then
    echo -e "${YELLOW}  GitHub CLI (gh) not found. Installing...${NC}"
    brew install gh
fi
echo -e "  ${GREEN}✓ gh is installed${NC}"
echo ""

# ----------------------------------------------------------
# STEP 2: Authenticate with GitHub
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 2: GitHub authentication...${NC}"
echo ""

# Check if already logged in
CURRENT_USER=$(gh auth status 2>&1 | grep "Logged in to" | head -1 || true)

if echo "$CURRENT_USER" | grep -q "xnftrek"; then
    echo -e "  ${GREEN}✓ Already logged in as xnftrek${NC}"
else
    echo -e "  You need to log in as ${BLUE}xnftrek${NC}."
    echo ""
    echo -e "  ${YELLOW}IMPORTANT: Since you have 2 GitHub accounts,${NC}"
    echo -e "  ${YELLOW}make sure to log in with the xnftrek account.${NC}"
    echo ""
    echo "  A browser window will open. Log in with your xnftrek credentials."
    echo ""
    read -p "  Press ENTER to open GitHub login..."
    gh auth login -h github.com -p https -w
    echo ""

    # Verify correct account
    LOGGED_USER=$(gh api user -q .login 2>/dev/null || echo "unknown")
    if [ "$LOGGED_USER" != "xnftrek" ]; then
        echo -e "${RED}  ⚠ You're logged in as '$LOGGED_USER', not 'xnftrek'.${NC}"
        echo "  Run: gh auth logout"
        echo "  Then re-run this script and log in with xnftrek."
        exit 1
    fi
    echo -e "  ${GREEN}✓ Authenticated as xnftrek${NC}"
fi
echo ""

# ----------------------------------------------------------
# STEP 3: Configure git identity for this repo
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 3: Configuring git identity...${NC}"

cd "$SPIKE_DIR"

# Initialize git repo if not already
if [ ! -d .git ]; then
    git init
    echo -e "  ${GREEN}✓ Git repository initialized${NC}"
else
    echo -e "  ${GREEN}✓ Git repository already exists${NC}"
fi

# Set identity for THIS repo only (won't affect your other account)
git config user.name "xnftrek"
git config user.email "amsfajardo@gmail.com"
echo -e "  ${GREEN}✓ Git identity set for this repo (xnftrek)${NC}"
echo ""

# ----------------------------------------------------------
# STEP 4: Organize files into clean structure
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 4: Organizing files...${NC}"

# Create directories
mkdir -p scripts docs dashboards assets

# Move scripts to scripts/
for f in fetch_nft_images.sh; do
    [ -f "$f" ] && mv "$f" scripts/ 2>/dev/null && echo "  Moved $f → scripts/"
done

# Move soul scripts to scripts/
for f in souls/deploy-team.sh souls/setup-team.sh souls/fix-comms.sh souls/fix-comms-v2.sh souls/fix-permissions-restart.sh souls/scrape-docs.py souls/scrape-openclaw-docs.sh souls/scrape-solana-docs.sh souls/scrape-solana-git.sh souls/discord-diag.py souls/discord-perms.py; do
    [ -f "$f" ] && mv "$f" scripts/ 2>/dev/null && echo "  Moved $(basename $f) → scripts/"
done

# Move docs
for f in starthere.md openclawdocs.md openclawdocs2.md "openclawdocs copy.md" solanadocs.md openclaw-secrets-and-agents.md spike-team-souls.md; do
    [ -f "$f" ] && mv "$f" docs/ 2>/dev/null && echo "  Moved $f → docs/"
done

# Move dashboards
for f in comms-dashboard.html; do
    [ -f "$f" ] && mv "$f" dashboards/ 2>/dev/null && echo "  Moved $f → dashboards/"
done

# Move soul JSON configs (non-sensitive ones)
for f in souls/openclaw-mercury.json; do
    [ -f "$f" ] && mv "$f" docs/ 2>/dev/null && echo "  Moved $(basename $f) → docs/"
done

# Move character portraits to assets/
for f in "Gamalt Portrait.png" Gamalt.jpeg "Menora.png" Menora.jpeg "Nerea Portrait.png" Nerea.jpeg "Ragna Portrait.png" Ragna.jpeg "Senith Portrait.png" Senith.jpeg "Theela Portrait.png" Theela.jpeg Spike.jpg; do
    [ -f "$f" ] && mv "$f" assets/ 2>/dev/null && echo "  Moved $f → assets/"
done

# Move discord-collab skill
[ -d "discord-collab" ] && mv discord-collab/ docs/discord-collab/ 2>/dev/null && echo "  Moved discord-collab/ → docs/"

# Copy setup files
cp github-setup/.gitignore .gitignore 2>/dev/null
cp github-setup/README.md README.md 2>/dev/null

echo -e "  ${GREEN}✓ Files organized${NC}"
echo ""

# ----------------------------------------------------------
# STEP 5: Security check — scrub secrets
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 5: Security check...${NC}"
echo ""
echo -e "  ${RED}⚠  IMPORTANT: Before pushing, review these files for secrets:${NC}"
echo ""
echo "  1. scripts/fetch_nft_images.sh  — contains Helius API key"
echo "  2. docs/starthere.md            — contains server IPs & SSH details"
echo "  3. openclaw.json                — already in .gitignore (won't be pushed)"
echo ""
echo -e "  ${YELLOW}Options:${NC}"
echo "    a) Replace real values with placeholders like YOUR_API_KEY_HERE"
echo "    b) Move secrets to a .env file (already gitignored)"
echo "    c) Keep them if you're OK with them being public"
echo ""
read -p "  Have you reviewed/scrubbed secrets? (y/n): " SECRETS_OK
if [ "$SECRETS_OK" != "y" ]; then
    echo ""
    echo "  No worries! Edit those files, then re-run this script."
    echo "  Or just run the remaining steps manually (see below)."
    echo ""
    echo "  Remaining steps:"
    echo "    git add ."
    echo "    git commit -m 'Initial commit: xNFTrek OpenClaw agent team'"
    echo "    gh repo create xnftrek/$REPO_NAME --public --source=. --remote=origin --push"
    exit 0
fi
echo ""

# ----------------------------------------------------------
# STEP 6: Create GitHub repo and push
# ----------------------------------------------------------
echo -e "${YELLOW}STEP 6: Creating GitHub repo and pushing...${NC}"

# Stage all files
git add .

# Show what will be committed
echo ""
echo -e "  ${BLUE}Files to be committed:${NC}"
git status --short | head -30
FILE_COUNT=$(git status --short | wc -l | tr -d ' ')
echo "  ... ($FILE_COUNT files total)"
echo ""

read -p "  Look good? Create repo and push? (y/n): " PUSH_OK
if [ "$PUSH_OK" != "y" ]; then
    echo "  Commit staged but not pushed. Run these when ready:"
    echo "    git commit -m 'Initial commit: xNFTrek OpenClaw agent team'"
    echo "    gh repo create xnftrek/$REPO_NAME --public --source=. --remote=origin --push"
    exit 0
fi

# Commit
git commit -m "Initial commit: xNFTrek OpenClaw agent team

7-agent AI team built on OpenClaw with souls, scripts,
documentation, dashboards, and character assets."

# Create repo on GitHub and push
gh repo create "xnftrek/$REPO_NAME" --public --source=. --remote=origin --push

echo ""
echo -e "${GREEN}============================================${NC}"
echo -e "${GREEN}  ✓ SUCCESS!${NC}"
echo -e "${GREEN}============================================${NC}"
echo ""
echo -e "  Your repo is live at:"
echo -e "  ${BLUE}https://github.com/xnftrek/$REPO_NAME${NC}"
echo ""
echo -e "  ${YELLOW}Next steps:${NC}"
echo "  • Visit the URL above to see your repo"
echo "  • To make changes: edit files, then run:"
echo "      git add ."
echo '      git commit -m "describe what you changed"'
echo "      git push"
echo ""
