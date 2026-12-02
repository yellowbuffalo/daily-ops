#!/bin/zsh
# Opened by the dashboard tool button "mo-clean" (dashboard/server.py TOOLS).
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "▶ mo clean"; echo
mo clean
echo; read -k1 "?Done. Press any key to close this window…"
