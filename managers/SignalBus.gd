extends Node

@warning_ignore_start("unused_signal")

# -----------------------------
# Navigation (MainShell / cross-tab)
# -----------------------------
signal request_navigation(screen: String, sub: String)
## 純意圖：由 GameFlow Autoload 訂閱並轉成佇列；UI 優先 emit 這組訊號而非直接呼叫 GameFlow。
signal game_flow_shell_tab_requested(tab_index: int)
signal game_flow_homestead_shop_requested(shop_type: String)
signal game_flow_world_map_stage_focus_requested(stage_id: String)
signal game_flow_pet_evolution_material_focus_requested(item_id: String)

# -----------------------------
# Dialogue / Quest
# -----------------------------
signal dialogue_triggered(dialogue_id: String, speaker: String)
signal dialogue_completed(dialogue_id: String)
signal quest_state_changed(quest_id: String, state: String)
signal npc_paper_doll_mode_requested(npc_id: String)

# -----------------------------
# Persistence / Settings
# -----------------------------
signal save_requested(reason: String)
signal save_completed(reason: String, success: bool)
signal settings_changed(key: String, value: Variant)

@warning_ignore_restore("unused_signal")
