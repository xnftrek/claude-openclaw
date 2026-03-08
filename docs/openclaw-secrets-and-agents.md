# OpenClaw — Secrets Management & Agent Management Reference

## Table of Contents

- [Secrets Management](#secrets-management)
- [Agent Management](#agent-management)

---

## Secrets Management

### Credential Storage Map

All sensitive data lives under `~/.openclaw/` (or `$OPENCLAW_STATE_DIR/`):

| Path | Contents |
|------|----------|
| `openclaw.json` | Config with gateway tokens, provider settings, allowlists |
| `credentials/**` | Channel creds (WhatsApp), pairing allowlists, legacy OAuth |
| `agents/<agentId>/agent/auth-profiles.json` | API keys, token profiles, OAuth tokens, optional `keyRef`/`tokenRef` |
| `secrets.json` (optional) | File-backed secret payload for `file` SecretRef providers |
| `agents/<agentId>/agent/auth.json` | Legacy compat file (static `api_key` entries are auto-scrubbed) |
| `agents/<agentId>/sessions/**` | Session transcripts + routing metadata (may contain private messages) |

### SecretRef System

Instead of storing secrets as plaintext in config, OpenClaw supports **SecretRef** — a pointer that resolves secrets at runtime from external providers.

A SecretRef has three fields:
- `source` — the provider type: `env`, `file`, or `exec`
- `provider` — which configured provider to use (e.g., `"default"`, `"filemain"`, `"vault"`)
- `id` — the secret identifier (env var name, JSON path, or exec argument)

#### SecretRef Examples

```json
{
  "models": {
    "providers": {
      "openai": {
        "apiKey": { "source": "env", "provider": "default", "id": "OPENAI_API_KEY" }
      }
    }
  },
  "skills": {
    "entries": {
      "nano-banana-pro": {
        "apiKey": { "source": "file", "provider": "filemain", "id": "/skills/entries/nano-banana-pro/apiKey" }
      }
    }
  },
  "channels": {
    "googlechat": {
      "serviceAccountRef": { "source": "exec", "provider": "vault", "id": "channels/googlechat/serviceAccount" }
    }
  }
}
```

#### Auth Profiles with SecretRef

In `auth-profiles.json`, credentials can use:
- `keyRef: { source, provider, id }` for `api_key` credentials
- `tokenRef: { source, provider, id }` for token credentials

### Environment Variables

OpenClaw resolves secrets from multiple sources in priority order:

1. **Config values** — `models.providers.*.apiKey`, `tools.web.search.apiKey`, etc.
2. **Environment variables** — `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `BRAVE_API_KEY`, `XAI_API_KEY`, `GOOGLE_API_KEY`, etc.
3. **`.env` file** — `~/.openclaw/.env` (read by daemon/service on startup)
4. **Shell env** — `env.shellEnv` config option for inheriting from parent shell

For daemons (systemd/launchd), prefer `~/.openclaw/.env`:

```bash
cat >> ~/.openclaw/.env <<'EOF'
ANTHROPIC_API_KEY=sk-ant-...
XAI_API_KEY=xai-...
BRAVE_API_KEY=BSA...
EOF
```

### Secrets CLI Commands

```bash
# Re-resolve refs and atomically swap the runtime snapshot
openclaw secrets reload

# Scan for plaintext residues, unresolved refs, and precedence drift
openclaw secrets audit

# Interactive helper: provider setup + SecretRef mapping + preflight/apply
openclaw secrets configure

# Apply a previously generated plan (supports --dry-run)
openclaw secrets apply --from <plan.json>

# Migrate plaintext secrets to SecretRef format
openclaw secrets migrate
```

### Onboarding with Ref Mode

When running the onboard wizard, use `--secret-input-mode ref` to store SecretRef pointers instead of plaintext keys:

```bash
openclaw onboard --secret-input-mode ref
```

### Hardening Secrets on Disk

- Keep permissions tight: `700` on dirs, `600` on files
- Use full-disk encryption on the gateway host
- Prefer a dedicated OS user account if the host is shared
- Enable log redaction: `logging.redactSensitive: "tools"` (default)
- Add custom redaction patterns via `logging.redactPatterns`
- Prune old session transcripts and log files

### Web Search API Keys

Brave Search requires an API key. Two ways to provide it:

1. **Config:** `tools.web.search.apiKey`
2. **Environment:** `BRAVE_API_KEY`

```json
{
  "tools": {
    "web": {
      "search": {
        "enabled": true,
        "apiKey": "BRAVE_API_KEY_HERE",
        "maxResults": 5,
        "timeoutSeconds": 30,
        "cacheTtlMinutes": 15
      },
      "fetch": {
        "enabled": true
      }
    }
  }
}
```

Alternative search providers: Perplexity (direct or via OpenRouter), Grok (via `XAI_API_KEY`).

---

## Agent Management

### Core Concepts

Each agent has:
- **ID** — unique identifier (e.g., `main`, `mimi`, `sal`, `work`)
- **Workspace** — dedicated directory for files, memory, and context
- **Auth profiles** — per-agent API keys and credentials
- **Identity** — name, emoji, theme, avatar
- **Model config** — primary model + fallbacks (can override defaults)
- **Routing bindings** — which channels/accounts route to this agent

### Agent CLI Commands

```bash
# List all agents
openclaw agents list

# Add a new agent with its own workspace
openclaw agents add work --workspace ~/.openclaw/workspace-work

# Delete an agent
openclaw agents delete work

# List routing bindings
openclaw agents bindings
openclaw agents bindings --agent work
openclaw agents bindings --json

# Bind channels to an agent
openclaw agents bind --agent work --bind telegram:ops
openclaw agents bind --agent work --bind telegram:ops --bind discord:guild-a

# Remove bindings
openclaw agents unbind --agent work --bind telegram:ops
openclaw agents unbind --agent work --all

# Set identity from IDENTITY.md file
openclaw agents set-identity --workspace ~/.openclaw/workspace --from-identity

# Set identity fields explicitly
openclaw agents set-identity --agent main --name "Mimi" --emoji "🐱" --avatar avatars/mimi.png
```

### Config: Agent Definitions

Agents are defined in `openclaw.json` under `agents.list`:

```json
{
  "agents": {
    "defaults": {
      "model": {
        "primary": "ollama/qwen3",
        "fallbacks": ["anthropic/claude-haiku-4-5"]
      },
      "maxConcurrent": 4,
      "subagents": { "maxConcurrent": 8 },
      "compaction": { "mode": "safeguard" }
    },
    "list": [
      {
        "id": "mimi",
        "workspace": "~/.openclaw/workspace-mimi",
        "default": true,
        "identity": {
          "name": "Mimi",
          "emoji": "🐱"
        },
        "model": {
          "primary": "ollama/qwen3",
          "fallbacks": ["anthropic/claude-haiku-4-5"]
        }
      },
      {
        "id": "sal",
        "workspace": "~/.openclaw/workspace-sal",
        "identity": {
          "name": "Sal"
        },
        "model": {
          "primary": "ollama/qwen3.5:35b-a3b",
          "fallbacks": ["ollama/qwen3", "anthropic/claude-haiku-4-5"]
        }
      }
    ]
  }
}
```

### Routing Bindings

Bindings pin inbound channel traffic to a specific agent:

- A binding without `accountId` matches the channel default account only
- `accountId: "*"` is the channel-wide fallback (all accounts), less specific than explicit
- Upgrading from channel-only to account-scoped binding replaces the existing binding

### Identity Files

Each agent workspace can include `IDENTITY.md` at the workspace root. Avatar paths resolve relative to the workspace root.

Config identity fields:
- `name` — display name
- `theme` — personality/description
- `emoji` — reaction emoji (falls back to 👀)
- `avatar` — workspace-relative path, URL, or data URI

### Per-Agent Security Profiles

Each agent can have its own sandbox + tool policy:

**Full access (personal agent):**
```json
{
  "id": "personal",
  "workspace": "~/.openclaw/workspace-personal",
  "sandbox": { "mode": "off" }
}
```

**Read-only (shared/family agent):**
```json
{
  "id": "family",
  "workspace": "~/.openclaw/workspace-family",
  "sandbox": {
    "mode": "all",
    "scope": "agent",
    "workspaceAccess": "ro"
  },
  "tools": {
    "allow": ["read"],
    "deny": ["write", "edit", "apply_patch", "exec", "process", "browser"]
  }
}
```

**No filesystem (messaging-only agent):**
```json
{
  "id": "public",
  "workspace": "~/.openclaw/workspace-public",
  "sandbox": {
    "mode": "all",
    "scope": "agent",
    "workspaceAccess": "none"
  },
  "tools": {
    "allow": ["whatsapp", "telegram", "slack", "discord"],
    "deny": ["read", "write", "edit", "exec", "process", "browser", "cron", "gateway"]
  }
}
```

### Auth Per Agent

Each agent has its own auth store at:
```
~/.openclaw/agents/<agentId>/agent/auth-profiles.json
```

Manage auth order:
```bash
openclaw models auth order get --provider anthropic --agent mimi
openclaw models auth order set --provider anthropic anthropic:default --agent mimi
openclaw models auth order clear --provider anthropic --agent mimi
```

Pin a credential for a session:
```
/model <alias>@<profileId>
```

### Model Configuration Per Agent

Each agent can override the default model:
```bash
# In chat, switch model
/model ollama/qwen3
/model anthropic/claude-haiku-4-5

# CLI
openclaw models set ollama/qwen3 --agent mimi
openclaw models fallbacks add anthropic/claude-haiku-4-5 --agent mimi
```

### Key Security Notes

- **Model choice matters for security**: smaller models are more susceptible to prompt injection. Use the best available model for agents with tools enabled.
- **Sandbox agents touching untrusted input**: enable sandboxing and strict tool allowlists.
- **Keep secrets out of prompts**: pass them via env/config on the gateway host.
- **Separate trust boundaries**: if users are adversarial, run separate gateways.
- Run `openclaw security audit --deep` regularly after config changes.

---

*Source: [docs.openclaw.ai](https://docs.openclaw.ai) — February 2026*
