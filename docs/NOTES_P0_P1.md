早期原型階段（2026-12-16）的紀錄，部分限制已在之後解決，以 README 為準。

# P0 生命生成器

## 操作
- 左側：親代基因。改任何一項，右邊的突變子代會重算。
- 突變／子代接手當親代／隨機生命／重設（回到該 seed 的預設基因）。
- 圖鑑畫法：切換博物學圖鑑上色。音樂：開關背景音樂；點生物聽牠的音型。
- 樣本牆：30～100 個隨機樣本或親代的突變樣本（靜態貼圖），點一下載入實驗台。
- 匯出參數：寫到 `user://exports/`（Windows：`%APPDATA%\Godot\app_userdata\Planet Genesis\exports`）並複製到剪貼簿。

## 測試（在專案根目錄）
    Godot_v4.8-stable_win64_console.exe --headless --path . --import
    Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tests/run_tests.gd
    Godot_v4.8-stable_win64_console.exe --path . -s res://tests/visual_check.gd   # 開視窗，截圖到 captures/

## P0 實測（2026-12-16，1440×860，關閉垂直同步）
| 項目 | 結果 |
|---|---|
| 邏輯測試 | 14 項通過 |
| 同基因重畫 | 像素完全相同（同一次執行、同一台機器） |
| 實驗台（2 隻即時動畫） | 平均 3.2 ms／幀，99 百分位 4.8 ms |
| 100 個樣本烘焙 | 約 0.19 秒 |
| 記憶體峰值（靜態） | 約 110 MB；顯示記憶體約 35 MB |
| CPU 外觀資料生成 | 約 0.06 ms／隻 |

## 已知限制
- 手機（iOS／Android）完全未匯出、未測試。
- 樣本牆是靜態圖；批量動畫未做、未驗證。
- 部分突變（只動色相、透明度或非外觀基因的組合）看起來很接近親代。
- 矽基只是角狀外形的候選畫法（虛構設定）。
- 代謝、溫度、氧化、繁殖等基因已儲存與突變，但要到 P1 才有作用。
- 尚無本機存檔（P3）、星球與演化模擬（P1／P2）。

## P1 演化核心（無畫面）
    Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tests/sim_tests.gd
    Godot_v4.8-stable_win64_console.exe --headless --path . -s res://tools/sim_report.gd -- 1 40   # seed、年數 → docs/P1_REPORT.md
規則在 `data/rules/sim_v1.json`。程式在 `src/simulation/`。

已知限制：分節體長期偏多（節數的取捨還壓不住漂移）；固定環境下的變化主要是競爭汰換；物種數常頂到上限 20。
