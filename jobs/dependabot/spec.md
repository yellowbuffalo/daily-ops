# Dependabot report: rules and format

Goal: on Monday morning, see at a glance which Dependabot PRs are safe to merge, which need a look, and which are blocked.

## Classification

Parse the version change from the PR title (`bump <package> from <old> to <new>`).
`build(deps-dev)` in the title means a development-only dependency.

| Situation | Recommendation |
|---|---|
| Dev-only dependency (linters, test tools), any bump | Safe to merge |
| Patch bump | Safe to merge |
| Minor bump on a non-core package | Safe to merge |
| Minor bump on a core runtime package (config `DEPENDABOT_CORE_PACKAGES`) | Needs review |
| Major bump on any package | Needs review |
| Failing CI, merge conflict, or a dependency constraint violation (below) | Blocked |
| Two PRs bump the same package | Keep the newer one; mark the older as superseded |

### Checks for every PR

1. `mergeable` is `MERGEABLE` and `mergeStateStatus` is `CLEAN` or `UNSTABLE`. `UNKNOWN` right after listing is common: query that PR again before judging.
2. No check in `statusCheckRollup` concluded `FAILURE`.
3. **Lock-file constraints.** Look at `gh pr diff`. Dependabot sometimes changes only one entry of a lock file while another
   locked package caps that version (for example a library requiring `somepkg<6.5` while the PR moves `somepkg` to 8.x).
   CI that installs from the lock file will still pass. If you find such a cap, mark the PR **Blocked** and quote the constraint.
4. If one PR's lock file already contains another PR's change, say so: merging the first makes the second redundant.

## Format (markdown)

```
# Dependabot report YYYY-Www

One-line summary: N safe to merge, N need review, N blocked.

| PR | Repo | Package | Version | Type | CI | Recommendation | Reason |
|---|---|---|---|---|---|---|---|
| [#123](https://github.com/<owner>/<repo>/pull/123) | <owner>/<repo> | pkg | 1.2.3 → 1.2.4 | patch | ✅ | Safe to merge | one sentence |

## Needs review / blocked

### #<n> <package> <old> → <new>
- What to check
- Possible impact (mark unverified inference as such)
- Suggested next step
```

- Order rows: blocked, needs review, safe to merge.
- No open Dependabot PRs: write "No open Dependabot PRs" and an empty table.
