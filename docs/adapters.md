# Agent adapters

Jobs call `agent_run` in `bin/lib.sh`, which picks the CLI from `AGENT` in `config.env`.
The agent must be able to: read files, write one output file, run a few allow-listed commands (`bin/fetch`, `gh`, `bin/gitread`), and fetch web pages.

## claude (reference)

```
AGENT=claude
AGENT_MODEL=sonnet      # optional
```

Runs `claude -p "<prompt>" --allowedTools <rules>`. Each job passes the narrowest rules it needs
(`Read(/<job>/**)`, `Edit(/<job>/out/**)`, `Bash(<repo>/bin/fetch:*)`, MCP tool names…), so a scheduled run cannot
read or write elsewhere or run other commands (see the table in docs/security.md). The list is passed as one comma-separated value (Claude Code 2.1.333+ may refuse several values).

Scheduled runs are unattended: an interactive sign-in expires after a while and the jobs start failing silently at
night. Either renew it before it expires (`claude auth login`; Claude Code prints a warning with the dates) or create a
long-lived token for unattended use with `claude setup-token` and keep it out of this repo.

MCP servers (e.g. Telebugs for error triage) must be connected to Claude Code; find the tool prefix with
`claude mcp list` and set `TELEBUGS_MCP_PREFIX`.

## kiro

```
AGENT=kiro
AGENT_MODEL=""          # optional, any model your Kiro plan offers
```

Runs `kiro-cli chat --no-interactive --agent daily-ops-job "<prompt>"` from the job folder. Before each run,
`bin/kiro-agent.py` writes `jobs/<job>/.kiro/agents/daily-ops-job.json` from the same rules the job gives Claude:

| Job rule | Kiro agent config |
|---|---|
| `Read(/path/**)` | `read`, only `toolsSettings.read.allowedPaths` |
| `Edit(/path/**)` | `write`, only `toolsSettings.write.allowedPaths` |
| `Bash(/repo/bin/fetch:*)` | `shell`, only `toolsSettings.shell.allowedCommands` (`/repo/bin/fetch( .*)?`) |
| `WebFetch`, `WebSearch` | `web_fetch`, `web_search`, trusted |
| `mcp__telebugs__list_reports_tool` | `@telebugs/list_reports_tool` |

Anything outside those lists needs approval, which non-interactive mode denies — tested: a read and a write outside
the job folder and a shell command not on the list were all refused. Do **not** use `--trust-all-tools` or `--trust-tools=write`:
Kiro trusts those on every path, including deletes.

For error triage, configure the Telebugs MCP server in Kiro under the name used in `TELEBUGS_MCP_PREFIX`
(`mcp__telebugs__` → a Kiro MCP server named `telebugs`). Log in once with `kiro-cli login`.

## codex

```
AGENT=codex
```

Runs `codex exec --sandbox workspace-write --skip-git-repo-check -C <job dir> "<prompt>"`.
Codex has no per-tool allow-list, so the sandbox is the boundary: writes are limited to the job folder, but it can run
any command there and read what the sandbox allows. **The read/command/network limits in docs/security.md do not apply.**
The digest and Dependabot jobs need network access, which the workspace-write sandbox disables by default —
enable it in `~/.codex/config.toml` (`[sandbox_workspace_write] network_access = true`).
Flags change between releases: check `codex exec --help` and adjust `agent_run` if needed.

## custom

```
AGENT=custom
AGENT_CMD="my-agent --non-interactive"
```

The prompt is piped to `AGENT_CMD` on stdin. Use this for any other CLI (Gemini CLI, aider, a local model wrapper…).
The command is your own config and runs with your user's permissions: restrict it with the tool's own sandbox options.
**The limits in docs/security.md do not apply** unless your command enforces them.

## Checking an adapter

```bash
cp config.example.env config.env          # set AGENT
cp jobs/digest/sources.example.md jobs/digest/sources.md
JOB_FORCE=1 bash jobs/digest/run.sh daily
tail -n 20 jobs/digest/logs/daily-*.log   # ends with "end (exit 0)"
ls jobs/digest/out/
```

## Usage panels

The overview's AI-usage cards are optional providers:

- **Claude Code** (`USAGE_CLAUDE=1`): `integrations/claude-statusline-usage.sh` saves the statusline's `rate_limits`
  to `dashboard/state/claude-usage.json`. No API call, no credentials.
- **Kiro** (`USAGE_KIRO=1`): runs `kiro-cli chat --no-interactive /usage` (a slash command, no model call), cached
  for an hour.

To add another provider, write a function in `server.py` that returns `{ok, used/total or percentages}` and a card
in `loadUsage()` in `index.html`.
