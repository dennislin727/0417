# 下一則對話 AI：請從這裡開工（複製下方「---」內整段到使用者訊息即可）

---

你是接手 **Godot 4** 專案 **`D:\2026monsterroad\新遊戲專案`** 的實作 AI。

### 新人版 3 行口訣（先背）

1. `.tscn` 不硬綁 `AnimatedSprite2D.animation = ...`（可替換資源角色一律走資料驅動）。
2. 播放動畫前先 `sprite_frames` 檢查，再 `has_animation(anim_name)`，最後才 `play(anim_name)`。
3. 遇到 `There is no animation with name ...`：先查場景序列化，再查資源命名，最後查流程邏輯。

### 工作區與路徑（必讀）

1. **唯一要改、要跑、要提交程式與場景的專案根目錄**  
   `D:\2026monsterroad\新遊戲專案\`  
   專案入口：`project.godot`，主執行場景為 `res://scenes/MainMenuScene.tscn`。

2. **架構債務與扳平手冊（你的主任務說明書）**  
   必讀：`D:\2026monsterroad\新遊戲專案\ARCHITECTURE_REBALANCE_PLAYBOOK.md`  
   內含：與參考專案鐵則對照、`MainShell`+`SubViewport` 與 `/root` Autoload 的結構說明、**20** 個 Autoload 清單（含 `EconomySignals`／`StageSignals`／`BattleSignals`／`ProgressionSignals`／`AnalyticsHub`）、`SignalBus` 與分域總線說明、**§八 可勾選技術債 checklist**（**8.1～8.6 含 §8.3 分域已完成**）。接手後請先讀 playbook **§七、附錄 A～E** 與 `docs/SIGNAL_BUS_INTEGRATION.md` 再動工。

3. **參考專案（唯讀，禁止當工作區或改檔）**  
   路徑：`D:\2026monsterroad\參考\`（與 `新遊戲專案` **同層**，不是子目錄）。  
   強制規則：`D:\2026monsterroad\參考\READ_ONLY_給Cursor與AI.md`  
   用途：對照「大模式誰蓋誰、誰能互動」、轉場、Locker 等穩定做法；**只讀、不 merge、不在此目錄內重構**。

4. **使用者根目錄**  
   `D:\2026monsterroad\` 下可能還有其他資料夾；**除非使用者明確指定，否則只動 `新遊戲專案`**。

### 動畫名防雷（開工前必讀）

- 工程硬規範：`ARCHITECTURE.md` **§F-1 `AnimatedSprite2D 動畫名防雷`**
- 設計側規範：`DESIGN_BIBLE.md` **12.2.1 `AnimatedSprite2D 安全規範`**
- 同框／座標系相關：`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` + `ARCHITECTURE.md` **§E-6 / §E-6.1**
- 原則：不在 `.tscn` 硬綁固定 `animation`；播放前必做 `has_animation` 防護；先查場景序列化再查流程邏輯。

### 專案現況摘要（30 秒版）

- **主殼**：`MainShell` 五個分頁；各分頁內容經 **`SubViewport`（360×640）** 載入。多數 **Autoload UI（如 `NpcDialoguePresenter`）掛在 `/root`**，與 SubViewport 內世界**不同子樹** → 疊圖／輸入／暗層必須遵守 playbook 的契約說明。
- **序章／對話**：`managers/PresentationDirector.gd`（root `CanvasLayer` 出口）；`managers/NpcDialoguePresenter.gd`（Wake、眼皮、媽媽→嘟嘟串接）；台詞資料 `data/dialogue/opening_homestead_prologue.tres`；`managers/DialogueIds.gd`；`scripts/ui/MainShell.gd` 聽 `dialogue_completed`（`opening_doodoo`）做教學箭頭。
- **全域訊號**：分域見 `managers/EconomySignals.gd`、`StageSignals.gd`、`BattleSignals.gd`、`ProgressionSignals.gd`；`managers/AnalyticsHub.gd` 僅訂閱養成訊號（成就／遙測雛形，release no-op；debug 預設靜音，設 **`MR_ANALYTICS_HUB_LOG=1`** 才印）；`managers/SignalBus.gd` 承載導航／對話／存檔等。改動前先看 playbook §四與 `docs/SIGNAL_BUS_INTEGRATION.md`。

### 建議你開工後的第一步

1. 讀完 `ARCHITECTURE_REBALANCE_PLAYBOOK.md` 全文（至少 §零～§八與附錄）。  
2. **§八 主線**：8.1～8.6 已完成；**§8.3** 已做 **`EconomySignals`、`StageSignals`、`BattleSignals`、`ProgressionSignals`** 分域（導航／對話／存檔等仍用 `SignalBus`）。  
3. 依使用者指令執行功能；改全螢幕 UI 時遵守 `docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` 與 `PresentationDirector`；訊號改接 `docs/SIGNAL_BUS_INTEGRATION.md` 對應總線。

### 與使用者協作時

- 大改前**小步提交**；不要一次改動過多無關檔案。  
- 若設計規格與 playbook 衝突，**以 `DESIGN_BIBLE.md` 等設計檔為準**，playbook 描述的是工程現況與債務。

---

（以上區塊可整段複製給下一則對話的 AI 作為第一則訊息。）
