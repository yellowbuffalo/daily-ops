#!/bin/zsh
# Opened by the dashboard tool button "mo-installer-dry" (dashboard/server.py TOOLS).
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "▶ mo installer --dry-run"; echo
mo installer --dry-run
echo; read -k1 "?Done. Press any key to close this window…"
