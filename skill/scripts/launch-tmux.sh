#!/usr/bin/env bash
# launch-tmux.sh — open a six-pane tmux layout to watch Phantom run live
#
# Layout:
#   +-------------------+-------------------+-------------------+
#   |  Codex reviewer   |  Gemini reviewer  | OpenCode reviewer |
#   +-------------------+-------------------+-------------------+
#   |        Claude Code orchestrator       |   Status / logs   |
#   +---------------------------------------+-------------------+
#
# Useful for the first few runs while you're still building trust in
# the loop. Not necessary for daily use.

set -euo pipefail

SESSION="phantom"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(dirname "$SCRIPT_DIR")"

if ! command -v tmux >/dev/null 2>&1; then
  echo "fatal: tmux is not installed." >&2
  exit 1
fi

# If a session already exists, attach to it instead of recreating.
if tmux has-session -t "$SESSION" 2>/dev/null; then
  exec tmux attach -t "$SESSION"
fi

tmux new-session -d -s "$SESSION" -n main

# Top row: three reviewer panes.
tmux send-keys -t "$SESSION:0" "codex" C-m
tmux split-window -h -t "$SESSION:0"
tmux send-keys -t "$SESSION:0" "gemini" C-m
tmux split-window -h -t "$SESSION:0"
tmux send-keys -t "$SESSION:0" "opencode" C-m

# Bottom row: orchestrator + status.
tmux select-pane -t "$SESSION:0.0"
tmux split-window -v -t "$SESSION:0"
tmux send-keys -t "$SESSION:0" "claude" C-m

tmux split-window -h -t "$SESSION:0"
tmux send-keys -t "$SESSION:0" "tail -F $SKILL_DIR/run-history/*/context.txt 2>/dev/null || echo 'waiting for first run...'" C-m

# Even out the layout.
tmux select-layout -t "$SESSION:0" tiled

exec tmux attach -t "$SESSION"
