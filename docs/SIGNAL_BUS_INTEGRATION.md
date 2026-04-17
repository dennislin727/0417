# 訊號總線整合表（手冊 §8.3）

> **維護約定**：新增 `connect` 至任一總線時，請在本檔補一行（誰、何時 disconnect、若永不斷線請註明原因）。  
> **相關**：`managers/SignalBus.gd`、`managers/EconomySignals.gd`、`managers/StageSignals.gd`、`managers/BattleSignals.gd`、`managers/ProgressionSignals.gd`、`managers/AnalyticsHub.gd`（僅監聽、不發域訊號）、`docs/SUBVIEWPORT_ROOT_CANVAS_CONTRACT.md`。

---

## 總線分工（分域：經濟／關卡／戰鬥／養成）

| Autoload | 檔案 | 職責 |
|----------|------|------|
| **`EconomySignals`** | `managers/EconomySignals.gd` | `item_granted`、`item_consumed`、`currency_changed` |
| **`StageSignals`** | `managers/StageSignals.gd` | 體力（`stamina_*`）、關卡流程（`stage_*`）、掃蕩（`sweep_*`） |
| **`BattleSignals`** | `managers/BattleSignals.gd` | `battle_weather_applied`、`battle_action_performed`、`ultimate_triggered`、`cc_interrupt_applied` |
| **`ProgressionSignals`** | `managers/ProgressionSignals.gd` | `pet_star_upgraded`、`pet_level_changed`、`pet_evolved`、`homestead_pet_refresh_requested` |
| **`SignalBus`** | `managers/SignalBus.gd` | `request_navigation`、對話／任務、存檔／設定等 **其餘** 訊號（**不含**寵物進度／家園展示刷新） |
| **`AnalyticsHub`** | `managers/AnalyticsHub.gd` | 訂閱 **`ProgressionSignals`**（`pet_evolved`、`pet_star_upgraded`、`pet_level_changed`）；release **no-op**；debug 下僅當 **`MR_ANALYTICS_HUB_LOG=1`** 時才 `print`（預設靜音含 debug CI）。不宣告與經濟／關卡／戰鬥並列的域訊號。 |

---

## `AnalyticsHub`（監聽者；不 emit 域訊號）

### 職責

- 集中未來 **成就／第三方遙測** 接線點；避免把統計塞進 `PetUpgradeScene` 等 UI。
- **Console**：僅 `OS.is_debug_build()` 且環境變數 **`MR_ANALYTICS_HUB_LOG=1`** 時輸出；其餘 no-op。
- **永不 disconnect**（與 Autoload 同壽命）；若改為可替換後端，再於本檔註記。

### connect（誰聽）

| 監聽者 | 檔案 | 訊號（來源總線） |
|--------|------|------------------|
| `AnalyticsHub` | `managers/AnalyticsHub.gd` | `ProgressionSignals.pet_evolved`、`pet_star_upgraded`、`pet_level_changed` |

---

## `EconomySignals`

### 訊號

- `item_granted(item_id, amount, source)`
- `item_consumed(item_id, amount, source)`
- `currency_changed(currency_id, new_value)`

### 主要 emit

| 檔案 | 訊號 |
|------|------|
| `managers/SaveManager.gd` | `currency_changed` |
| `managers/StageRewardService.gd` | `item_granted`（`_grant_item`） |
| `scripts/FarmGrid.gd` | `item_granted` / `item_consumed` |
| `scripts/ShopManager.gd` | `item_granted` / `item_consumed` |
| `scripts/battle/FeedbackManager.gd` | `item_granted` |
| `scripts/ui/QuestManager.gd` | `item_granted`（任務獎勵） |
| `scripts/ui/NpcManager.gd` | `item_consumed`（紙娃娃裝扮消耗） |
| `scripts/evolution/EvolutionManager.gd` | `item_consumed`（升星消耗） |
| `scripts/evolution/SpecialEvolutionChecker.gd` | `item_consumed` |

### 主要 connect

| 監聽者 | 檔案 | 訊號 |
|--------|------|------|
| `MainShell` | `scripts/ui/MainShell.gd` | `currency_changed`（頂欄金幣） |

---

## `StageSignals`

### 訊號

- `stamina_changed`、`stamina_spent`、`stamina_insufficient`
- `stage_started`、`stage_cleared`、`stage_progression_applied`、`stage_failed`
- `sweep_requested`、`sweep_resolved`

### 主要 emit

| 檔案 | 訊號 |
|------|------|
| `managers/StaminaManager.gd` | `stamina_*` |
| `managers/StageFlowService.gd` | `stage_cleared` / `stage_failed` / `stage_started` / `sweep_requested`（`save_requested` 仍走 **`SignalBus`**） |
| `scripts/battle/BattleManager.gd` | `stage_cleared` / `stage_failed` |
| `managers/BattleFlowRouter.gd` | `stage_failed`（fallback） |
| `managers/StageRewardService.gd` | `sweep_resolved` |
| `scripts/ui/ChapterStageListUI.gd` | `stage_started`（StageFlow 未啟動時的後備路徑） |

### 主要 connect

| 監聽者 | 檔案 | 訊號 |
|--------|------|------|
| `MainShell` | `scripts/ui/MainShell.gd` | `stamina_changed` |
| `StaminaToastLayer` | `scripts/ui/StaminaToastLayer.gd` | `stamina_insufficient` |
| `ChapterStageListUI` | `scripts/ui/ChapterStageListUI.gd` | `stamina_insufficient` |
| `StageResultUI` | `scripts/ui/StageResultUI.gd` | `stage_cleared`、`stage_progression_applied` |
| `StageFailedUI` | `scripts/ui/StageFailedUI.gd` | `stage_failed` |
| `BattleFlowRouter` | `managers/BattleFlowRouter.gd` | `stage_started` |
| `StageRewardService` | `managers/StageRewardService.gd` | `stage_cleared`、`sweep_requested` |
| `debug/IntegrityTest.gd` | — | `stamina_spent`（probe）；測試中 `emit stage_cleared` |

---

## `BattleSignals`

### 訊號

- `battle_weather_applied(stage_id, weather)`
- `battle_action_performed(actor_id, action_type, timestamp_sec)`
- `ultimate_triggered(caster_id, skill_id)`
- `cc_interrupt_applied(source_id, target_id, cc_type, duration_sec)`

### emit（誰發）

| 檔案 | 訊號 |
|------|------|
| `scripts/battle/BattleManager.gd` | `battle_weather_applied`、`battle_action_performed`（含 miss）、`ultimate_triggered` |
| `scripts/battle/SkillEffect.gd` | `cc_interrupt_applied` |

### connect（誰聽）

| 監聽者 | 檔案 | 訊號 |
|--------|------|------|
| `BattleWeatherHud` | `scripts/battle/BattleWeatherHud.gd` | `battle_weather_applied`（顯示 HUD 文案） |

### 備註

- `battle_action_performed`、`ultimate_triggered`、`cc_interrupt_applied` 目前 **多發少收**（遙測／除錯／未來成就用）；新增 listener 請補上表。

---

## `ProgressionSignals`

### 訊號

- `pet_star_upgraded(pet_instance_id, from_star, to_star)`
- `pet_level_changed(pet_instance_id, from_level, to_level)`
- `pet_evolved(pet_instance_id, from_form_id, to_form_id, is_special)`
- `homestead_pet_refresh_requested(pet_instance_id)`

### 主要 emit

| 檔案 | 訊號 |
|------|------|
| `scripts/evolution/EvolutionManager.gd` | `pet_star_upgraded`、`pet_evolved`（`save_requested` 仍走 **`SignalBus`**） |
| `scripts/progression/PetProgression.gd` | `pet_level_changed`（靜態輔助） |
| `scripts/evolution/StarUpgradeUI.gd` | `homestead_pet_refresh_requested` |
| `scripts/evolution/PetUpgradeScene.gd` | `homestead_pet_refresh_requested`（放生等） |

### 主要 connect

| 監聽者 | 檔案 | 訊號 |
|--------|------|------|
| `HomesteadScene` | `scripts/HomesteadScene.gd` | `homestead_pet_refresh_requested`、`pet_evolved`（皆觸發展示寵刷新） |
| `PetUpgradeScene` | `scripts/evolution/PetUpgradeScene.gd` | `homestead_pet_refresh_requested`、`pet_star_upgraded`、`pet_level_changed`、`pet_evolved` |
| `PetDetailView` | `scripts/ui/pet/PetDetailView.gd` | `pet_star_upgraded`、`pet_level_changed`、`pet_evolved` |

### 備註

- `pet_evolved` 仍適合作 **成就／遙測** 擴充；目前 UI 已由 **`PetUpgradeScene`**、**`PetDetailView`**、**`HomesteadScene`** 監聽以同步外觀／圖鑑列。

---

## `SignalBus`（精簡後仍保留的訊號）

見 `managers/SignalBus.gd`：`request_navigation`、`dialogue_*`、`quest_*`、`save_*`、`settings_changed` 等。

---

## `dialogue_completed(dialogue_id: String)`（仍在 `SignalBus`）

### 發射端（emit）

| 檔案 | 時機 |
|------|------|
| `scripts/ui/NpcDialogueUI.gd` | 玩家按「下一步」走完該 `dialogue_id` 的最後一行後。 |
| `scripts/ui/NpcManager.gd` | `complete_dialogue(dialogue_id)` 被呼叫時。 |

### 長期連線

| 監聽者 | 檔案 | 行為摘要 |
|--------|------|----------|
| `MainShell` | `scripts/ui/MainShell.gd` | 序章光球後由 `NpcDialoguePresenter` 呼叫 `apply_opening_prologue_battle_hint()` 切戰鬥分頁＋箭頭（**不再**綁 `dialogue_completed(opening_doodoo)`，避免切分頁清掉家園）。 |

### 非 `connect`、以 `await` 消費

| 位置 | 檔案 | 說明 |
|------|------|------|
| `_open_dialogue_and_wait` 迴圈 | `managers/NpcDialoguePresenter.gd` | `await signal_bus.dialogue_completed` 直到 `completed_id == dialogue_id`。 |

### 序章鏈

- **`opening_mom` 後接 `opening_doodoo`**：由 `NpcDialoguePresenter._run_mom_opening_sequence` 內 `await` 串接；**已移除** `DialogueFlowBridge`。

### `dialogue_id` 常數

- `managers/DialogueIds.gd`（`class_name DialogueIds`，非 Autoload）。

---

## `request_navigation(screen: String, sub: String)`（仍在 `SignalBus`）

### 發射端

| 檔案 | 備註 |
|------|------|
| `scripts/ui/pet/PetEvoView.gd` | `SignalBus.request_navigation.emit(screen, sub)` |

### 長期連線

| 監聽者 | 檔案 | 行為摘要 |
|--------|------|----------|
| `MainShell` | `scripts/ui/MainShell.gd` | 依 `screen` 切分頁或設定 `GameFlow`。 |
