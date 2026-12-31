#!/bin/bash
set -euo pipefail
BASE="/Users/sumu/WorkBuddy/2026-12-31-18-19-45"
URL="$(cat "$BASE/.local/dmg_url.txt")"
SIZE=92282880
CHUNK=8000000
OUT="$BASE/CamRecovery15-macOS-arm64-v0.5.3.dmg"
mkdir -p "$BASE/.local/chunks"

seq 0 $(( (SIZE + CHUNK - 1) / CHUNK - 1 )) | xargs -P 12 -I{} bash -c '
  i="$1"; chunk='"$CHUNK"'; size='"$SIZE"'; url="'"$URL"'"; base="'"$BASE"'"
  start=$((i * chunk))
  end=$((start + chunk - 1))
  [ "$end" -ge "$size" ] && end=$((size - 1))
  f="$base/.local/chunks/chunk_$(printf "%02d" "$i")"
  for try in 1 2 3 4; do
    if curl -sS -L -r "$start-$end" --max-time 600 -o "$f" "$url" && [ "$(stat -f%z "$f")" -eq "$((end - start + 1))" ]; then
      echo "chunk $i ok ($((end - start + 1)) bytes)"
      exit 0
    fi
    echo "chunk $i retry $try"
  done
  exit 1
' _ {}

cat "$BASE"/.local/chunks/chunk_* > "$OUT"
ls -lh "$OUT"
shasum -a 256 "$OUT"
