#!/bin/zsh
# Opened by the dashboard tool button "mo-optimize" (dashboard/server.py TOOLS).
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "▶ mo optimize"; echo
mo optimize
echo; read -k1 "?Done. Press any key to close this window…"
