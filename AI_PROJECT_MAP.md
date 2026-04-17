# 怪物之路 — AI 協作專案地圖（給 Gemini / 其他 AI 用）

目的：當 **UI 在編輯器內異常、錯位、無法點擊** 或需跨腳本追線時，依本檔快速知道「該讀哪些檔、誰跟誰連動」，避免只改單一腳本卻破壞流程。

引擎：**Godot 4.x**，直式 **360×640**（設計解析度）。

---

## 1. 必讀契約（人類維護）

| 檔案 | 用途 |
|------|------|
| `ARCHITECTURE.md` | 五大鐵則、五個分域訊號 Autoload（`EconomySignals`／`StageSignals`／`BattleSignals`／`ProgressionSignals`）＋`SignalBus` 事件契約；**新增 signal／Resource 欄位須同步更新**。 |
| `DESIGN_BIBLE.md` | 設計規格與 UI / AnimatedSprite2D 基線；動畫名防雷見 **12.2.1**。 |
| `docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md` | `MainShell` SubViewport 與 root `CanvasLayer` 座標／輸入契約；NPC 同框必讀。 |
| `PROJECT_STATUS.md` | 各系統現況、已知問題、待辦與 ⚠️ 決策。 |
| `INTEGRATION_LOG.md` | 接縫紀錄（若與程式不一致，**以程式與 PROJECT_STATUS 為準**）。 |

**動畫名地雷快速索引（新）**

- 工程硬規範：`ARCHITECTURE.md` **§F-1 `AnimatedSprite2D 動畫名防雷`**
- 設計側規範：`DESIGN_BIBLE.md` **§12.2.1 `AnimatedSprite2D 安全規範`**
- 同框座標與立繪層：`ARCHITECTURE.md` **§E-6 / §E-6.1** + `docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`

---

## 2. Autoload（全域單例）一覽

在 `project.godot` 的 `[autoload]`。與 UI／流程最常互動：

| 名稱 | 腳本 | 備註 |
|------|------|------|
| `SignalBus` | `managers/SignalBus.gd` | 導航、對話／任務、存檔／設定等（**戰鬥演出**在 `BattleSignals`；**寵物養成／家園展示刷新**在 `ProgressionSignals`）；**禁止改名既有 signal**。 |
| `EconomySignals` | `managers/EconomySignals.gd` | `item_*`、`currency_changed`（見 `docs/SIGNAL_BUS_INTEGRATION.md`）。 |
| `StageSignals` | `managers/StageSignals.gd` | `stamina_*`、`stage_*`、`sweep_*`。 |
| `BattleSignals` | `managers/BattleSignals.gd` | `battle_weather_applied`、`battle_action_performed`、`ultimate_triggered`、`cc_interrupt_applied`。 |
| `ProgressionSignals` | `managers/ProgressionSignals.gd` | `pet_star_upgraded`、`pet_level_changed`、`pet_evolved`、`homestead_pet_refresh_requested`。 |
| `AnalyticsHub` | `managers/AnalyticsHub.gd` | 訂閱 **`ProgressionSignals`**（進化／升星／等級）；**release 無副作用**；debug 下僅 **`MR_ANALYTICS_HUB_LOG=1`** 時才印 log（預設靜音）。未來換 SDK 或成就表由此集中。 |
| `GameFlow` | `managers/GameFlow.gd` | 進 `MainShell` 前的預設 **tab**、家園 **商店彈窗類型**（避免腳本循環引用）。 |
| `SaveManager` | `managers/SaveManager.gd` | 存檔單一真相；體力、金幣、背包、寵物 roster（含 `essence_item_id`；**schema 4** 與 `PetResource.star_essence_item_id` 對齊）。 |
| `StageFlowService` | `managers/StageFlowService.gd` | 扣體力；發 **`StageSignals.stage_started`** 等；`save_requested` 仍走 `SignalBus`。 |
| `StageRewardService` | `managers/StageRewardService.gd` | 監聽 **`StageSignals.stage_cleared`**；發 **`EconomySignals.item_granted`**。 |
| `DropResolver` | `managers/DropResolver.gd` | 關卡掉落表隨機。 |
| `BattleFlowRouter` | `managers/BattleFlowRouter.gd` | 監聽 **`StageSignals.stage_started`** → 切換 `BattleScene` 並注入 `StageResource`；**不在此自動處理戰鬥結束轉場**（由戰鬥內 UI 負責）。 |
| `PresentationDirector` | `managers/PresentationDirector.gd` | root `CanvasLayer` 層級與建立出口（§8.2）。 |
| `StaminaToastLayer` | `scripts/ui/StaminaToastLayer.gd` | 體力不足簡易浮字（連 **`StageSignals.stamina_insufficient`**）。 |
| `NpcManager` | `scripts/ui/NpcManager.gd` | 對話觸發、紙娃娃請求等。 |
| `QuestManager` | `scripts/ui/QuestManager.gd` | 任務（骨架為主）。 |

---

## 3. 主殼 MainShell（分頁與子場景）

| 檔案 | 角色 |
|------|------|
| `scenes/MainShell.tscn` | 頂欄體力／金幣、**ContentHost**、底欄五按鈕。 |
| `scripts/ui/MainShell.gd` | `TabId`：戰鬥／寵物／家園／商店／系統；`_push_scene()` 將子場景掛入 **`MainShell.tscn` 內固定** 的 `%TabSubViewport`（360×640），與頂欄同為靜態排版。 |

**連動**：`GameFlow.consume_shell_tab()` / `request_homestead_shop()` 在進場時被讀取；子場景內用 `get_tree().current_scene` 可拿到 **MainShell**，`pop_to_home()` 可回到家園分頁。

---

## 4. 家園 HomesteadScene（農田／商店）

| 檔案 | 角色 |
|------|------|
| `scenes/HomesteadScene.tscn` | 版面：TopBar、`PetArea`、`FarmPanel`（內含 `FarmGrid`）、`BottomBar`、`ShopPopup`（`PopupPanel`）等。（**升星 UI 已不在此場景**；見 §5。） |
| `scripts/HomesteadScene.gd` | 綁定按鈕、商店彈窗動畫、**商店彈窗淡入應動內層 `ShopPopup/PopupMargin`**（勿對 `PopupPanel` 設 `modulate`，Window 系節點易報錯）；寵物外觀讀 `SaveManager.get_pet_roster()`，並監聽 **`ProgressionSignals`** 的 `homestead_pet_refresh_requested` 與 `pet_evolved` 以刷新展示寵。 |
| `scripts/FarmGrid.gd` | 農地格子、播種、成熟、`crop_became_ready`。 |
| `scripts/ShopManager.gd` | 配方、製作、`craft_completed`。 |

**與訊號總線**：**`ProgressionSignals.homestead_pet_refresh_requested`**；**`EconomySignals`**（`item_granted` / `item_consumed`）等。

---

## 5. 寵物分頁 PetUpgradeScene（背包／資訊／進化）

主場景：`scenes/PetUpgradeScene.tscn`（由 `MainShell` 寵物 tab 載入）。養成資料以 **`SaveManager.get_pet_roster()`** 為準；執行期寵物狀態由 **`EvolutionManager`**（場景內 `%PetEvolutionManager`）註冊。

| 檔案 | 角色 |
|------|------|
| `scripts/evolution/PetUpgradeScene.gd` | 子頁狀態機（背包／資訊／進化）、`ProgressionSignals.pet_star_upgraded`／`pet_level_changed` 刷新；**已移除**全螢幕「強化」overlay。 |
| `scenes/ui/PetBagView.tscn` + `PetBagView.gd` | 寵物列表／選槽進入資訊頁。 |
| `scenes/ui/PetDetailView.tscn` + `PetDetailView.gd` | **主升星入口**：精華持有／下一星需求（讀 `SaveManager` + `EvolutionManager.star_essence_costs`）、按鈕「升星」→ `ConfirmationDialog`「確認升星嗎？」（確認／取消）→ `request_star_upgrade`；`evolution_manager_path` 指到同場景的 `PetEvolutionManager`。 |
| `scenes/ui/PetEvoView.tscn` + `PetEvoView.gd` | 進化預覽（標準／特殊條件列）；不承擔主升星數值列。 |
| `scripts/evolution/EvolutionManager.gd` | 升星／進化邏輯；**`resolve_star_essence_item_id(form_id)`** 讀 `PetResource.star_essence_item_id`，空則 fallback `pet_essence_<屬性段>_001`。 |
| `scripts/evolution/StarUpgradeUI.gd` | 掛在場景 `StarUpgradeHost`／`StarUpgradePanel`（預設 **visible=false**）；可視為輔助同步，**玩家主升星流程以 `PetDetailView` 為準**（滿星時勿出現 `80/0` 分母）。 |
| `resources/PetResource.gd`、`data/pets/*.tres` | 每形態 **`star_essence_item_id`**（同系列多形態可共用同一 `item_id`，如蝙蝠線 `pet_essence_bat_001`）。 |
| `data/items/pet_essence_*.tres` | 精華道具定義（`display_name` 供 UI）。 |

**與 `ProgressionSignals`**：`pet_star_upgraded`、`pet_level_changed`、`homestead_pet_refresh_requested`（升星／進化／放生後刷新家園與背包）。

**返回**：在 `MainShell` 內嵌時，子腳本可呼叫 **`MainShell.pop_to_home()`** 回到家園分頁。

---

## 6. 戰鬥 BattleScene

| 檔案 | 角色 |
|------|------|
| `scenes/BattleScene.tscn` | `BattleManager`、角色槽、Feedback、`StageResultUI`、`StageFailedUI`、血條層等。 |
| `scripts/battle/BattleManager.gd` | ATB、傷害、`stage_cleared`／`stage_failed`、呼叫 `HitFeedbackManager`。 |
| `scripts/battle/HitFeedbackManager.gd` | 震動、縮放、傷害飄字；**勿再用全域 `Engine.time_scale` 做 Hit Stop**（連續命中曾導致整局時間縮放無法還原）。 |

**與訊號總線**：**`BattleSignals`**（`battle_weather_applied` 等）、**`StageSignals`**（`stage_cleared`／`stage_failed`）、**`SignalBus`**（`save_requested`）。細表見 `docs/SIGNAL_BUS_INTEGRATION.md`。

---

## 7. 其他常用場景

| 場景 | 腳本 | 備註 |
|------|------|------|
| `WorldMapScene` | `scripts/ui/WorldMapManager.gd` | 章節／關卡；進關靠 `StageFlowService`。 |
| `SettingsScene` | `scripts/ui/SettingsManager.gd` | 設定；返回 MainShell 同上。 |

---

## 8. 除錯建議（給 AI）

1. **先確認錯誤是 Parser、執行期還是版面**：Parser 常與 `:=` 推斷、`PopupPanel` 不支援的屬性有關。  
2. **MainShell 內子場景** 以 `SubViewport` 固定 360×640；若仍錯位，檢查子場景根節點是否假設「全螢幕像素座標」。  
3. **點不到按鈕**：檢查上層 `mouse_filter`、全螢幕 `ColorRect`、`Popup` 是否擋住、以及 `z_index`。  
4. **戰鬥變慢**：搜尋專案內 `Engine.time_scale`；應維持 `1.0` 除非有明確全域暫停需求。  
5. **道具顯示內部 id**：UI 應優先顯示 `ItemResource.display_name`（見 `data/items/`、`ItemDataHelper.gd`）。

---

## 9. 建議附給 AI 的最小檔案包（依問題類型）

| 問題類型 | 建議一併附上 |
|----------|----------------|
| 主殼／分頁／嵌入 | `MainShell.tscn`、`MainShell.gd`、`GameFlow.gd` |
| 家園／商店彈窗 | `HomesteadScene.tscn`、`HomesteadScene.gd`、`ShopManager.gd` |
| **寵物／升星／精華** | `PetUpgradeScene.tscn`、`PetUpgradeScene.gd`、`PetDetailView.tscn`、`PetDetailView.gd`、`EvolutionManager.gd`、`SaveManager.gd`、`PetResource.gd`、相關 `data/pets/*.tres` 與 `data/items/pet_essence_*.tres` |
| 戰鬥變慢／打擊感 | `HitFeedbackManager.gd`、`BattleManager.gd` |
| 訊號／存檔 | `SignalBus.gd`、`ProgressionSignals.gd`、`SaveManager.gd`、`StageRewardService.gd` |

## 10. 與 Cursor 工程銜接（給 Gemini／視覺向 AI）

**2026-04-09 起**：地基任務已對齊根目錄 `MonsterRoad_最終任務書.md`；`.\check.ps1` 須通過後再合主線。**2026-04-11 補**：寵物升星改以 `PetResource.star_essence_item_id`／`PetDetailView` 確認流程為準（見 §5、`ARCHITECTURE.md` v0.3.1）；合主線前仍須 **`.\check.ps1` 綠燈**。

| 可放手做 | 請先對齊工程再動 |
|----------|-------------------|
| 版面、動畫、過場、空狀態文案、教學箭頭美術、按鈕回饋 | 新增／改名 `SignalBus` signal、`SaveManager` 欄位、任意 `res://` 路徑 |
| 換皮、圖層、`theme`、粒子 | 假灌存檔、改 `item_id` 字串而不補 `data/items/{id}.tres` |
| `PetUpgradeScene`／`StageResultUI` 視覺強化 | 掃蕩／金幣／roster 的業務邏輯（已在腳本內） |

若需新道具：在 `data/items/` 新增 `{item_id}.tres`，並讓劇情／商店只引用該 `item_id`。

---

*本檔隨架構調整一併更新；與 `ARCHITECTURE.md` 衝突時以 ARCHITECTURE 的契約為準。*
