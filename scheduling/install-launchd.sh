#!/usr/bin/env bash
# macOS: install launchd agents for the enabled jobs and the dashboard.
#   bash scheduling/install-launchd.sh --dry-run    print the plists, install nothing
#   bash scheduling/install-launchd.sh              write ~/Library/LaunchAgents/<prefix>.*.plist and load them
#   bash scheduling/install-launchd.sh --uninstall  unload and delete them
# Schedules come from config.env (SCHEDULE_*), in this Mac's local time.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ -f "$ROOT/config.env" ] || { echo "missing config.env" >&2; exit 2; }
set -a
# shellcheck disable=SC1091
. "$ROOT/config.env"
set +a
MODE="${1:-install}"
PREFIX="${LAUNCHD_PREFIX:-com.dailyops}"
LA="$HOME/Library/LaunchAgents"
GUI="gui/$(id -u)"
PY="$(command -v python3 || echo python3)"
# macOS ships /usr/bin/python3 3.9; the dashboard needs 3.10+ (launchd would restart a crashing server forever).
# Checked only when installing: --uninstall must work even without a suitable Python.
if [ "$MODE" != "--uninstall" ] && ! "$PY" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' 2>/dev/null; then
  echo "$PY is $("$PY" --version 2>&1); the dashboard needs Python 3.10+ (e.g. brew install python), first in PATH" >&2
  exit 2
fi
mkdir -p "$ROOT/logs"

weekday() {
  case "$1" in
    Sun) echo 0 ;; Mon) echo 1 ;; Tue) echo 2 ;; Wed) echo 3 ;; Thu) echo 4 ;; Fri) echo 5 ;; Sat) echo 6 ;;
    *) echo "bad weekday: $1" >&2; exit 2 ;;
  esac
}

# check_schedule <id> <schedule>: "HH:MM" or "Day HH:MM" (Sun..Sat, 00:00-23:59), else stop before installing anything
check_schedule() {
  local s="$2"
  [[ "$s" =~ ^((Sun|Mon|Tue|Wed|Thu|Fri|Sat)\ )?([01]?[0-9]|2[0-3]):[0-5][0-9]$ ]] && return 0
  echo "bad schedule for $1: '$s' (use HH:MM or Day HH:MM, Day = Sun Mon Tue Wed Thu Fri Sat)" >&2
  exit 2
}

# calendar "HH:MM" | "Day HH:MM" -> <dict> for StartCalendarInterval
calendar() {
  local day="" time="$1"
  if [ "${1#* }" != "$1" ]; then day="${1%% *}"; time="${1#* }"; fi
  local h="${time%%:*}" m="${time#*:}"
  printf '<dict>'
  [ -n "$day" ] && printf '<key>Weekday</key><integer>%s</integer>' "$(weekday "$day")"
  printf '<key>Hour</key><integer>%d</integer><key>Minute</key><integer>%d</integer></dict>' "$((10#$h))" "$((10#$m))"
}

xml() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

# plist <label> <schedule|""> <program args...>
plist() {
  local label="$1" sched="$2"
  shift 2
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">'
  echo '<plist version="1.0"><dict>'
  echo "  <key>Label</key><string>$label</string>"
  echo '  <key>ProgramArguments</key><array>'
  for a in "$@"; do echo "    <string>$(xml "$a")</string>"; done
  echo '  </array>'
  if [ -n "$sched" ]; then
    echo "  <key>StartCalendarInterval</key>$(calendar "$sched")"
  else
    echo '  <key>RunAtLoad</key><true/><key>KeepAlive</key><true/>'
  fi
  echo "  <key>StandardOutPath</key><string>$(xml "$ROOT/logs/$label.out")</string>"
  echo "  <key>StandardErrorPath</key><string>$(xml "$ROOT/logs/$label.err")</string>"
  echo '</dict></plist>'
}

# id | enabled | schedule | program args separated by ";" (so paths may contain spaces)
ENTRIES=(
  "error-triage|${ENABLE_ERROR_TRIAGE:-0}|${SCHEDULE_ERROR_TRIAGE:-}|/bin/bash;$ROOT/jobs/error-triage/run.sh"
  "digest-daily|${ENABLE_DIGEST:-1}|${SCHEDULE_DIGEST_DAILY:-}|/bin/bash;$ROOT/jobs/digest/run.sh;daily"
  "dependabot|${ENABLE_DEPENDABOT:-0}|${SCHEDULE_DEPENDABOT:-}|/bin/bash;$ROOT/jobs/dependabot/run.sh"
  "digest-weekly|${ENABLE_DIGEST:-1}|${SCHEDULE_DIGEST_WEEKLY:-}|/bin/bash;$ROOT/jobs/digest/run.sh;weekly"
  "dashboard|1||$PY;$ROOT/dashboard/server.py"
)

if [ "$MODE" != "--uninstall" ]; then
  for e in "${ENTRIES[@]}"; do
    IFS='|' read -r id enabled sched _ <<<"$e"
    [ "$enabled" = "1" ] && [ -n "$sched" ] && check_schedule "$id" "$sched"
  done
fi

for e in "${ENTRIES[@]}"; do
  IFS='|' read -r id enabled sched args <<<"$e"
  IFS=';' read -r -a argv <<<"$args"
  label="$PREFIX.$id"
  file="$LA/$label.plist"
  case "$MODE" in
    --uninstall)
      launchctl bootout "$GUI" "$file" 2>/dev/null || true
      rm -f "$file" && echo "removed $label"
      ;;
    --dry-run)
      [ "$enabled" = "1" ] || { echo "# skip $label (disabled)"; continue; }
      echo "# ---- $file"
      plist "$label" "$sched" "${argv[@]}"
      ;;
    install)
      [ "$enabled" = "1" ] || { echo "skip $label (disabled)"; continue; }
      mkdir -p "$LA"
      plist "$label" "$sched" "${argv[@]}" >"$file"
      launchctl bootout "$GUI" "$file" 2>/dev/null || true
      launchctl bootstrap "$GUI" "$file"
      echo "loaded $label${sched:+ ($sched)}"
      ;;
    *) echo "usage: $0 [--dry-run|--uninstall]" >&2; exit 2 ;;
  esac
done
