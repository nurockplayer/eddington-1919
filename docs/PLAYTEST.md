# 試玩與驗證紀錄

## v3 macOS 本機試玩版

在專案根目錄執行以下指令。全新的 worktree 請先用 `tachi-run --host --memory 4g -- godot --headless --path . --import` 匯入資源。macOS 匯出需要與本機 Godot 版本相符的匯出模板。

```sh
tachi-run --host --memory 4g -- tools/perf/build_macos.sh
```

指令使用 `macOS` 匯出預設，檢查 PCK 是否排除開發工具，並用無頭模式驗證打包後的標題畫面與 Act I 劍橋入口。完成後，在 Finder 開啟 `/Volumes/KIOXIA/eddington-1919-cache/builds/<YYYYmmdd-HHMM>/Eddington1919.app`，資料夾名稱採 JST。

## v0.1 — 第一個可玩切片（2026-10-19，Opus 5.5）

**環境**：Godot 4.7.2.stable.official（Homebrew），macOS（Apple M2 Pro，Metal 4，Forward+），1600×900。

### 真人試玩：**尚未進行（ABSENT）**
目前沒有任何人親手玩過。下面的內容全部來自自動化測試，**不能取代真人試玩**。最需要真人回答的問題：
1. 全食時能否靠肉眼看出「雲正在變薄」，並在雲縫期間開始與停止曝光？（目前只用機器人調校過。）
2. 準備倒數 150 秒（對話時暫停）會不會太寬鬆或太緊？
3. 底片檢視器裡，星點數、霧和拖線能不能讓人「看圖選片」，而不是看數字？
4. 判斷與回應是否公允，有沒有說教感？Eddington 的語氣是否可信？
5. 整體時長（預估 6–10 分鐘）與重玩意願。

### 自動化驗證（實際執行過的）

**預設 E2E 是 headless：`tachi-run --heavy --host -- ./tools/e2e_headless.sh`。** 它依序跑完六條路線（一次只跑一個 Godot，各有 wall-clock 上限），最後印出 route / seed / ending / evidence / score / stuck / cue checks / wall / exit 表格，任何一條失敗就以非零結束。單獨一條路線用 `tachi-run --host -- godot --headless --path . --fixed-fps 60 -- <route args>`。`--always-on-top --fixed-fps 60 --shots=DIR` 只在需要看畫面或截圖時使用（Owner 的 windowed-run rule，見 [HANDOFF](HANDOFF.md)）。

2026-10-25 連跑兩次，結果完全相同（fixed-fps headless 具決定性；表為其中一次，時間取自 `/usr/bin/time`、不含等鎖，會隨機器負載變動）：

| route | seed | ending | evidence | score | stuck | cue checks | wall | exit |
|---|---|---|---|---|---|---|---|---|
| autoplay careful | 77 | 雲層之後的希望 | favors_e | 4 | 0 | pass | 4.61s | 0 |
| autoplay rushed | 515 | 過早的宣告 | none | 0 | 0 | n/a | 3.29s | 0 |
| autoplay cherry | 4242 | 不完整的判斷 | favors_e | 3 | 0 | n/a | 4.14s | 0 |
| prologue honest | 77 | ENDING | favors_e | 4 | n/a | pass | 6.23s | 0 |
| prologue tidy | 78 | PREP | none | -1 | n/a | n/a | 3.60s | 0 |
| prologue accuse | 79 | PREP | none | -1 | n/a | n/a | 5.36s | 0 |

執行器要求每條路線到達它視窗版對應的終點階段（autoplay 三條與 prologue honest 為 `ENDING`，tidy/accuse 依既有契約停在 `PREP`），並把 phase timeout、卡住、cue 檢查失敗、缺少結局或分數都算失敗。

| 檢查 | 指令 | 結果 |
|---|---|---|
| 邏輯測試（雲層決定性、雲縫、曝光後果、拖線偏差、證據分類、評分組合、審查回歸） | `tachi-run --host -- godot --headless --path . --script res://tests/test_sim.gd` | **155 checks, 0 failures** |
| 端到端：careful（完成全部準備、只在雲縫曝光、按品質選片、電報 HOPEFUL） | `tachi-run --heavy --host -- ./tools/e2e_headless.sh`（或 `tachi-run --host -- godot --headless --path . --fixed-fps 60 -- --autoplay=careful --seed=77`） | 通關，結局「雲層之後的希望」，合併 1.37″ ± 0.21″（favors_e），卡住 0 次 |
| 暫停 | （careful 流程中） | 對話中按 Esc 會暫停；暫停時按 E 不會推進對話；再按 Esc 繼續 ✓ |
| 重玩「新的天空」 | （careful 結尾按鈕） | 重新載入，回到標題，種子 77 → 新種子 ✓（headless 亦同） |
| 端到端：rushed（跳過準備、無視雲層連續長曝光、全選、電報 CONFIRMED + 日冕理由） | `--autoplay=rushed --seed=515`（headless，見上表） | 通關，只有 4 張底片，星像拖線、起霧，結局「過早的宣告」，分數 0 |
| 端到端：cherry（先漏掉一張好片，看到數值後才補回） | `--autoplay=cherry --seed=4242`（headless，見上表） | 通關，Eddington 指出「看過數值之後又改了選擇」，結局「不完整的判斷」，分數 3 |
| 即時速度（speed=1） | `--autoplay=careful --seed=77 --speed=1` | 機器人約 178 秒走完（準備 33 秒＋全食 121 秒＋夜晚約 20 秒）。真人閱讀對話與探索的時間未計入 |
| macOS 匯出 | `godot --headless --path . --export-release "macOS" build/Eddington1919-macOS.zip` | 產生 universal `.app`（ad-hoc 簽章，約 60 MB），實際啟動 600 幀無腳本錯誤。匯出版排除 `tests/`，所以**匯出版沒有跑完整的自動化流程** |

機器人用的是真實輸入事件：按鍵移動與互動、Input actions、對話數字鍵、對底片檢視器做滑鼠點擊。它不是直接呼叫遊戲函式（只有一個例外：標題按鈕點擊失敗時的備援，最終版本沒有用到）。結果 JSON 在 [docs/playtest/](playtest/)。

### 獨立審查
- **Codex（gpt-6-astra，唯讀、全新 session）**：第一輪「REQUEST CHANGES」，提出 1 個 P1、8 個 P2 問題，全部修正於 `f107a85`。修正後的複審結果見 Issue #1。

### 截圖（自動化流程擷取）
| | |
|---|---|
| ![抵達](playtest/01-arrival.jpg) 抵達 Roça Sundy 觀測站 | ![簡報](playtest/02-briefing.jpg) Eddington 簡報 |
| ![定天鏡](playtest/03-coelostat.jpg) 協助 Cottingham 上發條 | ![雲縫](playtest/04-totality-gap.jpg) 全食：雲縫中露出日冕，喊「開始」 |
| ![厚雲](playtest/05-totality-cloud.jpg) 全食：厚雲中只剩一團光暈 | ![草率的底片](playtest/06-plates-rushed.jpg) 草率曝光：霧、拖線、不足五顆星 |
| ![細心的底片](playtest/07-plates-careful.jpg) 細心曝光：量測圖 | ![結局](playtest/08-ending-cherry.jpg) 結局：Eddington 指出選片問題 |

### 已知限制
- 美術全用基本幾何體，人物是方塊人，沒有動畫。
- 沒有配樂，只有程式產生的節拍器、快門與環境聲。
- 量測模型為示意，數值不是 1919 年的資料。
- 全食的雲縫判讀與難度只經過機器人調校。
- 匯出版只在這台 Apple Silicon Mac 上啟動過，Intel Mac、Windows 與 Linux 都未測。
