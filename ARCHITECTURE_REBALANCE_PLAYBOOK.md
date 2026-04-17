# 架構扳平手冊（給下一則對話的 AI 與維護者）

> **目的**：本檔是 `新遊戲專案` 的**架構債務盤點 + 扳平方向**，以「下一串對話能安全接手、逐步剷債」為唯一目標。  
> **範圍**：不取代 `DESIGN_BIBLE.md`／`ARCHITECTURE.md` 的設計規格；本檔專注 **工程結構、耦合點、與參考專案的對照**。

**導覽**：專案根目錄 [`README.md`](./README.md) 鏈結至此檔；給下一則 AI 的**可複製開場白**見 [`AI_SESSION_OPENING.md`](./AI_SESSION_OPENING.md)。

---

## 零、參考專案資料夾（極重要）

| 項目 | 說明 |
|------|------|
| **路徑** | `D:\2026monsterroad\參考\`（與 `新遊戲專案` **同層**，**不是** `新遊戲專案` 子目錄） |
| **性質** | 與 Gemini 協作的 **唯讀範本**，用來對照「大模式誰蓋誰、誰能互動」、轉場、封印／Live2D 等 **行為穩定度**。 |
| **鐵則** | **禁止**在 `參考\` 內改程式、重構、或當成 Cursor 的「主要工作區」。若要比對，請 **複製思路或檔名對照**，在 **`新遊戲專案\`** 內實作。 |
| **專案內備份說明** | `參考\` 根目錄另有 **`READ_ONLY_給Cursor與AI.md`**，請一併遵守。 |

**常見錯誤**：把 `參考` 當成要編譯的專案、或 merge 進 `新遊戲專案` → 會路徑錯亂、雙真相來源。

---

## 一、與「參考專案鐵則」對照（Omni-Protocol 精神）

| 原則 | 參考專案給人的感覺 | `新遊戲專案` 現況 | 扳平時要做的事（方向） |
|------|-------------------|-------------------|-------------------------|
| **誰蓋誰、誰能互動** | 大模式清楚（Locker／Overlay／Manager 分工） | **已有** `PresentationDirector`（root `CanvasLayer` 出口）；戰鬥內、結算 Dimmer 等仍可能各自實作 | 其餘全螢幕暗化／轉場／HUD 鎖定 **逐步** 只經此出口；長期可加 **InputMode** 仲裁 |
| **解耦、少硬編碼** | 數值集中（如 `GlobalBalance`），邏輯薄 | **有** `.tres`／`Resource`；序章台詞已外提至 `OpeningHomesteadPrologueData`；家園 demo 種子改 **export 旗標預設關** | 其餘文案 → `DialogueResource` 鏈；數值評估見 [`docs/DATA_AND_BALANCE.md`](./docs/DATA_AND_BALANCE.md) |
| **數據驅動** | 實體＝身分證 | 寵物、關卡、道具、作物等 **已有資料**；家園序章台詞 **已** 走 `data/dialogue/opening_homestead_prologue.tres` | 其餘 NPC 對話逐步改 `DialogueResource`；`dialogue_id` 常數見 `managers/DialogueIds.gd` |

---

## 二、專案骨架（執行時必須心裡有這張圖）

1. **入口**：`scenes/MainMenuScene.tscn` → 進入遊戲後 **`MainShell`**（五個分頁：戰鬥／寵物／家園／商店／系統）。  
2. **分頁內容**：`scripts/ui/MainShell.gd` 以 **`SubViewport`（360×640）** 載入各分頁場景（`WorldMapScene`、`PetUpgradeScene`、`HomesteadScene`、`ShopScene`、`SettingsScene`）。  
3. **關鍵結構事實**：  
   - **世界畫面（農場、地圖等）在 SubViewport 的子樹內**。  
   - **多數 Autoload 掛在 `/root` 下**，與 `MainShell` **同層**（例如 `PresentationDirector` 建立的對話用 `CanvasLayer`）。  
   - **結果**：「根層全螢幕 UI／暗層」與「Viewport 內的 NPC／農場」**不在同一座標／同一渲染子樹**，疊圖、點擊穿透、相機縮放 **必須有明文規則**，否則每加一個效果就踩雷。

**下一任 AI 任務提示**：任何「全螢幕對話／暗角／轉場」改動，先回答：**目標畫面在 SubViewport 內還是 root 上？** 再動手。

**繪製／輸入契約（§8.1 成文）**：詳見 [`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`](./docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md)（主殼安全區、layer 表、輸入、`CanvasLayer` 與 SubViewport 分層）。

---

## 三、Autoload 現況（`project.godot`）

目前 **20 個** Autoload（順序以 `project.godot` 為準）：

`SignalBus`、`EconomySignals`、`StageSignals`、`BattleSignals`、`ProgressionSignals`、`AnalyticsHub`、`GameFlow`、`SaveManager`、`StaminaManager`、`StageFlowService`、`StageRewardService`、`StageCatalog`、`DropResolver`、`BattleFlowRouter`、`TutorialManager`、`NpcManager`、`PresentationDirector`、`NpcDialoguePresenter`、`QuestManager`、`StaminaToastLayer`

**觀察**：

- **優點**：跨分頁呼叫方便。  
- **風險**：全域入口多，若無「模式堆疊」約束，容易各自加監聽、加 CanvasLayer、加暗角 → **隱性全域狀態機**。

**扳平方向**：新功能優先問「是否已有 Autoload 職責重疊？」；長期可考慮 **分域**（見第八點）。

---

## 四、`SignalBus`：事件總線（耦合熱點）

- **角色**：**經濟／關卡體力／戰鬥演出／寵物養成與家園展示刷新** 已拆至 **`EconomySignals`**、**`StageSignals`**、**`BattleSignals`**、**`ProgressionSignals`**；`managers/SignalBus.gd` 保留導航、對話、存檔等訊號。  
- **使用方式**：依域選對 Autoload（或 `get_node("/root/...")`）；見 [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md) 分工表。  
- **已知敏感鏈**：`dialogue_completed` 牽涉 **`MainShell`**（`opening_doodoo` 後切戰鬥＋箭頭）、**`NpcDialoguePresenter`**（內部 `await dialogue_completed`）、**`NpcDialogueUI`／`NpcManager`**（emit）等；**listener 表**見 [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md)。  
- **已併鏈**：`opening_mom` → `opening_doodoo` 改在 **`NpcDialoguePresenter`** 內 `await` 串接，**已移除** `DialogueFlowBridge` Autoload。

**風險**：新 listener 無文件 → 難追「誰在聽誰」、除錯時訊號順序不透明。

**扳平方向**：

- 維持 `SignalBus` 短期可行；**高頻訊號** `dialogue_completed`、`request_navigation` 已有 **註冊表** → [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md)。  
- **分域已完成**（`EconomySignals`、`StageSignals`、`BattleSignals`、`ProgressionSignals`）；中期可再拆其他域或改 **顯式 API**。

---

## 五、`GameFlow` vs 其它導航

- **`managers/GameFlow.gd`**：僅存 **pending 意圖**（分頁、地圖關卡、家園商店類型、進化焦點道具等），註解說明是為 **避免腳本循環引用** — 這是好的薄層。  
- **缺口**：實際「切分頁、清 SubViewport、教學箭頭」仍散在 **`MainShell`** 與各 UI；序章「媽媽→嘟嘟」對話鏈已收斂至 **`NpcDialoguePresenter`**。

**扳平方向**：  
「導航意圖」可繼續用 `GameFlow`；「**畫面模式／可互動範圍**」應收斂到 **單一 Presentation／Input 仲裁**（與第二點呼應）。

---

## 六、資料驅動：已有底子，劇情／教學尚未完全上車

**已有（範例路徑）**：

- `data/pets/*.tres`、`data/stages/*.tres`、`data/items/*.tres`、`data/farm/**/*.tres`、`data/monsters/*.tres`
- `data/configs/battle_config.tres`、`resources/*.gd`（`PetResource`、`StageResource`、`ItemResource`、`DialogueResource` 等）

**仍偏腳本或可再拆（舉例）**：

- 其它 NPC 對白、非序章鏈：仍可逐步改 **`DialogueResource`**。  
- `scripts/HomesteadScene.gd`：農場執行與 UI 仍同檔（日後可拆「家園執行層」）；demo 種子已改 **`grant_demo_seed_inventory` export（預設關）**。

**扳平順序建議**：

1. 先把 **對話 ID → 資料列** 外提（即使仍用簡單 Dictionary 檔也好）。  
2. 再讓 Presenter 只做 **await 步驟 + 呼叫 Presentation**（暗角、層級）。

---

## 七、資料夾邊界（`managers/` vs `scripts/ui/`）

- **`managers/`**：多為服務型 Autoload（存檔、關卡流、掉落、對話橋等）。  
- **`scripts/ui/`**：同時存在 **`NpcManager`、`QuestManager`、`TutorialManager`** 等 **也是 Autoload** 的腳本。

**問題**：「系統服務」與「UI 腳本」**物理目錄不一致**，新人／AI 易把新檔放錯、或重複造輪子。

**已定規則（§8.6）**：**新 Autoload 腳本一律放在 `managers/`**（與 `project.godot` 路徑一致）。  
既有在 `scripts/ui/` 的 Autoload（`TutorialManager`、`NpcManager`、`QuestManager`、`StaminaToastLayer`）**暫不搬**，下次集中搬遷時再批次處理。

**長期選項**：全部 Autoload 移入 `managers/autoload/`（需另開工單）。

---

## 八、技術債清單（建議剷除順序：成本低 → 依賴少）

以下順序給「下一則對話」當 **checklist**；每項完成後可在本檔自行打勾（複製一行 `[ ]` → `[x]`）。

### 8.1 SubViewport × Root Autoload 契約（最高優先理解成本）

- [x] 用 **一段文字或圖** 寫清：`MainShell` 的 `SubViewport` 與 `/root` 上 `CanvasLayer` 的 **繪製順序、輸入、安全區（底欄高度）**。→ [`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`](./docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md)  
- [x] 全螢幕對話／暗角：**預設應蓋住 SubViewport 還是只蓋內容區**，與底欄是否重疊 — 產品決策後寫入契約。→ 契約 §6：**現況＝整個視窗**；若改「僅內容區」須同步改程式與該檔。  
- [x] 任何新全螢幕 UI：**先標註 layer 與父節點**（root vs viewport 內）。→ 契約 §7 檢查清單。

### 8.2 單一「氛圍／呈現」出口（對照 `參考` 的 Locker／Overlay 精神）

- [x] 建立 **唯一** 管理呈現的節點（Autoload 或 `MainShell` 子節點，需團隊定案）。→ **`PresentationDirector`**（`managers/PresentationDirector.gd`）Autoload。  
- [x] 遷移：`NpcDialoguePresenter` 內 Wake／眼皮 layer 常數、日後其他 `Dimmer` — **逐步**改為呼叫該出口。→ 對話／Wake／眼皮層已改 `create_canvas_layer`；`StaminaToastLayer` 使用 `LAYER_TOAST`。  
- [x] 禁止（或強烈不建議）新功能直接 `CanvasLayer.new()` 掛 root 而不登記。→ 見 `PresentationDirector` 檔頭註解與契約 §7。

### 8.3 `SignalBus` 分域或文件化

- [x] 為 `dialogue_completed`、`request_navigation` 畫 **listener 表**（誰 connect、何時 disconnect）。→ [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md)  
- [x] 考慮拆：`EconomySignals`、`StageSignals` 等（**大改**，排在中後期）。→ 已新增 **`EconomySignals`、`StageSignals`、`BattleSignals`、`ProgressionSignals`** 並遷移 emit／connect；細表見 [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md)。

### 8.4 對話／教學鏈

- [x] `DialogueFlowBridge` 與 `MainShell._on_dialogue_completed_hint`：**是否可合併為單一「開場劇本步驟」**（資料驅動一步接一步）。→ **已移除** `DialogueFlowBridge`；嘟嘟段在 **`NpcDialoguePresenter`** 內 `await` 串接；`MainShell` 仍聽 `opening_doodoo` 做教學箭頭。  
- [x] 減少「同一 `dialogue_id` 字串散落多檔」的魔法字串（常數或表）。→ `managers/DialogueIds.gd`。

### 8.5 數值與文案外提

- [x] 序章字串 → 資料。→ `data/dialogue/opening_homestead_prologue.tres` + `OpeningHomesteadPrologueData`。  
- [x] 家園 demo 種子 → 開發用 flag 或 `debug` 區塊，預設關閉。→ `HomesteadScene.grant_demo_seed_inventory`（預設 `false`）。  
- [x] 評估是否需要 **`GlobalBalance` 類** 的單一數值表（名稱可不同）。→ 評估結論見 [`docs/DATA_AND_BALANCE.md`](./docs/DATA_AND_BALANCE.md)。

### 8.6 目錄規則

- [x] 寫一行 **Autoload 腳本必須放哪個資料夾**；舊檔 **分批搬** 或僅規定新檔。→ **新檔** 一律 `managers/`；舊的 `scripts/ui/` Autoload 保留至批次搬遷（見 **§七**）。

---

## 附錄 A：已知的關鍵檔案路徑（快速跳轉）

| 主題 | 路徑 |
|------|------|
| 主殼／分頁／SubViewport | `scenes/MainShell.tscn`、`scripts/ui/MainShell.gd` |
| 家園 | `scenes/HomesteadScene.tscn`、`scripts/HomesteadScene.gd` |
| 序章呈現＋Wake／眼皮 | `managers/NpcDialoguePresenter.gd` |
| 對話 UI prefab | `scenes/ui/NpcDialogueUI.tscn`、`scripts/ui/NpcDialogueUI.gd` |
| 序章台詞資料 | `data/dialogue/opening_homestead_prologue.tres`、`resources/OpeningHomesteadPrologueData.gd` |
| `dialogue_id` 常數 | `managers/DialogueIds.gd` |
| root 呈現層出口 | `managers/PresentationDirector.gd` |
| `SignalBus` 高頻訊號表 | `docs/SIGNAL_BUS_INTEGRATION.md` |
| 經濟訊號 | `managers/EconomySignals.gd` |
| 關卡／體力訊號 | `managers/StageSignals.gd` |
| 戰鬥演出訊號 | `managers/BattleSignals.gd` |
| 養成／家園展示刷新 | `managers/ProgressionSignals.gd` |
| 成就／遙測雛形（監聽 ProgressionSignals；`MR_ANALYTICS_HUB_LOG=1` 才在 debug 印 log） | `managers/AnalyticsHub.gd` |
| 其餘全域訊號 | `managers/SignalBus.gd` |
| 跨場意圖 | `managers/GameFlow.gd` |
| 存檔 | `managers/SaveManager.gd` |

---

## 附錄 B：本檔維護約定

- 大架構變更（例如引入 `PresentationDirector`）時：**更新本檔對應小節 + 附錄路徑**。  
- 若 `DESIGN_BIBLE` 與本檔衝突：**以設計規格檔為準**，本檔只描述「工程現況與債務」。

## 附錄 C：SubViewport × root `CanvasLayer` 契約（獨立文件）

- [`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`](./docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md) — 主殼安全區數值、已知 `layer`、輸入與全螢幕語意、新功能必填註記。

## 附錄 D：`SignalBus` 整合表

- [`docs/SIGNAL_BUS_INTEGRATION.md`](./docs/SIGNAL_BUS_INTEGRATION.md) — `dialogue_completed`、`request_navigation` 的 emit／connect／`await` 消費者。

## 附錄 E：數值／文案外提與 GlobalBalance 評估

- [`docs/DATA_AND_BALANCE.md`](./docs/DATA_AND_BALANCE.md) — 序章資料路徑、家園 demo 旗標、`GlobalBalance` 是否需要。

---

*本檔由架構審視對話整理；供 `新遊戲專案` 後續迭代使用。*
