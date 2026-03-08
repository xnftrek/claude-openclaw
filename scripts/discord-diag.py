#!/usr/bin/env python3
"""Quick diagnostic to figure out why Discord API returns error 1010.

Requires: .env file in parent directory with DISCORD_TOKEN_* and DISCORD_GUILD_ID
"""
import urllib.request
import json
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
if not GUILD_ID:
    print("ERROR: DISCORD_GUILD_ID must be set in .env")
    exit(1)

BOTS = {
    "spike":  os.environ.get("DISCORD_TOKEN_SPIKE", ""),
    "gamalt": os.environ.get("DISCORD_TOKEN_GAMALT", ""),
}

missing = [name for name, token in BOTS.items() if not token]
if missing:
    print(f"ERROR: Missing bot tokens for: {', '.join(missing)}")
    print("Make sure DISCORD_TOKEN_* variables are set in .env")
    exit(1)

TEST_CHANNEL = "1475917645894385861"  # #build

def api(token, method, path):
    url = f"https://discord.com/api/v10{path}"
    req = urllib.request.Request(url, method=method)
    req.add_header("Authorization", f"Bot {token}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as resp:
            return resp.status, json.loads(resp.read())
    except urllib.error.HTTPError as e:
        body = e.read().decode()
        return e.code, json.loads(body) if body else {}

print("=== DISCORD API DIAGNOSTIC ===\n")

# Test 1: Can Spike identify itself?
print("1. Spike GET /users/@me")
s, r = api(BOTS["spike"], "GET", "/users/@me")
print(f"   Status: {s}")
if s == 200:
    print(f"   Bot: {r.get('username')}#{r.get('discriminator')} (ID: {r.get('id')})")
else:
    print(f"   Error: {r}")

# Test 2: Can Gamalt identify itself?
print("\n2. Gamalt GET /users/@me")
s, r = api(BOTS["gamalt"], "GET", "/users/@me")
print(f"   Status: {s}")
if s == 200:
    print(f"   Bot: {r.get('username')}#{r.get('discriminator')} (ID: {r.get('id')})")
else:
    print(f"   Error: {r}")

# Test 3: Can Spike see the guild?
print("\n3. Spike GET /guilds/{GUILD_ID}")
s, r = api(BOTS["spike"], "GET", f"/guilds/{GUILD_ID}")
print(f"   Status: {s}")
if s == 200:
    print(f"   Guild: {r.get('name')} (ID: {r.get('id')})")
else:
    print(f"   Error: {r}")

# Test 4: Can Spike see the test channel?
print(f"\n4. Spike GET /channels/{TEST_CHANNEL}")
s, r = api(BOTS["spike"], "GET", f"/channels/{TEST_CHANNEL}")
print(f"   Status: {s}")
if s == 200:
    print(f"   Channel: #{r.get('name')} (type: {r.get('type')})")
else:
    print(f"   Error: {r}")

# Test 5: What permissions does Spike actually have in the guild?
print(f"\n5. Spike's guild member info")
s, r = api(BOTS["spike"], "GET", f"/guilds/{GUILD_ID}/members/1475918609652912350")
print(f"   Status: {s}")
if s == 200:
    print(f"   Roles: {r.get('roles', [])}")
else:
    print(f"   Error: {r}")

# Test 6: List guild roles to see permissions
print(f"\n6. Guild roles")
s, r = api(BOTS["spike"], "GET", f"/guilds/{GUILD_ID}/roles")
print(f"   Status: {s}")
if s == 200:
    for role in r:
        perms = int(role.get("permissions", "0"))
        manage_ch = bool(perms & 0x10)       # MANAGE_CHANNELS
        manage_roles = bool(perms & 0x10000000)  # MANAGE_ROLES
        admin = bool(perms & 0x8)             # ADMINISTRATOR
        print(f"   Role: {role['name']} (ID: {role['id']}) pos={role.get('position',0)} admin={admin} manage_ch={manage_ch} manage_roles={manage_roles}")
else:
    print(f"   Error: {r}")

# Test 7: Get channel permission overrides
print(f"\n7. Channel overrides for #build")
s, r = api(BOTS["spike"], "GET", f"/channels/{TEST_CHANNEL}")
print(f"   Status: {s}")
if s == 200:
    overrides = r.get("permission_overwrites", [])
    if overrides:
        for o in overrides:
            print(f"   Override: id={o['id']} type={o['type']} allow={o.get('allow','0')} deny={o.get('deny','0')}")
    else:
        print("   No overrides set")

print("\n=== DONE ===")
