#!/usr/bin/env bash
# dispatch.sh — run the three reviewers in parallel and collect their verdicts
#
# Usage:
#   echo "$context_pack" | ./dispatch.sh <run-id>
#
# Reads the context pack from stdin, dispatches it to all reviewers defined
# in ../config.json, and writes each reviewer's verdict to:
#   ../run-history/<run-id>/<family>.json
#
# Exits 0 if all reviewers responded (regardless of verdict).
# Exits 1 if fewer than two reviewer families responded.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="$SKILL_DIR/config.json"

if [[ $# -lt 1 ]]; then
  echo "usage: dispatch.sh <run-id>" >&2
  exit 2
fi

RUN_ID="$1"
RUN_DIR="$SKILL_DIR/run-history/$RUN_ID"
mkdir -p "$RUN_DIR"

# Read the context pack once and save it for the run history.
CONTEXT_FILE="$RUN_DIR/context.txt"
cat > "$CONTEXT_FILE"

# Pull reviewer config and timeout from config.json.
TIMEOUT_SECONDS=$(jq -r '.reviewer_timeout_seconds // 120' "$CONFIG_FILE")
REVIEWERS=$(jq -c '.reviewers[]' "$CONFIG_FILE")

run_reviewer() {
  local family="$1"
  local cmd="$2"
  local model="$3"
  local out_file="$RUN_DIR/${family}.json"
  local err_file="$RUN_DIR/${family}.err"

  # Each reviewer CLI gets the prompt + context pack on stdin.
  # The prompt framing lives in prompts/reviewer.md.
  local prompt
  prompt=$(cat "$SKILL_DIR/prompts/reviewer.md")

  {
    printf '%s\n\n---\n\n' "$prompt"
    cat "$CONTEXT_FILE"
  } | timeout "$TIMEOUT_SECONDS" "$cmd" --model "$model" > "$out_file" 2> "$err_file" \
    || echo '{"verdict":"unavailable","blocking_issues":[],"non_blocking_notes":["reviewer timed out or failed"],"confidence":"low"}' > "$out_file"

  # Validate the response is JSON. If not, mark it unavailable.
  if ! jq empty "$out_file" >/dev/null 2>&1; then
    echo '{"verdict":"unavailable","blocking_issues":[],"non_blocking_notes":["reviewer returned non-JSON output"],"confidence":"low"}' > "$out_file"
  fi
}

# Dispatch all reviewers in parallel.
PIDS=()
while IFS= read -r reviewer; do
  family=$(jq -r '.family' <<< "$reviewer")
  cmd=$(jq -r '.command' <<< "$reviewer")
  model=$(jq -r '.model' <<< "$reviewer")
  run_reviewer "$family" "$cmd" "$model" &
  PIDS+=("$!")
done <<< "$REVIEWERS"

# Wait for all reviewers.
for pid in "${PIDS[@]}"; do
  wait "$pid" || true
done

# Count how many distinct families actually responded.
RESPONSIVE_FAMILIES=0
while IFS= read -r reviewer; do
  family=$(jq -r '.family' <<< "$reviewer")
  out_file="$RUN_DIR/${family}.json"
  verdict=$(jq -r '.verdict' "$out_file" 2>/dev/null || echo "unavailable")
  if [[ "$verdict" != "unavailable" ]]; then
    RESPONSIVE_FAMILIES=$((RESPONSIVE_FAMILIES + 1))
  fi
done <<< "$REVIEWERS"

if [[ "$RESPONSIVE_FAMILIES" -lt 2 ]]; then
  echo "error: fewer than two reviewer families responded" >&2
  exit 1
fi

echo "$RUN_DIR"
exit 0
