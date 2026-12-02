# Projects

Copy to `projects.md` (git-ignored) and add one section per repo the dispatcher may work in.
The dispatch skill reads the section of the repo before every ticket.

## example-api

| Field | Value |
|---|---|
| Repo path | `~/code/example-api` |
| Worktree root | `~/worktrees/example-api/` |
| Base branch | `develop` (hotfixes are backported to `main`) |
| Title prefix | `[API]` |
| Verify | `ruff check . && ruff format --check .`; `pytest -q` (report pass/fail counts) |

House rules (copied into every worker brief):

- Untracked credential-like files in the repo root (`*.json` keys, `.env`): never read, commit or delete them.
- The frontend lives in another repo: read it with `gh` only, never modify it.
- Updated docs end with a "Last updated" line; change only that line.
