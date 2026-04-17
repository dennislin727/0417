# 接縫確認紀錄

> **閱讀順序**：① **Signal／Resource** 與目前程式對齊 ② **歷史（2026-04-08）** 修復與勾選 ③ **近期已接縫（2026-04-11）** ④ **尚未接上的接縫**（單一清單；已刪除舊稿中與現況矛盾的敘述，例如「`stage_started` 無接收端」「`DropResolver` 空實作」）。

## Signal 清單（多 Autoload；權威表見 `docs/SIGNAL_BUS_INTEGRATION.md`）

以下為 **精簡對照**（實作以 `EconomySignals`／`StageSignals`／`BattleSignals`／`ProgressionSignals`／`SignalBus` **五檔分域 + 主總線** 為準）。

| Signal | 總線 | 發出方（目前） | 接收方（目前） |
|---|---|---|---|
| `stamina_*`、`stage_*`、`sweep_*` | `StageSignals` | `StaminaManager`、`StageFlowService`、`BattleManager`、`BattleFlowRouter`、`ChapterStageListUI`、`StageRewardService` 等 | `MainShell`、`StaminaToastLayer`、`ChapterStageListUI`、`StageResultUI`、`StageFailedUI`、`BattleFlowRouter`、`StageRewardService`、`IntegrityTest`（probe）等 |
| `item_*`、`currency_changed` | `EconomySignals` | `SaveManager`、`StageRewardService`、`FarmGrid`、`ShopManager` 等 | `MainShell`（`currency_changed`）等 |
| `battle_weather_applied` 等 | `BattleSignals` | `BattleManager`、`SkillEffect` | `BattleWeatherHud`（`battle_weather_applied`）；其餘戰鬥訊號目前多發少收 |
| `pet_star_upgraded`、`pet_level_changed`、`pet_evolved`、`homestead_pet_refresh_requested` | `ProgressionSignals` | `EvolutionManager`、`PetProgression`、`StarUpgradeUI`、`PetUpgradeScene` 等 | `HomesteadScene`（`homestead_pet_refresh_requested` 與 `pet_evolved`）、`PetUpgradeScene`、`PetDetailView`（細表見 `docs/SIGNAL_BUS_INTEGRATION.md`） |
| `request_navigation`、`dialogue_*`、`save_*` 等 | `SignalBus` | 各 UI／Manager | 見 `docs/SIGNAL_BUS_INTEGRATION.md` |
| （監聽者，**不**發域訊號）`ProgressionSignals` 的 `pet_evolved` 等 | `AnalyticsHub` | — | 見 `docs/SIGNAL_BUS_INTEGRATION.md` §`AnalyticsHub` |

### 舊表（歷史列；若與上表衝突以上表＋整合文件為準）

| Signal | 發出方（目前） | 接收方（目前） |
|---|---|---|
| `request_navigation(screen, sub)` | `PetEvoView` 等 | `MainShell._on_request_navigation()` |
| `npc_paper_doll_mode_requested(npc_id)` | `NpcManager` | `MainShell._on_paper_doll_requested()` |
| `dialogue_triggered(dialogue_id, speaker)` | `NpcManager` | （未發現明確 connect） |
| `dialogue_completed(dialogue_id)` | `NpcManager`、`NpcDialogueUI` | `MainShell`（教學箭頭）、`NpcDialoguePresenter`（`await`）；細表見 `docs/SIGNAL_BUS_INTEGRATION.md` |
| `quest_state_changed(quest_id, state)` | `QuestManager` | （未發現明確 connect） |
| `save_requested(reason)` | `BattleManager`、`StageRewardService`、`StageFlowService`、`StaminaManager`、`EvolutionManager`、`TutorialManager` | `SaveManager._on_save_requested()` |
| `save_completed(reason, success)` | `SaveManager` | （未發現明確 connect） |
| `settings_changed(key, value)` | `SaveManager` | （未發現明確 connect） |

## Resource 欄位對齊確認

### 現行執行用 Resource（`新遊戲專案/resources`）

- `PetResource`：`pet_id`、`display_name`、`attribute`、`base_stats`、`skill_active`、`evolution_id`、`evolution_branch_ids`、`is_final_form`、`star_essence_item_id`、`sprite_frames_path`。
- `MonsterResource`：`monster_id`、`display_name`、`attribute`、`base_stats`、`skills`、`sprite_frames_path`、`is_boss`、`boss_flags`。
- `ItemResource`：`item_id`、`display_name`、`rarity`、`source_stages`、`usable_in_battle`、`item_type`、`stack_limit`、`tags`。
- `StageResource`：`stage_id`、`stage_name`、`chapter`、`waves`、`weather_mode`、`fixed_weather`、`weather_weights`、`drop_table`、`background_path`、`stamina_cost`、`sweep_unlocked_by_three_star`、`clear_star_on_clear`。
- `DialogueResource`：`dialogue_id`、`speaker`、`lines`、`trigger_condition(Dictionary)`、`next_dialogue_id`、`skippable`。
- 家園擴充：`CraftRecipeResource`（`input_items/output_items/unlock_item_ids`）、`FarmCropResource`（`seed_item_id/output_item_id/stage_durations_sec`）。

### 與根目錄舊契約（`resources/*`）差異重點

- `PetResource`：舊版拆分 `base_hp/base_atk/...`，現行改為 `base_stats` 字典；技能欄位也由 `ultimate_*` 改為 `skill_active/skill_passive`。
- `MonsterResource`：舊版 `hp/atk/def/speed + skill_ids`，現行改為 `base_stats + skills(Array[Dictionary])`。
- `StageResource`：舊版天氣值使用 `rain/fog`，現行資料使用 `rainy/foggy`；現行多 `weather_mode/sweep_unlocked_by_three_star/clear_star_on_clear`。
- `DialogueResource`：舊版 `trigger_condition` 為 `String`，現行為 `Dictionary`。

> 結論：`新遊戲專案` 內部欄位命名已大致一致；但與根目錄舊版骨架存在雙軌定義，後續整合時需避免混用。

## 歷史：本輪整合修復（2026-04-08 / 架構接縫 + 戰鬥掉落 + 家園UI）

### 現況診斷（修復前）

- `SaveManager.pets` 存在雙軌：新格式為 `Dictionary`，舊檔仍可能是 `String(form_id)`。
- `currency_changed` 只有宣告，缺少實際 emit 與持久化對應。
- `DropResolver.resolve_stage_rewards()` 為空實作，掃蕩/關卡補算拿不到真實掉落。
- `BattleManager._start_wave()` 未展開 `monsters[].count`，導致同怪多數量無法正確進入 3 槽位。
- `BattleFlowRouter` 在 `StageResource` 缺失時只警告不回退，存在黑屏停滯風險。
- 家園場景仍有 `StarUpgradePanel` 的硬編碼測試寵物綁定值，與存檔 roster 不一致。

### 已完成修復（摘要）

- `SaveManager.gd`：舊 `pets` 字串遷移 Dictionary、schema 2、`currency` API 與 `item_granted/item_consumed` 入庫等（細節見當時 commit／下方勾選）。
- `ProgressionSignals`（當時仍併於 `SignalBus`）：`homestead_pet_refresh_requested`。
- `StageRewardService`：改為只發 `item_granted`，避免雙寫存檔。
- `DropResolver.gd`：依 `StageResource.drop_table` 實作 `resolve_stage_rewards`。
- `BattleManager.gd`：展開 `waves[].monsters[].count` 填入敵方槽位。
- `BattleFlowRouter.gd`：`stage_started` 轉場並注入 `StageResource`；缺場景／缺管理員時 fallback。
- `HomesteadScene`：改讀 `SaveManager.get_pet_roster()`、監聽 `homestead_pet_refresh_requested`；移除硬編碼升星綁定。
- `StarUpgradeUI.gd`：升星／進化後 emit `homestead_pet_refresh_requested`。

## 歷史：本次完成勾選（2026-04-08）

- `WorldMapScene.tscn` 已清理單一版本，移除同檔雙內容拼接衝突。
- 世界地圖 Debug 工具按鈕改為僅 `OS.is_debug_build()` 顯示。
- `ChapterStageListUI` 進關流程改為優先呼叫 `StageFlowService.request_start_stage()`。
- `PetUpgradeScene.gd` 改為優先讀取 `SaveManager.get_pet_roster()`。
- `SaveManager.gd`：`get_pet_roster`／`upsert_pet_entry`／`request_save_evolution` 等與養成欄位同步。
- `EvolutionManager.gd`：升星與進化回寫存檔。
- `ChapterStageListUI` 已接 `SignalBus.stamina_insufficient`。
- 新增 `BattleFlowRouter.gd`（Autoload）：監聽 `stage_started` 並切換至 `BattleScene`，注入 `StageResource`。

## 近期已接縫（2026-04-11）

- **升星精華道具 id**：各形態 `PetResource.star_essence_item_id`（例：蝙蝠線 `pet_essence_bat_001`）；`EvolutionManager.resolve_star_essence_item_id(form_id)`，空欄位時 fallback `pet_essence_<form 第二段>_001`。
- **存檔**：`SaveManager` **schema 4** 依 `data/pets/<form_id>.tres` 重寫 `essence_item_id`。
- **UI**：`PetDetailView` 顯示精華持有／下一星需求，`ConfirmationDialog` 確認升星；`PetUpgradeScene` 移除強化 overlay。

## 尚未接上的接縫

- `StageFlowService.request_sweep`：已有服務端與結算聯動，**全面 UI 入口／多次結算展示**仍可再強化（與願景掃蕩段落對照）。
- `SignalBus`：多數事件仍偏「只發不收」（如 `dialogue_triggered`、`quest_state_changed`、`save_completed`、`settings_changed`、多數 `item_granted` 接收端等），視功能擴充逐步補連線。
- **家園**：`HomesteadScene` 仍混入進化／示範相關節點邊界，模組拆分待整理。
- **世界地圖**：`WorldMapManager` 推薦屬性由 `fixed_weather` 推導；無固定天氣關卡顯示 `-`——若需穩定顯示，宜在 `StageResource` 增 `recommended_attribute` 等顯式欄位。
- **舊存檔**：`pets.<id>=String(form_id)` 遷移後星級仍可能回落為 1，**尚未**提供「依歷史備份恢復星級」的一次性工具（僅工程 Debug 改檔）。
- **體力不足 UX**：`ChapterStageListUI` 仍以標題文字回饋為主，尚未統一為共用 Toast／Dialog。
- **`BattleFlowRouter`**：仍依賴 `BattleScene` 內節點名 `BattleManager`；場景重構時需同步或改群組查找。
- **掉落閉環（內容向）**：`DropResolver` 已能讀 `drop_table`；若關卡 **未配表** 或表為空，掃蕩／結算仍會得到空道具陣列——屬 **關卡資料／經濟表** 待補，非解析器未實作。

---
