#!/usr/bin/env bash
# Shared helpers for job scripts. Usage inside a job:
#   . "$(cd "$(dirname "$0")/../.." && pwd)/bin/lib.sh"
#   job_init <job-folder> <log-prefix>
#   skip_if_exists out/<file>.md
#   agent_run "$PROMPT" <claude tool rules...>
#
# Environment overrides:
#   DAILY_OPS_CONFIG  path to the config file (default: <repo>/config.env)
#   JOB_FORCE=1            run even if today's report already exists
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${DAILY_OPS_CONFIG:-$ROOT/config.env}"
if [ ! -f "$CONFIG" ]; then
  echo "missing $CONFIG — copy config.example.env to config.env first" >&2
  exit 2
fi
set -a
# shellcheck disable=SC1090
. "$CONFIG"
set +a
# Schedulers (launchd, cron) start with a minimal PATH.
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

# cleanup <folder> <name-pattern> <days>
# Retention: with CLEANUP_DELETE=0 it only prints what would be deleted.
cleanup() {
  [ -d "$1" ] || return 0
  if [ "${CLEANUP_DELETE:-0}" = "1" ]; then
    find "$1" -maxdepth 1 -type f -name "$2" -mtime +"$3" -print -delete | sed 's/^/deleted: /'
  else
    find "$1" -maxdepth 1 -type f -name "$2" -mtime +"$3" -print | sed 's/^/would delete: /'
  fi
}

# job_init <job-folder> <log-prefix>: cd into the job, create out/ and logs/, open a log file.
job_init() {
  JOB_DIR="$ROOT/jobs/$1"
  cd "$JOB_DIR" || exit 1
  mkdir -p out logs
  LOG="logs/$2-$(date +%F-%H%M).log"
  cleanup logs '*.log' "${LOG_RETENTION_DAYS:-30}" >>"$LOG" 2>&1
  # The agent quotes a path with a space, and Claude Code's Bash(<path>:*) rules then no longer match.
  case "$ROOT" in *" "*)
    echo "== warning: '$ROOT' contains a space; bin/fetch and bin/gitread will be denied. Move daily-ops to a path without spaces." >>"$LOG" ;;
  esac
}

# skip_if_exists <file>: schedulers may fire twice (wake from sleep, manual rerun).
skip_if_exists() {
  if [ -s "$1" ] && [ "${JOB_FORCE:-0}" != "1" ]; then
    echo "== $(date '+%F %T') skip: $1 already exists" >>"$LOG"
    exit 0
  fi
  # Exact start time (sub-second): finish_job only accepts a report modified after it, so a forced rerun
  # cannot pass on the previous run's report, however recent.
  RUN_START="$(python3 -c 'import time; print(repr(time.time()))')"
}

# agent_run <prompt> [claude tool rules...]
# Runs the configured agent non-interactively. The tool rules are enforced for Claude Code
# (--allowedTools) and Kiro (generated agent config); codex / custom rely on their own sandbox (docs/adapters.md).
# Writes "== ... end (exit N)" to the log: the dashboard reads that line.
agent_run() {
  local prompt="$1"
  shift
  echo "== $(date '+%F %T') start (agent=${AGENT:-claude})" >>"$LOG"
  case "${AGENT:-claude}" in
    claude)
      # One comma-separated value: Claude Code 2.1.333+ may refuse to start when the list is given as several values.
      local tools
      tools="$(IFS=,; printf '%s' "$*")"
      claude -p "$prompt" ${AGENT_MODEL:+--model "$AGENT_MODEL"} --allowedTools "$tools" >>"$LOG" 2>&1
      ;;
    kiro)
      # Same limits as Claude: a per-run Kiro agent that may write only the listed paths and run only the
      # listed commands; anything else is denied in --no-interactive mode (bin/kiro-agent.py).
      mkdir -p "$JOB_DIR/.kiro/agents"
      python3 "$ROOT/bin/kiro-agent.py" "$JOB_DIR/.kiro/agents/daily-ops-job.json" "$@" >>"$LOG" 2>&1 &&
        kiro-cli chat --no-interactive --wrap never --agent daily-ops-job \
          ${AGENT_MODEL:+--model "$AGENT_MODEL"} "$prompt" >>"$LOG" 2>&1
      ;;
    codex)
      codex exec ${AGENT_MODEL:+--model "$AGENT_MODEL"} --sandbox workspace-write \
        --skip-git-repo-check -C "$JOB_DIR" "$prompt" >>"$LOG" 2>&1
      ;;
    custom)
      if [ -z "${AGENT_CMD:-}" ]; then
        echo "AGENT=custom but AGENT_CMD is empty" >>"$LOG"
        (exit 2) # falls through to the "end (exit 2)" line below
      else
        printf '%s' "$prompt" | bash -c "$AGENT_CMD" >>"$LOG" 2>&1
      fi
      ;;
    *)
      echo "unknown AGENT=${AGENT}" >>"$LOG"
      (exit 2)
      ;;
  esac
  local rc=$?
  echo "== $(date '+%F %T') end (exit $rc)" >>"$LOG"
  return $rc
}

# finish_job <report> <agent exit code>: fail when the agent failed, and when it exits 0 without writing a report
# during this run (e.g. its tools were denied) — an older report left from a previous run does not count.
finish_job() {
  if [ "${2:-0}" != "0" ]; then
    exit "$2"
  fi
  local fresh=1
  if [ -n "${RUN_START:-}" ] && [ -e "$1" ] &&
    ! python3 -c 'import os, sys; sys.exit(0 if os.path.getmtime(sys.argv[1]) > float(sys.argv[2]) else 1)' "$1" "$RUN_START"; then
    fresh=0
  fi
  if [ ! -s "$1" ] || [ "$fresh" = "0" ]; then
    echo "== $(date '+%F %T') no new report written: $1" >>"$LOG"
    echo "== $(date '+%F %T') end (exit 3)" >>"$LOG"
    exit 3
  fi
}

# require <command> <hint>: log and stop if a CLI is missing.
require() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "== $(date '+%F %T') missing command: $1 ($2)" >>"$LOG"
    echo "== $(date '+%F %T') end (exit 127)" >>"$LOG"
    exit 127
  fi
}
