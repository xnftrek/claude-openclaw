#!/usr/bin/env python3
"""Scrape docs sites into a single markdown reference file.
Usage:
  python3 souls/scrape-docs.py openclaw    # → openclawdocs2.md
  python3 souls/scrape-docs.py solana      # → solanadocs.md
"""
import sys, os, re, time, signal
from pathlib import Path
from urllib.parse import urlparse

# Timeout handler
class TimeoutError(Exception): pass
def timeout_handler(signum, frame): raise TimeoutError()

try:
    import trafilatura
    from trafilatura import fetch_url, extract
except ImportError:
    print("Installing trafilatura...")
    os.system(f"{sys.executable} -m pip install --break-system-packages trafilatura")
    import trafilatura
    from trafilatura import fetch_url, extract

# --- Config per site ---
SITES = {
    "openclaw": {
        "name": "OpenClaw",
        "sitemap_urls": [
            "https://docs.openclaw.ai/sitemap.xml",
            "https://docs.openclaw.ai/sitemap-0.xml",
        ],
        "base": "https://docs.openclaw.ai",
        "output": "openclawdocs2.md",
        "filter_path": None,  # keep all
    },
    "solana": {
        "name": "Solana",
        "sitemap_urls": [
            "https://solana.com/sitemap.xml",
            "https://solana.com/docs/sitemap.xml",
        ],
        "base": "https://solana.com",
        "output": "solanadocs.md",
        "filter_path": "/docs",  # only /docs/ paths
    },
}

def get_urls_from_sitemap(sitemap_url):
    """Fetch sitemap XML and extract URLs."""
    try:
        html = trafilatura.fetch_url(sitemap_url)
        if not html:
            return []
        # Extract URLs from <loc> tags
        urls = re.findall(r'<loc>\s*(https?://[^<\s]+)\s*</loc>', html)
        # Also check for nested sitemaps
        nested = [u for u in urls if 'sitemap' in u.lower() and u.endswith('.xml')]
        page_urls = [u for u in urls if u not in nested]
        for nested_url in nested:
            page_urls.extend(get_urls_from_sitemap(nested_url))
        return page_urls
    except Exception as e:
        print(f"  Warning: sitemap fetch failed for {sitemap_url}: {e}")
        return []

def scrape_url(url, timeout_sec=15):
    """Fetch and extract markdown from a URL with timeout."""
    try:
        signal.signal(signal.SIGALRM, timeout_handler)
        signal.alarm(timeout_sec)
        downloaded = fetch_url(url)
        if not downloaded:
            signal.alarm(0)
            return None
        result = extract(downloaded, output_format='markdown', include_links=True,
                        include_formatting=True, include_tables=True)
        signal.alarm(0)
        return result
    except TimeoutError:
        return None
    except Exception:
        signal.alarm(0)
        return None

def main():
    if len(sys.argv) < 2 or sys.argv[1] not in SITES:
        print(f"Usage: python3 {sys.argv[0]} [{' | '.join(SITES.keys())}]")
        sys.exit(1)

    site_key = sys.argv[1]
    site = SITES[site_key]
    spike_dir = Path.home() / "Spike"
    cache_dir = spike_dir / f"{site_key}-docs-raw"
    cache_dir.mkdir(exist_ok=True)
    cache_file = cache_dir / "sitemap.txt"
    output_file = spike_dir / site["output"]

    print(f"=== {site['name']} Docs Scraper ===")
    print(f"Output: {output_file}\n")

    # --- Step 1: Discover URLs ---
    print("[1/3] Discovering pages...")
    if cache_file.exists() and cache_file.stat().st_size > 0:
        urls = [u.strip() for u in cache_file.read_text().splitlines() if u.strip()]
        print(f"  Using cached sitemap ({len(urls)} URLs)")
    else:
        urls = []
        for sitemap_url in site["sitemap_urls"]:
            print(f"  Trying {sitemap_url}...")
            found = get_urls_from_sitemap(sitemap_url)
            if found:
                urls.extend(found)
                print(f"  Found {len(found)} URLs")
                break

        if not urls:
            # Fallback: spider with trafilatura
            print("  No sitemap — using trafilatura spider...")
            try:
                from trafilatura.spider import focused_crawler
                urls_found, _ = focused_crawler(site["base"], max_seen_urls=1000, max_known_urls=2000)
                urls = list(urls_found) if urls_found else []
            except Exception as e:
                print(f"  Spider failed: {e}")

        if not urls:
            print("ERROR: No pages found.")
            sys.exit(1)

        # Filter and deduplicate
        urls = sorted(set(urls))
        if site["filter_path"]:
            urls = [u for u in urls if site["filter_path"] in u]

        # Filter out non-doc URLs
        skip = ['.png', '.jpg', '.svg', '.css', '.js', '.woff', '/blog/', '/changelog',
                '/pricing', '/careers', '/legal', '/privacy', '/terms']
        urls = [u for u in urls if not any(s in u.lower() for s in skip)]

        cache_file.write_text('\n'.join(urls) + '\n')
        print(f"  Cached {len(urls)} URLs")

    print(f"  Total: {len(urls)} pages\n")

    # --- Step 2: Scrape ---
    print("[2/3] Downloading and converting...")
    total = len(urls)
    scraped = 0
    failed = 0

    with open(output_file, 'w') as f:
        f.write(f"# {site['name']} Documentation Reference\n\n")
        f.write(f"> Auto-scraped from {site['base']}\n")
        f.write(f"> Generated: {time.strftime('%Y-%m-%dT%H:%M:%S')}\n\n---\n\n")

        for i, url in enumerate(urls, 1):
            # Create section name from URL path
            path = urlparse(url).path.strip('/')
            slug = path.replace('/', ' > ') if path else 'home'

            sys.stdout.write(f"  [{i}/{total}] {slug}")
            sys.stdout.flush()

            content = scrape_url(url, timeout_sec=15)

            if content and len(content.strip()) > 50:
                f.write(f"\n## {slug}\n\n{content}\n\n---\n\n")
                scraped += 1
                print(" ✓")
            else:
                failed += 1
                print(" ✗")

            time.sleep(0.2)

    # --- Step 3: Summary ---
    size = output_file.stat().st_size
    size_str = f"{size / 1024:.0f}K" if size < 1048576 else f"{size / 1048576:.1f}M"
    print(f"\n[3/3] Done!")
    print(f"  Pages scraped: {scraped} / {total} ({failed} failed)")
    print(f"  Output: {output_file} ({size_str})")

if __name__ == "__main__":
    main()
