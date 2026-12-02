# daily-ops

一個在本機執行的單頁 dashboard：收集 AI agent 排程產出的報告，並且可以把任何一段報告一鍵交給 **dispatcher** agent 處理。

[English](README.md)

![Dashboard 示範：總覽、技術小報、即時顯示 PR 狀態的 Dependabot 週報、把錯誤整理的一段交給 dispatcher、切換主題](docs/dashboard-demo.gif)

*畫面中的資料皆為虛構。*

- **總覽**：AI 方案用量（Claude Code、Kiro）、機器狀態（macOS 用 Mole）、Homebrew 可更新項目、dispatch worktree 容量、排程執行結果、各整合的連線狀態，以及幾個安全的 Mac 小工具按鈕。
- **Docker**：只讀檢視所有容器的狀態、健康檢查、port、CPU／記憶體、compose 專案，可看最後 200 行 log。
- **五種主題**：Neon Sunset（跟著系統深淺色）、Light、Dark、Cyberpunk、Shinobi，每個主題有自己的 logo 與分頁圖示，從頁首切換。
- **每日／每週技術小報**：依你列的來源，整理你技術棧的資安公告、你在用的工具新版本、熱門專案與長文。每一則標示可信度（高／中／低），報告最上面另有不經過 AI 的檢查，標出可疑連結與「要你執行指令」的內容。
- **Dependabot 週報**：每週把 open 的 Dependabot PR 分成「可合併／需 review／被擋」，並即時顯示是否已合併。
- **錯誤整理**：每天整理前一天 Telebugs 的錯誤，並對照程式碼找原因。
- **交給 dispatcher**：選取報告中的一段，送到常駐的 dispatcher session。問題類只查證說明，工作類會先整理、等你同意才動。
- **Dispatch skill**：dispatcher 遵循的流程：每張票一個 worktree、交給 worker agent、獨立驗證、PR review 留言分類、收尾。

dashboard 和排程都在你的電腦上執行：沒有雲端服務、不需要註冊 daily-ops 帳號、不回傳任何資料，只用 Python 標準函式庫。選用的模組會用到你本來就有的登入（AI CLI、`gh`、Telebugs），排程也會抓公開網頁。

## 快速開始：讓你的 AI 幫你設定

clone 下來後，在這個資料夾開你的 coding agent（Claude Code、Codex 等），對它說：

> 讀 AGENTS.md，幫我設定好。

[`AGENTS.md`](AGENTS.md) 是寫給 AI 看的設定流程：它會問你幾個問題、檢查需要的工具、寫好設定檔、每個工作先試跑一次、啟動 dashboard、裝好排程。動到這個資料夾以外的東西前，都會先問你。

## 快速開始：手動

```bash
cp config.example.env config.env                         # 選 AGENT、要開的模組、排程時間
cp jobs/digest/sources.example.md jobs/digest/sources.md # 描述你自己和你的技術棧
JOB_FORCE=1 bash jobs/digest/run.sh daily                # 產出第一份小報
python3 dashboard/server.py                              # 打開 http://127.0.0.1:8765
bash scheduling/install-launchd.sh --dry-run             # macOS：先看內容，確認後拿掉 --dry-run 再跑
```

## 需要的工具

| 用途 | 需要 |
|---|---|
| 全部 | macOS（主要）、Linux 或 Windows（[見下方](#windows)）、Python 3.10 以上、`jq`、一個 agent CLI（`claude`、`kiro-cli`、`codex`，或任何能讀 prompt 的 CLI） |
| Dependabot 週報 | [GitHub CLI](https://cli.github.com)，並先 `gh auth login` |
| 錯誤整理 | [Telebugs](https://telebugs.com)，並把它的 MCP server 接到你的 agent |
| Dispatcher | 任何 agent；參考實作用 [herdr](https://herdr.dev)（可選） |
| Docker 頁籤 | Docker CLI 與執行中的 daemon（可選） |
| Mac 小工具與健康卡片 | [Mole](https://github.com/tw93/Mole)（`mo`）、Homebrew（可選） |

請把 repo 放在沒有空格的路徑（例如 `~/code/daily-ops`）：Claude Code 的允許規則比對不到加了引號的路徑，排程會無法執行 `bin/fetch`／`bin/gitread`。

### Windows

在 Git Bash（[Git for Windows](https://gitforwindows.org)）裡執行；`python3`、`jq`（`winget install jqlang.jq`）和你的 agent CLI 要在它的 `PATH` 上。只有 Mac 才有的部分（launchd、Mole 小工具與健康卡片、Homebrew）會自動隱藏。

- `TZ`：Git Bash 不認得 IANA 時區名稱，請用 POSIX 格式，例如 UTC+8 寫成 `TZ=CST-8`。
- `DISPATCH_CMD`：前面要指定 Git Bash，例如 `"'C:/Program Files/Git/usr/bin/bash.exe' dispatch/adapters/inbox.sh"`。
- 排程：用工作排程器，見 [`scheduling/windows-tasks.example.ps1`](scheduling/windows-tasks.example.ps1)。

## 架構

```mermaid
flowchart LR
  subgraph Night["每天早上（launchd / cron）"]
    J["jobs/*/run.sh"] -->|prompt| A["Agent CLI<br/>claude / kiro / codex"]
    A -->|markdown| O[("jobs/*/out/*.md")]
  end
  O --> S["Dashboard<br/>127.0.0.1"]
  You((你)) -->|閱讀、選取段落| S
  S -->|交給 dispatcher| D["Dispatcher session"]
  You -->|票號或任務| D
  D -->|每張票一個 worktree + 一個 worker| W1["Worker A"]
  D --> W2["Worker B"]
  W1 -->|回報：改了哪些檔、測試結果| D
  W2 -->|回報| D
  D -->|驗證後的摘要，等你同意| You
```

每個排程工作是一支 shell script：把 prompt 交給 agent CLI，產出 markdown 存到 `jobs/<job>/out/`。dashboard 只讀這些檔案；「交給 dispatcher」則是把文字送進你指定的指令。換 agent、加新工作、換掉 dispatcher 都不會互相影響，細節見 [`docs/architecture.md`](docs/architecture.md)。

### Dispatcher 怎麼運作

你開著一個常駐的 **dispatcher** agent session。丟給它一個票號（或一段任務描述、或 dashboard 上選取的段落），它會替這張票開一個 git worktree，在裡面啟動一個 **worker** agent session，並交代範圍：票上的要做的事與驗收條件、這個 repo 的規則，以及停手點（不 commit、不 push、不改票）。worker 回報後，dispatcher 把回報當成「主張」而不是證據：自己重跑測試、逐條對照驗收條件，必要時請另一個模型獨立 review，確認後才給你摘要。由你 commit、開 PR；dispatcher 接著看 CI、把每一條 bot review 留言查證後再分類，merge 後收掉 worktree。任何會寫到你電腦以外的動作，都要等你明確同意。完整流程與時序圖見 [`dispatch/README.md`](dispatch/README.md)。

![Dispatcher 示範：把任務交給 dispatcher，worker 在專案 space 的 worktree 分頁自動啟動、補測試並修好問題，dispatcher 自己驗證後回報](docs/dispatcher-demo.gif)

*示範專案為虛構，在 Windows 上以 [herdr](https://herdr.dev) 錄製。*

## 安全

只聽 localhost、檢查 Host header、寫入動作需要每次啟動產生的 token、不載入第三方腳本、小工具只能跑寫死的指令，所有報告內容都當成不可信的資料。用 `AGENT=claude` 或 `AGENT=kiro` 時，排程只能讀自己的資料夾、只能寫自己的報告、只能跑白名單上的唯讀指令；`codex`／`custom` 則靠它們自己的沙箱。修改 server 前請先讀 [`docs/security.md`](docs/security.md)。

## 授權

MIT
