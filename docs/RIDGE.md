# 山雨之後 · 普林西比島

《愛丁頓觀測隊》的獨立第三人稱試玩關卡。山徑、洪水、吊橋與人物互動是遊戲創作，沒有重建歷史現場的地形。五月二十九日，你和基特護送四張玻璃底片回觀測棚。在營地校準反射光路後，進入原有的追蹤、日全食、復光、印樣和冬日回信。片匣狀況、器材和你對基特的回答會帶到觀測。山徑用七個臨時落腳點，離開關卡後不保存。五幕遠征仍使用自己的存檔。

## 操作

| 動作 | 鍵盤與滑鼠 | 手把 |
|---|---|---|
| 行走 | WASD 或方向鍵 | 左搖桿 |
| 環顧、回正 | 按住右鍵拖曳或 IJKL、Q | 右搖桿、RB |
| 起跳 | 空白鍵 | A |
| 攀爬、撿拾、操作 | E 或 Enter | X |
| 放慢、涉水、微調 | 按住 Shift | 按住 LB |
| 回到落腳點 | R | Y |
| 暫停、返回五幕封面 | Esc 後按 Tab | Start 後按 B |

從五幕版的劍橋封面按 G 或點「山雨之後」進入。到達觀測棚後，面對白紙，用移動鍵把光斑送進小銅環。調整追蹤鏡起，依照畫面下方的原版儀器鍵位進行。全食時按 H 或 RB 讓鏡。

<details><summary>過不了山路時</summary>

- 在兩側都有木樁的斷口起跳，向前跑。對岸邊緣還有一次由基特拉住的機會。
- 黃色標記在可攀爬的橫木上。靠近後按操作鍵。
- 左邊走木橋，水勢變強前就按住慢行。右邊跨斷階，第二塊石台可撿發條。拿發條會放棄遮光罩。
- 到吊橋左側的絞盤前。等白針進入銅色範圍，按一次，等下次再按。三下後等橋面放平。
- 第二次攀爬後放開慢行，一口氣跑到底。第二段棧道會在腳下崩解。
- 如果片匣受潮，在鏡架前先綁乾繩。乾繩讓受潮的額外換片時間從兩秒降到一秒。

</details>

## 開發與驗收

在匯入過素材的 Godot 4.7.2 專案開啟 `res://v3/ridge/trail.tscn`。使用原有五幕封裝腳本並設定 `EDD_RIDGE=1` 可製作直接從登島開始的獨立 Mac 版。保留預設值時仍以劍橋封面啟動。

`tools/ridge/crossing.gd` 從五幕封面送入鍵盤事件，實際走過山路。選 `EDD_ROUTE=high` 取發條，`low` 兩次故意失足再重試，`wet` 讓片匣進水、綁繩並婉拒承諾。到達營地後以時間步進完成四次拍攝。加速重播不能換算真人遊玩時間。從成品檢查時，將下方的 APP 設為腳本輸出的 .app 路徑。驗證會在空目錄讀取封裝的 PCK。若同目錄有冷啟動建立的劍橋存檔，受潮路線會使用副本並逐位元組比對。繪圖時段可用時，`bash tools/ridge/capture.sh high` 會在背景擷取同一條路的遊戲畫面。

```sh
tachi-run --host --cpu --memory 2200m -- env EDD_ROUTE=high EDD_TEST_DEADLINE=160 godot --headless --fixed-fps 60 --path . --script res://tools/ridge/crossing.gd
job-run --id "ridge-mac-$(date +%s)" -- tachi-run --host --cpu --memory 2900m --est 5m -- env EDD_RIDGE=1 bash v3/campaign/package_macos.sh
job-run --id "ridge-verify-$(date +%s)" -- tachi-run --host --cpu --memory 2600m --est 6m -- bash tools/ridge/verify.sh "$APP"
```

Metal 畫面取自 M2 Pro、Forward+、1440 × 810、關閉垂直同步的遊戲攝影機。重播以固定 60 Hz 模擬步進。日誌中的時間是山路渲染幀之間的實際間隔，未計入觀測階段，不宜換算為玩家的持續幀率。繪圖程序退出時仍會出現 7 個紋理 RID 未釋放的警告，先前的五幕版也有同一筆警告。

[材質來源](../v3/ridge/ART.md)　·　[遠征與觀測手冊](CAMPAIGN.md)
