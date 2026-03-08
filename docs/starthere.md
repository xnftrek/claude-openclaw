# Start Here — xNFTrek Agent Team on OpenClaw

## Objective

Build and operate a 7-agent AI team on OpenClaw. The agents need to communicate with each other (spawn tasks, send messages) and be reachable via WhatsApp (and eventually Discord).

## Infrastructure

- **Gateway host**: monero01 (Ubuntu Linux)
  - IP: `$GATEWAY_HOST` (see `.env`)
  - User: `$GATEWAY_USER` (see `.env`)
  - SSH: `ssh $GATEWAY_USER@$GATEWAY_HOST`
- **OpenClaw version**: 2026.2.23 (updated from 2026.2.22-2)
- **Gateway**: systemd service, running on port `$GATEWAY_PORT` (local loopback)
- **Channel**: WhatsApp linked (`$WHATSAPP_NUMBER` — see `.env`), bound to Spike
- **Mac (Captain Spike)**: macOS, Spike folder at `~/xNFTrek/Spike/` (also accessible as `~/Spike/`)

## The 7 Agents

| Agent   | Role                        | Status        |
|---------|-----------------------------|---------------|
| Spike   | Strategist & Comms (default)| Registered ✅ |
| Gamalt  | Rust / Solana Builder       | Registered ✅ |
| Senith  | Security & Auditor          | Registered ✅ |
| Ragna   | Data & Analytics            | Registered ✅ |
| Theela  | UX & Frontend               | Registered ✅ |
| Menora  | DevOps & Infrastructure     | Registered ✅ |
| Nerea   | Research & Documentation    | Registered ✅ |

All 7 agents appear in `openclaw status`. Spike is the `default: true` agent.

## Current Config

The main config is at `~/.openclaw/openclaw.json` on monero01. A copy lives in this folder at `souls/openclaw.json`.

Key settings already in place:
- **Models**: primary `claude-haiku-4-5`, fallbacks `ollama/qwen2.5:14b` (local) + `claude-sonnet-4-6`
- **Inter-agent comms**: `tools.agentToAgent.enabled: true` with all 7 agents in the allow list
- **Session visibility**: `tools.sessions.visibility: "all"` + `agents.defaults.sandbox.sessionToolsVisibility: "all"` (fixes the "agentId targeting not allowed" error)
- **Subagent permissions**: Each agent has `subagents.allowAgents` listing all other 6 agents
- **Ping-pong**: `session.agentToAgent.maxPingPongTurns: 5`
- **Session maintenance**: enforce mode, 14d prune, 500 max entries
- **Context pruning**: cache-ttl mode, 1h TTL
- **WhatsApp**: bound to Spike via `bindings`

## What's Working

- Gateway runs as systemd service ✅
- All 7 agents registered and visible ✅
- WhatsApp linked and receiving messages ✅
- Ollama running locally with qwen2.5:14b ✅
- Config deployed with inter-agent comms settings ✅

## Resolved Issues (2026-02-24)

### 1. LLM Request Timeout — FIXED
**Root cause**: DNS resolution broken on monero01. Default gateway route was missing from the routing table (netplan config was correct but route had dropped at runtime). `api.anthropic.com` and `web.whatsapp.com` both unreachable.
**Fix**: `sudo ip route add default via 192.168.68.1 dev enp34s0` + `sudo netplan apply`. Netplan already had the correct config in `/etc/netplan/01-netcfg.yaml`.

### 2. Inter-Agent Communication — FIXED & TESTED
**Root cause**: `subagents.allowAgents` was missing from the live config on monero01 (the local copy had it, but it was never deployed). All 7 agents showed MISSING.
**Fix**: Set `allowAgents: ["*"]` for all 7 agents via `openclaw config set`. Tested: Spike successfully spawned Gamalt, got response in 4 seconds.
**CLI note**: `openclaw run` was removed in 2026.2.23. Use `openclaw agent --agent <id> -m "message"` instead.

### 3. Security Permissions — FIXED
Ran `chmod 700 ~/.openclaw/credentials` and `chmod 600` on all agent auth-profiles.json files.

### 4. Memory Search — RESOLVED
Built-in `memorySearch` disabled (no cloud embedding API needed). Memory handled by **ClawVault v2.6.1** + **QMD v1.0.8** (local-first, markdown-first). Ollama's `nomic-embed-text` available for future use. ClawVault vault at `/home/$GATEWAY_USER/memory`, health: ok.

### 5. OpenClaw Updated to 2026.2.23
Updated from 2026.2.22-2 via `sudo npm install -g openclaw@latest`.

## Resolved Issues (2026-02-25) — Session 2: Discord Setup

### 6. Discord Multi-Bot Architecture — WORKING
Set up 7 Discord bot applications (one per agent) with channel isolation.

**Bot Tokens & IDs:**
| Agent  | Bot User ID           | Discord Account |
|--------|-----------------------|-----------------|
| Spike  | 1475918609652912350   | spike-discord   |
| Gamalt | 1475923445194686646   | gamalt-discord  |
| Senith | 1475924382135091200   | senith-discord  |
| Ragna  | 1475925413850251478   | ragna-discord   |
| Theela | 1475927201143722104   | theela-discord  |
| Menora | 1475927966163931146   | menora-discord  |
| Nerea  | 1475928777556099072   | nerea-discord   |

**Guild/Server ID**: 1475917644367396967
**Captain's Discord User ID**: 715528151635066911

**Channel Layout & Assignments:**
| Channel     | Channel ID            | Agents              | requireMention |
|-------------|-----------------------|----------------------|----------------|
| #general    | 1475917645894385860   | All (via @mention)   | true           |
| #spike      | 1475949045175423057   | Spike only           | false          |
| #build      | 1475917645894385861   | Gamalt only          | false          |
| #security   | 1475917645894385862   | Senith only          | false          |
| #trading    | 1475943686834487306   | Nerea only           | false          |
| #data       | 1475944152037589053   | Theela only          | false          |
| #devops     | 1475944208190799912   | Menora only          | false          |
| #schedule   | 1475944497996370134   | Spike + Ragna        | false          |

**Channel Isolation**: Discord permission overrides deny @everyone VIEW_CHANNEL on dedicated channels, then explicitly allow the assigned bot(s) + Captain. Script at `souls/discord-perms.py` (requires curl, not Python urllib — Cloudflare blocks Python User-Agent from Discord API).

**Key Issues Resolved:**
- **Fatal Gateway error 4014**: Message Content Intent was disabled on all bots. Enabled in Discord Developer Portal for each.
- **groupPolicy "allowlist" with empty list**: Changed to `"open"` globally and per-account.
- **requireMention defaulting to true**: Added per-channel `requireMention: false` in guild config for all 7 dedicated channels.
- **All bots responding everywhere**: Administrator permission on bot roles overrides all channel denials. Removed Admin from all bots (except Spike temporarily for the permissions script).
- **Permissions script 403 / Cloudflare 1010**: Python urllib blocked by Cloudflare (User-Agent `Python-urllib/3.x`). Rewrote script to use `curl` subprocess calls. Also needed Spike's bot to have Administrator temporarily to bypass role hierarchy restrictions.
- **#general not responding**: Channel wasn't in guild config. Added explicitly with `requireMention: true`. Bots respond only when individually @mentioned.

**OpenClaw Discord Config:**
- `channels.discord.enabled: true`
- `channels.discord.groupPolicy: "open"` (global + per-account)
- All 7 accounts configured with tokens
- Guild `requireMention: true` (default for unlisted channels)
- 7 dedicated channels with `requireMention: false`
- #general with `requireMention: true`
- Bindings: 7 Discord account-to-agent mappings + 1 WhatsApp for Spike

## Remaining Items

- **Systemd gateway service**: Shows "stopped" in `openclaw status` even when running manually. Investigate service file.
- **Security warnings**: Small model sandbox (qwen2.5:14b without sandboxing), reverse proxy headers, Haiku tier warnings. Policy decisions — not blockers.
- **Heartbeat**: Only Spike has heartbeat enabled (30m). Other 6 agents have it disabled.
- **Remove Spike's Administrator permission**: Spike's bot role still has Admin (needed for permissions script). Remove it in Discord Server Settings > Roles > Spike's role once channel isolation is confirmed working.

## Key Files in This Folder

| File | Purpose |
|------|---------|
| `starthere.md` | This file — project overview and handoff |
| `souls/openclaw.json` | Master config (copy — deploy to monero01) |
| `openclawdocs.md` | OpenClaw docs reference (68K, 16 sections) |
| `openclawdocs2.md` | Scraped docs (automation sections, raw) |
| `spike-team-souls.md` | SOUL.md templates for all 7 agents |
| `souls/deploy-team.sh` | Initial agent deployment script |
| `souls/setup-team.sh` | Team setup script |
| `souls/fix-comms-v2.sh` | Deploys inter-agent comms config |
| `souls/fix-permissions-restart.sh` | Fixes file permissions + restarts gateway |
| `comms-dashboard.html` | HTML dashboard for monitoring agent comms |
| `OpenClaw_Team_Roster.pptx` | Team roster presentation with portraits |
| `souls/DISCORD_SETUP.md` | Discord server setup guide |
| `souls/discord-perms.py` | Channel permissions script (uses curl, run from Mac) |
| `souls/discord-diag.py` | Discord API diagnostic script |
| `solanadocs.md` | Solana docs (mostly empty — scraper didn't work well) |
| `souls/scrape-docs.py` | Python doc scraper (works for OpenClaw, partially) |

## Agent Portraits

In this folder: `Spike.jpg`, `Gamalt.jpeg`/`Gamalt Portrait.png`, `Senith.jpeg`/`Senith Portrait.png`, `Ragna.jpeg`/`Ragna Portrait.png`, `Theela.jpeg`/`Theela Portrait.png`, `Menora.png`, `Nerea.jpeg`/`Nerea Portrait.png`

## OpenClaw Inter-Agent Communication (from docs)

Two mechanisms:
1. **`sessions_spawn`** — task delegation. Non-blocking. Creates isolated `agent:<targetId>:subagent:<uuid>` session. Requires `subagents.allowAgents` per agent.
2. **`sessions_send`** — direct messaging. Supports reply-back ping-pong (up to 5 turns). Requires `tools.agentToAgent.enabled: true`.

**Critical config for cross-agent access**: `agents.defaults.sandbox.sessionToolsVisibility` must be `"all"` (default `"spawned"` clamps visibility to `tree`, blocking cross-agent calls).

**Known bugs** (Feb 2026):
- Bug #17330: Custom agents may not be recognized — restart gateway + `openclaw doctor --fix`
- Bug #12210: "pairing required" for internal subagents — `openclaw devices approve --latest`
- Sub-agents cannot spawn sub-agents (by design)

## Priority Next Steps

1. **Remove Spike's Administrator** — Discord Server Settings > Roles > Spike role > disable Administrator. Test that channel isolation still works after removal.
2. **Enable heartbeat for all agents** — currently only Spike has 30m heartbeat.
3. **Create MEMORY.md** — some agents showed ENOENT errors for workspace files. Ensure each agent has its workspace set up.
4. **Fix systemd service** — gateway service shows "stopped" even when running.
5. **Set up each agent's SOUL.md** — templates in `spike-team-souls.md`, deploy to each agent's workspace.
6. **Test all dedicated channels** — verify each agent responds only in its assigned channel and is silent elsewhere.

## Reference Docs

- `openclawdocs.md` — comprehensive local reference (sessions, tools, memory, multi-agent, channels, automation, hooks, cron, lobster)
- OpenClaw docs site: https://docs.openclaw.ai (can't be accessed from Cowork sandbox — use the local file)
- Solana docs: https://solana.com/docs
