# OpenClaw Documentation Reference

> Auto-scraped from https://docs.openclaw.ai
> Generated: 2026-02-24T00:10:02

---


## home

# OpenClaw 🦞


“EXFOLIATE! EXFOLIATE!”— A space lobster, probably

**Any OS gateway for AI agents across WhatsApp, Telegram, Discord, iMessage, and more.**

Send a message, get an agent response from your pocket. Plugins add Mattermost and more.


## Get Started

Install OpenClaw and bring up the Gateway in minutes.


## Run the Wizard

Guided setup with

`openclaw onboard`

and pairing flows.

## Open the Control UI

Launch the browser dashboard for chat, config, and sessions.

## What is OpenClaw?

OpenClaw is a**self-hosted gateway**that connects your favorite chat apps — WhatsApp, Telegram, Discord, iMessage, and more — to AI coding agents like Pi. You run a single Gateway process on your own machine (or a server), and it becomes the bridge between your messaging apps and an always-available AI assistant.

**Who is it for?**Developers and power users who want a personal AI assistant they can message from anywhere — without giving up control of their data or relying on a hosted service.

**What makes it different?**

**Self-hosted**: runs on your hardware, your rules**Multi-channel**: one Gateway serves WhatsApp, Telegram, Discord, and more simultaneously**Agent-native**: built for coding agents with tool use, sessions, memory, and multi-agent routing**Open source**: MIT licensed, community-driven

**What do you need?**Node 22+, an API key (Anthropic recommended), and 5 minutes.

## How it works

The Gateway is the single source of truth for sessions, routing, and channel connections.## Key capabilities

## Multi-channel gateway

WhatsApp, Telegram, Discord, and iMessage with a single Gateway process.

## Plugin channels

Add Mattermost and more with extension packages.

## Multi-agent routing

Isolated sessions per agent, workspace, or sender.

## Media support

Send and receive images, audio, and documents.

## Web Control UI

Browser dashboard for chat, config, sessions, and nodes.

## Mobile nodes

Pair iOS and Android nodes with Canvas support.

## Quick start

Need the full install and dev setup? See[Quick start](/start/quickstart).

## Dashboard

Open the browser Control UI after the Gateway starts.- Local default:
[http://127.0.0.1:18789/](http://127.0.0.1:18789/) - Remote access:
[Web surfaces](/web)and[Tailscale](/gateway/tailscale)


## Configuration (optional)

Config lives at`~/.openclaw/openclaw.json`

.
- If you
**do nothing**, OpenClaw uses the bundled Pi binary in RPC mode with per-sender sessions. - If you want to lock it down, start with
`channels.whatsapp.allowFrom`

and (for groups) mention rules.

## Start here


## Docs hubs

All docs and guides, organized by use case.


## Configuration

Core Gateway settings, tokens, and provider config.


## Remote access

SSH and tailnet access patterns.


## Channels

Channel-specific setup for WhatsApp, Telegram, Discord, and more.


## Nodes

iOS and Android nodes with pairing and Canvas.


## Help

Common fixes and troubleshooting entry point.

---


## automation > auth-monitoring

# Auth monitoring

OpenClaw exposes OAuth expiry health via`openclaw models status`

. Use that for
automation and alerting; scripts are optional extras for phone workflows.
## Preferred: CLI check (portable)

`0`

: OK`1`

: expired or missing credentials`2`

: expiring soon (within 24h)

## Optional scripts (ops / phone workflows)

These live under`scripts/`

and are **optional**. They assume SSH access to the gateway host and are tuned for systemd + Termux.

`scripts/claude-auth-status.sh`

now uses`openclaw models status --json`

as the source of truth (falling back to direct file reads if the CLI is unavailable), so keep`openclaw`

on`PATH`

for timers.`scripts/auth-monitor.sh`

: cron/systemd timer target; sends alerts (ntfy or phone).`scripts/systemd/openclaw-auth-monitor.{service,timer}`

: systemd user timer.`scripts/claude-auth-status.sh`

: Claude Code + OpenClaw auth checker (full/json/simple).`scripts/mobile-reauth.sh`

: guided re‑auth flow over SSH.`scripts/termux-quick-auth.sh`

: one‑tap widget status + open auth URL.`scripts/termux-auth-widget.sh`

: full guided widget flow.`scripts/termux-sync-widget.sh`

: sync Claude Code creds → OpenClaw.

---


## automation > cron-jobs

# Cron jobs (Gateway scheduler)

Cron is the Gateway’s built-in scheduler. It persists jobs, wakes the agent at the right time, and can optionally deliver output back to a chat. If you wantCron vs Heartbeat?See[Cron vs Heartbeat]for guidance on when to use each.

*“run this every morning”*or

*“poke the agent in 20 minutes”*, cron is the mechanism. Troubleshooting:

[/automation/troubleshooting](/automation/troubleshooting)

## TL;DR

- Cron runs
**inside the Gateway**(not inside the model). - Jobs persist under
`~/.openclaw/cron/`

so restarts don’t lose schedules. - Two execution styles:
**Main session**: enqueue a system event, then run on the next heartbeat.**Isolated**: run a dedicated agent turn in`cron:<jobId>`

, with delivery (announce by default or none).

- Wakeups are first-class: a job can request “wake now” vs “next heartbeat”.
- Webhook posting is per job via
`delivery.mode = "webhook"`

+`delivery.to = "<url>"`

. - Legacy fallback remains for stored jobs with
`notify: true`

when`cron.webhook`

is set, migrate those jobs to webhook delivery mode.

## Quick start (actionable)

Create a one-shot reminder, verify it exists, and run it immediately:## Tool-call equivalents (Gateway cron tool)

For the canonical JSON shapes and examples, see[JSON schema for tool calls](/automation/cron-jobs#json-schema-for-tool-calls).

## Where cron jobs are stored

Cron jobs are persisted on the Gateway host at`~/.openclaw/cron/jobs.json`

by default.
The Gateway loads the file into memory and writes it back on changes, so manual edits
are only safe when the Gateway is stopped. Prefer `openclaw cron add/edit`

or the cron
tool call API for changes.
## Beginner-friendly overview

Think of a cron job as:**when**to run +

**what**to do.

-
**Choose a schedule**- One-shot reminder →
`schedule.kind = "at"`

(CLI:`--at`

) - Repeating job →
`schedule.kind = "every"`

or`schedule.kind = "cron"`

- If your ISO timestamp omits a timezone, it is treated as
**UTC**.

- One-shot reminder →
-
**Choose where it runs**`sessionTarget: "main"`

→ run during the next heartbeat with main context.`sessionTarget: "isolated"`

→ run a dedicated agent turn in`cron:<jobId>`

.

-
**Choose the payload**- Main session →
`payload.kind = "systemEvent"`

- Isolated session →
`payload.kind = "agentTurn"`


- Main session →

`schedule.kind = "at"`

) delete after success by default. Set
`deleteAfterRun: false`

to keep them (they will disable after success).
## Concepts

### Jobs

A cron job is a stored record with:- a
**schedule**(when it should run), - a
**payload**(what it should do), - optional
**delivery mode**(`announce`

,`webhook`

, or`none`

). - optional
**agent binding**(`agentId`

): run the job under a specific agent; if missing or unknown, the gateway falls back to the default agent.

`jobId`

(used by CLI/Gateway APIs).
In agent tool calls, `jobId`

is canonical; legacy `id`

is accepted for compatibility.
One-shot jobs auto-delete after success by default; set `deleteAfterRun: false`

to keep them.
### Schedules

Cron supports three schedule kinds:`at`

: one-shot timestamp via`schedule.at`

(ISO 8601).`every`

: fixed interval (ms).`cron`

: 5-field cron expression (or 6-field with seconds) with optional IANA timezone.

`croner`

. If a timezone is omitted, the Gateway host’s
local timezone is used.
To reduce top-of-hour load spikes across many gateways, OpenClaw applies a
deterministic per-job stagger window of up to 5 minutes for recurring
top-of-hour expressions (for example `0 * * * *`

, `0 */2 * * *`

). Fixed-hour
expressions such as `0 7 * * *`

remain exact.
For any cron schedule, you can set an explicit stagger window with `schedule.staggerMs`

(`0`

keeps exact timing). CLI shortcuts:
`--stagger 30s`

(or`1m`

,`5m`

) to set an explicit stagger window.`--exact`

to force`staggerMs = 0`

.

### Main vs isolated execution

#### Main session jobs (system events)

Main jobs enqueue a system event and optionally wake the heartbeat runner. They must use`payload.kind = "systemEvent"`

.
`wakeMode: "now"`

(default): event triggers an immediate heartbeat run.`wakeMode: "next-heartbeat"`

: event waits for the next scheduled heartbeat.

[Heartbeat](/gateway/heartbeat).

#### Isolated jobs (dedicated cron sessions)

Isolated jobs run a dedicated agent turn in session`cron:<jobId>`

.
Key behaviors:
- Prompt is prefixed with
`[cron:<jobId> <job name>]`

for traceability. - Each run starts a
**fresh session id**(no prior conversation carry-over). - Default behavior: if
`delivery`

is omitted, isolated jobs announce a summary (`delivery.mode = "announce"`

). `delivery.mode`

chooses what happens:`announce`

: deliver a summary to the target channel and post a brief summary to the main session.`webhook`

: POST the finished event payload to`delivery.to`

when the finished event includes a summary.`none`

: internal only (no delivery, no main-session summary).

`wakeMode`

controls when the main-session summary posts:`now`

: immediate heartbeat.`next-heartbeat`

: waits for the next scheduled heartbeat.


### Payload shapes (what runs)

Two payload kinds are supported:`systemEvent`

: main-session only, routed through the heartbeat prompt.`agentTurn`

: isolated-session only, runs a dedicated agent turn.

`agentTurn`

fields:
`message`

: required text prompt.`model`

/`thinking`

: optional overrides (see below).`timeoutSeconds`

: optional timeout override.

`delivery.mode`

:`none`

|`announce`

|`webhook`

.`delivery.channel`

:`last`

or a specific channel.`delivery.to`

: channel-specific target (announce) or webhook URL (webhook mode).`delivery.bestEffort`

: avoid failing the job if announce delivery fails.

`delivery.channel`

/`delivery.to`

to target the chat instead. When `delivery.mode = "none"`

, no summary is posted to the main session.
If `delivery`

is omitted for isolated jobs, OpenClaw defaults to `announce`

.
#### Announce delivery flow

When`delivery.mode = "announce"`

, cron delivers directly via the outbound channel adapters.
The main agent is not spun up to craft or forward the message.
Behavior details:
- Content: delivery uses the isolated run’s outbound payloads (text/media) with normal chunking and channel formatting.
- Heartbeat-only responses (
`HEARTBEAT_OK`

with no real content) are not delivered. - If the isolated run already sent a message to the same target via the message tool, delivery is skipped to avoid duplicates.
- Missing or invalid delivery targets fail the job unless
`delivery.bestEffort = true`

. - A short summary is posted to the main session only when
`delivery.mode = "announce"`

. - The main-session summary respects
`wakeMode`

:`now`

triggers an immediate heartbeat and`next-heartbeat`

waits for the next scheduled heartbeat.

#### Webhook delivery flow

When`delivery.mode = "webhook"`

, cron posts the finished event payload to `delivery.to`

when the finished event includes a summary.
Behavior details:
- The endpoint must be a valid HTTP(S) URL.
- No channel delivery is attempted in webhook mode.
- No main-session summary is posted in webhook mode.
- If
`cron.webhookToken`

is set, auth header is`Authorization: Bearer <cron.webhookToken>`

. - Deprecated fallback: stored legacy jobs with
`notify: true`

still post to`cron.webhook`

(if configured), with a warning so you can migrate to`delivery.mode = "webhook"`

.

### Model and thinking overrides

Isolated jobs (`agentTurn`

) can override the model and thinking level:
`model`

: Provider/model string (e.g.,`anthropic/claude-sonnet-4-20250514`

) or alias (e.g.,`opus`

)`thinking`

: Thinking level (`off`

,`minimal`

,`low`

,`medium`

,`high`

,`xhigh`

; GPT-5.2 + Codex models only)

`model`

on main-session jobs too, but it changes the shared main
session model. We recommend model overrides only for isolated jobs to avoid
unexpected context shifts.
Resolution priority:
- Job payload override (highest)
- Hook-specific defaults (e.g.,
`hooks.gmail.model`

) - Agent config default

### Delivery (channel + target)

Isolated jobs can deliver output to a channel via the top-level`delivery`

config:
`delivery.mode`

:`announce`

(channel delivery),`webhook`

(HTTP POST), or`none`

.`delivery.channel`

:`whatsapp`

/`telegram`

/`discord`

/`slack`

/`mattermost`

(plugin) /`signal`

/`imessage`

/`last`

.`delivery.to`

: channel-specific recipient target.

`announce`

delivery is only valid for isolated jobs (`sessionTarget: "isolated"`

).
`webhook`

delivery is valid for both main and isolated jobs.
If `delivery.channel`

or `delivery.to`

is omitted, cron can fall back to the main session’s
“last route” (the last place the agent replied).
Target format reminders:
- Slack/Discord/Mattermost (plugin) targets should use explicit prefixes (e.g.
`channel:<id>`

,`user:<id>`

) to avoid ambiguity. - Telegram topics should use the
`:topic:`

form (see below).

#### Telegram delivery targets (topics / forum threads)

Telegram supports forum topics via`message_thread_id`

. For cron delivery, you can encode
the topic/thread into the `to`

field:
`-1001234567890`

(chat id only)`-1001234567890:topic:123`

(preferred: explicit topic marker)`-1001234567890:123`

(shorthand: numeric suffix)

`telegram:...`

/ `telegram:group:...`

are also accepted:
`telegram:group:-1001234567890:topic:123`


## JSON schema for tool calls

Use these shapes when calling Gateway`cron.*`

tools directly (agent tool calls or RPC).
CLI flags accept human durations like `20m`

, but tool calls should use an ISO 8601 string
for `schedule.at`

and milliseconds for `schedule.everyMs`

.
### cron.add params

One-shot, main session job (system event):`schedule.kind`

:`at`

(`at`

),`every`

(`everyMs`

), or`cron`

(`expr`

, optional`tz`

).`schedule.at`

accepts ISO 8601 (timezone optional; treated as UTC when omitted).`everyMs`

is milliseconds.`sessionTarget`

must be`"main"`

or`"isolated"`

and must match`payload.kind`

.- Optional fields:
`agentId`

,`description`

,`enabled`

,`deleteAfterRun`

(defaults to true for`at`

),`delivery`

. `wakeMode`

defaults to`"now"`

when omitted.

### cron.update params

`jobId`

is canonical;`id`

is accepted for compatibility.- Use
`agentId: null`

in the patch to clear an agent binding.

### cron.run and cron.remove params

## Storage & history

- Job store:
`~/.openclaw/cron/jobs.json`

(Gateway-managed JSON). - Run history:
`~/.openclaw/cron/runs/<jobId>.jsonl`

(JSONL, auto-pruned by size and line count). - Isolated cron run sessions in
`sessions.json`

are pruned by`cron.sessionRetention`

(default`24h`

; set`false`

to disable). - Override store path:
`cron.store`

in config.

## Configuration

`cron.runLog.maxBytes`

: max run-log file size before pruning.`cron.runLog.keepLines`

: when pruning, keep only the newest N lines.- Both apply to
`cron/runs/<jobId>.jsonl`

files.

- Preferred: set
`delivery.mode: "webhook"`

with`delivery.to: "https://..."`

per job. - Webhook URLs must be valid
`http://`

or`https://`

URLs. - When posted, payload is the cron finished event JSON.
- If
`cron.webhookToken`

is set, auth header is`Authorization: Bearer <cron.webhookToken>`

. - If
`cron.webhookToken`

is not set, no`Authorization`

header is sent. - Deprecated fallback: stored legacy jobs with
`notify: true`

still use`cron.webhook`

when present.

`cron.enabled: false`

(config)`OPENCLAW_SKIP_CRON=1`

(env)

## Maintenance

Cron has two built-in maintenance paths: isolated run-session retention and run-log pruning.### Defaults

`cron.sessionRetention`

:`24h`

(set`false`

to disable run-session pruning)`cron.runLog.maxBytes`

:`2_000_000`

bytes`cron.runLog.keepLines`

:`2000`


### How it works

- Isolated runs create session entries (
`...:cron:<jobId>:run:<uuid>`

) and transcript files. - The reaper removes expired run-session entries older than
`cron.sessionRetention`

. - For removed run sessions no longer referenced by the session store, OpenClaw archives transcript files and purges old deleted archives on the same retention window.
- After each run append,
`cron/runs/<jobId>.jsonl`

is size-checked:- if file size exceeds
`runLog.maxBytes`

, it is trimmed to the newest`runLog.keepLines`

lines.

- if file size exceeds

### Performance caveat for high volume schedulers

High-frequency cron setups can generate large run-session and run-log footprints. Maintenance is built in, but loose limits can still create avoidable IO and cleanup work. What to watch:- long
`cron.sessionRetention`

windows with many isolated runs - high
`cron.runLog.keepLines`

combined with large`runLog.maxBytes`

- many noisy recurring jobs writing to the same
`cron/runs/<jobId>.jsonl`


- keep
`cron.sessionRetention`

as short as your debugging/audit needs allow - keep run logs bounded with moderate
`runLog.maxBytes`

and`runLog.keepLines`

- move noisy background jobs to isolated mode with delivery rules that avoid unnecessary chatter
- review growth periodically with
`openclaw cron runs`

and adjust retention before logs become large

### Customize examples

Keep run sessions for a week and allow bigger run logs:## CLI quickstart

One-shot reminder (UTC ISO, auto-delete after success):`--due`

to only run when due):
## Gateway API surface

`cron.list`

,`cron.status`

,`cron.add`

,`cron.update`

,`cron.remove`

`cron.run`

(force or due),`cron.runs`

For immediate system events without a job, use.`openclaw system event`


## Troubleshooting

### “Nothing runs”

- Check cron is enabled:
`cron.enabled`

and`OPENCLAW_SKIP_CRON`

. - Check the Gateway is running continuously (cron runs inside the Gateway process).
- For
`cron`

schedules: confirm timezone (`--tz`

) vs the host timezone.

### A recurring job keeps delaying after failures

- OpenClaw applies exponential retry backoff for recurring jobs after consecutive errors: 30s, 1m, 5m, 15m, then 60m between retries.
- Backoff resets automatically after the next successful run.
- One-shot (
`at`

) jobs disable after a terminal run (`ok`

,`error`

, or`skipped`

) and do not retry.

### Telegram delivers to the wrong place

- For forum topics, use
`-100…:topic:<id>`

so it’s explicit and unambiguous. - If you see
`telegram:...`

prefixes in logs or stored “last route” targets, that’s normal; cron delivery accepts them and still parses topic IDs correctly.

### Subagent announce delivery retries

- When a subagent run completes, the gateway announces the result to the requester session.
- If the announce flow returns
`false`

(e.g. requester session is busy), the gateway retries up to 3 times with tracking via`announceRetryCount`

. - Announces older than 5 minutes past
`endedAt`

are force-expired to prevent stale entries from looping indefinitely. - If you see repeated announce deliveries in logs, check the subagent registry for entries with high
`announceRetryCount`

values.

---


## automation > cron-vs-heartbeat

# Cron vs Heartbeat: When to Use Each

Both heartbeats and cron jobs let you run tasks on a schedule. This guide helps you choose the right mechanism for your use case.## Quick Decision Guide

| Use Case | Recommended | Why |
|---|---|---|
| Check inbox every 30 min | Heartbeat | Batches with other checks, context-aware |
| Send daily report at 9am sharp | Cron (isolated) | Exact timing needed |
| Monitor calendar for upcoming events | Heartbeat | Natural fit for periodic awareness |
| Run weekly deep analysis | Cron (isolated) | Standalone task, can use different model |
| Remind me in 20 minutes | Cron (main, `--at` ) | One-shot with precise timing |
| Background project health check | Heartbeat | Piggybacks on existing cycle |

## Heartbeat: Periodic Awareness

Heartbeats run in the**main session**at a regular interval (default: 30 min). They’re designed for the agent to check on things and surface anything important.

### When to use heartbeat

**Multiple periodic checks**: Instead of 5 separate cron jobs checking inbox, calendar, weather, notifications, and project status, a single heartbeat can batch all of these.**Context-aware decisions**: The agent has full main-session context, so it can make smart decisions about what’s urgent vs. what can wait.**Conversational continuity**: Heartbeat runs share the same session, so the agent remembers recent conversations and can follow up naturally.**Low-overhead monitoring**: One heartbeat replaces many small polling tasks.

### Heartbeat advantages

**Batches multiple checks**: One agent turn can review inbox, calendar, and notifications together.**Reduces API calls**: A single heartbeat is cheaper than 5 isolated cron jobs.**Context-aware**: The agent knows what you’ve been working on and can prioritize accordingly.**Smart suppression**: If nothing needs attention, the agent replies`HEARTBEAT_OK`

and no message is delivered.**Natural timing**: Drifts slightly based on queue load, which is fine for most monitoring.

### Heartbeat example: HEARTBEAT.md checklist

### Configuring heartbeat

[Heartbeat](/gateway/heartbeat)for full configuration.

## Cron: Precise Scheduling

Cron jobs run at precise times and can run in isolated sessions without affecting main context. Recurring top-of-hour schedules are automatically spread by a deterministic per-job offset in a 0-5 minute window.### When to use cron

**Exact timing required**: “Send this at 9:00 AM every Monday” (not “sometime around 9”).**Standalone tasks**: Tasks that don’t need conversational context.**Different model/thinking**: Heavy analysis that warrants a more powerful model.**One-shot reminders**: “Remind me in 20 minutes” with`--at`

.**Noisy/frequent tasks**: Tasks that would clutter main session history.**External triggers**: Tasks that should run independently of whether the agent is otherwise active.

### Cron advantages

**Precise timing**: 5-field or 6-field (seconds) cron expressions with timezone support.**Built-in load spreading**: recurring top-of-hour schedules are staggered by up to 5 minutes by default.**Per-job control**: override stagger with`--stagger <duration>`

or force exact timing with`--exact`

.**Session isolation**: Runs in`cron:<jobId>`

without polluting main history.**Model overrides**: Use a cheaper or more powerful model per job.**Delivery control**: Isolated jobs default to`announce`

(summary); choose`none`

as needed.**Immediate delivery**: Announce mode posts directly without waiting for heartbeat.**No agent context needed**: Runs even if main session is idle or compacted.**One-shot support**:`--at`

for precise future timestamps.

### Cron example: Daily morning briefing

### Cron example: One-shot reminder

[Cron jobs](/automation/cron-jobs)for full CLI reference.

## Decision Flowchart

## Combining Both

The most efficient setup uses**both**:

**Heartbeat**handles routine monitoring (inbox, calendar, notifications) in one batched turn every 30 minutes.**Cron**handles precise schedules (daily reports, weekly reviews) and one-shot reminders.

### Example: Efficient automation setup

**HEARTBEAT.md**(checked every 30 min):

**Cron jobs**(precise timing):

## Lobster: Deterministic workflows with approvals

Lobster is the workflow runtime for**multi-step tool pipelines**that need deterministic execution and explicit approvals. Use it when the task is more than a single agent turn, and you want a resumable workflow with human checkpoints.

### When Lobster fits

**Multi-step automation**: You need a fixed pipeline of tool calls, not a one-off prompt.**Approval gates**: Side effects should pause until you approve, then resume.**Resumable runs**: Continue a paused workflow without re-running earlier steps.

### How it pairs with heartbeat and cron

**Heartbeat/cron**decide*when*a run happens.**Lobster**defines*what steps*happen once the run starts.

### Operational notes (from the code)

- Lobster runs as a
**local subprocess**(`lobster`

CLI) in tool mode and returns a**JSON envelope**. - If the tool returns
`needs_approval`

, you resume with a`resumeToken`

and`approve`

flag. - The tool is an
**optional plugin**; enable it additively via`tools.alsoAllow: ["lobster"]`

(recommended). - Lobster expects the
`lobster`

CLI to be available on`PATH`

.

[Lobster](/tools/lobster)for full usage and examples.

## Main Session vs Isolated Session

Both heartbeat and cron can interact with the main session, but differently:| Heartbeat | Cron (main) | Cron (isolated) | |
|---|---|---|---|
| Session | Main | Main (via system event) | `cron:<jobId>` |
| History | Shared | Shared | Fresh each run |
| Context | Full | Full | None (starts clean) |
| Model | Main session model | Main session model | Can override |
| Output | Delivered if not `HEARTBEAT_OK` | Heartbeat prompt + event | Announce summary (default) |

### When to use main session cron

Use`--session main`

with `--system-event`

when you want:
- The reminder/event to appear in main session context
- The agent to handle it during the next heartbeat with full context
- No separate isolated run

### When to use isolated cron

Use`--session isolated`

when you want:
- A clean slate without prior context
- Different model or thinking settings
- Announce summaries directly to a channel
- History that doesn’t clutter main session

## Cost Considerations

| Mechanism | Cost Profile |
|---|---|
| Heartbeat | One turn every N minutes; scales with HEARTBEAT.md size |
| Cron (main) | Adds event to next heartbeat (no isolated turn) |
| Cron (isolated) | Full agent turn per job; can use cheaper model |

**Tips**:

- Keep
`HEARTBEAT.md`

small to minimize token overhead. - Batch similar checks into heartbeat instead of multiple cron jobs.
- Use
`target: "none"`

on heartbeat if you only want internal processing. - Use isolated cron with a cheaper model for routine tasks.

---


## automation > gmail-pubsub

# Gmail Pub/Sub -> OpenClaw

Goal: Gmail watch -> Pub/Sub push ->`gog gmail watch serve`

-> OpenClaw webhook.
## Prereqs

`gcloud`

installed and logged in ([install guide](https://docs.cloud.google.com/sdk/docs/install-sdk)).`gog`

(gogcli) installed and authorized for the Gmail account ([gogcli.sh](https://gogcli.sh/)).- OpenClaw hooks enabled (see
[Webhooks](/automation/webhook)). `tailscale`

logged in ([tailscale.com](https://tailscale.com/)). Supported setup uses Tailscale Funnel for the public HTTPS endpoint. Other tunnel services can work, but are DIY/unsupported and require manual wiring. Right now, Tailscale is what we support.

`deliver`

+ optional `channel`

/`to`

:
`channel`

+ `to`

. Otherwise `channel: "last"`

uses the last delivery route (falls back to WhatsApp).
To force a cheaper model for Gmail runs, set `model`

in the mapping
(`provider/model`

or alias). If you enforce `agents.defaults.models`

, include it there.
To set a default model and thinking level specifically for Gmail hooks, add
`hooks.gmail.model`

/ `hooks.gmail.thinking`

in your config:
- Per-hook
`model`

/`thinking`

in the mapping still overrides these defaults. - Fallback order:
`hooks.gmail.model`

→`agents.defaults.model.fallbacks`

→ primary (auth/rate-limit/timeouts). - If
`agents.defaults.models`

is set, the Gmail model must be in the allowlist. - Gmail hook content is wrapped with external-content safety boundaries by default.
To disable (dangerous), set
`hooks.gmail.allowUnsafeExternalContent: true`

.

`hooks.mappings`

or a JS/TS transform module
under `~/.openclaw/hooks/transforms`

(see [Webhooks](/automation/webhook)).

## Wizard (recommended)

Use the OpenClaw helper to wire everything together (installs deps on macOS via brew):- Uses Tailscale Funnel for the public push endpoint.
- Writes
`hooks.gmail`

config for`openclaw webhooks gmail run`

. - Enables the Gmail hook preset (
`hooks.presets: ["gmail"]`

).

`tailscale.mode`

is enabled, OpenClaw automatically sets
`hooks.gmail.serve.path`

to `/`

and keeps the public path at
`hooks.gmail.tailscale.path`

(default `/gmail-pubsub`

) because Tailscale
strips the set-path prefix before proxying.
If you need the backend to receive the prefixed path, set
`hooks.gmail.tailscale.target`

(or `--tailscale-target`

) to a full URL like
`http://127.0.0.1:8788/gmail-pubsub`

and match `hooks.gmail.serve.path`

.
Want a custom endpoint? Use `--push-endpoint <url>`

or `--tailscale off`

.
Platform note: on macOS the wizard installs `gcloud`

, `gogcli`

, and `tailscale`

via Homebrew; on Linux install them manually first.
Gateway auto-start (recommended):
- When
`hooks.enabled=true`

and`hooks.gmail.account`

is set, the Gateway starts`gog gmail watch serve`

on boot and auto-renews the watch. - Set
`OPENCLAW_SKIP_GMAIL_WATCHER=1`

to opt out (useful if you run the daemon yourself). - Do not run the manual daemon at the same time, or you will hit
`listen tcp 127.0.0.1:8788: bind: address already in use`

.

`gog gmail watch serve`

+ auto-renew):
## One-time setup

- Select the GCP project
**that owns the OAuth client**used by`gog`

.

- Enable APIs:

- Create a topic:

- Allow Gmail push to publish:

## Start the watch

`history_id`

from the output (for debugging).
## Run the push handler

Local example (shared token auth):`--token`

protects the push endpoint (`x-gog-token`

or`?token=`

).`--hook-url`

points to OpenClaw`/hooks/gmail`

(mapped; isolated run + summary to main).`--include-body`

and`--max-bytes`

control the body snippet sent to OpenClaw.

`openclaw webhooks gmail run`

wraps the same flow and auto-renews the watch.
## Expose the handler (advanced, unsupported)

If you need a non-Tailscale tunnel, wire it manually and use the public URL in the push subscription (unsupported, no guardrails):## Test

Send a message to the watched inbox:## Troubleshooting

`Invalid topicName`

: project mismatch (topic not in the OAuth client project).`User not authorized`

: missing`roles/pubsub.publisher`

on the topic.- Empty messages: Gmail push only provides
`historyId`

; fetch via`gog gmail history`

.

---


## automation > hooks

# Hooks

Hooks provide an extensible event-driven system for automating actions in response to agent commands and events. Hooks are automatically discovered from directories and can be managed via CLI commands, similar to how skills work in OpenClaw.## Getting Oriented

Hooks are small scripts that run when something happens. There are two kinds:**Hooks**(this page): run inside the Gateway when agent events fire, like`/new`

,`/reset`

,`/stop`

, or lifecycle events.**Webhooks**: external HTTP webhooks that let other systems trigger work in OpenClaw. See[Webhook Hooks](/automation/webhook)or use`openclaw webhooks`

for Gmail helper commands.

[Plugins](/tools/plugin#plugin-hooks). Common uses:

- Save a memory snapshot when you reset a session
- Keep an audit trail of commands for troubleshooting or compliance
- Trigger follow-up automation when a session starts or ends
- Write files into the agent workspace or call external APIs when events fire

## Overview

The hooks system allows you to:- Save session context to memory when
`/new`

is issued - Log all commands for auditing
- Trigger custom automations on agent lifecycle events
- Extend OpenClaw’s behavior without modifying core code

## Getting Started

### Bundled Hooks

OpenClaw ships with four bundled hooks that are automatically discovered:**💾 session-memory**: Saves session context to your agent workspace (default`~/.openclaw/workspace/memory/`

) when you issue`/new`

**📎 bootstrap-extra-files**: Injects additional workspace bootstrap files from configured glob/path patterns during`agent:bootstrap`

**📝 command-logger**: Logs all command events to`~/.openclaw/logs/commands.log`

**🚀 boot-md**: Runs`BOOT.md`

when the gateway starts (requires internal hooks enabled)

### Onboarding

During onboarding (`openclaw onboard`

), you’ll be prompted to enable recommended hooks. The wizard automatically discovers eligible hooks and presents them for selection.
## Hook Discovery

Hooks are automatically discovered from three directories (in order of precedence):**Workspace hooks**:`<workspace>/hooks/`

(per-agent, highest precedence)**Managed hooks**:`~/.openclaw/hooks/`

(user-installed, shared across workspaces)**Bundled hooks**:`<openclaw>/dist/hooks/bundled/`

(shipped with OpenClaw)

**single hook**or a

**hook pack**(package directory). Each hook is a directory containing:

## Hook Packs (npm/archives)

Hook packs are standard npm packages that export one or more hooks via`openclaw.hooks`

in
`package.json`

. Install them with:
`package.json`

:
`HOOK.md`

and `handler.ts`

(or `index.ts`

).
Hook packs can ship dependencies; they will be installed under `~/.openclaw/hooks/<id>`

.
Each `openclaw.hooks`

entry must stay inside the package directory after symlink
resolution; entries that escape are rejected.
Security note: `openclaw hooks install`

installs dependencies with `npm install --ignore-scripts`

(no lifecycle scripts). Keep hook pack dependency trees “pure JS/TS” and avoid packages that rely
on `postinstall`

builds.
## Hook Structure

### HOOK.md Format

The`HOOK.md`

file contains metadata in YAML frontmatter plus Markdown documentation:
### Metadata Fields

The`metadata.openclaw`

object supports:
: Display emoji for CLI (e.g.,`emoji`

`"💾"`

): Array of events to listen for (e.g.,`events`

`["command:new", "command:reset"]`

): Named export to use (defaults to`export`

`"default"`

): Documentation URL`homepage`

: Optional requirements`requires`

: Required binaries on PATH (e.g.,`bins`

`["git", "node"]`

): At least one of these binaries must be present`anyBins`

: Required environment variables`env`

: Required config paths (e.g.,`config`

`["workspace.dir"]`

): Required platforms (e.g.,`os`

`["darwin", "linux"]`

)

: Bypass eligibility checks (boolean)`always`

: Installation methods (for bundled hooks:`install`

`[{"id":"bundled","kind":"bundled"}]`

)

### Handler Implementation

The`handler.ts`

file exports a `HookHandler`

function:
#### Event Context

Each event includes:## Event Types

### Command Events

Triggered when agent commands are issued:: All command events (general listener)`command`

: When`command:new`

`/new`

command is issued: When`command:reset`

`/reset`

command is issued: When`command:stop`

`/stop`

command is issued

### Agent Events

: Before workspace bootstrap files are injected (hooks may mutate`agent:bootstrap`

`context.bootstrapFiles`

)

### Gateway Events

Triggered when the gateway starts:: After channels start and hooks are loaded`gateway:startup`


### Message Events

Triggered when messages are received or sent:: All message events (general listener)`message`

: When an inbound message is received from any channel`message:received`

: When an outbound message is successfully sent`message:sent`


#### Message Event Context

Message events include rich context about the message:#### Example: Message Logger Hook

### Tool Result Hooks (Plugin API)

These hooks are not event-stream listeners; they let plugins synchronously adjust tool results before OpenClaw persists them.: transform tool results before they are written to the session transcript. Must be synchronous; return the updated tool result payload or`tool_result_persist`

`undefined`

to keep it as-is. See[Agent Loop](/concepts/agent-loop).

### Future Events

Planned event types:: When a new session begins`session:start`

: When a session ends`session:end`

: When an agent encounters an error`agent:error`


## Creating Custom Hooks

### 1. Choose Location

**Workspace hooks**(`<workspace>/hooks/`

): Per-agent, highest precedence**Managed hooks**(`~/.openclaw/hooks/`

): Shared across workspaces

### 2. Create Directory Structure

### 3. Create HOOK.md

### 4. Create handler.ts

### 5. Enable and Test

## Configuration

### New Config Format (Recommended)

### Per-Hook Configuration

Hooks can have custom configuration:### Extra Directories

Load hooks from additional directories:### Legacy Config Format (Still Supported)

The old config format still works for backwards compatibility:`module`

must be a workspace-relative path. Absolute paths and traversal outside the workspace are rejected.
**Migration**: Use the new discovery-based system for new hooks. Legacy handlers are loaded after directory-based hooks.

## CLI Commands

### List Hooks

### Hook Information

### Check Eligibility

### Enable/Disable

## Bundled hook reference

### session-memory

Saves session context to memory when you issue`/new`

.
**Events**:

`command:new`

**Requirements**:

`workspace.dir`

must be configured
**Output**:

`<workspace>/memory/YYYY-MM-DD-slug.md`

(defaults to `~/.openclaw/workspace`

)
**What it does**:

- Uses the pre-reset session entry to locate the correct transcript
- Extracts the last 15 lines of conversation
- Uses LLM to generate a descriptive filename slug
- Saves session metadata to a dated memory file

**Example output**:

**Filename examples**:

`2026-01-16-vendor-pitch.md`

`2026-01-16-api-design.md`

`2026-01-16-1430.md`

(fallback timestamp if slug generation fails)

**Enable**:

### bootstrap-extra-files

Injects additional bootstrap files (for example monorepo-local`AGENTS.md`

/ `TOOLS.md`

) during `agent:bootstrap`

.
**Events**:

`agent:bootstrap`

**Requirements**:

`workspace.dir`

must be configured
**Output**: No files written; bootstrap context is modified in-memory only.

**Config**:

**Notes**:

- Paths are resolved relative to workspace.
- Files must stay inside workspace (realpath-checked).
- Only recognized bootstrap basenames are loaded.
- Subagent allowlist is preserved (
`AGENTS.md`

and`TOOLS.md`

only).

**Enable**:

### command-logger

Logs all command events to a centralized audit file.**Events**:

`command`

**Requirements**: None

**Output**:

`~/.openclaw/logs/commands.log`

**What it does**:

- Captures event details (command action, timestamp, session key, sender ID, source)
- Appends to log file in JSONL format
- Runs silently in the background

**Example log entries**:

**View logs**:

**Enable**:

### boot-md

Runs`BOOT.md`

when the gateway starts (after channels start).
Internal hooks must be enabled for this to run.
**Events**:

`gateway:startup`

**Requirements**:

`workspace.dir`

must be configured
**What it does**:

- Reads
`BOOT.md`

from your workspace - Runs the instructions via the agent runner
- Sends any requested outbound messages via the message tool

**Enable**:

## Best Practices

### Keep Handlers Fast

Hooks run during command processing. Keep them lightweight:### Handle Errors Gracefully

Always wrap risky operations:### Filter Events Early

Return early if the event isn’t relevant:### Use Specific Event Keys

Specify exact events in metadata when possible:## Debugging

### Enable Hook Logging

The gateway logs hook loading at startup:### Check Discovery

List all discovered hooks:### Check Registration

In your handler, log when it’s called:### Verify Eligibility

Check why a hook isn’t eligible:## Testing

### Gateway Logs

Monitor gateway logs to see hook execution:### Test Hooks Directly

Test your handlers in isolation:## Architecture

### Core Components

: Type definitions`src/hooks/types.ts`

: Directory scanning and loading`src/hooks/workspace.ts`

: HOOK.md metadata parsing`src/hooks/frontmatter.ts`

: Eligibility checking`src/hooks/config.ts`

: Status reporting`src/hooks/hooks-status.ts`

: Dynamic module loader`src/hooks/loader.ts`

: CLI commands`src/cli/hooks-cli.ts`

: Loads hooks at gateway start`src/gateway/server-startup.ts`

: Triggers command events`src/auto-reply/reply/commands-core.ts`


### Discovery Flow

### Event Flow

## Troubleshooting

### Hook Not Discovered

-
Check directory structure:
-
Verify HOOK.md format:
-
List all discovered hooks:

### Hook Not Eligible

Check requirements:- Binaries (check PATH)
- Environment variables
- Config values
- OS compatibility

### Hook Not Executing

-
Verify hook is enabled:
- Restart your gateway process so hooks reload.
-
Check gateway logs for errors:

### Handler Errors

Check for TypeScript/import errors:## Migration Guide

### From Legacy Config to Discovery

**Before**:

**After**:

-
Create hook directory:
-
Create HOOK.md:
-
Update config:
-
Verify and restart your gateway process:

**Benefits of migration**:

- Automatic discovery
- CLI management
- Eligibility checking
- Better documentation
- Consistent structure

---


## automation > poll

```
# WhatsApp
openclaw message poll --target +15555550123 \
--poll-question "Lunch today?" --poll-option "Yes" --poll-option "No" --poll-option "Maybe"
openclaw message poll --target 123456789@g.us \
--poll-question "Meeting time?" --poll-option "10am" --poll-option "2pm" --poll-option "4pm" --poll-multi
# Discord
openclaw message poll --channel discord --target channel:123456789 \
--poll-question "Snack?" --poll-option "Pizza" --poll-option "Sushi"
openclaw message poll --channel discord --target channel:123456789 \
--poll-question "Plan?" --poll-option "A" --poll-option "B" --poll-duration-hours 48
# MS Teams
openclaw message poll --channel msteams --target conversation:19:abc@thread.tacv2 \
--poll-question "Lunch?" --poll-option "Pizza" --poll-option "Sushi"
```

---

