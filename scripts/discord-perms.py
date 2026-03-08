#!/usr/bin/env python3
"""
Discord channel permissions script for xNFTrek agent team.
Sets up dedicated channels so only the assigned bot + Captain can see them.

KEY FIX: Each channel's FIRST assigned bot is used as the API caller for that
channel. This avoids role-hierarchy issues where one bot (Spike) can't modify
permissions for channels managed by other bots.

Prerequisite: ALL 7 bots need "Manage Channels" + "Manage Roles" server
permissions (set in Server Settings > Roles for each bot's role).

Requires: .env file in parent directory with DISCORD_TOKEN_* and DISCORD_GUILD_ID
Run on monero01: python3 discord-perms.py
"""

import urllib.request
import json
import time
import os
from pathlib import Path


def load_env():
    """Load environment variables from .env file."""
    env_file = Path(__file__).resolve().parent.parent / ".env"
    if env_file.exists():
        with open(env_file) as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#") and "=" in line:
                    key, _, value = line.partition("=")
                    os.environ.setdefault(key.strip(), value.strip())


load_env()

GUILD_ID = os.environ.get("DISCORD_GUILD_ID", "")
CAPTAIN_ID = os.environ.get("DISCORD_CAPTAIN_ID", "")

if not GUILD_ID or not CAPTAIN_ID:
    print("ERROR: DISCORD_GUILD_ID and DISCORD_CAPTAIN_ID must be set in .env")
    exit(1)

# Bot tokens and their user IDs (tokens loaded from env)
BOTS = {
    "spike":  {"token": os.environ.get("DISCORD_TOKEN_SPIKE", ""),   "user_id": "1475918609652912350"},
    "gamalt": {"token": os.environ.get("DISCORD_TOKEN_GAMALT", ""),  "user_id": "1475923445194686646"},
    "senith": {"token": os.environ.get("DISCORD_TOKEN_SENITH", ""),  "user_id": "1475924382135091200"},
    "ragna":  {"token": os.environ.get("DISCORD_TOKEN_RAGNA", ""),   "user_id": "1475925413850251478"},
    "theela": {"token": os.environ.get("DISCORD_TOKEN_THEELA", ""),  "user_id": "1475927201143722104"},
    "menora": {"token": os.environ.get("DISCORD_TOKEN_MENORA", ""),  "user_id": "1475927966163931146"},
    "nerea":  {"token": os.environ.get("DISCORD_TOKEN_NEREA", ""),   "user_id": "1475928777556099072"},
}

# Verify all tokens are loaded
missing = [name for name, bot in BOTS.items() if not bot["token"]]
if missing:
    print(f"ERROR: Missing bot tokens for: {', '.join(missing)}")
    print("Make sure DISCORD_TOKEN_* variables are set in .env")
    exit(1)

# Channel -> assigned agents (first agent's token is used for API calls)
CHANNELS = {
    "1475949045175423057": {"name": "#spike",    "agents": ["spike"]},
    "1475917645894385861": {"name": "#build",    "agents": ["gamalt"]},
    "1475917645894385862": {"name": "#security", "agents": ["senith"]},
    "1475943686834487306": {"name": "#trading",  "agents": ["nerea"]},
    "1475944152037589053": {"name": "#data",     "agents": ["theela"]},
    "1475944208190799912": {"name": "#devops",   "agents": ["menora"]},
    "1475944497996370134": {"name": "#schedule", "agents": ["spike", "ragna"]},
}

# Discord permission bits
VIEW_CHANNEL = 1024
SEND_MESSAGES = 2048
READ_HISTORY = 65536
EMBED_LINKS = 16384
ATTACH_FILES = 32768
ALLOW_BITS = str(VIEW_CHANNEL | SEND_MESSAGES | READ_HISTORY | EMBED_LINKS | ATTACH_FILES)


def api_call(token, method, path, data=None):
    """Make a Discord API call using the specified bot token."""
    url = f"https://discord.com/api/v10{path}"
    body = json.dumps(data).encode() if data else None
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("Authorization", f"Bot {token}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status, json.loads(resp.read()) if resp.status != 204 else {}
    except urllib.error.HTTPError as e:
        err_body = e.read().decode()
        err_json = json.loads(err_body) if err_body else {}
        print(f"    HTTP {e.code}: {err_json.get('message', 'unknown')} (code {err_json.get('code', '?')})")
        return e.code, err_json


def set_permission(token, channel_id, target_id, target_type, allow="0", deny="0"):
    """Set a permission override. type: 0=role, 1=member"""
    status, resp = api_call(token, "PUT", f"/channels/{channel_id}/permissions/{target_id}", {
        "id": target_id,
        "type": target_type,
        "allow": allow,
        "deny": deny,
    })
    return status in (200, 204)


def main():
    print("xNFTrek Discord Permissions Setup (per-bot tokens)")
    print("=" * 50)
    print(f"Guild: {GUILD_ID}")
    print(f"Captain: {CAPTAIN_ID}")
    print(f"Channels: {len(CHANNELS)}")
    print()

    all_bot_ids = {name: bot["user_id"] for name, bot in BOTS.items()}
    failures = []

    for chan_id, config in CHANNELS.items():
        name = config["name"]
        allowed_agents = config["agents"]

        # Use the FIRST assigned bot's token as API caller for this channel
        caller_agent = allowed_agents[0]
        caller_token = BOTS[caller_agent]["token"]

        denied_agents = [n for n in BOTS if n not in allowed_agents]

        print(f"{name} ({chan_id})")
        print(f"  API caller: {caller_agent}")
        print(f"  Allow: {', '.join(allowed_agents)} + Captain")
        print(f"  Deny: {', '.join(denied_agents)}")

        # 1. Deny @everyone (role ID = guild ID)
        ok = set_permission(caller_token, chan_id, GUILD_ID, 0, allow="0", deny=str(VIEW_CHANNEL))
        status = "OK" if ok else "FAILED"
        print(f"  @everyone deny view: {status}")
        if not ok:
            failures.append(f"{name}: @everyone deny")
        time.sleep(0.5)

        # 2. Allow Captain
        ok = set_permission(caller_token, chan_id, CAPTAIN_ID, 1, allow=ALLOW_BITS, deny="0")
        status = "OK" if ok else "FAILED"
        print(f"  Captain allow: {status}")
        if not ok:
            failures.append(f"{name}: Captain allow")
        time.sleep(0.5)

        # 3. Allow assigned bot(s)
        for agent in allowed_agents:
            bot_id = BOTS[agent]["user_id"]
            ok = set_permission(caller_token, chan_id, bot_id, 1, allow=ALLOW_BITS, deny="0")
            status = "OK" if ok else "FAILED"
            print(f"  {agent} allow: {status}")
            if not ok:
                failures.append(f"{name}: {agent} allow")
            time.sleep(0.5)

        # 4. Deny non-assigned bots
        for agent in denied_agents:
            bot_id = BOTS[agent]["user_id"]
            ok = set_permission(caller_token, chan_id, bot_id, 1, allow="0", deny=str(VIEW_CHANNEL))
            status = "OK" if ok else "FAILED"
            print(f"  {agent} deny: {status}")
            if not ok:
                failures.append(f"{name}: {agent} deny")
            time.sleep(0.5)

        print()

    # Summary
    print("=" * 50)
    if failures:
        print(f"DONE with {len(failures)} failure(s):")
        for f in failures:
            print(f"  - {f}")
        print()
        print("If failures are 403s, check that each bot's role has")
        print("'Manage Channels' + 'Manage Roles' in Server Settings > Roles.")
        print("Also ensure bot roles are ABOVE @everyone in the role list.")
    else:
        print("SUCCESS — all channel permissions set!")

    print()
    print("Restart the gateway: openclaw gateway stop && openclaw gateway")


if __name__ == "__main__":
    main()
