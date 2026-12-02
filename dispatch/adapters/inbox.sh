#!/usr/bin/env bash
# Dispatch adapter that works with any agent: append the dashboard message to a markdown inbox.
# Your dispatcher (or you) reads dispatch/inbox.md and clears handled items.
# Set in config.env:  DISPATCH_CMD="dispatch/adapters/inbox.sh"
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
INBOX="$ROOT/dispatch/inbox.md"

msg="$(cat)"
[ -n "$msg" ] || { echo "empty message" >&2; exit 2; }
{
  printf '\n## %s\n\n' "$(date '+%F %T')"
  printf '%s\n' "$msg"
} >>"$INBOX"
echo "added to dispatch/inbox.md"
