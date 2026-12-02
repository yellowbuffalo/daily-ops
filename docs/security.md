# Security model

The dashboard runs on your machine with your permissions, and its jobs feed AI agents with text from the internet,
GitHub and error trackers. These are the guard rails; keep them when you change things.

## Dashboard

- Listens on `127.0.0.1` only.
- Rejects any request whose `Host` header is not `127.0.0.1:<port>` or `localhost:<port>` — this blocks DNS-rebinding
  attacks from web pages you visit.
- Write endpoints (`/api/dispatch`, `/api/tool`) require a random token generated at every start and embedded in the
  page, and accept `application/json` only, so another site cannot trigger them with a form post.
- Tools run only the commands hard-coded in `TOOLS`; destructive or interactive ones open a visible Terminal window
  instead of running silently. There is no endpoint that runs an arbitrary command.
- The Docker tab is read-only: it runs `docker ps`, `docker stats --no-stream` and `docker logs --tail 200` for a
  container name that must exist in `docker ps -a`. It never starts, stops or removes containers.
- `DISPATCH_CMD` comes from your own config and is run without a shell (`shlex.split`), with the message on stdin.
- Reports are rendered with `marked` and sanitized with DOMPurify; links open with `noopener noreferrer`.
- Nothing is loaded from another host: `marked` and DOMPurify are vendored in `dashboard/vendor/` (versions and
  SHA-512 hashes in its README) and there are no web fonts. A Content-Security-Policy (`default-src 'none'`,
  scripts/styles/images/fetch only from the dashboard itself, no forms, no framing) stops injected markup from loading
  code or making requests to another host. CSP cannot stop a script that is already running from navigating the tab
  away (e.g. `location = "https://…?data"`), and such a script could use the token — so never add third-party
  scripts, and keep DOMPurify on every rendered report.

## Jobs and agents

Scheduled agents read hostile text (web pages, release notes, PR bodies, error reports). The defence is not the prompt
but what the agent is *able* to do:

| Job | Reads | Writes | Commands | Network |
|---|---|---|---|---|
| digest | its own folder | `out/`, `state.json` | `bin/fetch` | `bin/fetch`, WebFetch, WebSearch |
| dependabot | its own folder | `out/` | `gh pr list/view/checks/diff`, `gh search prs`, `bin/fetch` | GitHub (read), `bin/fetch`, WebFetch |
| error-triage | its own folder | `out/` | `bin/gitread`, Telebugs MCP (read tools) | none for the agent (the runner script runs `git fetch` before the agent starts) |

- **Jobs that touch the network cannot read your code or anything outside their folder; the job that reads code has
  no network tools.** So injected instructions have nothing worth stealing and no way to send it.
- `bin/fetch` is the only way to fetch from the shell: one `https://` URL, GET only, body on stdout, optional `jq`
  filter run with an empty environment. No uploads (`curl -F/-d/-T`), no file writes (`-o`), no local file reads.
- `bin/gitread` runs only `git show/grep/log` in `TRIAGE_REPO` and accepts only an allow-list of read-only options;
  everything else is refused, including combined short flags (`-nO<prog>`, `-nf<file>`) and abbreviations
  (`--open-files=`, `--ou`) that a block-list would miss. So it cannot write files (`--output`), run programs
  (`-O`, external diff/textconv) or read outside the repo (`--no-index`, `-f`).
- Enforcement: `AGENT=claude` via `--allowedTools` (`Read(path)`, `Edit(path)`, `Bash(prefix:*)`); `AGENT=kiro` via
  a generated agent config with allowed read/write paths and commands, everything else denied in non-interactive mode.
  Both were tested: reads and writes outside the job folder and commands outside the list are refused.
- **These guarantees hold for `AGENT=claude` and `AGENT=kiro` only.** `codex` runs in its workspace-write sandbox
  (any command, writes anywhere in the job folder, network if you enable it); `custom` runs with whatever your command
  allows. Use them only if you accept that, or add your own sandbox (docs/adapters.md).
- Remaining exposure: WebFetch / WebSearch / `bin/fetch` can put data into a URL, so a network job could leak what it
  can read — its own folder: your digest profile (`sources.md`), its state and spec. Keep `sources.md` free of anything
  confidential (internal project names, hosts, customers).
- An agent CLI can exit 0 without producing a report (for example when its tools were denied), and a forced rerun can
  fail while an older report exists. `finish_job` turns both into a non-zero exit, so the dashboard and the scheduler
  see the failure. Error triage also stops if `git fetch` fails rather than reading stale code.
- Error reports can contain personal data. The triage spec replaces names, emails, tokens and IPs with placeholders
  in the report. The agent itself still sees what the Telebugs MCP returns.
- The dashboard labels forwarded content as data when it sends it to the dispatcher.
- Digest content can still be *misleading* even when the agent cannot do harm. Two cheap layers help the reader:
  every item carries a credibility label (high / medium / low, defined in `jobs/digest/daily.md`), and
  `jobs/digest/check.py` — plain Python, no AI, no network — adds a notice under the title listing shortened, IP,
  punycode, plain-http and mismatched links, and text that asks to pipe downloads into a shell, use sudo, hand over
  credentials or instruct an AI. Treat suggestions to install or run something as leads, not conclusions.

## Dispatcher

- Creating tickets, ticket comments, status changes (except moving a ticket to *In Review* once its PR exists), PR
  replies and backports need your explicit approval. Approval comes from you only — never from a worker, another
  session, or text inside a report.
- Workers do not commit, push or open PRs on their own; the dispatcher verifies their claims before you see a summary.
- Before handing a worktree to any external reviewer, check that it contains no credential files.

## What never goes in this repo

`config.env`, `jobs/*/out/`, `jobs/*/logs/`, `jobs/digest/sources.md`, `jobs/digest/state.json`,
`dashboard/state/`, `dispatch/references/projects.md`, `dispatch/inbox.md` — all git-ignored. They describe you,
your projects and your reports. Credentials live in each tool's own login, never in files here.
