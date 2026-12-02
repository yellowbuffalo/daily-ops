# Dispatch

A workflow for running one **dispatcher** agent session that hands tickets to **worker** agent sessions, each in its own
git worktree, and verifies their work before anything reaches a PR.

| File | What it is |
|---|---|
| `SKILL.md` | The dispatch workflow (steps 1–8). Agent-agnostic; herdr commands are shown as the reference runner |
| `dispatcher-agent.md` | System prompt for the long-running dispatcher session |
| `references/projects.example.md` | Per-repo settings; copy to `references/projects.md` |
| `adapters/herdr.sh` | Dashboard → dispatcher: types the message into the herdr pane of your dispatcher |
| `adapters/inbox.sh` | Dashboard → dispatcher for any agent: appends to `dispatch/inbox.md` |

## How a ticket flows

```mermaid
sequenceDiagram
  autonumber
  actor You
  participant D as Dispatcher
  participant T as Issue tracker
  participant W as Worker (own worktree)
  participant R as Second model (optional)
  participant GH as GitHub

  You->>D: ticket id / task / dashboard item
  D->>T: read scope + acceptance criteria
  Note over D,You: new ticket? show a draft, create only after your OK
  D->>D: check capacity (max 2 worktrees), git worktree add
  D->>W: start session + brief (scope, repo rules, stop line)
  W->>W: implement, run tests
  W-->>D: report: changed files, test numbers, open questions
  D->>D: re-run verification, check every acceptance criterion
  D->>R: read-only review of the diff
  R-->>D: findings (each verified before it counts)
  D-->>You: summary + suggested ticket comment
  You->>W: commit, open PR
  D->>T: move ticket to In Review
  GH-->>D: CI result, bot review comments
  D-->>You: each comment classified: real issue / false positive / judgement call
  You->>GH: merge (and approve any replies or ticket updates)
  D->>D: clean up worktree and worker session
```

The worker writes the code; the dispatcher only reads, verifies and reports. Ticket comments, status changes other
than *In Review*, PR replies and backports always wait for your explicit approval.

## Install

**Claude Code** (reference setup):

```bash
mkdir -p ~/.claude/skills/dispatch/references ~/.claude/agents
cp dispatch/SKILL.md ~/.claude/skills/dispatch/SKILL.md
cp dispatch/references/projects.example.md ~/.claude/skills/dispatch/references/projects.md   # then edit
cp dispatch/dispatcher-agent.md ~/.claude/agents/dispatcher.md
claude --agent dispatcher -n dispatcher
```

**Other agents**: point the agent at `dispatch/SKILL.md` (e.g. reference it from your agent's instruction file, or
paste it as the session's system prompt) and keep `references/projects.md` next to it.

## Runners

The skill needs something that can start an agent session in a folder, send it text, and list running sessions.
[herdr](https://herdr.dev) does all three from the command line and is used in the examples.
Without a runner, open a terminal per worktree and paste the brief yourself; everything else stays the same.

## Dashboard hook

Set `DISPATCH_CMD` in `config.env`. The dashboard pipes the message to the command's stdin:

```
DISPATCH_CMD="dispatch/adapters/herdr.sh"   # or dispatch/adapters/inbox.sh
```

Any executable that reads stdin works, e.g. a script that posts to your own chat bot.
