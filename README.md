# daily-ops

A local, single-page dashboard for the reports your AI agents write while you sleep — and a one-click path from any
report to a **dispatcher** agent that turns it into work.

[繁體中文說明](README.zh-TW.md)

![Dashboard demo: overview, a tech digest, a Dependabot report with live PR status, sending an error-triage item to the dispatcher, and theme switching](docs/dashboard-demo.gif)

*Demo with fictional data.*

- **Overview** — AI plan usage (Claude Code, Kiro), machine health (macOS via Mole), Homebrew updates, dispatch worktree
  capacity, scheduled-job status, integration status, and a few safe one-click Mac tools.
- **Docker** — read-only view of every container: state, health, ports, CPU / memory, compose project, last 200 log lines.
- **Five themes** — Neon Sunset (follows system light/dark), Light, Dark, Cyberpunk, Shinobi, each with its own logo and tab icon; switch from the header.
- **Daily / weekly tech digest** — security advisories for *your* stack, releases of *your* tools, trending repos and
  long reads, written by your agent from sources you list. Each item is labelled high / medium / low credibility, and
  a no-AI check flags suspicious links and "run this command" text at the top of every report.
- **Dependabot report** — weekly risk triage of open Dependabot PRs (safe / needs review / blocked), with live merge status.
- **Error triage** — daily summary of yesterday's Telebugs errors, with causes traced in your code.
- **Send to dispatcher** — select a paragraph, send it to your long-running dispatcher session, which investigates
  (questions) or plans the work and asks for approval (work items).
- **Dispatch skill** — the workflow the dispatcher follows: worktree per ticket, worker agents, independent
  verification, PR review triage, cleanup (diagram below).

The dashboard and jobs run on your machine — no hosted service, no daily-ops account, no telemetry, Python standard
library only. Optional modules use logins you already have (your agent CLI, `gh`, Telebugs), and the jobs fetch public
web pages.

## Quick start: let your agent set it up

Clone the repo, open your coding agent (Claude Code, Codex, …) in it and say:

> Read AGENTS.md and set this up for me.

[`AGENTS.md`](AGENTS.md) is a setup playbook written for AI agents: it interviews you, checks prerequisites, writes
your config, dry-runs each job, starts the dashboard and installs the schedules — asking before it touches anything
outside the folder.

## Quick start: by hand

```bash
cp config.example.env config.env                         # pick AGENT, modules, schedules
cp jobs/digest/sources.example.md jobs/digest/sources.md # describe yourself and your stack
JOB_FORCE=1 bash jobs/digest/run.sh daily                # first report
python3 dashboard/server.py                              # http://127.0.0.1:8765
bash scheduling/install-launchd.sh --dry-run             # macOS: review, then run without --dry-run
```

## Requirements

| For | You need |
|---|---|
| Everything | macOS (primary), Linux or Windows ([below](#windows)), Python 3.10+, `jq`, an agent CLI (`claude`, `kiro-cli`, `codex`, or any CLI that reads a prompt) |
| Dependabot report | [GitHub CLI](https://cli.github.com) logged in (`gh auth login`) |
| Error triage | A [Telebugs](https://telebugs.com) instance and its MCP server connected to your agent |
| Dispatcher | Any agent; [herdr](https://herdr.dev) for the reference runner (optional) |
| Docker tab | Docker CLI with a running daemon (optional) |
| Mac tools / health card | [Mole](https://github.com/tw93/Mole) (`mo`), Homebrew (optional) |

Put the repo in a path without spaces (e.g. `~/code/daily-ops`): Claude Code's allow rules do not match a quoted
path, so jobs could not run `bin/fetch` / `bin/gitread`.

### Windows

Runs in Git Bash ([Git for Windows](https://gitforwindows.org)); `python3`, `jq` (`winget install jqlang.jq`) and
your agent CLI must be on its `PATH`. The Mac-only parts (launchd, Mole tools and health card, Homebrew) simply stay hidden.

- `TZ`: Git Bash ignores IANA names; use the POSIX form, e.g. `TZ=CST-8` for UTC+8.
- `DISPATCH_CMD`: name Git Bash first, e.g. `"'C:/Program Files/Git/usr/bin/bash.exe' dispatch/adapters/inbox.sh"`.
- Schedules: Task Scheduler, see [`scheduling/windows-tasks.example.ps1`](scheduling/windows-tasks.example.ps1).

## How it fits together

```mermaid
flowchart LR
  subgraph Night["Every morning (launchd / cron)"]
    J["jobs/*/run.sh"] -->|prompt| A["Agent CLI<br/>claude / kiro / codex"]
    A -->|markdown| O[("jobs/*/out/*.md")]
  end
  O --> S["Dashboard<br/>127.0.0.1"]
  You((You)) -->|read, select a paragraph| S
  S -->|"Send to dispatcher"| D["Dispatcher session"]
  You -->|ticket id or task| D
  D -->|"1 worktree + 1 worker per ticket"| W1["Worker A"]
  D --> W2["Worker B"]
  W1 -->|claims: files, test results| D
  W2 -->|claims| D
  D -->|"verified summary, asks for approval"| You
```

Jobs are shell scripts that hand a prompt to your agent CLI and get a markdown file back in `jobs/<job>/out/`.
The dashboard only reads those files. "Send to dispatcher" pipes text into a command you choose. Swap the agent,
add a job, or replace the dispatcher without touching the other parts — see [`docs/architecture.md`](docs/architecture.md).

### The dispatcher in one paragraph

You keep one long-running **dispatcher** agent session open. Give it a ticket id (or a task, or a paragraph from the
dashboard) and it creates a git worktree for that ticket, starts a **worker** agent session inside it, and briefs the
worker with the ticket's scope, the repo's rules and a hard stop line (no commits, no pushes, no ticket changes).
When the worker reports back, the dispatcher treats the report as a claim: it re-runs the tests itself, checks every
acceptance criterion, optionally asks a second model for an independent review, and only then gives you a summary.
You commit and open the PR; the dispatcher watches CI, verifies every bot review comment before classifying it, and
cleans up the worktree after merge. Anything that writes outside your machine waits for your explicit yes.
Full workflow and a sequence diagram: [`dispatch/README.md`](dispatch/README.md).

![Dispatcher demo: a task goes to the dispatcher, a worker starts in its own worktree tab in the project's space, fixes the bug with tests, and the dispatcher verifies the result itself before reporting](docs/dispatcher-demo.gif)

*Demo with a fictional project, recorded in [herdr](https://herdr.dev) on Windows.*

```
bin/lib.sh                 shared job runner (config, logging, skip-if-done, agent adapters)
jobs/digest/               daily + weekly tech digest
jobs/dependabot/           weekly Dependabot report
jobs/error-triage/         daily Telebugs triage
dashboard/                 server.py + index.html (+ Terminal tool scripts)
dispatch/                  dispatch skill, dispatcher agent prompt, dashboard adapters
scheduling/                launchd installer, crontab and Windows Task Scheduler examples
integrations/              Claude Code statusline snippet for the usage card
docs/                      architecture, agent adapters, security model
```

## Security

Localhost only, Host-header check, per-start token for write actions, no third-party scripts, a fixed tool list, and
every report treated as untrusted data. With `AGENT=claude` or `AGENT=kiro`, jobs can only read their own folder, write
their report, and run allow-listed read-only commands; `codex` / `custom` rely on their own sandbox. Read [`docs/security.md`](docs/security.md) before changing the server.

## License

MIT
