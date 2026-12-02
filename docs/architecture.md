# Architecture

Three loosely coupled parts that only meet through files and one command.

```
 scheduler (launchd / cron)
        │  runs
        ▼
 jobs/<job>/run.sh ──► AI agent CLI (claude -p / codex exec / custom) ──► jobs/<job>/out/<prefix>-<date>.md
                                                                                   │ reads
                                                                                   ▼
                                                       dashboard/server.py ──► browser (127.0.0.1)
                                                                                   │ "Send to dispatcher"
                                                                                   ▼
                                                             DISPATCH_CMD (stdin) ──► your dispatcher agent
```

## Contract 1: jobs write markdown

A job is a folder `jobs/<name>/` with:

- `run.sh` — sources `bin/lib.sh`, builds a prompt, calls `agent_run`.
- `spec.md` (or similar) — the rules and output format the agent follows. Keep the prompt in `run.sh` short and
  put the real instructions here, so changing the report never means editing shell code.
- `out/<prefix>-YYYY-MM-DD.md` (daily) or `out/<prefix>-YYYY-Www.md` (weekly) — the result. The dashboard groups
  daily files by month and weekly files by year using these names.
- `logs/*.log` — one per run. `agent_run` writes `== … end (exit N)` at the end; the dashboard's job table reads it.

`bin/lib.sh` gives every job the same behaviour: load `config.env`, a predictable `PATH` for schedulers, skip if the
report already exists (`JOB_FORCE=1` overrides), log retention, and `agent_run`.

### Adding a job

1. Create `jobs/<name>/run.sh` and `spec.md` (copy `jobs/dependabot/` as a template).
2. Pick the narrowest tool rules that work: `Read(/$JOB_DIR/**)`, `Edit(/$JOB_DIR/out/**)`, `bin/fetch` for the
   web, specific read-only `Bash(cmd sub:*)` prefixes. Never give one job both network access and access to code or
   private files (docs/security.md). End `run.sh` with `finish_job "$OUT" "$?"` right after `agent_run`.
3. Register it in `dashboard/server.py`: one line in `SOURCES` (title, folder, file prefix, `ask` or `dispatch`)
   and one entry in `JOBS` (for the status table).
4. Add an `ENABLE_*` and `SCHEDULE_*` key to `config.example.env` and an entry to `scheduling/install-launchd.sh`.

`ask` vs `dispatch` decides what the dashboard button tells the dispatcher: *ask* = investigate and explain only
(news, digests); *dispatch* = a work item that goes through the dispatch workflow with user approval.

## Contract 2: dispatch is a command reading stdin

The dashboard never talks to an agent directly. It runs `DISPATCH_CMD` with the message on stdin and shows the
command's output. Two adapters ship with the repo (`dispatch/adapters/`); anything executable works.

## Contract 3: config is one flat file

`config.env` is `KEY=value` lines read by both bash (`source`) and Python (`load_config` in `server.py`).
No secrets belong in it: credentials stay in each tool's own login (`gh auth login`, the agent CLI's login, MCP connectors).
