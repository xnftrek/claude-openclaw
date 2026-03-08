#!/usr/bin/env bash
# scrape-openclaw-docs.sh — Crawl docs.openclaw.ai and save as a single markdown file
# Run from Spike folder: bash souls/scrape-openclaw-docs.sh

DOCS_URL="https://docs.openclaw.ai"
OUT_DIR="$HOME/Spike/openclaw-docs-raw"
FINAL="$HOME/Spike/openclawdocs2.md"
TEMP_SITEMAP="$OUT_DIR/sitemap.txt"

mkdir -p "$OUT_DIR"

echo "=== OpenClaw Docs Scraper ==="
echo "Output: $FINAL"
echo ""

# --- Step 1: Install trafilatura if missing ---
if ! command -v trafilatura &>/dev/null; then
  echo "[1/4] Installing trafilatura..."
  pip3 install trafilatura 2>/dev/null || pip install trafilatura
else
  echo "[1/4] trafilatura already installed"
fi

# --- Step 2: Discover all doc pages ---
echo "[2/4] Discovering pages..."

# Use cached sitemap if available, otherwise fetch fresh
if [ -f "$TEMP_SITEMAP" ] && [ -s "$TEMP_SITEMAP" ]; then
  echo "  Using cached sitemap"
else
  SITEMAP_URLS=""
  for sitemap_path in /sitemap.xml /sitemap-0.xml /docs/sitemap.xml; do
    SITEMAP_URLS=$(curl -sL "${DOCS_URL}${sitemap_path}" 2>/dev/null \
      | grep -o 'https*://docs\.openclaw\.ai[^<"]*' || true)
    if [ -n "$SITEMAP_URLS" ]; then
      echo "  Found sitemap at ${sitemap_path}"
      break
    fi
  done
  if [ -z "$SITEMAP_URLS" ]; then
    echo "  No sitemap — using trafilatura spider..."
    SITEMAP_URLS=$(trafilatura --list --crawl "$DOCS_URL" 2>/dev/null || true)
  fi
  if [ -z "$SITEMAP_URLS" ]; then
    echo "ERROR: Could not discover any pages."
    exit 1
  fi
  echo "$SITEMAP_URLS" | tr ' ' '\n' | sort -u | grep -v '^$' > "$TEMP_SITEMAP"
fi

PAGE_COUNT=$(wc -l < "$TEMP_SITEMAP" | tr -d ' ')
echo "  Found $PAGE_COUNT pages"

# --- Step 3: Download and convert each page ---
echo "[3/4] Downloading and converting pages..."

# Start the combined file with a header
printf '# OpenClaw Documentation Reference\n\n' > "$FINAL"
printf '> Auto-scraped from docs.openclaw.ai\n' >> "$FINAL"
printf '> Generated: %s\n\n---\n\n' "$(date '+%Y-%m-%dT%H:%M:%S')" >> "$FINAL"

COUNT=0
SCRAPED=0
FAILED=0
while IFS= read -r url <&3 || [ -n "$url" ]; do
  [ -z "$url" ] && continue
  COUNT=$((COUNT + 1))

  # Create a section slug from the URL path
  SLUG=$(echo "$url" | sed "s|${DOCS_URL}||" | sed 's|^/||;s|/$||;s|/| > |g')
  [ -z "$SLUG" ] && SLUG="home"

  printf "  [%d/%s] %s" "$COUNT" "$PAGE_COUNT" "$SLUG"

  # Extract clean text with trafilatura
  PAGE_MD=$(trafilatura --url "$url" --output-format markdown 2>/dev/null) || PAGE_MD=""

  if [ -n "$PAGE_MD" ]; then
    { echo ""; echo "## $SLUG"; echo ""; echo "$PAGE_MD"; echo ""; echo "---"; } >> "$FINAL"
    SCRAPED=$((SCRAPED + 1))
    echo " ✓"
  else
    # Fallback: curl + python html-to-text
    FALLBACK=$(curl -sL --max-time 10 "$url" 2>/dev/null | python3 -c "
import sys, html, re
try:
    raw = sys.stdin.read()
    text = re.sub(r'<script[^>]*>.*?</script>', '', raw, flags=re.S)
    text = re.sub(r'<style[^>]*>.*?</style>', '', text, flags=re.S)
    text = re.sub(r'<[^>]+>', '\n', text)
    text = html.unescape(text)
    lines = [l.strip() for l in text.split('\n') if l.strip()]
    print('\n'.join(lines))
except:
    pass
" 2>/dev/null) || FALLBACK=""

    if [ -n "$FALLBACK" ] && [ ${#FALLBACK} -gt 100 ]; then
      { echo ""; echo "## $SLUG"; echo ""; echo "$FALLBACK"; echo ""; echo "---"; } >> "$FINAL"
      SCRAPED=$((SCRAPED + 1))
      echo " ✓ (fallback)"
    else
      FAILED=$((FAILED + 1))
      echo " ✗ (empty)"
    fi
  fi

  # Small delay between requests
  sleep 0.3
done 3< "$TEMP_SITEMAP"

# --- Step 4: Summary ---
FINAL_SIZE=$(du -h "$FINAL" | cut -f1)
echo ""
echo "[4/4] Done!"
echo "  Pages scraped: $SCRAPED / $COUNT ($FAILED failed)"
echo "  Output file:   $FINAL ($FINAL_SIZE)"
echo ""
echo "You can now reference $FINAL from any agent."
