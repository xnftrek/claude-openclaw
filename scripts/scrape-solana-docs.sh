#!/usr/bin/env bash
# scrape-solana-docs.sh — Grab Solana docs (already markdown) into a single reference file
# Run from Spike folder: bash souls/scrape-solana-docs.sh

DOCS_URL="https://solana.com/docs"
OUT_DIR="$HOME/Spike/solana-docs-raw"
FINAL="$HOME/Spike/solanadocs.md"
TEMP_SITEMAP="$OUT_DIR/sitemap.txt"

mkdir -p "$OUT_DIR"

echo "=== Solana Docs Scraper ==="
echo "Output: $FINAL"
echo ""

# --- Step 1: Check trafilatura ---
if ! command -v trafilatura &>/dev/null; then
  echo "[1/4] Installing trafilatura..."
  pip3 install trafilatura 2>/dev/null || pip install trafilatura
else
  echo "[1/4] trafilatura already installed"
fi

# --- Step 2: Discover pages ---
echo "[2/4] Discovering pages..."

if [ -f "$TEMP_SITEMAP" ] && [ -s "$TEMP_SITEMAP" ]; then
  echo "  Using cached sitemap"
else
  # Try solana.com sitemaps
  SITEMAP_URLS=""
  for sitemap_path in /sitemap.xml /docs/sitemap.xml /sitemap-docs.xml; do
    RAW=$(curl -sL "https://solana.com${sitemap_path}" 2>/dev/null)
    SITEMAP_URLS=$(echo "$RAW" | grep -o 'https*://solana\.com/docs[^<"]*' || true)
    if [ -n "$SITEMAP_URLS" ]; then
      echo "  Found sitemap at ${sitemap_path}"
      break
    fi
  done

  # Fallback: trafilatura spider
  if [ -z "$SITEMAP_URLS" ]; then
    echo "  No sitemap — using trafilatura spider..."
    SITEMAP_URLS=$(trafilatura --list --crawl "$DOCS_URL" 2>/dev/null || true)
  fi

  # Fallback 2: known doc paths
  if [ -z "$SITEMAP_URLS" ]; then
    echo "  Spider failed — trying to crawl links from docs index..."
    SITEMAP_URLS=$(curl -sL "$DOCS_URL" 2>/dev/null \
      | grep -o 'href="/docs/[^"]*"' \
      | sed 's|href="||;s|"$||' \
      | sort -u \
      | sed "s|^|https://solana.com|" || true)
  fi

  if [ -z "$SITEMAP_URLS" ]; then
    echo "ERROR: Could not discover any pages."
    exit 1
  fi

  # Save one URL per line, filter to /docs/ paths only
  echo "$SITEMAP_URLS" | tr ' ' '\n' | sort -u \
    | grep '/docs' \
    | grep -v -i -e '\.png$' -e '\.jpg$' -e '\.svg$' -e '\.css$' -e '\.js$' \
    | grep -v '^$' > "$TEMP_SITEMAP"
fi

PAGE_COUNT=$(wc -l < "$TEMP_SITEMAP" | tr -d ' ')
echo "  Found $PAGE_COUNT pages"

# --- Step 3: Download and convert ---
echo "[3/4] Downloading and converting pages..."

printf '# Solana Documentation Reference\n\n' > "$FINAL"
printf '> Auto-scraped from solana.com/docs\n' >> "$FINAL"
printf '> Generated: %s\n\n---\n\n' "$(date '+%Y-%m-%dT%H:%M:%S')" >> "$FINAL"

COUNT=0
SCRAPED=0
FAILED=0
while IFS= read -r url <&3 || [ -n "$url" ]; do
  [ -z "$url" ] && continue
  COUNT=$((COUNT + 1))

  SLUG=$(echo "$url" | sed 's|https*://solana\.com/docs||' | sed 's|^/||;s|/$||;s|/| > |g')
  [ -z "$SLUG" ] && SLUG="home"

  printf "  [%d/%s] %s" "$COUNT" "$PAGE_COUNT" "$SLUG"

  # Try trafilatura first
  PAGE_MD=$(trafilatura --url "$url" --output-format markdown 2>/dev/null) || PAGE_MD=""

  if [ -n "$PAGE_MD" ]; then
    { echo ""; echo "## $SLUG"; echo ""; echo "$PAGE_MD"; echo ""; echo "---"; } >> "$FINAL"
    SCRAPED=$((SCRAPED + 1))
    echo " ✓"
  else
    # Fallback: curl + strip HTML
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

  sleep 0.3
done 3< "$TEMP_SITEMAP"

# --- Step 4: Summary ---
FINAL_SIZE=$(du -h "$FINAL" | cut -f1)
echo ""
echo "[4/4] Done!"
echo "  Pages scraped: $SCRAPED / $COUNT ($FAILED failed)"
echo "  Output file:   $FINAL ($FINAL_SIZE)"
echo ""
