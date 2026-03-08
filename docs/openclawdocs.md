# OpenClaw Documentation Reference

> Saved from https://docs.openclaw.ai/ — for local reference since docs.openclaw.ai is blocked from sandbox environments.

---

## CLI Quick Reference (OpenClaw 2026.2.23)

```
openclaw agent           Run one agent turn via the Gateway (replaces old `openclaw run`)
openclaw agents *        Manage isolated agents (workspaces, auth, routing)
openclaw config *        Non-interactive config helpers (get/set/unset)
openclaw configure       Interactive setup wizard
openclaw cron *          Manage cron jobs via the Gateway scheduler
openclaw channels *      Manage connected chat channels
openclaw devices *       Device pairing + token management
openclaw dashboard       Open the Control UI
openclaw doctor          Diagnose issues (use --fix to auto-repair)
openclaw health          Health check
openclaw tui             Terminal UI chat
openclaw status          System status overview
openclaw logs --follow   Live gateway logs
```

**Key syntax:**
- `openclaw agent --agent <id> -m "message"` — send a single turn to an agent
- `openclaw config set <path> <value>` — set a config value
- `openclaw config get <path>` — read a config value
- `openclaw tui --agent <id>` — open TUI for a specific agent

**Note:** `openclaw run` was removed in 2026.2.23. Use `openclaw agent` instead.

---

## Session Management

OpenClaw treats one direct-chat session per agent as primary. Direct chats collapse to `agent:<agentId>:<mainKey>` (default `main`), while group/channel chats get their own keys. `session.mainKey` is honored.

Use `session.dmScope` to control how direct messages are grouped:

- `main` (default): all DMs share the main session for continuity.
- `per-peer`: isolate by sender id across channels.
- `per-channel-peer`: isolate by channel + sender (recommended for multi-user inboxes).
- `per-account-channel-peer`: isolate by account + channel + sender (recommended for multi-account inboxes).

Use `session.identityLinks` to map provider-prefixed peer ids to a canonical identity so the same person shares a DM session across channels when using `per-peer`, `per-channel-peer`, or `per-account-channel-peer`.

### Secure DM mode (recommended for multi-user setups)

**Security Warning:** If your agent can receive DMs from multiple people, you should strongly consider enabling secure DM mode. Without it, all users share the same conversation context, which can leak private information between users.

Example of the problem with default settings:

- Alice (`<SENDER_A>`) messages your agent about a private topic (for example, a medical appointment)
- Bob (`<SENDER_B>`) messages your agent asking "What were we talking about?"
- Because both DMs share the same session, the model may answer Bob using Alice's prior context.

The fix: Set `dmScope` to isolate sessions per user:

```jsonc
// ~/.openclaw/openclaw.json
{
  "session": {
    // Secure DM mode: isolate DM context per channel + sender.
    "dmScope": "per-channel-peer"
  }
}
```

When to enable this:

- You have pairing approvals for more than one sender
- You use a DM allowlist with multiple entries
- You set `dmPolicy: "open"`
- Multiple phone numbers or accounts can message your agent

Notes:

- Default is `dmScope: "main"` for continuity (all DMs share the main session). This is fine for single-user setups.
- Local CLI onboarding writes `session.dmScope: "per-channel-peer"` by default when unset (existing explicit values are preserved).
- For multi-account inboxes on the same channel, prefer `per-account-channel-peer`.
- If the same person contacts you on multiple channels, use `session.identityLinks` to collapse their DM sessions into one canonical identity.
- You can verify your DM settings with `openclaw security audit` (see security).

### Gateway is the source of truth

All session state is owned by the gateway (the "master" OpenClaw). UI clients (macOS app, WebChat, etc.) must query the gateway for session lists and token counts instead of reading local files.

- In remote mode, the session store you care about lives on the remote gateway host, not your Mac.
- Token counts shown in UIs come from the gateway's store fields (`inputTokens`, `outputTokens`, `totalTokens`, `contextTokens`). Clients do not parse JSONL transcripts to "fix up" totals.

### Where state lives

- On the gateway host:
  - Store file: `~/.openclaw/agents/<agentId>/sessions/sessions.json` (per agent).
  - Transcripts: `~/.openclaw/agents/<agentId>/sessions/<SessionId>.jsonl` (Telegram topic sessions use `.../<SessionId>-topic-<threadId>.jsonl`).
- The store is a map `sessionKey -> { sessionId, updatedAt, ... }`. Deleting entries is safe; they are recreated on demand.
- Group entries may include `displayName`, `channel`, `subject`, `room`, and `space` to label sessions in UIs.
- Session entries include `origin` metadata (label + routing hints) so UIs can explain where a session came from.
- OpenClaw does not read legacy Pi/Tau session folders.

### Maintenance

OpenClaw applies session-store maintenance to keep `sessions.json` and transcript artifacts bounded over time.

**Defaults:**

- `session.maintenance.mode`: `warn`
- `session.maintenance.pruneAfter`: `30d`
- `session.maintenance.maxEntries`: `500`
- `session.maintenance.rotateBytes`: `10mb`
- `session.maintenance.resetArchiveRetention`: defaults to `pruneAfter` (`30d`)
- `session.maintenance.maxDiskBytes`: unset (disabled)
- `session.maintenance.highWaterBytes`: defaults to `80%` of `maxDiskBytes` when budgeting is enabled

**How it works:**

Maintenance runs during session-store writes, and you can trigger it on demand with `openclaw sessions cleanup`.

- `mode: "warn"`: reports what would be evicted but does not mutate entries/transcripts.
- `mode: "enforce"`: applies cleanup in this order:
  1. prune stale entries older than `pruneAfter`
  2. cap entry count to `maxEntries` (oldest first)
  3. archive transcript files for removed entries that are no longer referenced
  4. purge old `*.deleted.<timestamp>` and `*.reset.<timestamp>` archives by retention policy
  5. rotate `sessions.json` when it exceeds `rotateBytes`
  6. if `maxDiskBytes` is set, enforce disk budget toward `highWaterBytes` (oldest artifacts first, then oldest sessions)

**Performance caveat for large stores:**

What increases cost most:

- very high `session.maintenance.maxEntries` values
- long `pruneAfter` windows that keep stale entries around
- many transcript/archive artifacts in `~/.openclaw/agents/<agentId>/sessions/`
- enabling disk budgets (`maxDiskBytes`) without reasonable pruning/cap limits

What to do:

- use `mode: "enforce"` in production so growth is bounded automatically
- set both time and count limits (`pruneAfter` + `maxEntries`), not just one
- set `maxDiskBytes` + `highWaterBytes` for hard upper bounds in large deployments
- keep `highWaterBytes` meaningfully below `maxDiskBytes` (default is 80%)
- run `openclaw sessions cleanup --dry-run --json` after config changes to verify projected impact before enforcing
- for frequent active sessions, pass `--active-key` when running manual cleanup

**Customize examples:**

Conservative enforce policy:

```jsonc
{
  "session": {
    "maintenance": {
      "mode": "enforce",
      "pruneAfter": "45d",
      "maxEntries": 800,
      "rotateBytes": "20mb",
      "resetArchiveRetention": "14d"
    }
  }
}
```

Hard disk budget:

```jsonc
{
  "session": {
    "maintenance": {
      "mode": "enforce",
      "maxDiskBytes": "1gb",
      "highWaterBytes": "800mb"
    }
  }
}
```

Larger installs:

```jsonc
{
  "session": {
    "maintenance": {
      "mode": "enforce",
      "pruneAfter": "14d",
      "maxEntries": 2000,
      "rotateBytes": "25mb",
      "maxDiskBytes": "2gb",
      "highWaterBytes": "1.6gb"
    }
  }
}
```

CLI:

```bash
openclaw sessions cleanup --dry-run
openclaw sessions cleanup --enforce
```

### Session pruning

OpenClaw trims old tool results from the in-memory context right before LLM calls by default. This does not rewrite JSONL history. See /concepts/session-pruning.

### Pre-compaction memory flush

When a session nears auto-compaction, OpenClaw can run a silent memory flush turn that reminds the model to write durable notes to disk. This only runs when the workspace is writable. See Memory and Compaction.

### Mapping transports → session keys

- **Direct chats** follow `session.dmScope` (default `main`).
  - `main`: `agent:<agentId>:<mainKey>` (continuity across devices/channels).
    - Multiple phone numbers and channels can map to the same agent main key; they act as transports into one conversation.
  - `per-peer`: `agent:<agentId>:dm:<peerId>`.
  - `per-channel-peer`: `agent:<agentId>:<channel>:dm:<peerId>`.
  - `per-account-channel-peer`: `agent:<agentId>:<channel>:<accountId>:dm:<peerId>` (accountId defaults to `default`).
  - If `session.identityLinks` matches a provider-prefixed peer id (for example `telegram:123`), the canonical key replaces `<peerId>` so the same person shares a session across channels.
- **Group chats** isolate state: `agent:<agentId>:<channel>:group:<id>` (rooms/channels use `agent:<agentId>:<channel>:channel:<id>`).
  - Telegram forum topics append `:topic:<threadId>` to the group id for isolation.
  - Legacy `group:<id>` keys are still recognized for migration.
- Inbound contexts may still use `group:<id>`; the channel is inferred from `Provider` and normalized to the canonical form.
- **Other sources:**
  - Cron jobs: `cron:<job.id>`
  - Webhooks: `hook:<uuid>` (unless explicitly set by the hook)
  - Node runs: `node-<nodeId>`

### Lifecycle

- **Reset policy:** sessions are reused until they expire, and expiry is evaluated on the next inbound message.
- **Daily reset:** defaults to 4:00 AM local time on the gateway host. A session is stale once its last update is earlier than the most recent daily reset time.
- **Idle reset (optional):** `idleMinutes` adds a sliding idle window. When both daily and idle resets are configured, whichever expires first forces a new session.
- **Legacy idle-only:** if you set `session.idleMinutes` without any `session.reset`/`resetByType` config, OpenClaw stays in idle-only mode for backward compatibility.
- **Per-type overrides (optional):** `resetByType` lets you override the policy for `direct`, `group`, and `thread` sessions.
- **Per-channel overrides (optional):** `resetByChannel` overrides the reset policy for a channel.
- **Reset triggers:** exact `/new` or `/reset` (plus any extras in `resetTriggers`) start a fresh session id. `/new <model>` accepts a model alias.
- **Manual reset:** delete specific keys from the store or remove the JSONL transcript; the next message recreates them.
- **Isolated cron jobs** always mint a fresh `sessionId` per run (no idle reuse).

### Send policy (optional)

Block delivery for specific session types without listing individual ids.

```jsonc
{
  "session": {
    "sendPolicy": {
      "rules": [
        { "action": "deny", "match": { "channel": "discord", "chatType": "group" } },
        { "action": "deny", "match": { "keyPrefix": "cron:" } },
        { "action": "deny", "match": { "rawKeyPrefix": "agent:main:discord:" } }
      ],
      "default": "allow"
    }
  }
}
```

Runtime override (owner only):

- `/send on` → allow for this session
- `/send off` → deny for this session
- `/send inherit` → clear override and use config rules

### Configuration example

```jsonc
// ~/.openclaw/openclaw.json
{
  "session": {
    "scope": "per-sender",
    "dmScope": "main",
    "identityLinks": {
      "alice": ["telegram:123456789", "discord:987654321012345678"]
    },
    "reset": {
      "mode": "daily",
      "atHour": 4,
      "idleMinutes": 120
    },
    "resetByType": {
      "thread": { "mode": "daily", "atHour": 4 },
      "direct": { "mode": "idle", "idleMinutes": 240 },
      "group": { "mode": "idle", "idleMinutes": 120 }
    },
    "resetByChannel": {
      "discord": { "mode": "idle", "idleMinutes": 10080 }
    },
    "resetTriggers": ["/new", "/reset"],
    "store": "~/.openclaw/agents/{agentId}/sessions/sessions.json",
    "mainKey": "main"
  }
}
```

### Inspecting

- `openclaw status` — shows store path and recent sessions.
- `openclaw sessions --json` — dumps every entry (filter with `--active <minutes>`).
- `openclaw gateway call sessions.list --params '{}'` — fetch sessions from the running gateway.
- `/status` in chat — see if agent is reachable, context usage, toggles, WhatsApp creds status.
- `/context list` or `/context detail` — see system prompt and injected workspace files.
- `/stop` — abort current run, clear queued followups, stop sub-agent runs.
- `/compact` — summarize older context and free up window space.
- JSONL transcripts can be opened directly to review full turns.

### Tips

- Keep the primary key dedicated to 1:1 traffic; let groups keep their own keys.
- When automating cleanup, delete individual keys instead of the whole store to preserve context elsewhere.

### Session origin metadata

Each session entry records where it came from (best-effort) in `origin`:

- `label`: human label (resolved from conversation label + group subject/channel)
- `provider`: normalized channel id (including extensions)
- `from`/`to`: raw routing ids from the inbound envelope
- `accountId`: provider account id (when multi-account)
- `threadId`: thread/topic id when the channel supports it

---

## Session Pruning

Session pruning trims old tool results from the in-memory context right before each LLM call. It does not rewrite the on-disk session history (`*.jsonl`).

### When it runs

- When `mode: "cache-ttl"` is enabled and the last Anthropic call for the session is older than `ttl`.
- Only affects the messages sent to the model for that request.
- Only active for Anthropic API calls (and OpenRouter Anthropic models).
- For best results, match `ttl` to your model `cacheRetention` policy (`short` = 5m, `long` = 1h).
- After a prune, the TTL window resets so subsequent requests keep cache until `ttl` expires again.

### Smart defaults (Anthropic)

- OAuth or setup-token profiles: enable `cache-ttl` pruning and set heartbeat to `1h`.
- API key profiles: enable `cache-ttl` pruning, set heartbeat to `30m`, and default `cacheRetention: "short"` on Anthropic models.
- If you set any of these values explicitly, OpenClaw does not override them.

### What this improves (cost + cache behavior)

- Why prune: Anthropic prompt caching only applies within the TTL. If a session goes idle past the TTL, the next request re-caches the full prompt unless you trim it first.
- What gets cheaper: pruning reduces the cacheWrite size for that first request after the TTL expires.
- Why the TTL reset matters: once pruning runs, the cache window resets, so follow‑up requests can reuse the freshly cached prompt instead of re-caching the full history again.
- What it does not do: pruning doesn't add tokens or "double" costs; it only changes what gets cached on that first post‑TTL request.

### What can be pruned

- Only `toolResult` messages.
- User + assistant messages are never modified.
- The last `keepLastAssistants` assistant messages are protected; tool results after that cutoff are not pruned.
- If there aren't enough assistant messages to establish the cutoff, pruning is skipped.
- Tool results containing image blocks are skipped (never trimmed/cleared).

### Defaults (when enabled)

- `ttl`: `"5m"`
- `keepLastAssistants`: `3`
- `softTrimRatio`: `0.3`
- `hardClearRatio`: `0.5`
- `minPrunableToolChars`: `50000`
- `softTrim`: `{ maxChars: 4000, headChars: 1500, tailChars: 1500 }`
- `hardClear`: `{ enabled: true, placeholder: "[Old tool result content cleared]" }`

### Examples

Default (off):

```jsonc
{
  "agents": { "defaults": { "contextPruning": { "mode": "off" } } }
}
```

Enable TTL-aware pruning:

```jsonc
{
  "agents": { "defaults": { "contextPruning": { "mode": "cache-ttl", "ttl": "5m" } } }
}
```

Restrict pruning to specific tools:

```jsonc
{
  "agents": {
    "defaults": {
      "contextPruning": {
        "mode": "cache-ttl",
        "tools": { "allow": ["exec", "read"], "deny": ["*image*"] }
      }
    }
  }
}
```

---

## Session Tools

Goal: small, hard-to-misuse tool set so agents can list sessions, fetch history, and send to another session.

### Tool Names

- `sessions_list`
- `sessions_history`
- `sessions_send`
- `sessions_spawn`

### Key Model

- Main direct chat bucket is always the literal key `"main"` (resolved to the current agent's main key).
- Group chats use `agent:<agentId>:<channel>:group:<id>` or `agent:<agentId>:<channel>:channel:<id>` (pass the full key).
- Cron jobs use `cron:<job.id>`.
- Hooks use `hook:<uuid>` unless explicitly set.
- Node sessions use `node-<nodeId>` unless explicitly set.
- `global` and `unknown` are reserved values and are never listed.

### sessions_list

List sessions as an array of rows.

**Parameters:**

- `kinds?: string[]` filter: any of `"main" | "group" | "cron" | "hook" | "node" | "other"`
- `limit?: number` max rows (default: server default, clamp e.g. 200)
- `activeMinutes?: number` only sessions updated within N minutes
- `messageLimit?: number` 0 = no messages (default 0); >0 = include last N messages

**Behavior:**

- `messageLimit > 0` fetches `chat.history` per session and includes the last N messages.
- Tool results are filtered out in list output; use `sessions_history` for tool messages.
- When running in a sandboxed agent session, session tools default to spawned-only visibility (see below).

**Row shape (JSON):**

- `key`, `kind`, `channel`, `displayName`, `updatedAt`, `sessionId`
- `model`, `contextTokens`, `totalTokens`
- `thinkingLevel`, `verboseLevel`, `systemSent`, `abortedLastRun`
- `sendPolicy`, `lastChannel`, `lastTo`
- `deliveryContext` (normalized `{ channel, to, accountId }`)
- `transcriptPath`
- `messages?` (only when `messageLimit > 0`)

### sessions_history

Fetch transcript for one session.

**Parameters:**

- `sessionKey` (required; accepts session key or `sessionId`)
- `limit?: number` max messages
- `includeTools?: boolean` (default false)

**Behavior:**

- `includeTools=false` filters `role: "toolResult"` messages.
- Returns messages array in the raw transcript format.
- When given a `sessionId`, OpenClaw resolves it to the corresponding session key.

### sessions_send

Send a message into another session.

**Parameters:**

- `sessionKey` (required; accepts session key or `sessionId`)
- `message` (required)
- `timeoutSeconds?: number` (default >0; 0 = fire-and-forget)

**Behavior:**

- `timeoutSeconds = 0`: enqueue and return `{ runId, status: "accepted" }`.
- `timeoutSeconds > 0`: wait up to N seconds for completion, then return `{ runId, status: "ok", reply }`.
- If wait times out: `{ runId, status: "timeout", error }`. Run continues; call `sessions_history` later.
- Agent-to-agent message context is injected for the primary run.
- Inter-session messages are persisted with `message.provenance.kind = "inter_session"`.
- After the primary run completes, OpenClaw runs a **reply-back loop**:
  - Round 2+ alternates between requester and target agents.
  - Reply exactly `REPLY_SKIP` to stop the ping‑pong.
  - Max turns is `session.agentToAgent.maxPingPongTurns` (0–5, default 5).
- Once the loop ends, OpenClaw runs the **agent‑to‑agent announce step** (target agent only):
  - Reply exactly `ANNOUNCE_SKIP` to stay silent.
  - Any other reply is sent to the target channel.

### sessions_spawn

Spawn a sub-agent run in an isolated session and announce the result back to the requester chat channel.

**Parameters:**

- `task` (required)
- `label?` (optional; used for logs/UI)
- `agentId?` (optional; spawn under another agent id if allowed)
- `model?` (optional; overrides the sub-agent model)
- `thinking?` (optional; overrides thinking level)
- `runTimeoutSeconds?` (default 0; when set, aborts after N seconds)
- `thread?` (default false)
- `mode?` (`run|session`; defaults to `run`)
- `cleanup?` (`delete|keep`, default `keep`)

**Allowlist:**

- **`agents.list[].subagents.allowAgents`**: list of agent ids allowed via `agentId` (`["*"]` to allow any). Default: only the requester agent.

**Discovery:**

- Use **`agents_list`** to discover which agent ids are allowed for `sessions_spawn`.

**Behavior:**

- Starts a new `agent:<agentId>:subagent:<uuid>` session with `deliver: false`.
- Sub-agents default to the full tool set minus session tools (configurable via `tools.subagents.tools`).
- **Sub-agents are NOT allowed to call `sessions_spawn`** (no sub-agent → sub-agent spawning).
- Always non-blocking: returns `{ status: "accepted", runId, childSessionKey }` immediately.
- After completion, OpenClaw runs a sub-agent announce step and posts the result to the requester chat channel.
- Reply exactly `ANNOUNCE_SKIP` during the announce step to stay silent.
- Sub-agent sessions are auto-archived after `agents.defaults.subagents.archiveAfterMinutes` (default: 60).

### Sandbox Session Visibility

Session tools can be scoped to reduce cross-session access.

**Default behavior:**

- `tools.sessions.visibility` defaults to `tree` (current session + spawned subagent sessions).
- For sandboxed sessions, `agents.defaults.sandbox.sessionToolsVisibility` can hard-clamp visibility.

**Config:**

```jsonc
{
  "tools": {
    "sessions": {
      // "self" | "tree" | "agent" | "all"
      // default: "tree"
      "visibility": "tree"
    }
  },
  "agents": {
    "defaults": {
      "sandbox": {
        // default: "spawned"
        "sessionToolsVisibility": "spawned" // or "all"
      }
    }
  }
}
```

**Notes:**

- `self`: only the current session key.
- `tree`: current session + sessions spawned by the current session.
- `agent`: any session belonging to the current agent id.
- `all`: any session (cross-agent access still requires `tools.agentToAgent`).
- When a session is sandboxed and `sessionToolsVisibility="spawned"`, OpenClaw clamps visibility to `tree` even if you set `tools.sessions.visibility="all"`.

---

## Memory

OpenClaw memory is plain Markdown in the agent workspace. The files are the source of truth; the model only "remembers" what gets written to disk. Memory search tools are provided by the active memory plugin (default: `memory-core`). Disable memory plugins with `plugins.slots.memory = "none"`.

### Memory files (Markdown)

The default workspace layout uses two memory layers:

- `memory/YYYY-MM-DD.md` — Daily log (append-only). Read today + yesterday at session start.
- `MEMORY.md` (optional) — Curated long-term memory. Only load in the main, private session (never in group contexts).

These files live under the workspace (`agents.defaults.workspace`, default `~/.openclaw/workspace`).

### Memory tools

OpenClaw exposes two agent-facing tools for these Markdown files:

- `memory_search` — semantic recall over indexed snippets.
- `memory_get` — targeted read of a specific Markdown file/line range.

`memory_get` degrades gracefully when a file doesn't exist — returns `{ text: "", path }` instead of throwing `ENOENT`.

### When to write memory

- Decisions, preferences, and durable facts go to `MEMORY.md`.
- Day-to-day notes and running context go to `memory/YYYY-MM-DD.md`.
- If someone says "remember this," write it down (do not keep it in RAM).
- If you want something to stick, ask the bot to write it into memory.

### Automatic memory flush (pre-compaction ping)

When a session is close to auto-compaction, OpenClaw triggers a silent, agentic turn that reminds the model to write durable memory before the context is compacted.

Controlled by `agents.defaults.compaction.memoryFlush`:

```jsonc
{
  "agents": {
    "defaults": {
      "compaction": {
        "reserveTokensFloor": 20000,
        "memoryFlush": {
          "enabled": true,
          "softThresholdTokens": 4000,
          "systemPrompt": "Session nearing compaction. Store durable memories now.",
          "prompt": "Write any lasting notes to memory/YYYY-MM-DD.md; reply with NO_REPLY if nothing to store."
        }
      }
    }
  }
}
```

Details:

- Soft threshold: flush triggers when the session token estimate crosses `contextWindow - reserveTokensFloor - softThresholdTokens`.
- Silent by default: prompts include `NO_REPLY` so nothing is delivered.
- One flush per compaction cycle (tracked in `sessions.json`).
- Workspace must be writable: skipped if `workspaceAccess: "ro"` or `"none"`.

### Vector memory search

OpenClaw can build a small vector index over `MEMORY.md` and `memory/*.md` so semantic queries can find related notes even when wording differs.

**Defaults:**

- Enabled by default. Watches memory files for changes (debounced).
- Configure under `agents.defaults.memorySearch` (not top-level `memorySearch`).
- Uses remote embeddings by default. Auto-selects provider:
  1. `local` if `memorySearch.local.modelPath` is configured
  2. `openai` if an OpenAI key can be resolved
  3. `gemini` if a Gemini key can be resolved
  4. `voyage` if a Voyage key can be resolved
  5. `mistral` if a Mistral key can be resolved
  6. Otherwise memory search stays disabled

### QMD backend (experimental)

Set `memory.backend = "qmd"` to swap the built-in SQLite indexer for QMD: a local-first search sidecar that combines BM25 + vectors + reranking.

**Key points:**

- Disabled by default. Opt in per-config (`memory.backend = "qmd"`).
- Install QMD CLI separately (`bun install -g https://github.com/tobi/qmd`).
- Runs fully locally via Bun + `node-llama-cpp`.
- Gateway writes QMD home under `~/.openclaw/agents/<agentId>/qmd/`.
- Collections created via `qmd collection add` from `memory.qmd.paths`.
- `qmd update` + `qmd embed` run on boot and configurable interval (default 5m).

**Config surface (`memory.qmd.*`):**

- `command` (default `qmd`): override executable path.
- `searchMode` (default `search`): pick QMD command (`search`, `vsearch`, `query`).
- `includeDefaultMemory` (default `true`): auto-index `MEMORY.md` + `memory/**/*.md`.
- `paths[]`: add extra directories/files.
- `sessions`: opt into session JSONL indexing (`enabled`, `retentionDays`, `exportDir`).
- `update`: refresh cadence and maintenance (`interval`, `debounceMs`, `onBoot`, etc.).
- `limits`: clamp recall payload (`maxResults`, `maxSnippetChars`, `maxInjectedChars`, `timeoutMs`).
- `scope`: same schema as `session.sendPolicy`. Default is DM-only.

### Hybrid search (BM25 + vector)

When enabled, OpenClaw combines vector similarity (semantic match) with BM25 keyword relevance (exact tokens like IDs, env vars, code symbols).

**How results are merged:**

1. Retrieve candidates from both vector (cosine similarity) and BM25 (FTS5 rank).
2. Convert BM25 rank to score: `textScore = 1 / (1 + max(0, bm25Rank))`
3. Union by chunk id: `finalScore = vectorWeight * vectorScore + textWeight * textScore`

### Post-processing pipeline

```
Vector + Keyword → Weighted Merge → Temporal Decay → Sort → MMR → Top-K Results
```

**MMR re-ranking (diversity):** Re-ranks results to balance relevance with diversity. `lambda` controls trade-off (0 = max diversity, 1 = max relevance, default 0.7).

**Temporal decay (recency boost):** Applies exponential multiplier based on age. `decayedScore = score × e^(-λ × ageInDays)` where `λ = ln(2) / halfLifeDays`. Default half-life 30 days. Evergreen files (`MEMORY.md`, non-dated files) are never decayed.

**Configuration:**

```jsonc
{
  "agents": {
    "defaults": {
      "memorySearch": {
        "query": {
          "hybrid": {
            "enabled": true,
            "vectorWeight": 0.7,
            "textWeight": 0.3,
            "candidateMultiplier": 4,
            "mmr": { "enabled": true, "lambda": 0.7 },
            "temporalDecay": { "enabled": true, "halfLifeDays": 30 }
          }
        }
      }
    }
  }
}
```

### Additional memory paths

Index Markdown files outside the default workspace:

```jsonc
{
  "agents": {
    "defaults": {
      "memorySearch": {
        "extraPaths": ["../team-docs", "/srv/shared-notes/overview.md"]
      }
    }
  }
}
```

### Session memory search (experimental)

Optionally index session transcripts and surface via `memory_search`:

```jsonc
{
  "agents": {
    "defaults": {
      "memorySearch": {
        "experimental": { "sessionMemory": true },
        "sources": ["memory", "sessions"]
      }
    }
  }
}
```

Session indexing is opt-in, debounced, async, isolated per agent.

### How memory tools work

- `memory_search`: semantically searches Markdown chunks (~400 token target, 80-token overlap). Returns snippet text (~700 chars), file path, line range, score, provider/model.
- `memory_get`: reads a specific memory Markdown file (workspace-relative). Paths outside `MEMORY.md` / `memory/` are rejected.
- Both tools enabled only when `memorySearch.enabled` resolves true.

### What gets indexed (and when)

- File type: Markdown only.
- Index storage: per-agent SQLite at `~/.openclaw/memory/<agentId>.sqlite`.
- Freshness: watcher marks index dirty (debounce 1.5s). Sync scheduled on session start, on search, or on interval.
- Reindex triggers: changes to embedding provider/model, endpoint fingerprint, or chunking params.

---

## Compaction

Every model has a context window (max tokens it can see). Long-running chats accumulate messages and tool results; once the window is tight, OpenClaw compacts older history to stay within limits.

### What compaction is

Compaction summarizes older conversation into a compact summary entry and keeps recent messages intact. The summary is stored in the session history, so future requests use the compaction summary + recent messages after the compaction point. Compaction persists in the session's JSONL history.

### Configuration

Use `agents.defaults.compaction` in `openclaw.json` to configure compaction behavior (mode, target tokens, etc.).

### Auto-compaction (default on)

When a session nears or exceeds the model's context window, OpenClaw triggers auto-compaction and may retry the original request using the compacted context.

Before compaction, OpenClaw can run a silent memory flush turn to store durable notes to disk.

### Manual compaction

Use `/compact` (optionally with instructions) to force a compaction pass:

```
/compact Focus on decisions and open questions
```

### Compaction vs pruning

- **Compaction**: summarizes and persists in JSONL.
- **Session pruning**: trims old tool results only, in-memory, per request.

### Tips

- Use `/compact` when sessions feel stale or context is bloated.
- Large tool outputs are already truncated; pruning can further reduce tool-result buildup.
- `/new` or `/reset` starts a fresh session id for a clean slate.

---

## Multi-Agent Setup

> Source: https://docs.openclaw.ai/concepts/multi-agent + session tools docs + config reference

### Architecture

OpenClaw supports running multiple named agents from a single gateway. Each agent has its own workspace, session store, SOUL.md, and memory files. The gateway routes messages to the correct agent based on `agents.list[]` entries and `bindings[]`.

### Agent Registration

Agents are declared in `agents.list[]` in `openclaw.json`:

```jsonc
{
  "agents": {
    "list": [
      {
        "id": "spike",
        "default": true,
        "name": "Spike",
        "workspace": "~/.openclaw/workspace-spike",
        "agentDir": "~/.openclaw/agents/spike/agent",
        "subagents": {
          "allowAgents": ["gamalt", "senith", "ragna", "theela", "menora", "nerea"]
        }
      },
      {
        "id": "gamalt",
        "name": "Gamalt",
        "workspace": "~/.openclaw/workspace-gamalt",
        "agentDir": "~/.openclaw/agents/gamalt/agent",
        "subagents": {
          "allowAgents": ["spike", "senith", "ragna", "theela", "menora", "nerea"]
        }
      }
      // ... more agents
    ]
  }
}
```

Key fields per agent:

- `id`: unique agent identifier (used in session keys, routing, and `agentId` targeting).
- `default`: one agent must be `true` — this is the fallback for unmatched inbound messages.
- `workspace`: agent's file workspace (MEMORY.md, memory/, SOUL.md live here).
- `agentDir`: agent's config/state directory (sessions.json, transcripts live here).
- `subagents.allowAgents`: list of agent ids this agent is allowed to spawn via `sessions_spawn` with `agentId`. Use `["*"]` to allow any.

### Inter-Agent Communication

Two mechanisms exist for agents to talk to each other:

#### 1. `sessions_send` (Direct Messaging)

Send a message into another agent's session and optionally wait for a reply.

- Requires `tools.agentToAgent.enabled: true` and the target agent in `tools.agentToAgent.allow`.
- Uses session keys: to message Gamalt's main session, use `sessionKey: "agent:gamalt:main"`.
- Supports reply-back loop: after the primary run, agents alternate replies up to `session.agentToAgent.maxPingPongTurns` (0–5, default 5).
- Reply `REPLY_SKIP` to stop the ping-pong loop.
- Inter-session messages are tagged with `message.provenance.kind = "inter_session"`.

#### 2. `sessions_spawn` (Task Delegation)

Spawn a sub-agent run under another agent's identity in an isolated session.

- Requires `agents.list[].subagents.allowAgents` to include the target agent id.
- Creates `agent:<targetAgentId>:subagent:<uuid>` session — the target agent runs with its own SOUL.md, workspace, and tools.
- Always non-blocking: returns `{ status: "accepted", runId, childSessionKey }` immediately.
- Result is announced back to the requester's chat channel after completion.
- Sub-agents get the full tool set minus session tools (no `sessions_spawn`, `sessions_send`, etc.).
- Sub-agents are NOT allowed to call `sessions_spawn` (no nested spawning).
- Use `agents_list` to discover which agents are available for spawning.

### Required Configuration for Inter-Agent Comms

```jsonc
{
  // 1. Per-agent spawn permissions
  "agents": {
    "defaults": {
      "sandbox": {
        "sessionToolsVisibility": "all"  // CRITICAL: default "spawned" clamps to "tree"
      },
      "subagents": {
        "archiveAfterMinutes": 120
      }
    },
    "list": [
      {
        "id": "spike",
        "subagents": {
          "allowAgents": ["gamalt", "senith", "ragna", "theela", "menora", "nerea"]
        }
        // ... other fields
      }
      // ... each agent needs allowAgents
    ]
  },

  // 2. Agent-to-agent messaging (sessions_send)
  "tools": {
    "agentToAgent": {
      "enabled": true,
      "allow": ["spike", "gamalt", "senith", "ragna", "theela", "menora", "nerea"]
    },
    "sessions": {
      "visibility": "all"  // "self" | "tree" | "agent" | "all"
    }
  },

  // 3. Reply loop config
  "session": {
    "agentToAgent": {
      "maxPingPongTurns": 5
    }
  }
}
```

### Visibility Levels (important for multi-agent)

- `self`: only the current session key.
- `tree`: current session + sessions spawned by the current session (default).
- `agent`: any session belonging to the current agent id.
- `all`: any session across all agents (cross-agent access still requires `tools.agentToAgent`).

**Sandbox clamping:** When `agents.defaults.sandbox.sessionToolsVisibility` is `"spawned"` (the default), visibility is hard-clamped to `tree` even if `tools.sessions.visibility` is `"all"`. You MUST set `sandbox.sessionToolsVisibility: "all"` for cross-agent visibility.

### Bindings (Routing Inbound Messages to Agents)

Use `bindings[]` to route inbound messages to specific agents:

```jsonc
{
  "bindings": [
    { "agentId": "spike", "match": { "channel": "whatsapp" } },
    { "agentId": "spike", "match": { "channel": "telegram" } },
    { "agentId": "gamalt", "match": { "channel": "discord", "room": "dev-build" } }
  ]
}
```

Unmatched messages go to the `default: true` agent.

### Session Key Format (Multi-Agent)

Each agent's sessions are namespaced:

- Main session: `agent:<agentId>:main`
- Sub-agent session: `agent:<agentId>:subagent:<uuid>`
- Group session: `agent:<agentId>:<channel>:group:<id>`
- Cron: `cron:<job.id>`

### Discovery

Agents can discover each other via:

- `agents_list` tool — returns available agents and which ones can be spawned.
- `sessions_list` with `visibility: "all"` — see sessions across agents.

### Anti-Hallucination Rule (recommended for multi-agent)

Add this to every agent's SOUL.md to prevent fabricated inter-agent responses:

```markdown
## Inter-Agent Communication

I use `sessions_send` to message another agent directly and `sessions_spawn` to
delegate a task. Both are OpenClaw tools — they go through the gateway.

**Hard rule:** If `sessions_send` or `sessions_spawn` returns an error, I report
the failure exactly as it happened. I never fabricate another agent's response.
I never pretend a message was delivered when it wasn't.

If I cannot reach an agent, I say:
"I tried to reach [name] via [tool] and got [error]. The message was not delivered."
```

### Known Issues (February 2026)

- **Bug #17330**: Custom agents in `agents.list` may not be recognized by the gateway — only the `default: true` agent is available. Workaround: restart gateway after config changes, run `openclaw doctor --fix`.
- **Bug #12210**: `sessions_spawn` fails with "pairing required" for internal subagents on loopback gateway. Workaround: `openclaw devices approve --latest` after gateway restart.
- **Feature #11741**: Sub-agents cannot spawn sub-agents (hardcoded block). No workaround — design around this by having the main agent orchestrate all spawns.

### Debugging Multi-Agent

```bash
# Check what the gateway sees
openclaw status
openclaw sessions --json
openclaw gateway call sessions.list --params '{}'

# Fix scope/pairing issues
openclaw doctor --fix
openclaw devices approve --latest

# Check session transcripts
ls ~/.openclaw/agents/*/sessions/*.jsonl

# Inspect a specific agent's session store
cat ~/.openclaw/agents/gamalt/sessions/sessions.json | python3 -m json.tool
```

### Cost Optimization for Multi-Agent

- Use cheaper models for sub-agent tasks: `sessions_spawn` supports `model` override.
- Set `contextPruning.mode: "cache-ttl"` to reduce re-caching costs on idle sessions.
- Use `session.maintenance.mode: "enforce"` to auto-prune old sessions.
- Sub-agents default to `archiveAfterMinutes: 60` — increase for long-running tasks.
- Heartbeat every 30m keeps cache warm on API-key profiles (`cacheRetention: "short"` = 5m TTL).

---

## Chat Channels

OpenClaw can talk to you on any chat app you already use. Each channel connects via the Gateway. Text is supported everywhere; media and reactions vary by channel.

### Supported channels

- **WhatsApp** — Most popular; uses Baileys and requires QR pairing.
- **Telegram** — Bot API via grammY; supports groups.
- **Discord** — Discord Bot API + Gateway; supports servers, channels, and DMs.
- **IRC** — Classic IRC servers; channels + DMs with pairing/allowlist controls.
- **Slack** — Bolt SDK; workspace apps.
- **Feishu** — Feishu/Lark bot via WebSocket (plugin).
- **Google Chat** — Google Chat API app via HTTP webhook.
- **Mattermost** — Bot API + WebSocket; channels, groups, DMs (plugin).
- **Signal** — signal-cli; privacy-focused.
- **BlueBubbles** — Recommended for iMessage; uses BlueBubbles macOS server REST API.
- **iMessage (legacy)** — Legacy macOS integration via imsg CLI (deprecated, use BlueBubbles).
- **Microsoft Teams** — Bot Framework; enterprise support (plugin).
- **Synology Chat** — Synology NAS Chat via webhooks (plugin).
- **LINE** — LINE Messaging API bot (plugin).
- **Nextcloud Talk** — Self-hosted chat via Nextcloud Talk (plugin).
- **Matrix** — Matrix protocol (plugin).
- **Nostr** — Decentralized DMs via NIP-04 (plugin).
- **Tlon** — Urbit-based messenger (plugin).
- **Twitch** — Twitch chat via IRC connection (plugin).
- **Zalo** — Zalo Bot API; Vietnam's popular messenger (plugin).
- **Zalo Personal** — Zalo personal account via QR login (plugin).
- **WebChat** — Gateway WebChat UI over WebSocket.

### Notes

- Channels can run simultaneously; configure multiple and OpenClaw will route per chat.
- Fastest setup is usually Telegram (simple bot token). WhatsApp requires QR pairing.
- Group behavior varies by channel.
- DM pairing and allowlists are enforced for safety.

---

### WhatsApp

**Status:** production-ready via WhatsApp Web (Baileys). Gateway owns linked session(s).

#### Quick setup

1. Configure WhatsApp access policy:

```jsonc
{
  "channels": {
    "whatsapp": {
      "dmPolicy": "pairing",
      "allowFrom": ["+15551234567"],
      "groupPolicy": "allowlist",
      "groupAllowFrom": ["+15551234567"]
    }
  }
}
```

2. Link WhatsApp (QR): `openclaw channels login --channel whatsapp`
3. Start the gateway: `openclaw gateway`
4. Approve first pairing: `openclaw pairing list whatsapp` then `openclaw pairing approve whatsapp <CODE>`

#### Runtime model

- Gateway owns the WhatsApp socket and reconnect loop.
- Status and broadcast chats are ignored (`@status`, `@broadcast`).
- Direct chats use DM session rules (`session.dmScope`; default `main`).
- Group sessions isolated: `agent:<agentId>:whatsapp:group:<jid>`.

#### Access control

`channels.whatsapp.dmPolicy` controls DM access:

- `pairing` (default)
- `allowlist`
- `open` (requires `allowFrom` to include `"*"`)
- `disabled`

`allowFrom` accepts E.164-style numbers. Multi-account override: `channels.whatsapp.accounts.<id>.dmPolicy`.

#### Acknowledgment reactions

```jsonc
{
  "channels": {
    "whatsapp": {
      "ackReaction": {
        "emoji": "👀",
        "direct": true,
        "group": "mentions"
      }
    }
  }
}
```

#### Configuration reference pointers

High-signal WhatsApp fields:

- access: `dmPolicy`, `allowFrom`, `groupPolicy`, `groupAllowFrom`, `groups`
- delivery: `textChunkLimit`, `chunkMode`, `mediaMaxMb`, `sendReadReceipts`, `ackReaction`
- multi-account: `accounts.<id>.enabled`, `accounts.<id>.authDir`
- operations: `configWrites`, `debounceMs`, `web.enabled`
- session behavior: `session.dmScope`, `historyLimit`, `dmHistoryLimit`

---

### Discord

**Status:** ready for DMs and guild channels via the official Discord gateway.

#### Quick setup

1. Create a Discord application and bot at the [Discord Developer Portal](https://discord.com/developers/applications).
2. Enable privileged intents: **Message Content Intent** (required), **Server Members Intent** (recommended), **Presence Intent** (optional).
3. Copy your bot token.
4. Generate OAuth2 invite URL with scopes `bot` + `applications.commands`. Permissions: View Channels, Send Messages, Read Message History, Embed Links, Attach Files, Add Reactions.
5. Enable Developer Mode in Discord: User Settings → Advanced → Developer Mode.
6. Allow DMs from server members: right-click server → Privacy Settings → Direct Messages.
7. Set bot token securely:

```bash
openclaw config set channels.discord.token '"YOUR_BOT_TOKEN"' --json
openclaw config set channels.discord.enabled true --json
openclaw gateway
```

8. Approve first DM pairing (DM your bot, it responds with a code).

#### Recommended: Guild workspace setup

Once DMs work, set up your Discord server as a workspace:

1. Add server to guild allowlist.
2. Allow responses without @mention (for private servers).
3. Each channel gets its own isolated session — set up `#coding`, `#home`, `#research`, etc.

#### Runtime model

- Gateway owns the Discord connection.
- DMs share agent main session by default (`session.dmScope=main`).
- Guild channels isolated: `agent:<agentId>:discord:channel:<channelId>`.
- Group DMs ignored by default (`channels.discord.dm.groupEnabled=false`).
- Native slash commands run in isolated sessions (`agent:<agentId>:discord:slash:<userId>`).

#### Forum channels

Forum/media channels only accept thread posts:

```bash
# Send to forum parent to create a thread
openclaw message send --channel discord --target channel:<forumId> \
  --message "Topic title\nBody of the post"

# Create a forum thread explicitly
openclaw message thread create --channel discord --target channel:<forumId> \
  --thread-name "Topic title" --message "Body of the post"
```

#### Interactive components (v2)

Supported blocks: `text`, `section`, `separator`, `actions`, `media-gallery`, `file`.

- Action rows: up to 5 buttons or a single select menu.
- Select types: `string`, `user`, `role`, `mentionable`, `channel`.
- `components.reusable=true` for multi-use buttons/selects.
- `allowedUsers` on buttons to restrict who can click.
- Modal forms with up to 5 fields (`text`, `checkbox`, `radio`, `select`, `role-select`, `user-select`).

Example:

```jsonc
{
  "channel": "discord",
  "action": "send",
  "to": "channel:123456789012345678",
  "message": "Optional fallback text",
  "components": {
    "reusable": true,
    "text": "Choose a path",
    "blocks": [
      {
        "type": "actions",
        "buttons": [
          { "label": "Approve", "style": "success", "allowedUsers": ["123456789012345678"] },
          { "label": "Decline", "style": "danger" }
        ]
      },
      {
        "type": "actions",
        "select": {
          "type": "string",
          "placeholder": "Pick an option",
          "options": [
            { "label": "Option A", "value": "a" },
            { "label": "Option B", "value": "b" }
          ]
        }
      }
    ],
    "modal": {
      "title": "Details",
      "triggerLabel": "Open form",
      "fields": [
        { "type": "text", "label": "Requester" },
        { "type": "select", "label": "Priority", "options": [
          { "label": "Low", "value": "low" },
          { "label": "High", "value": "high" }
        ]}
      ]
    }
  }
}
```

#### Access control and routing

`channels.discord.dmPolicy` controls DM access:

- `pairing` (default)
- `allowlist`
- `open` (requires `allowFrom` to include `"*"`)
- `disabled`

#### Role-based agent routing

Route guild members to different agents by role:

```jsonc
{
  "bindings": [
    {
      "agentId": "opus",
      "match": {
        "channel": "discord",
        "guildId": "123456789012345678",
        "roles": ["111111111111111111"]
      }
    },
    {
      "agentId": "sonnet",
      "match": {
        "channel": "discord",
        "guildId": "123456789012345678"
      }
    }
  ]
}
```

#### Voice channels

OpenClaw can join Discord voice channels for realtime conversations.

- Enable native commands + configure `channels.discord.voice`.
- Bot needs Connect + Speak permissions.
- Control via `/vc join|leave|status`.

```jsonc
{
  "channels": {
    "discord": {
      "voice": {
        "enabled": true,
        "autoJoin": [
          { "guildId": "123456789012345678", "channelId": "234567890123456789" }
        ],
        "tts": {
          "provider": "openai",
          "openai": { "voice": "alloy" }
        }
      }
    }
  }
}
```

#### Action gates (defaults)

| Action group | Default |
|---|---|
| reactions, messages, threads, pins, polls, search, memberInfo, roleInfo, channelInfo, channels, voiceStatus, events, stickers, emojiUploads, stickerUploads, permissions | enabled |
| roles | disabled |
| moderation | disabled |
| presence | disabled |

#### Components v2 UI

- `channels.discord.ui.components.accentColor` sets accent color (hex).
- Per account: `channels.discord.accounts.<id>.ui.components.accentColor`.

#### Configuration reference pointers

High-signal Discord fields:

- startup/auth: `enabled`, `token`, `accounts.*`, `allowBots`
- policy: `groupPolicy`, `dm.*`, `guilds.*`, `guilds.*.channels.*`
- command: `commands.native`, `configWrites`, `slashCommand.*`
- reply/history: `replyToMode`, `historyLimit`, `dmHistoryLimit`
- delivery: `textChunkLimit`, `chunkMode`, `maxLinesPerMessage`
- streaming: `streaming`, `draftChunk`, `blockStreaming`
- media/retry: `mediaMaxMb`, `retry`
- actions: `actions.*`
- presence: `activity`, `status`, `activityType`, `activityUrl`
- UI: `ui.components.accentColor`

#### Safety

- Treat bot tokens as secrets (`DISCORD_BOT_TOKEN` preferred).
- Grant least-privilege Discord permissions.
- If command state is stale, restart gateway and check with `openclaw channels status --probe`.

---

## Overview (from scraper)

OpenClaw is an any-OS gateway for AI agents across WhatsApp, Telegram, Discord, iMessage, and more. Send a message, get an agent response from your pocket. Plugins add Mattermost and more.

Key features: Multi-channel gateway, Plugin channels, Multi-agent routing, Media support, Web Control UI, Mobile nodes.

- Config lives at `~/.openclaw/openclaw.json`
- Dashboard at `http://127.0.0.1:18789/`
- Quick start: `openclaw onboard` (guided wizard)

---

## Auth Monitoring

OpenClaw exposes OAuth expiry health via `openclaw models status`. Use that for automation and alerting.

- Exit code `0`: OK
- Exit code `1`: expired or missing credentials
- Exit code `2`: expiring soon (within 24h)

Optional scripts under `scripts/`:
- `scripts/claude-auth-status.sh`: Claude Code + OpenClaw auth checker (full/json/simple)
- `scripts/auth-monitor.sh`: cron/systemd timer target; sends alerts (ntfy or phone)
- `scripts/mobile-reauth.sh`: guided re-auth flow over SSH
- `scripts/termux-quick-auth.sh`: one-tap widget status + open auth URL
- `scripts/termux-auth-widget.sh`: full guided widget flow
- `scripts/termux-sync-widget.sh`: sync Claude Code creds → OpenClaw

---

## Cron Jobs

Cron is the Gateway's built-in scheduler. It persists jobs, wakes the agent at the right time, and can optionally deliver output back to a chat.

### TL;DR

- Cron runs **inside the Gateway** (not inside the model).
- Jobs persist under `~/.openclaw/cron/` so restarts don't lose schedules.
- Two execution styles: **Main session** (system event on heartbeat) or **Isolated** (dedicated agent turn in `cron:<jobId>`).
- One-shot jobs (`schedule.kind: "at"`) auto-delete after success by default.

### Schedule Kinds

- `at`: one-shot timestamp via `schedule.at` (ISO 8601). If timezone omitted, treated as UTC.
- `every`: fixed interval in milliseconds (`schedule.everyMs`).
- `cron`: 5-field or 6-field (seconds) cron expression with optional IANA timezone.

Recurring top-of-hour schedules get a deterministic per-job stagger window of 0-5 minutes. Use `--stagger <duration>` to set explicitly, `--exact` for `staggerMs = 0`.

### Main vs Isolated Execution

**Main session jobs** (system events): Enqueue a system event and optionally wake heartbeat.
- `wakeMode: "now"` (default): immediate heartbeat run.
- `wakeMode: "next-heartbeat"`: waits for next scheduled heartbeat.

**Isolated jobs**: Run a dedicated agent turn in `cron:<jobId>` session.
- Each run starts a fresh session id (no prior conversation carry-over).
- Default delivery: `announce` (summary to target channel + brief to main session).
- Delivery modes: `announce` | `webhook` | `none`.

### Payload Shapes

- `systemEvent`: main-session only, routed through heartbeat prompt.
- `agentTurn`: isolated-session only, runs a dedicated agent turn.
  - Fields: `message` (required), `model`/`thinking` (optional overrides), `timeoutSeconds`.

### Model and Thinking Overrides

Isolated jobs can override: `model` (provider/model string or alias like `opus`) and `thinking` level (`off`, `minimal`, `low`, `medium`, `high`, `xhigh`).

### Delivery Config

- `delivery.mode`: `announce` | `webhook` | `none`
- `delivery.channel`: `whatsapp` / `telegram` / `discord` / `slack` / `last`
- `delivery.to`: channel-specific target or webhook URL
- `delivery.bestEffort`: avoid failing job if delivery fails

Telegram topics: use `-1001234567890:topic:123` format.

### JSON Schema (tool calls)

`cron.add` params: `schedule.kind`, `schedule.at` (ISO 8601), `schedule.everyMs`, `sessionTarget` (`"main"` or `"isolated"`), `payload.kind`, `agentId`, `description`, `enabled`, `deleteAfterRun`, `delivery`, `wakeMode`.

`cron.update`: uses `jobId` (canonical), `id` accepted for compat. `agentId: null` clears binding.

### Storage & History

- Job store: `~/.openclaw/cron/jobs.json`
- Run history: `~/.openclaw/cron/runs/<jobId>.jsonl` (auto-pruned)
- Session retention: `cron.sessionRetention` (default `24h`)

### CLI

```bash
# One-shot reminder
openclaw cron add --at "2026-03-01T09:00:00" --message "Send report"

# Recurring
openclaw cron add --cron "0 9 * * 1" --tz "America/New_York" --session isolated --message "Weekly review"

# List/run
openclaw cron list
openclaw cron run <jobId> --due
```

### Gateway API

`cron.list`, `cron.status`, `cron.add`, `cron.update`, `cron.remove`, `cron.run` (force or due), `cron.runs`

### Troubleshooting

- **"Nothing runs"**: Check `cron.enabled` and `OPENCLAW_SKIP_CRON`. Check gateway is running.
- **Recurring job keeps delaying**: Exponential retry backoff after consecutive errors (30s, 1m, 5m, 15m, 60m). Resets after next success.
- **Telegram wrong place**: Use `-100…:topic:<id>` format for forum topics.
- **Subagent announce retries**: Gateway retries up to 3 times. Announces older than 5min past `endedAt` are force-expired.

---

## Cron vs Heartbeat

### Quick Decision Guide

| Use Case | Recommended | Why |
|---|---|---|
| Check inbox every 30 min | Heartbeat | Batches with other checks, context-aware |
| Send daily report at 9am sharp | Cron (isolated) | Exact timing needed |
| Monitor calendar for upcoming events | Heartbeat | Natural fit for periodic awareness |
| Run weekly deep analysis | Cron (isolated) | Standalone task, can use different model |
| Remind me in 20 minutes | Cron (main, `--at`) | One-shot with precise timing |
| Background project health check | Heartbeat | Piggybacks on existing cycle |

### Heartbeat

Runs in the **main session** at a regular interval (default: 30 min). Good for: multiple periodic checks, context-aware decisions, conversational continuity, low-overhead monitoring. If nothing needs attention, agent replies `HEARTBEAT_OK` and no message is delivered.

### Cron

Runs at precise times, can use isolated sessions. Good for: exact timing, standalone tasks, different model/thinking, one-shot reminders, noisy/frequent tasks.

### Combining Both

Best setup uses both: **Heartbeat** handles routine monitoring (inbox, calendar, notifications) in one batched turn. **Cron** handles precise schedules (daily reports, weekly reviews) and one-shot reminders.

### Main Session vs Isolated Session

| | Heartbeat | Cron (main) | Cron (isolated) |
|---|---|---|---|
| Session | Main | Main (via system event) | `cron:<jobId>` |
| History | Shared | Shared | Fresh each run |
| Context | Full | Full | None (starts clean) |
| Model | Main session model | Main session model | Can override |
| Output | Delivered if not `HEARTBEAT_OK` | Heartbeat prompt + event | Announce summary (default) |

### Cost

| Mechanism | Cost Profile |
|---|---|
| Heartbeat | One turn every N minutes; scales with HEARTBEAT.md size |
| Cron (main) | Adds event to next heartbeat (no isolated turn) |
| Cron (isolated) | Full agent turn per job; can use cheaper model |

---

## Gmail Pub/Sub

Goal: Gmail watch → Pub/Sub push → `gog gmail watch serve` → OpenClaw webhook.

### Prerequisites

- `gcloud` installed and logged in
- `gog` (gogcli) installed and authorized for the Gmail account
- OpenClaw hooks enabled
- `tailscale` logged in (Tailscale Funnel for public HTTPS endpoint)

### Wizard (recommended)

```bash
openclaw webhooks gmail setup
```

Uses Tailscale Funnel for public push endpoint. Writes `hooks.gmail` config. Enables Gmail hook preset (`hooks.presets: ["gmail"]`).

### Model overrides for Gmail hooks

- `hooks.gmail.model` / `hooks.gmail.thinking` in config
- Per-hook `model`/`thinking` in mapping overrides these defaults
- Gmail hook content is wrapped with external-content safety boundaries by default

### Gateway auto-start

When `hooks.enabled=true` and `hooks.gmail.account` is set, Gateway starts `gog gmail watch serve` on boot and auto-renews. Set `OPENCLAW_SKIP_GMAIL_WATCHER=1` to opt out.

---

## Hooks

Hooks provide an extensible event-driven system for automating actions in response to agent commands and events.

### Two Kinds

- **Hooks** (event-driven): run inside the Gateway when agent events fire (`/new`, `/reset`, `/stop`, lifecycle events)
- **Webhooks**: external HTTP webhooks that let other systems trigger work in OpenClaw

### Hook Discovery (precedence order)

1. **Workspace hooks**: `<workspace>/hooks/` (per-agent, highest precedence)
2. **Managed hooks**: `~/.openclaw/hooks/` (user-installed, shared)
3. **Bundled hooks**: `<openclaw>/dist/hooks/bundled/` (shipped with OpenClaw)

### Bundled Hooks

- **session-memory**: Saves session context to `<workspace>/memory/` when `/new` is issued. Extracts last 15 lines, uses LLM for descriptive filename slug.
- **bootstrap-extra-files**: Injects additional workspace bootstrap files from configured glob/path patterns during `agent:bootstrap`.
- **command-logger**: Logs all command events to `~/.openclaw/logs/commands.log` in JSONL format.
- **boot-md**: Runs `BOOT.md` when gateway starts (requires internal hooks enabled).

### Event Types

**Command events**: `command`, `command:new`, `command:reset`, `command:stop`
**Agent events**: `agent:bootstrap` (before workspace bootstrap files injected)
**Gateway events**: `gateway:startup` (after channels start and hooks loaded)
**Message events**: `message`, `message:received`, `message:sent`
**Tool result hooks**: `tool_result_persist` (transform tool results before persisting)

### Hook Structure

Each hook is a directory containing `HOOK.md` (YAML frontmatter + docs) and `handler.ts`.

HOOK.md metadata fields: `emoji`, `events[]`, `export`, `homepage`, `requires` (`bins`, `anyBins`, `env`, `config`, `os`), `always`, `install`.

### Hook Packs (npm)

Install with `openclaw hooks install <package>`. Dependencies installed with `--ignore-scripts`. Entries must stay inside package directory.

### CLI

```bash
openclaw hooks list
openclaw hooks info <id>
openclaw hooks check <id>
openclaw hooks enable <id>
openclaw hooks disable <id>
```

---

## Polls

CLI examples for sending polls across channels:

```bash
# WhatsApp
openclaw message poll --target +15555550123 \
  --poll-question "Lunch today?" --poll-option "Yes" --poll-option "No" --poll-option "Maybe"

# Discord
openclaw message poll --channel discord --target channel:123456789 \
  --poll-question "Snack?" --poll-option "Pizza" --poll-option "Sushi"

# MS Teams
openclaw message poll --channel msteams --target conversation:19:abc@thread.tacv2 \
  --poll-question "Lunch?" --poll-option "Pizza" --poll-option "Sushi"
```

---

## Docs Site Navigation Map

Full table of contents from docs.openclaw.ai for tracking coverage:

- **Get started**: Install, Channels, Agents, Tools, Models, Platforms, Gateway & Ops, Reference, Help
- **Overview**
- **Tools**
  - Built-in tools
  - Lobster ✅
  - LLM Task
  - Exec Tool
  - Web Tools
  - apply_patch Tool
  - Elevated Mode
  - Thinking Levels
  - Reactions
- **Browser**
  - Browser (OpenClaw-managed)
  - Browser Login
  - Chrome Extension
  - Browser Troubleshooting
- **Agent coordination**
  - Agent Send
  - Sub-Agents
  - Multi-Agent Sandbox & Tools
- **Skills**
  - Slash Commands
  - Skills
  - Skills Config
  - ClawHub
  - Plugins
- **Extensions**
  - Community plugins
  - Voice Call Plugin
  - Zalo Personal Plugin
- **Automation**
  - Hooks ✅
  - Cron Jobs ✅
  - Cron vs Heartbeat ✅
  - Automation Troubleshooting
  - Webhooks
  - Gmail PubSub ✅
  - Polls ✅
  - Auth Monitoring ✅
- **Media and devices**
  - Nodes
  - Node Troubleshooting
  - Image and Media Support
  - Audio and Voice Notes
  - Camera Capture
  - Talk Mode
  - Voice Wake
  - Location Command

Captured sections: Session Management ✅, Session Pruning ✅, Session Tools ✅, Memory ✅, Compaction ✅, Multi-Agent Setup ✅, Inter-Agent Communication ✅, Chat Channels ✅, Overview ✅, Lobster ✅, Auth Monitoring ✅, Cron Jobs ✅, Cron vs Heartbeat ✅, Gmail PubSub ✅, Hooks ✅, Polls ✅

---

## Lobster

Typed workflow runtime for OpenClaw — composable pipelines with approval gates.

Lobster is a workflow shell that lets OpenClaw run multi-step tool sequences as a single, deterministic operation with explicit approval checkpoints.

### Why

Today, complex workflows require many back-and-forth tool calls. Each call costs tokens, and the LLM has to orchestrate every step. Lobster moves that orchestration into a typed runtime:

- **One call instead of many**: OpenClaw runs one Lobster tool call and gets a structured result.
- **Approvals built in**: Side effects (send email, post comment) halt the workflow until explicitly approved.
- **Resumable**: Halted workflows return a token; approve and resume without re-running everything.

### Why a DSL instead of plain programs?

Lobster is intentionally small. The goal is not "a new language," it's a predictable, AI-friendly pipeline spec with first-class approvals and resume tokens.

- **Approve/resume is built in**: A normal program can prompt a human, but it can't pause and resume with a durable token without you inventing that runtime yourself.
- **Determinism + auditability**: Pipelines are data, so they're easy to log, diff, replay, and review.
- **Constrained surface for AI**: A tiny grammar + JSON piping reduces "creative" code paths and makes validation realistic.
- **Safety policy baked in**: Timeouts, output caps, sandbox checks, and allowlists are enforced by the runtime, not each script.
- **Still programmable**: Each step can call any CLI or script. If you want JS/TS, generate `.lobster` files from code.

### How it works

OpenClaw launches the local `lobster` CLI in tool mode and parses a JSON envelope from stdout. If the pipeline pauses for approval, the tool returns a `resumeToken` so you can continue later.

**Pattern: small CLI + JSON pipes + approvals**

Build tiny commands that speak JSON, then chain them into a single Lobster call:

```
inbox list --json
inbox categorize --json
inbox apply --json
```

```json
{
  "action": "run",
  "pipeline": "exec --json --shell 'inbox list --json' | exec --stdin json --shell 'inbox categorize --json' | exec --stdin json --shell 'inbox apply --json' | approve --preview-from-stdin --limit 5 --prompt 'Apply changes?'",
  "timeoutMs": 30000
}
```

If the pipeline requests approval, resume with the token:

```json
{
  "action": "resume",
  "token": "<resumeToken>",
  "approve": true
}
```

AI triggers the workflow; Lobster executes the steps. Approval gates keep side effects explicit and auditable.

Example — map input items into tool calls:

```
gog.gmail.search --query 'newer_than:1d' \
  | openclaw.invoke --tool message --action send --each --item-key message --args-json '{"provider":"telegram","to":"..."}'
```

### JSON-only LLM steps (llm-task)

For workflows that need a structured LLM step, enable the optional `llm-task` plugin tool and call it from Lobster. This keeps the workflow deterministic while still letting you classify/summarize/draft with a model.

Enable the tool:

```json
{
  "plugins": {
    "entries": {
      "llm-task": { "enabled": true }
    }
  },
  "agents": {
    "list": [
      {
        "id": "main",
        "tools": { "allow": ["llm-task"] }
      }
    ]
  }
}
```

Use it in a pipeline:

```json
openclaw.invoke --tool llm-task --action json --args-json '{
  "prompt": "Given the input email, return intent and draft.",
  "input": { "subject": "Hello", "body": "Can you help?" },
  "schema": {
    "type": "object",
    "properties": {
      "intent": { "type": "string" },
      "draft": { "type": "string" }
    },
    "required": ["intent", "draft"],
    "additionalProperties": false
  }
}'
```

See LLM Task for details and configuration options.

### Workflow files (.lobster)

Lobster can run YAML/JSON workflow files with `name`, `args`, `steps`, `env`, `condition`, and `approval` fields. In OpenClaw tool calls, set `pipeline` to the file path.

```yaml
name: inbox-triage
args:
  tag:
    default: "family"
steps:
  - id: collect
    command: inbox list --json
  - id: categorize
    command: inbox categorize --json
    stdin: $collect.stdout
  - id: approve
    command: inbox apply --approve
    stdin: $categorize.stdout
    approval: required
  - id: execute
    command: inbox apply --execute
    stdin: $categorize.stdout
    condition: $approve.approved
```

Notes:

- `stdin: $step.stdout` and `stdin: $step.json` pass a prior step's output.
- `condition` (or `when`) can gate steps on `$step.approved`.

### Install Lobster

Install the Lobster CLI on the same host that runs the OpenClaw Gateway (see the Lobster repo), and ensure `lobster` is on `PATH`.

### Enable the tool

Lobster is an optional plugin tool (not enabled by default).

Recommended (additive, safe):

```json
{
  "tools": {
    "alsoAllow": ["lobster"]
  }
}
```

Or per-agent:

```json
{
  "agents": {
    "list": [
      {
        "id": "main",
        "tools": {
          "alsoAllow": ["lobster"]
        }
      }
    ]
  }
}
```

Avoid using `tools.allow: ["lobster"]` unless you intend to run in restrictive allowlist mode. Note: allowlists are opt-in for optional plugins. If your allowlist only names plugin tools (like `lobster`), OpenClaw keeps core tools enabled. To restrict core tools, include the core tools or groups you want in the allowlist too.

### Tool parameters

#### `run`

Run a pipeline in tool mode:

```json
{
  "action": "run",
  "pipeline": "gog.gmail.search --query 'newer_than:1d' | email.triage",
  "cwd": "workspace",
  "timeoutMs": 30000,
  "maxStdoutBytes": 512000
}
```

Run a workflow file with args:

```json
{
  "action": "run",
  "pipeline": "/path/to/inbox-triage.lobster",
  "argsJson": "{\"tag\":\"family\"}"
}
```

#### `resume`

Continue a halted workflow after approval:

```json
{
  "action": "resume",
  "token": "<resumeToken>",
  "approve": true
}
```

#### Optional inputs

- `cwd`: Relative working directory for the pipeline (must stay within the current process working directory).
- `timeoutMs`: Kill the subprocess if it exceeds this duration (default: 20000).
- `maxStdoutBytes`: Kill the subprocess if stdout exceeds this size (default: 512000).
- `argsJson`: JSON string passed to `lobster run --args-json` (workflow files only).

### Output envelope

Lobster returns a JSON envelope with one of three statuses:

- `ok` → finished successfully
- `needs_approval` → paused; `requiresApproval.resumeToken` is required to resume
- `cancelled` → explicitly denied or cancelled

The tool surfaces the envelope in both `content` (pretty JSON) and `details` (raw object).

### Approvals

If `requiresApproval` is present, inspect the prompt and decide:

- `approve: true` → resume and continue side effects
- `approve: false` → cancel and finalize the workflow

Use `approve --preview-from-stdin --limit N` to attach a JSON preview to approval requests without custom jq/heredoc glue. Resume tokens are now compact: Lobster stores workflow resume state under its state dir and hands back a small token key.

### OpenProse

OpenProse pairs well with Lobster: use `/prose` to orchestrate multi-agent prep, then run a Lobster pipeline for deterministic approvals. If a Prose program needs Lobster, allow the `lobster` tool for sub-agents via `tools.subagents.tools`. See OpenProse.

### Safety

- Local subprocess only — no network calls from the plugin itself.
- No secrets — Lobster doesn't manage OAuth; it calls OpenClaw tools that do.
- Sandbox-aware — disabled when the tool context is sandboxed.
- Hardened — fixed executable name (`lobster`) on `PATH`; timeouts and output caps enforced.

### Troubleshooting

- `lobster subprocess timed out` → increase `timeoutMs`, or split a long pipeline.
- `lobster output exceeded maxStdoutBytes` → raise `maxStdoutBytes` or reduce output size.
- `lobster returned invalid JSON` → ensure the pipeline runs in tool mode and prints only JSON.
- `lobster failed (code …)` → run the same pipeline in a terminal to inspect stderr.
