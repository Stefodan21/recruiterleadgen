#!/usr/bin/env bash
set -euo pipefail

# fetch_and_normalize.sh
# Usage: ./fetch_and_normalize.sh url1 url2 ...
# If no URLs are provided, reads newline-separated URLs from stdin.

OUT_DIR="${OUT_DIR:-artifacts}"
mkdir -p "$OUT_DIR"

# Default user agent; update to a reachable contact URL for responsible crawling.
USER_AGENT="recruiterleadgen-iq/1.0 (+https://example.com)"

# Flags
RAW_MODE=0  # when 1, save raw HTML (.html) instead of normalized text

# Simple flag parsing: first argument may be --raw
if [ "${1:-}" = "--raw" ]; then
  RAW_MODE=1
  shift
fi

print_usage() {
  echo "Usage: $0 [--raw] url [url...]" >&2
  echo "  --raw   Save raw HTML to artifacts (artifact_N.html) instead of normalized text" >&2
  echo "Or: cat urls.txt | $0" >&2
}

read_urls_from_stdin=false
if [ "$#" -eq 0 ]; then
  # read from stdin
  read_urls_from_stdin=true
fi

count=0
process_url() {
  local url="$1"
  count=$((count+1))
  out_file="$OUT_DIR/artifact_${count}.txt"
  meta_file="$OUT_DIR/artifact_${count}.meta"

  echo "[iq] Fetching: $url" >&2

  # Fetch with curl, follow redirects, set timeouts
  if ! content=$(curl -sS -L --max-time 30 -A "$USER_AGENT" "$url" 2>/dev/null); then
    echo "[iq] WARNING: failed to fetch $url" >&2
    return 1
  fi

  if [ "$RAW_MODE" -eq 1 ]; then
    # Save raw HTML
    out_file="$OUT_DIR/artifact_${count}.html"
    printf "%s" "$content" > "$out_file"
    printf "%s\n" "$url" > "$meta_file"
    echo "[iq] Wrote raw HTML: $out_file" >&2
    return 0
  fi

  # Try to convert to readable text using common converters if available.
  # preferred: lynx, html2text, w3m; fallback to lightweight sed-based cleaning.
  if command -v lynx >/dev/null 2>&1; then
    normalized=$(printf "%s" "$content" | lynx -stdin -dump -nolist || true)
  elif command -v html2text >/dev/null 2>&1; then
    normalized=$(printf "%s" "$content" | html2text -width 200 || true)
  elif command -v w3m >/dev/null 2>&1; then
    normalized=$(printf "%s" "$content" | w3m -dump -T text/html || true)
  else
    # Naive HTML-to-text cleaning: remove scripts/styles, strip tags, decode entities lightly
    normalized=$(printf "%s" "$content" \
      | sed -E 's/<script[^>]*>.*?<\/script>//gI;s/<style[^>]*>.*?<\/style>//gI' \
      | sed -E 's/<[^>]+>/ /g' \
      | sed -E 's/\\&nbsp\\;|\\&amp\\;|\\&lt\\;|\\&gt\\;|\\&quot\\;/ /g' \
      | tr '\r\n' ' ' \
      | tr -s ' ' \
      | tr '[:upper:]' '[:lower:]' \
      | sed -E 's/[^a-z0-9[:space:]]/ /g' \
      | sed -E 's/[[:space:]]+/ /g' \
    )
  fi

  # final normalization: collapse whitespace and lowercase (if converter left mixed case)
  normalized=$(printf "%s" "$normalized" | tr -s ' ' | sed -E 's/^ //; s/ $//' )

  printf "%s" "$normalized" > "$out_file"
  printf "%s\n" "$url" > "$meta_file"
  echo "[iq] Wrote: $out_file" >&2
}

if $read_urls_from_stdin; then
  while IFS= read -r line || [ -n "$line" ]; do
    url=$(printf "%s" "$line" | sed -E 's/^\s+|\s+$//g')
    [ -z "$url" ] && continue
    process_url "$url" || true
  done
else
  for url in "$@"; do
    process_url "$url" || true
  done
fi

echo "[iq] Completed: $count artifacts in $OUT_DIR" >&2
