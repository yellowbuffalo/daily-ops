#!/usr/bin/env bash
# Dispatch adapter: type the dashboard message into your dispatcher session running in herdr.
# Reads the message on stdin. Config: DISPATCHER_NAME (herdr agent name or window title).
# Set in config.env:  DISPATCH_CMD="dispatch/adapters/herdr.sh"
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
set -a
# shellcheck disable=SC1091
[ -f "$ROOT/config.env" ] && . "$ROOT/config.env"
set +a
NAME="${DISPATCHER_NAME:-dispatcher}"
HERDR="${HERDR_BIN:-$(command -v herdr || echo "$HOME/.local/bin/herdr")}"

msg="$(cat)"
[ -n "$msg" ] || { echo "empty message" >&2; exit 2; }

# Find the pane: an agent whose herdr name matches, else one whose window title contains the name.
pane="$("$HERDR" agent list | python3 -c '
import json, sys
name = sys.argv[1]
agents = json.load(sys.stdin)["result"]["agents"]
exact = [a for a in agents if a.get("name") == name]
titled = [a for a in agents if name in (a.get("terminal_title_stripped") or "")]
hit = (exact or titled or [None])[0]
print(hit["pane_id"] if hit else "")
' "$NAME")"

if [ -z "$pane" ]; then
  echo "no herdr agent named or titled \"$NAME\" — is the dispatcher session open?" >&2
  exit 1
fi
"$HERDR" agent prompt "$pane" "$msg" >/dev/null
echo "sent to dispatcher ($pane)"
