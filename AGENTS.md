# AGENTS.md — set up daily-ops for your human

You are an AI coding agent and your user asked you to set up this repo as their personal dashboard.
Follow the steps in order. Each step ends with a **done when** check; do not move on until it holds.
Read `README.md` and `docs/architecture.md` once before starting.

## Ground rules

- Ask before anything that changes the machine outside this folder: installing packages, writing
  `~/Library/LaunchAgents`, editing crontab, copying files into the user's agent config (`~/.claude/…`).
- Never write secrets into this repo. Logins stay in each tool (`gh auth login`, the agent CLI's own login, MCP connectors).
- `config.env`, `sources.md`, `projects.md` and everything under `out/`, `logs/`, `state/` are personal and git-ignored.
  Keep them that way.
- Prefer the user's answers over defaults; when a default is fine, say which one you used.

## 1. Interview the user (one round of questions)

Ask, offering the default in brackets:

1. Which agent CLI should run the scheduled jobs? [the one you are running in: `claude`, `kiro`, `codex`, or `custom` + command]
2. Time zone for report dates, and the language reports should be written in. [system time zone, English]
3. Modules: tech digest [on], Dependabot report [off], Telebugs error triage [off], dispatcher hook [off].
4. For the digest: a two-line description of their work and the tools / packages / services they want watched.
5. For Dependabot: which repos (`owner/repo …`) or which GitHub owner to search; which packages are "core runtime".
6. For error triage: Telebugs project name, local path of the code, environment→branch pairs.
7. For the dispatcher: do they use herdr? [yes → herdr adapter, no → inbox adapter]; repos the dispatcher may work in.
8. Overview extras: Claude usage card, Kiro usage card, Mole (mo) tools, worktree capacity card, Docker tab; default theme.

**Done when** you have an answer or an accepted default for every question that applies.

## 2. Check prerequisites

Run and report: `python3 --version` (3.10+ required), the chosen agent CLI (`claude --version` / `kiro-cli --version` / `codex --version`),
`jq --version`, and per module: `gh auth status` (Dependabot), the Telebugs MCP tools visible to the agent
(`claude mcp list`), `herdr --version`, `mo --version`, `brew --version`, `kiro-cli --version`.
For anything missing, tell the user what to install and let them decide; turn the module off if they skip it.
If the repo path contains a space, tell the user to move it first (see README, jobs cannot run `bin/fetch` otherwise).
Windows: run everything in Git Bash and follow the README's Windows section; Mac-only checks (`mo`, `brew`) do not apply.

**Done when** every enabled module's prerequisite is present.

## 3. Write the personal files

```bash
cp config.example.env config.env
cp jobs/digest/sources.example.md jobs/digest/sources.md
cp dispatch/references/projects.example.md dispatch/references/projects.md   # dispatcher only
```

Fill them from the interview. In `sources.md`, replace the example reader and stack with the user's.
On Windows, use the POSIX `TZ` form and the Git Bash `DISPATCH_CMD` form noted in `config.example.env`.
In `projects.md`, one section per repo with its verification commands (read each repo's README / CI config to find them).

**Done when** `config.env` has every enabled module's keys filled and `bash -n bin/lib.sh` passes.

## 4. Dry-run each enabled job

```bash
JOB_FORCE=1 bash jobs/digest/run.sh daily
JOB_FORCE=1 bash jobs/digest/run.sh weekly
JOB_FORCE=1 bash jobs/dependabot/run.sh           # if enabled
JOB_FORCE=1 bash jobs/error-triage/run.sh         # if enabled
```

Check the newest log ends with `end (exit 0)` and the report exists in `out/`. On failure, read the log, fix the
config or the adapter, and rerun. Show the user the first report.

**Done when** every enabled job produced a report the user has seen.

## 5. Start the dashboard

`python3 dashboard/server.py`, open http://127.0.0.1:8765 (or `DASHBOARD_PORT`). Check the overview's
**Integrations** table: every enabled module should say "connected".

**Done when** the page loads, reports show in the sidebar, and integrations are green.

## 6. Optional integrations (ask for each)

- **Claude usage card**: add `integrations/claude-statusline-usage.sh` to the user's Claude Code statusline
  (instructions in the script header). Merge with an existing statusline instead of replacing it.
- **Dispatcher**: install the skill and agent as in `dispatch/README.md`, set `DISPATCH_CMD`, start the dispatcher
  session, then press "Send to dispatcher" on a report and confirm the message arrives.

## 7. Schedule

macOS: show `bash scheduling/install-launchd.sh --dry-run` to the user, then run it without `--dry-run` after they agree.
Linux: adapt `scheduling/crontab.example` and let the user add it with `crontab -e`.
Windows: adapt `scheduling/windows-tasks.example.ps1`, show it to the user, and run it in PowerShell after they agree.

**Done when** on macOS the dashboard's job table shows no "not scheduled" job; on Linux `crontab -l` lists every
enabled job (the dashboard cannot inspect cron, so it shows no schedule state there); on Windows
`Get-ScheduledTask -TaskName 'daily-ops *'` lists every enabled job.

## 8. Hand over

Tell the user: where reports land, how to rerun a job (`JOB_FORCE=1 bash jobs/<job>/run.sh`), how to change what the
digest watches (`jobs/digest/sources.md`), and how to stop the schedules (`bash scheduling/install-launchd.sh --uninstall`), and that their personal data stays in
this folder until they delete it: `config.env`, `jobs/*/out/`, `jobs/*/logs/`, `jobs/digest/sources.md`,
`jobs/digest/state.json`, `dashboard/state/`, `dispatch/references/projects.md`, `dispatch/inbox.md`.

## Changing this repo

- New job: follow "Adding a job" in `docs/architecture.md`.
- New agent: extend `agent_run` in `bin/lib.sh` and document it in `docs/adapters.md`.
- Keep the security model in `docs/security.md` intact (localhost only, Host check, token, fixed tool list,
  reports treated as data, read-only jobs).
