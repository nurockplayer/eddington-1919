# 遠征隊書簡的十九幅套色版畫

`prints.cpp` 直接用 Core Graphics 畫輪廓、刻線、紙紋與墨色，以 Core Text 排郵戳和印字。每一幅有獨立構圖與固定亂數種子。程式不讀底圖、不連網，遊戲則直接讀取版庫中的成品。信封上的預測、改口與底片數由 `album.gd` 依本局紀錄再畫上去。

在有 Xcode 命令列工具的 macOS，可從專案根目錄重印全部十九張。系統需有 Baskerville Italic 和 Courier Bold。不同 macOS 版本的字型和 JPEG 編碼可能有微小差別。

```sh
bash tools/campaign_art/build.sh
godot --headless --editor --path . --import
bash tools/fieldtest/check.sh
```

輸出是 `v3/campaign/prints/` 下的 1600 × 1106 JPEG。改稿時用 800 × 553 點座標，原點在左上角。請保留一月、十一月信封左下的書寫空間，並檢查正常和放大兩種顯示比例。空片匣與有片匣的書信各用一圖，單一流程只會看到其中一頁。

## 目鏡日冕

另以 `bash tools/campaign_art/corona.sh` 產出 `v3/campaign/corona.png`。這張圖的半徑基準是 200 像素，中心在 (800, 800)。`corona.cpp` 以彎曲的流線、細絲和局部日珥描繪日冕。遊戲依鏡頭視角、追蹤誤差和當下雲量繪製，初現和復光時的亮珠由 `totality.gd` 即時疊加。重建後要在 Godot 匯入，執行 `bash tools/fieldtest/proofs.sh` 可查看平面校樣。
