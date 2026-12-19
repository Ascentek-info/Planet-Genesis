# Planet Genesis

> **Ascentek.info**｜Curiosity & Discovery.　源於好奇，樂於探索。
> 獨立遊戲開發與創意實驗品牌。

一款放置型的星球生命演化遊戲（PC 原型，開發中）。你不能挑選要誕生什麼生命，只能增減一顆星球的元素與能量；生命會自己出現、分化、競爭、互相吞噬與滅絕。生命化學與物種都是遊戲內的虛構規則，不是真實科學。

## 宣傳影片

https://github.com/user-attachments/assets/d05c4f5f-3e50-400d-81b3-7083b4f98c35

## 遊戲畫面

![主選單](docs/images/title.png)

| 星球與干預 | 顯微視野 |
|---|---|
| ![星球畫面](docs/images/planet.png) | ![顯微視野](docs/images/micro.png) |

![演化樹與圖鑑](docs/images/tree.png)

## 作者的話
喜歡這類的東西，做了點研究，也因為 AI 所賜，能夠完成以前做不了的事情。創意的發展花了不少心力，也借鏡了不少 GitHub 上的研究參考。最後玩出來的這個版本，只能勉強算是 beta release。

也許用 AI 打造基本的程式只花了兩天，但研究始終是最耗費心力的事。希望能拋磚引玉，得到更多的創意激盪。

大家都想用最新的模型做出最炫的東西，我只想用最有效率的方式做出有用的東西，所以堅持全程只用 Claude Sonnet 5.5 來製作這個遊戲。

## 安裝與啟動
目前**沒有打包好的執行檔**，需要用免費的 Godot 引擎開啟原始碼。只在 Windows 上測試過；macOS、Linux 與手機未測試。

> **如果你有 AI 助手，讓它搞定就好。** 把下面這段貼給能在你電腦上執行指令的 AI（例如 Claude Code）：
> 「請幫我安裝並啟動這個遊戲：下載 Godot 4.8-stable 標準版和本專案，先執行一次 `godot --headless --path <專案資料夾> --import`，再用 `godot --path <專案資料夾>` 啟動。」

想自己動手，照這四步：

1. **下載 Godot**：到 [Godot 下載封存頁](https://godotengine.org/download/archive/) 選 **4.8-stable**，下載 Windows 的標準版（不是 .NET 版）。解壓縮後就能用，不需安裝。
2. **下載本遊戲**：按本頁上方綠色的 **Code → Download ZIP**，解壓縮到任一資料夾。
3. **匯入專案**：執行 Godot，按 **Import（匯入）**，選遊戲資料夾裡的 `project.godot`，再按 **Import & Edit（匯入並編輯）**。第一次會花一點時間匯入。
4. **開始玩**：編輯器打開後按 **F5**。

### 用 .bat 啟動（選用，Windows）
要先完成上面第 3 步一次，否則會出現找不到類別的錯誤。
- 遊戲：雙擊 `run_game.bat`（主選單：繼續／新建／設置／關於／離開）
- 生命實驗台（P0）：雙擊 `run_lab.bat`
- `.bat` 預設呼叫 PATH 裡的 `godot`；裝在別處的話，在專案根目錄建立 `godot_path.local.bat`，內容為 `set "GODOT=你的 Godot 執行檔完整路徑"`。

## 遊戲操作
### 開始
主選單按「新建」選一顆星球：隨機、類地海洋、高溫礦物、低溫冰封、冰下海洋、硫酸雲層、紅矮星風暴、甲烷湖衛星。第一次玩建議選類地海洋。有些星球不調整條件就長不出生命，有些有自己的長期威脅，放著不管生命會滅亡。

### 星球頁
- 上方：暫停／慢／正常／快／極快、音樂開關；右上「⋯ 選單」可存檔、回主選單、開新星球、離開。
- 左側：用 －／＋ 增減元素與能量（恆星光照、內部熱、輻射），每次 0.01，按住 Shift 為 0.05，下一個遊戲日生效。
- 右側：環境數值與事件紀錄。淡綠色區段是生命起源的適宜範圍。
- 中央：滾輪或右下角 ＋／－ 縮放。下方圖鑑卡用 ◀ ▶ 翻閱現存物種，可開關自動輪播。
- 右上角「⛶」或 F11：觀賞模式，只留星球並全螢幕，Esc 離開。

### 生命觀察頁
左側選物種。「個體」看單一生物與適應度；「顯微視野（族群）」看整群生物游動、分裂與吞噬，點任一個體可選取該物種。

### 演化樹・圖鑑頁
查看系譜，滅絕的物種也會保留；點物種看標本卡、耐受範圍與親代。

### 存檔
單一存檔槽，每 60 秒、回主選單、關閉視窗時自動存。Windows 位置：`%APPDATA%\Godot\app_userdata\Planet Genesis\saves`。

## 目前限制
- 只在 Windows 上測試；沒有打包好的執行檔。
- 遊戲關閉時星球不會演化（沒有離線結算）。
- 只有單細胞生命；多細胞與大型生物尚未製作。
- 舊版規則的存檔無法在新版讀取。

## 製作方式
程式、資料規則、音樂與著色器全部由 Anthropic 的 Claude Sonnet 5.5 撰寫，遊戲畫面由程式即時產生；方向、審美判斷與驗收由作者負責。過程見 [開發紀錄](docs/DEVELOPMENT_LOG.md) 與 [決策紀錄](docs/DECISIONS.md)。

## 開發與測試
在專案根目錄執行（`godot` 換成你的執行檔）。開視窗的兩個檢查不可加 `--headless`。

    godot --headless --path . --import
    godot --headless --path . -s res://tests/run_tests.gd
    godot --headless --path . -s res://tests/sim_tests.gd
    godot --path . -s res://tests/game_check.gd
    godot --path . -s res://tests/app_check.gd

規則在 `data/rules/`，模擬在 `src/simulation/`。早期原型紀錄見 [P0／P1 紀錄](docs/NOTES_P0_P1.md)。

## 研究參考與致謝
構想階段把下列作品列為研究方向，功勞屬於原作者。本專案**未使用它們的程式碼或素材**，遊戲中的生命化學與演化規則均為虛構。

- [Lenia](https://github.com/Chakazul/Lenia)（Chakazul）：自組織的微觀形態
- [Thrive](https://github.com/Revolutionary-Games/Thrive)（Revolutionary Games）：演化與環境適應
- [ALIEN](https://github.com/chrxh/alien)（chrxh）：人工生命、繁殖與突變
- [Particle Life](https://github.com/hunar4321/particle-life)（hunar4321）：粒子互動與程序化視覺
- [khem](https://github.com/funkybooboo/khem)（funkybooboo）：人工化學與元素規則
- [BlobWorks](https://github.com/agniiva/blobworks)（agniiva）：SDF 生物與程序化動畫
- [Procedural Pixel Creatures](https://github.com/idlerunner00/procedural-pixel-creatures)（idlerunner00）：基因驅動的 2D 生物
- [PET.EXE](https://github.com/lwansbrough/petexe)（lwansbrough）：基因與形態
- [PixelPlanets](https://github.com/Deep-Fold/PixelPlanets)（Deep-Fold）：2D 星球著色
- [Planet Generator](https://github.com/Hoimar/Planet-Generator)（Hoimar）：星球生成
- [Evolved Virtual Creatures](https://karlsims.com/evolved-virtual-creatures.html)（Karl Sims）：演化形態的研究先例
- 《紀念碑谷》（ustwo games）：音樂氛圍的靈感來源；本遊戲的曲子為原創，未使用其任何內容

遊戲引擎：[Godot Engine](https://godotengine.org)（MIT 授權）。

## 授權
原始碼公開供瀏覽與個人學習研究，可下載做個人、非商業試玩；**非開源授權**，保留所有權利。詳見 [LICENSE](LICENSE)。

## 意見與貢獻
歡迎開 [Issue](../../issues) 分享想法與回報問題，目前不接受 Pull Request。提供的意見視為同意本專案自由使用，詳見 [LICENSE](LICENSE)。

本專案按「現狀」提供，不負擔保責任。
