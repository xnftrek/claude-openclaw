#!/usr/bin/env bash
# scrape-solana-git.sh — Clone Solana docs repo and combine all .md/.mdx files
# Run from Spike folder: bash souls/scrape-solana-git.sh

OUT_DIR="$HOME/Spike/solana-docs-raw"
FINAL="$HOME/Spike/solanadocs.md"
REPO_DIR="$OUT_DIR/solana-com"

mkdir -p "$OUT_DIR"

echo "=== Solana Docs (from GitHub) ==="
echo "Output: $FINAL"
echo ""

# --- Step 1: Clone or pull the docs repo ---
echo "[1/3] Getting source..."
if [ -d "$REPO_DIR/.git" ]; then
  echo "  Pulling latest..."
  git -C "$REPO_DIR" pull --quiet 2>/dev/null || true
else
  echo "  Cloning solana-foundation/solana-com (docs folder only)..."
  # Sparse checkout — only grab the docs content folder
  git clone --depth 1 --filter=blob:none --sparse \
    https://github.com/solana-foundation/solana-com.git "$REPO_DIR" 2>/dev/null

  if [ $? -ne 0 ]; then
    echo "  Trying solana-labs/solana-com..."
    git clone --depth 1 --filter=blob:none --sparse \
      https://github.com/solana-labs/solana-com.git "$REPO_DIR" 2>/dev/null
  fi

  if [ -d "$REPO_DIR" ]; then
    cd "$REPO_DIR"
    git sparse-checkout set content/docs docs content 2>/dev/null
    git checkout 2>/dev/null
    cd - >/dev/null
  fi
fi

# --- Step 2: Find all doc markdown files ---
echo "[2/3] Finding markdown files..."

# Look for docs in common locations
DOC_FILES=""
for search_dir in "$REPO_DIR/content/docs" "$REPO_DIR/docs" "$REPO_DIR/content" "$REPO_DIR"; do
  if [ -d "$search_dir" ]; then
    DOC_FILES=$(find "$search_dir" -type f \( -name "*.md" -o -name "*.mdx" \) | sort)
    if [ -n "$DOC_FILES" ]; then
      echo "  Found docs in: $search_dir"
      break
    fi
  fi
done

if [ -z "$DOC_FILES" ]; then
  echo ""
  echo "  Could not find doc files. Repo structure:"
  ls -la "$REPO_DIR/" 2>/dev/null
  echo ""
  echo "  Try browsing: https://github.com/solana-foundation/solana-com"
  echo "  to find the docs content path, then update this script."
  exit 1
fi

FILE_COUNT=$(echo "$DOC_FILES" | wc -l | tr -d ' ')
echo "  Found $FILE_COUNT markdown files"

# --- Step 3: Combine into single file ---
echo "[3/3] Combining into $FINAL..."

printf '# Solana Documentation Reference\n\n' > "$FINAL"
printf '> Sourced from GitHub (solana-foundation/solana-com)\n' >> "$FINAL"
printf '> Generated: %s\n\n---\n\n' "$(date '+%Y-%m-%dT%H:%M:%S')" >> "$FINAL"

COUNT=0
echo "$DOC_FILES" | while IFS= read -r filepath; do
  [ -z "$filepath" ] && continue
  COUNT=$((COUNT + 1))

  # Create section name from relative path
  REL_PATH=$(echo "$filepath" | sed "s|$REPO_DIR/||" | sed 's|\.mdx\?$||' | sed 's|/| > |g')

  printf "  [%d/%s] %s\n" "$COUNT" "$FILE_COUNT" "$REL_PATH"

  {
    echo ""
    echo "## $REL_PATH"
    echo ""
    cat "$filepath"
    echo ""
    echo "---"
    echo ""
  } >> "$FINAL"
done

FINAL_SIZE=$(du -h "$FINAL" | cut -f1)
echo ""
echo "Done!"
echo "  Files combined: $FILE_COUNT"
echo "  Output: $FINAL ($FINAL_SIZE)"
