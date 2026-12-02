#!/usr/bin/env python3
"""Turn a job's Claude tool rules into a Kiro agent config with the same limits.

Usage: python3 bin/kiro-agent.py <output.json> <rule> [<rule> ...]

Rule mapping (the same list each job passes to `agent_run`):
  Read / Glob / Grep        -> tools read, glob, grep (trusted)
  Read(/<abs path or glob>) -> read, only under toolsSettings.read.allowedPaths
  Edit(/<abs path or glob>) -> write, only under toolsSettings.write.allowedPaths
  Bash(<prefix>:*)          -> shell, only commands matching "<prefix>( .*)?" (toolsSettings.shell.allowedCommands)
  mcp__<server>__<tool>     -> @<server>/<tool> (the MCP server must be configured in Kiro with that name)
  WebFetch / WebSearch      -> web_fetch, web_search (trusted, read-only)

Writes and shell commands outside the lists are not trusted, so `kiro-cli chat --no-interactive` denies them.
"""

import json
import re
import sys

WEB = {"WebFetch": "web_fetch", "WebSearch": "web_search"}


def build(rules: list[str]) -> dict:
    tools: list[str] = []
    trusted: list[str] = []
    paths: list[str] = []
    read_paths: list[str] = []
    commands: list[str] = []
    for rule in rules:
        if rule in ("Read", "Glob", "Grep"):
            name = rule.lower()
            tools.append(name)
            trusted.append(name)
        elif m := re.fullmatch(r"Read\((.+)\)", rule):
            read_paths.append("/" + m.group(1).lstrip("/"))
        elif m := re.fullmatch(r"Edit\((.+)\)", rule):
            path = m.group(1)
            paths.append("/" + path.lstrip("/"))  # Claude's "//abs" means an absolute path
        elif m := re.fullmatch(r"Bash\((.+):\*\)", rule):
            commands.append(re.escape(m.group(1)) + r"( .*)?")
        elif rule.startswith("mcp__"):
            server, _, tool = rule[len("mcp__") :].partition("__")
            ref = f"@{server}/{tool}"
            tools.append(ref)
            trusted.append(ref)
        elif rule in WEB:
            tools.append(WEB[rule])
            trusted.append(WEB[rule])
        # unknown rules are dropped on purpose
    settings: dict = {}
    if read_paths:
        tools.append("read")
        settings["read"] = {"allowedPaths": read_paths}
    if paths:
        tools.append("write")
        settings["write"] = {"allowedPaths": paths}
    if commands:
        tools.append("shell")
        settings["shell"] = {"allowedCommands": commands}
    return {
        "name": "daily-ops-job",
        "description": "Scheduled daily-ops job: read anything, write only the job's report, run only listed commands",
        "prompt": None,
        "mcpServers": {},
        "tools": tools,
        "toolAliases": {},
        "allowedTools": trusted,
        "resources": [],
        "hooks": {},
        "toolsSettings": settings,
        "useLegacyMcpJson": True,
        "model": None,
    }


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    with open(sys.argv[1], "w", encoding="utf-8") as f:
        json.dump(build(sys.argv[2:]), f, indent=2)
