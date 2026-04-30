#!/usr/bin/env bash
# verify.sh — smoke test for a fresh Phantom install
#
# Sends a trivial test prompt to each reviewer and reports which ones are
# reachable, authenticated, and responsive. Run this once after install
# and again any time a reviewer starts behaving strangely.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$SKILL_DIR/config.json"

if ! command -v jq >/dev/null 2>&1; then
  echo "fatal: jq is not installed. install it and rerun." >&2
  exit 1
fi

echo "Phantom install verification"
echo "==========================="
echo ""

REVIEWERS=$(jq -c '.reviewers[]' "$CONFIG_FILE")
ALL_OK=1

while IFS= read -r reviewer; do
  family=$(jq -r '.family' <<< "$reviewer")
  cmd=$(jq -r '.command' <<< "$reviewer")
  model=$(jq -r '.model' <<< "$reviewer")

  printf "[%s] command=%s model=%s ... " "$family" "$cmd" "$model"

  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "FAIL (CLI not on PATH)"
    ALL_OK=0
    continue
  fi

  # Send a trivial prompt that should round-trip in under 30 seconds.
  RESPONSE=$(timeout 30 "$cmd" --model "$model" <<< "Reply with the single word: ready" 2>/dev/null || echo "")

  if [[ -z "$RESPONSE" ]]; then
    echo "FAIL (no response within 30s — check auth or quota)"
    ALL_OK=0
  else
    echo "OK"
  fi
done <<< "$REVIEWERS"

echo ""

if [[ "$ALL_OK" -eq 1 ]]; then
  echo "All reviewers reachable. Phantom is ready."
  exit 0
else
  echo "One or more reviewers failed. Fix the failing CLIs before running Phantom."
  echo "Common fixes:"
  echo "  codex login        # for the OpenAI lineage"
  echo "  gemini auth        # for the Google lineage"
  echo "  opencode init      # for the open-weight lineage"
  exit 1
fi
