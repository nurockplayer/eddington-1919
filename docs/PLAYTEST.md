# 試玩與驗證紀錄

## 第二輪 · 基特的六秒

2026-12-21，從 `d2a88701` 接續。Opus 5.5 分別實作海上航路和分歧書信，整合時串起目鏡、敲擊、存檔、手繪紙片與倫敦結尾。玩法見[基特的六秒](CAMPAIGN.md#基特的六秒)。

### 留給盲玩的三個問題

1. 在第四張海圖經過紅旗後，玩家會因為什麼改變航向？開過三閃燈再退一更，能不能看懂哪條航跡會留下來？
2. 一月做過的約定，在雲散開的那一刻還記得嗎？記下第一次想交出目鏡的時機，以及當時還剩幾張底片。
3. 雨後先讓玩家自己翻完信，再問基特看見什麼、自己帶回了哪些證據。留意玩家能否說出這兩件事的差別。

### 本輪實測

| 範圍 | 結果 |
| --- | --- |
| [關卡重播](../tools/fieldtest/check.sh) | 79 個畫面狀態，0 排版警告、0 失敗。覆蓋兩個方向的海圖、繞道、略過、耗盡煤、退一更與重畫。另跑四個種子共 28 組工作臺、光學校準和 19 幅版畫 |
| [六秒與雲勢](../v3/campaign/test_totality.gd) | 三組天候的雲隙、整段厚雲、曝光中拒絕交接、中途收回、阻止第二次交接及最後不足六秒均通過。讓鏡不會新增底片 |
| [接續](../v3/campaign/test_resume.gd) | 八次重建場景均通過。滑鼠交出目鏡兩秒後存檔，讀回再走四秒，基特只看到雲。玩家稍後仍能拍到可用底片。測試依遊戲時鐘走到雲隙，計入厚雲中的自動加速 |
| [圖層校樣](../tools/fieldtest/proofs.sh) | 輸出 24 張圖，0 排版警告。由 Godot 的二維繪圖指令重繪海圖、亮珠、日冕、六秒倒數和分歧書信。以平色代替 3D 天空，未涵蓋完整操作列 |
| [Mac 成品](../tools/fieldtest/archive.sh) | 已驗簽並冷啟動，讀取七個工作臺與 19 幅版畫。另從獨立目錄載入成品 PCK，跑完五幕、重拍和空片匣發報。活動段 1,070 次輸入，兩張底片完成量測，0 失敗 |

工作區匯入資源後，可用下列兩項短測試重現。其餘指令見[驗證與匯出](CAMPAIGN.md#驗證與匯出)。

```sh
tachi-run --host --cpu --memory 1800m -- bash tools/fieldtest/check.sh
tachi-run --host --cpu --memory 1750m -- bash tools/fieldtest/proofs.sh
```

本輪電腦使用中，GPU 工作時段未開放。[Metal 擷取](../tools/fieldtest/capture.sh)已新增三閃燈、讓鏡與復光前的檢查點，待實機重跑。下方的四模型分段試玩、97 張畫面和效能數值均屬第一輪。兩輪都尚未量到真人首次通關時間，60～90 分鐘仍是設計目標。

## 《愛丁頓觀測隊》五幕遠征試玩與改版

2026-12-21，五幕版，試玩起點 `5d9a5fb8`。遊玩方式和存檔位置見[五幕遠征](CAMPAIGN.md)。

### 最值得保留的是「再試一格」

劍橋那兩顆星在 150° 和 60° 都沒套進去，舊版兩次都顯示 0/13。後一次只差一格。這一格能不能讓人想親手轉下去，是本輪四個工作臺共同的設計問題。改版保留原有判定，讓玩家看見自己上一步改變了什麼，並讓後面的同伴記得玩家做過的事。

| 試玩者與範圍 | 親手操作時遇見的事 | 交給 Opus 5.5 的四項實作 |
| --- | --- | --- |
| GPT-6.3-Astra，劍橋，14 次輸入，第一張圖核對成功 | 兩次 0/13 看不出遠近，角色在沒有翻面鍵時就問紙有沒有放反 | [星圖](../v3/campaign/cambridge.gd)圈出同一對星，鉛筆保留前一格，長短兩條線可比對。硬幣挪開才露出下張要看的壓痕 |
| AGY（Antigravity）上的 Gemini 4 Neon，大西洋，60 次輸入，到第 5 節星測 | 星星擦邊仍是零分，撞礁提示蓋住字，舵未回正和煤量變動都難察覺 | [航海](../v3/campaign/voyage.gd)加上貼近程度、船舵與下一更餘煤。遇浪要取捨，四次靠港能補救。受潮狀態跟到登陸及信中 |
| Fable 5.2，島上，26 次輸入，到第 3 節開場 | 正負號難辨，讀完配重表就能靠心算解題，換錘後筆記卻失準 | [機座](../v3/campaign/island.gd)推過才記下移動方向與格數，舊紀錄能被推翻。鎖偏就亮燈試光。最後的配法決定助手先擺鏡或壓沙包 |
| Opus 5.5，倫敦，39 次輸入，進入第 3 張圖 | 夾錯看不出是證據不足還是互相矛盾，成功就直接跳頁 | [幻燈](../v3/campaign/hearing.gd)保留夾取痕跡，讓會場點出另一個可能的解釋。投影後停留，後三輪可選答法，回答會被引述 |

各模型先自行決定按鍵，透過 Godot 實際關卡取得回應。試玩工具以固定情境重播，畫面由繪圖指令近似重建。Fable 的預覽遇到空白 JSON，當時只能依遊戲文字與另外兩張靜態圖判斷，因而捨棄了「沒有錘名和選取框」這項推論。島上實作者另操作舊版至第四關，確認大偏移時氣泡會貼在邊緣。工具現只讀指定的 `frame.json`，也印出單字標記。

四項實作分開交付，由一處整合存檔、滑鼠、鍵盤、手把和書信。保留精確配平與原始觀測判定，沒有把試錯轉成隱藏扣分。這四段是 AI 分段試玩，無法估計真人首輪時長或樂趣。

### 美術改動

八組信件共用[十九幅新繪的套色版畫](../tools/campaign_art/README.md)。以月色、黃銅和朱紅貫穿場景。看得見艾許比先押下的數字、海上分開的兩份清單和上岸接箱的人。選擇直接寫進版畫預留的位置。一月的信封到十一月仍有原來的鉛筆字。空片匣有自己的頁面。原有立體場景、配樂和量測儀器繼續使用。

### 下輪怎麼重現

需要已匯入資源的 Godot 專案。單關預覽使用 macOS 與 Swift。每人使用獨立代號，後續按鍵會接續該代號、該關的歷史。第二行應看到 60°、0/13、兩條線縮短。第三行應鎖定星對。

```sh
bash tools/fieldtest/play.sh player1 cambridge reset right enter
bash tools/fieldtest/play.sh player1 cambridge h t h 'left*6' enter
bash tools/fieldtest/play.sh player1 cambridge left enter
```

七個代號是 `cambridge`、`voyage`、`island`、`laboratory`、`variables`、`signals` 和 `hearing`。鍵名見 [record.gd](../tools/fieldtest/record.gd)。輸出在 `build/ink/player1/`，與玩家存檔分開。單關模式只用來判斷操作與回饋，動畫、字型、3D 與完整操作列仍需看真機。

| 檢查 | 本輪觀察 | 何時使用 |
| --- | --- | --- |
| [短測試](../tools/fieldtest/check.sh) | 重播 67 個狀態，排版警告和失敗均為 0。四個種子各走七個工作臺，另查校準片和 19 幅版畫 | 每次改稿。保留原本走錯的路，包括撞礁、撤銷用煤、退一更再進港與放錯玻片。重疊檢查是文字框近似值 |
| [接續測試](../v3/campaign/test_resume.gd) | 七個位置重建場景，逐項比對遊戲狀態。涵蓋未確認的海上選擇、曝光中、顯影到一半、測微器和另一種結局 | 變更存檔、選項或轉場 |
| [Metal 實機](../tools/fieldtest/capture.sh) | M2 Pro，1600 × 900，97 張畫面。營地遠景取暖機後 120 個間隔，中位 9.97 ms，第 95 百分位 12.89 ms。只代表該鏡頭 | 版面、美術與效能。這一步抓到角秒字形缺失，已換字型重拍 |
| [匯出後驗收](../tools/fieldtest/archive.sh) | 檢查簽章、啟動場景和測試檔排除。獨立目錄載入成品 PCK，再掛入外部測試。活動段 1,070 次輸入，通關、重拍、空片匣發報均通過 | 每次交付。另由打包腳本冷啟動真正的程式，讀取七個工作臺和所有版畫 |

```sh
tachi-run --host --cpu --memory 1800m -- bash tools/fieldtest/check.sh
job-run --id "edd-frames-$(date +%s)" -- tachi-run --heavy --host --gpu --memory 3250m --est 5m -- bash tools/fieldtest/capture.sh
# APP 指向 package_macos.sh 輸出的 Eddington1919.app
job-run --id "edd-archive-$(date +%s)" -- tachi-run --host --cpu --memory 2800m --est 5m -- bash tools/fieldtest/archive.sh "$APP"
```

快速試玩時曾在退出後遺留音訊，已延長 Dummy 音訊驅動的清理時間，重跑沒有再報此錯。Metal 關閉時仍報 7 個 Texture RID 未釋放，先前的短篇基準也有同一警告。尚未確認成因或是否會隨重玩累積。

### 下一輪真人試玩

讓第一次玩的人自行拿起星盤，先不要示範。記下他第一次失手後指向哪兩顆星，有沒有理由決定下一格往哪轉。遇浪後問「如果剛才留煤，現在船上會有什麼不同？」到倫敦再問「哪張片讓你改變說法？」若只能背出鍵名，下一次就改畫面上的證據。最後用工作簿分幕時間與玩家自述，核對 60～90 分鐘目標，另記哪些段落想主動重玩、哪些只想趕快結束。

## v3 macOS 本機試玩版

**試玩版**（2026-12-13 21:36 JST，commit `92a9788172174cbef246b45fd297876eb5637555`）

`/Volumes/KIOXIA/eddington-1919-cache/builds/20261213-2136/Eddington1919.app`

在 Finder 打開上面的 App，就會進入 v3 標題畫面「雲層之後」。選「開始遠征」（Begin Expedition），從 Act I 開始。已有進度時，標題的「繼續」（Continue）會從上次記錄的那一幕開頭接續。若在幕間日誌開著時離開，下次「繼續」會直接從下一幕開頭開始。

### 可以從頭玩到尾的流程

1. **Act I・劍橋** — 打開天文台圓頂，完成觀測。
2. **Act II・大西洋航程** — 在船艙的星圖上用分規量距，完成比對。
3. **Act III・普林西比島** — 觀察日食，在全食期間開合片匣擋板曝光，等到第三接觸。這一幕的日誌會列出實際曝光的底片及各張的透光率。
4. **Act IV・劍橋暗房** — 在工作台換片、比對星像並量出偏折。幕間日誌會記下你的量測值。
5. **Act V・倫敦伯靈頓府** — 送入玻片，結果板會顯示暗房留下的讀數。結尾可開「遠征日誌」看第五幕，也可選「返回標題」（Return to Title）。回到標題後選「繼續」，會從第五幕開頭重進倫敦，保留量測值。

第一至第四幕完成後，選該幕的「繼續」會翻開剛完成的那一幕的遠征日誌。可以翻頁回看，選「合上日誌」後就會進入下一幕。

### 真人試玩：**尚未進行（ABSENT）**

目前沒有 v3 真人試玩紀錄。這份 App 已通過 PCK 檢查與無頭啟動驗證，確認能到 v3 標題和 Act I 劍橋入口。五幕流程依據程式及[既有驗收紀錄](design/ART_V3.md)整理。

1. 日誌第一次翻開時，能看懂它記的是哪一幕、讀清楚第三幕的透光率，並找到「合上日誌」嗎？
2. 第三幕全食開始和雲變薄時，能否看出何時該開、何時該關片匣擋板？提示來得及嗎？
3. 分別用鍵鼠和手把試過星圖、暗房工作台與日誌後，哪一步最難找到可操作的位置或按鈕？
4. 從結尾返回標題再選「繼續」，實際回到的位置符合預期嗎？在倫敦能認出自己在暗房量出的數字嗎？

### 重新匯出

在專案根目錄執行以下指令。全新的 worktree 請先用 `tachi-run --host --memory 4g -- godot --headless --path . --import` 匯入資源。macOS 匯出需要與本機 Godot 版本相符的匯出模板。

```sh
tachi-run --host --memory 4g -- tools/perf/build_macos.sh
```

指令使用 `macOS` 匯出預設，檢查 PCK 是否排除根目錄的 `tools/` 和 `tests/`，並用無頭模式驗證打包後的標題畫面與 Act I 劍橋入口。完成後，在 Finder 開啟 `/Volumes/KIOXIA/eddington-1919-cache/builds/<YYYYmmdd-HHMM>/Eddington1919.app`，資料夾名稱採 JST。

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
