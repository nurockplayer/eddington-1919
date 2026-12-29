# 愛丁頓觀測隊 · 林間試鏡

1919 年 5 月，普林西比島雨後。基特穿亞麻襯衫、戴扁帽，繫紅領巾，背負儀器。兩位作者各自建立 Kit 和 Forest 收藏集。兩個版本共用遊戲裡的素材來源、取景與布光，人物的轉頭幅度、服裝細節、植物與山徑配置則由各自決定。

- `opus.py` 由 Claude Opus 5.6 建立。
- `astra.py` 由 GPT-6.3-Astra 建立。
- `studio.py` 負責相同的燈光、攝影機、色彩管理、打包與渲染。
- `reopen.py` 重新載入兩份檔案，檢查外部圖片已打包、角色與森林均存在、攝影機和燈光設定相同。
- `compare.py` 將四張原始 PNG 內嵌到可離線開啟的比較頁面。左 A 為 Opus，右 B 為 Astra。

## 重現

以 Blender 5.3.1 從專案根目錄執行。輸出在 `build/canopy/`。需要保留舊的試鏡檔時，請改用不同的輸出名稱。一次執行一個 Blender 工作。每個版本的第一個參數指定原始碼，第二個指定輸出名稱。

```sh
blender -b --factory-startup -t 6 --python-exit-code 1 -P tools/canopy/studio.py -- opus Opus56 1440 20 save wide close
blender -b --factory-startup -t 6 --python-exit-code 1 -P tools/canopy/studio.py -- astra KitAstra 1440 20 save wide close
blender -b --factory-startup -t 6 --python-exit-code 1 -P tools/canopy/reopen.py -- build/canopy/Opus56.blend build/canopy/KitAstra.blend
python3 tools/canopy/compare.py build/canopy/Opus56 build/canopy/KitAstra build/canopy/Príncipe.html
```

攝影機感光面寬 36 mm，近景 70 mm，全景 32 mm。兩版共用棚布反射、海面補光、林間逆光與日光。Cycles CPU，AgX Medium High Contrast，最多取樣 20 次加降噪，供構圖與材質比較。每份場景另有 front、side、low 三台檢視攝影機。打開檔案後，在場景中指定要看的攝影機再渲染即可。

## 使用範圍

這是獨立的美術試作。沒有取代遊戲中的人物、骨架、植被或關卡。近景臉部沿用遊戲自製的正面人像圖集，斜側面的膚色和耳後髮際仍需獨立修整。場景使用 Blender 程序材質和高密度曲線，導入 Godot 前須做拓撲、烘焙、綁定、動畫及實機測試。素材來源見 [ridge 美術紀錄](../../v3/ridge/ART.md)。
