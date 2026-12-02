#!/usr/bin/env bash
# Claude Code statusline hook: save the rate-limit snapshot for the dashboard's usage cards.
# Stores only `rate_limits` (no cwd, session id or prompt), written atomically.
#
# Use it standalone as your statusline command in ~/.claude/settings.json:
#   "statusLine": {"type": "command", "command": "bash /path/to/daily-ops/integrations/claude-statusline-usage.sh"}
# or call it from your existing statusline script:  echo "$input" | bash .../claude-statusline-usage.sh >/dev/null
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SNAP_DIR="$ROOT/dashboard/state"
input="$(cat)"
mkdir -p "$SNAP_DIR"
snap="$(printf '%s' "$input" | jq -c 'select(.rate_limits != null) | {rate_limits}' 2>/dev/null)"
if [ -n "$snap" ]; then
  printf '%s\n' "$snap" >"$SNAP_DIR/.claude-usage.$$" && mv "$SNAP_DIR/.claude-usage.$$" "$SNAP_DIR/claude-usage.json"
fi
# Minimal statusline text when used standalone
printf '%s' "$input" | jq -r '"\(.model.display_name // "claude") · 5h \(.rate_limits.five_hour.used_percentage // "?")% · 7d \(.rate_limits.seven_day.used_percentage // "?")%"' 2>/dev/null
