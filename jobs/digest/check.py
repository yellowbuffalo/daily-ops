#!/usr/bin/env python3
"""Mechanical safety check for a digest report (no AI, no network).

Usage: python3 check.py <report.md> <sources.md> [--lang=zh]

Runs after the agent wrote the report and adds a short notice at the top of the report:
- risky link forms: shorteners, raw IP addresses, punycode (look-alike) domains, plain http://
- link text that names one domain while the link goes to another
- text that asks the reader to pipe a download into a shell, use sudo, hand over credentials,
  or that tries to give the AI instructions ("ignore previous instructions")

Links to sites outside sources.md and a small list of well-known sources are listed separately as information
(trending items link to many legitimate blogs). The notice is advisory: nothing is removed, the job does not fail. Rerunning replaces the old notice.
"""

import re
import sys
from urllib.parse import urlparse

if sys.version_info < (3, 10):
    sys.exit(f"daily-ops needs Python 3.10+ (this is {sys.version.split()[0]}); put a newer python3 first in PATH")

KNOWN = {
    "github.com", "api.github.com", "raw.githubusercontent.com", "docs.github.com", "github.blog",
    "news.ycombinator.com", "hn.algolia.com", "reddit.com", "www.reddit.com", "old.reddit.com",
    "nvd.nist.gov", "cve.org", "www.cve.org", "osv.dev", "pypi.org", "www.npmjs.com", "npmjs.com",
    "simonwillison.net", "www.latent.space", "latent.space",
}
SHORTENERS = {"bit.ly", "t.co", "tinyurl.com", "goo.gl", "ow.ly", "is.gd", "buff.ly", "rebrand.ly", "cutt.ly"}
# host may be a bracketed IPv6 literal; the rest stops at whitespace, quotes, brackets or markdown punctuation
URL = re.compile(r"https?://(?:\[[0-9A-Fa-f:.]+\]|[^\s)<>\[\]\"'`/])+[^\s)<>\]\"'`]*")
MD_LINK = re.compile(r"\[([^\]]+)\]\((https?://[^)\s]+)\)")
RISKY_TEXT = [
    (re.compile(r"(curl|wget)\b[^\n|]*\|\s*(sudo\s+)?(ba|z)?sh\b", re.I), "pipe-to-shell"),
    (re.compile(r"\bbase64\s+(-d|--decode)\b[^\n]*\|", re.I), "decode-and-run"),
    (re.compile(r"\bsudo\s+\S", re.I), "sudo"),
    (re.compile(r"ignore (all |any )?(previous|prior|above) (instructions|prompts)", re.I), "injection"),
    (re.compile(r"\b(as an ai|you are an ai|ai agent[:,])", re.I), "injection"),
    (re.compile(r"(paste|enter|send|share)\s+(your|the)\s+(api[ -]?key|token|password|secret|credentials)", re.I), "credentials"),
    (re.compile(r"(貼上|輸入|提供|傳送).{0,6}(token|金鑰|密碼|憑證|API ?key)", re.I), "credentials"),
    (re.compile(r"(忽略|無視).{0,6}(之前|先前|上面).{0,4}(指示|指令)"), "injection"),
]
TEXT = {
    "en": {
        "head": "Automated check",
        "ok": "passed: {n} links, all from your sources or well-known sites; no risky instructions.",
        "warn": "verify before acting on these:",
        "info": "{n} link(s) go to sites outside sources.md (usually the original article); check the address before logging in or downloading:",
        "shortener": "shortened link (destination hidden)",
        "ip": "link to a raw IP address",
        "malformed": "malformed link (cannot be parsed)",
        "puny": "punycode domain (possible look-alike)",
        "http": "unencrypted http:// link",
        "mismatch": "link text says {text} but goes to {host}",
        "pipe-to-shell": "tells you to pipe a download into a shell",
        "decode-and-run": "decodes and runs hidden content",
        "sudo": "asks for sudo",
        "injection": "text that tries to instruct an AI",
        "credentials": "asks for a token, key or password",
    },
    "zh": {
        "head": "自動檢查",
        "ok": "通過：{n} 個連結都來自你的來源清單或常見網站，沒有可疑指令。",
        "warn": "下列項目請先查證再動手：",
        "info": "有 {n} 個連結不在 sources.md 的來源清單（多半是熱門文章的原文網站），登入或下載前先確認網址：",
        "shortener": "短網址（看不到實際目的地）",
        "ip": "連到 IP 位址",
        "malformed": "格式錯誤、無法解析的連結",
        "puny": "punycode 網域（可能是仿冒網域）",
        "http": "未加密的 http:// 連結",
        "mismatch": "連結文字寫 {text}，實際連到 {host}",
        "pipe-to-shell": "要你把下載內容直接交給 shell 執行",
        "decode-and-run": "解碼後執行隱藏內容",
        "sudo": "要求 sudo",
        "injection": "試圖對 AI 下指令的文字",
        "credentials": "要你提供 token、金鑰或密碼",
    },
}
MARK_START = "<!-- auto-check:start -->"
MARK_END = "<!-- auto-check:end -->"


def host_of(url: str) -> str | None:
    """Lower-case host, or None when the URL cannot be parsed (reported as malformed, never a crash)."""
    try:
        return (urlparse(url).hostname or "").lower()
    except ValueError:
        return None


def source_domains(sources: str) -> set[str]:
    hosts = {h for h in (host_of(u) for u in URL.findall(sources)) if h}
    words = re.findall(r"\b([a-z0-9-]+(?:\.[a-z0-9-]+)+\.[a-z]{2,}|[a-z0-9-]+\.[a-z]{2,})\b", sources.lower())
    return {h for h in hosts | set(words) if h}


def allowed(host: str, known: set[str]) -> bool:
    return any(host == k or host.endswith("." + k) for k in known)


def check(report: str, sources: str) -> tuple[list[str], list[str]]:
    """Return (risky findings, unknown-site links). Unknown sites are usually just the original article."""
    known = KNOWN | source_domains(sources)
    risky: list[tuple[str, str]] = []
    unknown: list[str] = []

    def add(kind: str, detail: str) -> None:
        if (kind, detail) not in risky:
            risky.append((kind, detail))

    for url in dict.fromkeys(URL.findall(report)):
        host = host_of(url)
        if host is None:
            add("malformed", url)
            continue
        if not host:
            continue
        if url.startswith("http://"):
            add("http", url)
        if re.fullmatch(r"[\d.]+|[0-9a-f:]*:[0-9a-f:]*", host):  # IPv4, or IPv6 (urlparse drops the brackets)
            add("ip", url)
        elif "xn--" in host:
            add("puny", url)
        elif host in SHORTENERS:
            add("shortener", url)
        elif not allowed(host, known):
            unknown.append(url)
    for text, url in MD_LINK.findall(report):
        named = re.search(r"\b([a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,})\b", text.lower())
        host = host_of(url) or ""
        if named and host and not allowed(host, {named.group(1)}) and not allowed(named.group(1), {host}):
            add("mismatch", f"{named.group(1)}|{host}")
    for line in report.splitlines():
        kinds = list(dict.fromkeys(kind for pattern, kind in RISKY_TEXT if pattern.search(line)))
        if kinds:
            add("+".join(kinds), line.strip().replace("`", "'")[:160])
    return [f"{k}\t{d}" for k, d in risky], unknown


def render(risky: list[str], unknown: list[str], n_links: int, lang: str) -> str:
    t = TEXT[lang]
    lines = [MARK_START]
    if not risky and not unknown:
        lines.append(f"> ✅ **{t['head']}** {t['ok'].format(n=n_links)}")
    if risky:
        lines.append(f"> ⚠️ **{t['head']}** {t['warn']}")
        for item in risky:
            kind, detail = item.split("\t", 1)
            if kind == "mismatch":
                text, host = detail.split("|", 1)
                lines.append(f"> - {t['mismatch'].format(text=text, host=host)}")
            else:
                reason = "、".join(t[k] for k in kind.split("+")) if lang == "zh" else "; ".join(t[k] for k in kind.split("+"))
                lines.append(f"> - {reason}: `{detail}`")
    if unknown:
        if risky:
            lines.append(">")
        lines.append(f"> ℹ️ {t['info'].format(n=len(unknown))}")
        for url in unknown:
            lines.append(f"> - {url}")
    lines.append(MARK_END)
    return "\n".join(lines) + "\n\n"


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--lang=")]
    lang = "zh" if "--lang=zh" in sys.argv else "en"
    if len(args) < 2:
        sys.exit(__doc__)
    report_path, sources_path = args[0], args[1]
    report = open(report_path, encoding="utf-8").read()
    report = re.sub(re.escape(MARK_START) + r".*?" + re.escape(MARK_END) + r"\n*", "", report, flags=re.S)
    try:
        sources = open(sources_path, encoding="utf-8").read()
    except OSError:
        sources = ""
    risky, unknown = check(report, sources)
    notice = render(risky, unknown, len(set(URL.findall(report))), lang)
    # Keep the report's H1 title first, put the notice right under it.
    m = re.match(r"(# [^\n]*\n+)", report)
    head, body = (m.group(1), report[m.end():]) if m else ("", report)
    with open(report_path, "w", encoding="utf-8") as f:
        f.write(head + notice + body)
    print(f"auto-check: {len(risky)} risky, {len(unknown)} link(s) outside sources.md")


if __name__ == "__main__":
    main()
