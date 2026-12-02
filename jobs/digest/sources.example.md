# Digest sources and watch list

Shared by the daily and weekly digest. Copy this file to `sources.md` (git-ignored) and
personalize it — this is the only file you need to change to retarget the digest.

The digest job reads the internet and can read this file, so keep it free of anything confidential:
describe your stack in public terms (languages, packages, services), not internal project names, hosts or customers.

## Reader

<!-- Describe yourself in two or three lines. Example: -->
Software engineer working on backend services (Python), cloud data pipelines and a few Linux hosts.
Wants technical news only: how tools work, what changed, what it means for daily work.
No stock prices, funding rounds or company gossip.

## Tools I use (report notable releases)

- AI coding tools: Claude Code, OpenAI Codex CLI, Gemini CLI
- Python tooling: ruff, uv, pytest
- CLIs: gh

GitHub releases (atom feeds):
- https://github.com/anthropics/claude-code/releases.atom
- https://github.com/openai/codex/releases.atom
- https://github.com/google-gemini/gemini-cli/releases.atom
- https://github.com/astral-sh/ruff/releases.atom
- https://github.com/astral-sh/uv/releases.atom
- https://github.com/cli/cli/releases.atom

## My stack (report CVEs, advisories, breaking changes)

<!-- List the packages and services you run. Example: -->
- Python packages: fastapi, celery, redis, pydantic, sqlalchemy
- Services: nginx, PostgreSQL, Redis, Ubuntu LTS
- How to check: GitHub Security Advisories
  (`bin/fetch "https://api.github.com/advisories?ecosystem=pip&affects=<package>"`, one query per package),
  plus the vendors' security pages.

## Trending

- Hacker News via the Algolia API:
  `https://hn.algolia.com/api/v1/search?tags=story&numericFilters=created_at_i>{24h ago},points>150`
  (weekly: 7 days, points>300)
- GitHub Trending (daily / weekly), AI-agent, CLI, terminal and developer-tool repos only
- Reddit weekly top (weekly digest only): r/programming, r/LocalLLaMA, r/ClaudeAI

## Skills, MCP servers, plugins (weekly)

- Official agent skill / plugin marketplaces of the tools above
- New entries in "awesome" lists for agent tools and MCP servers
- Judge by star growth, discussion and maintenance activity; say what it could do for the reader

## Long reads (weekly)

- Simon Willison (simonwillison.net)
- Engineering blogs and changelogs of the AI labs and cloud providers you use
- Latent Space
