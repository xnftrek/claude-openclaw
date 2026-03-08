#!/bin/bash
# Fetch Star Atlas NFT images for each agent via Helius DAS API
# Run on monero01: bash ~/Spike/scripts/fetch_nft_images.sh
#
# Requires: HELIUS_KEY set in environment (or source ../.env first)

# Load .env if HELIUS_KEY not already set
if [ -z "$HELIUS_KEY" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
  ENV_FILE="$SCRIPT_DIR/../.env"
  if [ -f "$ENV_FILE" ]; then
    export $(grep -v '^#' "$ENV_FILE" | grep HELIUS_KEY | xargs)
  fi
fi

if [ -z "$HELIUS_KEY" ]; then
  echo "ERROR: HELIUS_KEY not set. Create a .env file or export HELIUS_KEY."
  exit 1
fi

RPC="https://mainnet.helius-rpc.com/?api-key=${HELIUS_KEY}"
OUT_DIR="$HOME/nft_images"
mkdir -p "$OUT_DIR"

declare -A AGENTS
AGENTS["spike"]="8rZj1jHfk2Z4on4na1CSadgt6J7qTWPHVD5JapSbm25d"
AGENTS["gamalt"]="DFrYENUompcBP8dhjTFkSvNeY4ZWpp5KddfkPXx1x7MT"
AGENTS["senith"]="6fGo1FxdPzQfRfVvW7jZ1hpCsscdTJ9DXWbKGkadTamd"
AGENTS["ragna"]="VAbHXtQMKvf8WCL1e4coLg4E59NBgDsG4YBYUsy7xeN"
AGENTS["theela"]="2NbabmoB4YcjK6zfRKRrBrvvqdrvMPYrziNF8avehJyB"
AGENTS["menora"]="29qyaCA51vRmV4ZEgd9vvucr5a7q1LsefnekPC5XtvhD"
AGENTS["nerea"]="2G98pwszdaAcBJ2jmyHFM174CByzNsXtpaR7z4UFbGU9"

for name in spike gamalt senith ragna theela menora nerea; do
  mint="${AGENTS[$name]}"
  echo "--- $name ($mint) ---"

  # Get asset metadata via Helius DAS
  RESPONSE=$(curl -s "$RPC" \
    -X POST \
    -H "Content-Type: application/json" \
    -d "{\"jsonrpc\":\"2.0\",\"id\":\"$name\",\"method\":\"getAsset\",\"params\":{\"id\":\"$mint\"}}")

  # Extract image URL from response
  IMAGE_URL=$(echo "$RESPONSE" | python3 -c "
import sys, json
data = json.load(sys.stdin)
r = data.get('result', {})
c = r.get('content', {})
# Try links.image first, then json_uri fallback
img = (c.get('links', {}) or {}).get('image', '')
if img:
    print(img)
else:
    uri = c.get('json_uri', '')
    if uri:
        print('JSON_URI:' + uri)
    else:
        print('NOT_FOUND')
" 2>/dev/null)

  if [[ "$IMAGE_URL" == "NOT_FOUND" ]] || [[ -z "$IMAGE_URL" ]]; then
    echo "  ERROR: No image found"
    echo "$RESPONSE" | python3 -m json.tool 2>/dev/null | head -20
    continue
  fi

  # If we got a json_uri, fetch it to get the image
  if [[ "$IMAGE_URL" == JSON_URI:* ]]; then
    JSON_URL="${IMAGE_URL#JSON_URI:}"
    echo "  Fetching metadata from: $JSON_URL"
    IMAGE_URL=$(curl -sL "$JSON_URL" | python3 -c "
import sys, json
data = json.load(sys.stdin)
print(data.get('image', 'NOT_FOUND'))
" 2>/dev/null)

    if [[ "$IMAGE_URL" == "NOT_FOUND" ]]; then
      echo "  ERROR: No image in metadata JSON"
      continue
    fi
  fi

  echo "  Image: $IMAGE_URL"

  # Download the image
  EXT="png"
  [[ "$IMAGE_URL" == *".jpg"* ]] && EXT="jpg"
  [[ "$IMAGE_URL" == *".jpeg"* ]] && EXT="jpg"

  curl -sL "$IMAGE_URL" -o "$OUT_DIR/${name}.${EXT}"
  SIZE=$(stat -c%s "$OUT_DIR/${name}.${EXT}" 2>/dev/null || stat -f%z "$OUT_DIR/${name}.${EXT}" 2>/dev/null)
  echo "  Saved: $OUT_DIR/${name}.${EXT} ($SIZE bytes)"
done

echo ""
echo "=== Done! Images saved to $OUT_DIR ==="
ls -la "$OUT_DIR"
