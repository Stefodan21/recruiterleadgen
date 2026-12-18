#!/usr/bin/env bash
set -euo pipefail

# normalize_artifacts.sh
# Reads artifacts/*.txt (and .meta for source URL) and writes JSONL normalized artifacts to artifacts_norm/
# Usage: ./normalize_artifacts.sh [artifacts_dir]

ART_DIR="${1:-artifacts}"
OUT_DIR="${OUT_DIR:-artifacts_norm}"
mkdir -p "$OUT_DIR"

escape_json() {
  # Prefer python if available for correct escaping
  if command -v python3 >/dev/null 2>&1; then
    python3 -c "import sys, json; sys.stdout.write(json.dumps(sys.stdin.read()))"
  elif command -v jq >/dev/null 2>&1; then
    jq -Rs '.'
  else
    # Very minimal escaping fallback (unsafe for all edge cases)
    sed -e ':a' -e 'N' -e '$!ba' -e 's/"/\\\"/g' -e 's/\\/\\\\/g'
  fi
}

count=0
for txt in "$ART_DIR"/*.txt; do
  [ -e "$txt" ] || continue
  count=$((count+1))
  base=$(basename "$txt" .txt)
  meta="$ART_DIR/${base}.meta"
  url=""
  if [ -f "$meta" ]; then
    url=$(head -n 1 "$meta" | tr -d '\r\n')
  fi

  raw=$(cat "$txt")

  # Basic cleaning: trim, collapse whitespace, remove control chars
  cleaned=$(printf "%s" "$raw" \
    | tr -d '\r' \
    | tr '\n' ' ' \
    | sed -E 's/[[:space:]]+/ /g' \
    | sed -E 's/^ //; s/ $//' )

  # produce snippet (first 300 chars)
  snippet=$(printf "%s" "$cleaned" | cut -c1-300)

  # counts
  words=$(printf "%s" "$cleaned" | wc -w | tr -d ' ')
  chars=$(printf "%s" "$cleaned" | wc -c | tr -d ' ')

  # Build JSON object; use escape_json to quote strings
  id_quoted=$(printf "%s" "$base" | escape_json)
  url_quoted=$(printf "%s" "$url" | escape_json)
  snippet_quoted=$(printf "%s" "$snippet" | escape_json)
  text_quoted=$(printf "%s" "$cleaned" | escape_json)

  out_file="$OUT_DIR/${base}.jsonl"
  printf '{"id":%s,"url":%s,"words":%d,"chars":%d,"snippet":%s,"text":%s}\n' \
    "$id_quoted" "$url_quoted" "$words" "$chars" "$snippet_quoted" "$text_quoted" > "$out_file"
  echo "[iq] Normalized $txt -> $out_file (words:${words}, chars:${chars})" >&2
done

echo "[iq] Completed normalization: $count files -> $OUT_DIR" >&2
