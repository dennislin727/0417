extends Control
class_name HomesteadScene

const WAREHOUSE_GREETING_LINE := "兒子啊 歡迎回家! 今天種點什麼呢?"
const WAREHOUSE_PLANTING_DONE_LINE := "很棒喔! 晚點再來收成吧!"
const WAREHOUSE_MOM_HOME_POS := Vector2(166, 259)
const WAREHOUSE_MOM_NUDGE_RIGHT_PX := 95.0
const WAREHOUSE_MOM_SCALE_RATIO := 0.8
const WAREHOUSE_MOM_NUDGE_DOWN_PX := 30.0
const WAREHOUSE_EMPTY_CHAT_LINES := [
	"開心最重要!",
	"有沒有吃飽?",
	"戰鬥要注意別受傷喔!"
]
@onready var farm_grid: FarmGrid = %FarmGrid
@onready var hint_label: Label = %HintLabel
@onready var pet_area: Node2D = $PetArea
@onready var pet_more_btn: Button = %PetMoreBtn
@onready var pet_interaction_controller: PetInteractionController = $PetInteractionController
@onready var farm_world: Node2D = $MainBg/FarmWorld
@onready var main_bg: TextureRect = %MainBg
@onready var warehouse_btn: TextureButton = %WarehouseBtn
@onready var pet_place_btn: Button = %PetPlaceBtn
@onready var call_mom_btn: Button = %CallMomBtn
@onready var warehouse_bag_panel: WarehouseBagPanel = %WarehouseBagPanel
@onready var pet_place_panel: HomesteadPetPlacePanel = %HomesteadPetPlacePanel
@export var debug_log_layout_alignment: bool = false
## 開發用：進家園時若背包種子低於門檻則補到固定數量（手冊 §8.5，預設關閉）。
@export var grant_demo_seed_inventory: bool = false
@export_range(0.0, 0.2, 0.01) var harvest_fly_gap_sec: float = 0.05
@export_range(0.12, 0.7, 0.01) var harvest_fly_base_duration_sec: float = 0.42
@export_range(0.0, 0.2, 0.01) var harvest_fly_accel_step_sec: float = 0.06
@export_range(0.12, 0.5, 0.01) var harvest_fly_min_duration_sec: float = 0.22
## 採收飛倉庫光球整體大小（1.0＝光球圖檔原始比例，見 `PrologueTheaterFx`）。
@export_range(0.45, 1.2, 0.01) var harvest_fly_lightball_base_scale: float = 0.6
## 飛行終點的 scale 為「起始 scale」乘上此比例（舊版固定 0.4）。
@export_range(0.18, 0.55, 0.01) var harvest_fly_lightball_end_scale_ratio: float = 0.36

var _save_manager: Node
var _pet_form_map: Dictionary = {}
var _seed_crop_by_item: Dictionary = {}
var _harvest_fly_queue: Array[Vector2] = []
var _harvest_fly_playing: bool = false
var _suppress_harvest_signal_fx: bool = false
enum WarehouseFlowState { IDLE, OPENING, SELECTING, PLANTING, CLOSING }
var _warehouse_state: int = WarehouseFlowState.IDLE
var _warehouse_selected_seed_item_id: String = ""
var _warehouse_selected_crop: FarmCropResource = null
var _warehouse_has_seed_inventory: bool = false
var _warehouse_prompt_harvest: bool = false
var _warehouse_mom_actor: Node2D = null
var _warehouse_mom_sprite: AnimatedSprite2D = null
var _warehouse_mom_base_scale: Vector2 = Vector2.ONE
var _warehouse_dialogue_ui: NpcDialogueUI = null
var _warehouse_presenter: Node = null


func _mom_npc() -> Node:
	var m: Node = get_node_or_null("MainBg/MomNpc")
	if m == null:
		m = get_node_or_null("MomNpc")
	return m


## 媽媽應與背景／農田同屬 `MainBg` 座標系；若在場景根會與 `TextureRect` 的邊距／縮放脫節（序章演員層則用 global 對齊，視覺上像「只有家園偏低」）。
func _reparent_mom_npc_under_main_bg_if_needed() -> void:
	if main_bg == null:
		return
	var mom := get_node_or_null("MomNpc")
	if mom == null:
		return
	if mom.get_parent() == main_bg:
		return
	mom.reparent(main_bg, true)


func _exit_tree() -> void:
	if _warehouse_state != WarehouseFlowState.IDLE:
		_force_close_warehouse_immediately()
	if pet_place_panel != null and is_instance_valid(pet_place_panel):
		pet_place_panel.hide_panel()


func _force_close_warehouse_immediately() -> void:
	if warehouse_bag_panel != null and is_instance_valid(warehouse_bag_panel):
		warehouse_bag_panel.hide_panel()
	if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
		_warehouse_dialogue_ui.dismiss_dialogue_silent()
		_warehouse_dialogue_ui.set_theater_mode(false)
	if _warehouse_mom_actor != null and is_instance_valid(_warehouse_mom_actor):
		_warehouse_mom_actor.position = WAREHOUSE_MOM_HOME_POS
		_warehouse_mom_actor.scale = _warehouse_mom_base_scale
		if _warehouse_mom_actor is CanvasItem:
			(_warehouse_mom_actor as CanvasItem).modulate = Color.WHITE
		_warehouse_mom_actor.visible = false
	_warehouse_mom_actor = null
	_warehouse_mom_sprite = null
	_warehouse_mom_base_scale = Vector2.ONE
	_warehouse_dialogue_ui = null
	_warehouse_presenter = null
	_warehouse_state = WarehouseFlowState.IDLE
	_restore_pet_place_btn_if_homestead_unlocked()


func _hide_pet_place_btn_for_warehouse_overlay() -> void:
	if pet_place_btn != null:
		pet_place_btn.visible = false
	if pet_place_panel != null and is_instance_valid(pet_place_panel):
		pet_place_panel.hide_panel()


func _restore_pet_place_btn_if_homestead_unlocked() -> void:
	if pet_place_btn == null:
		return
	pet_place_btn.visible = _save_manager != null and _save_manager.is_tutorial_completed("prologue_mom_done")


func _ready() -> void:
	_save_manager = get_node_or_null("/root/SaveManager") as Node
	_apply_visual_assets()
	_bind_ui()
	_reparent_mom_npc_under_main_bg_if_needed()
	if debug_log_layout_alignment:
		resized.connect(_debug_print_layout_alignment)
		call_deferred("_debug_print_layout_alignment")
	_setup_demo_data()
	if _save_manager == null:
		hint_label.text = "找不到 SaveManager（請確認已設為 Autoload）"
		return
	if grant_demo_seed_inventory:
		_seed_test_inventory()
	farm_grid.bind_save_manager(_save_manager)
	_build_pet_form_map()
	_refresh_homestead_pets()
	_connect_runtime_signals()
	if not _save_manager.is_tutorial_completed("prologue_mom_done"):
		var mom := _mom_npc()
		if mom != null:
			mom.visible = false
			var spr := mom.get_node_or_null("AnimatedSprite2D")
			if spr is CanvasItem:
				(spr as CanvasItem).visible = false
	_maybe_trigger_prologue()
	_hide_mom_if_prologue_done()


func _hide_mom_if_prologue_done() -> void:
	if _save_manager == null or not _save_manager.is_tutorial_completed("prologue_mom_done"):
		return
	var mom := _mom_npc()
	if mom == null:
		return
	mom.visible = false
	var spr := mom.get_node_or_null("AnimatedSprite2D")
	if spr is CanvasItem:
		(spr as CanvasItem).visible = false


func _refresh_call_mom_button_visibility() -> void:
	if call_mom_btn == null:
		return
	call_mom_btn.visible = false


func _on_call_mom_pressed() -> void:
	var presenter: Node = get_node_or_null("/root/NpcDialoguePresenter")
	var mom := _mom_npc()
	if mom == null:
		return
	var mom_call_active := false
	if presenter != null and presenter.has_method("is_homestead_mom_call_active"):
		mom_call_active = bool(presenter.call("is_homestead_mom_call_active"))
	if mom_call_active:
		return
	if mom.visible:
		var ui = presenter.get_dialogue_ui() if presenter != null else null
		if ui != null and ui.visible:
			ui.dismiss_dialogue_silent()
		mom.visible = false
		var spr_hide := mom.get_node_or_null("AnimatedSprite2D")
		if spr_hide is CanvasItem:
			(spr_hide as CanvasItem).visible = false
		return
	# 立繪由 Presenter 掛在 root 118 層；場景內 MomNpc 僅作錨點，保持隱藏。
	mom.visible = false
	var spr := mom.get_node_or_null("AnimatedSprite2D")
	if spr is CanvasItem:
		(spr as CanvasItem).visible = false
	if presenter != null and presenter.has_method("run_homestead_mom_call_dialogue"):
		await presenter.run_homestead_mom_call_dialogue(self)


func _debug_print_layout_alignment() -> void:
	if main_bg == null or farm_world == null:
		return
	var vp_rect := get_viewport_rect()
	var bg_rect := main_bg.get_global_rect()
	print(
		"[HomesteadLayoutDebug] root_size=%s viewport_rect=%s main_bg_rect_pos=%s main_bg_rect_size=%s farm_world_global=%s farm_world_scale=%s" %
		[
			str(size),
			str(vp_rect),
			str(bg_rect.position),
			str(bg_rect.size),
			str(farm_world.global_position),
			str(farm_world.scale)
		]
	)


func _bind_ui() -> void:
	pet_more_btn.pressed.connect(_on_pet_more_pressed)
	if warehouse_btn != null:
		warehouse_btn.pressed.connect(_open_inventory_for_seeding)
		warehouse_btn.pivot_offset = Vector2(warehouse_btn.size.x * 0.5, warehouse_btn.size.y)
	if call_mom_btn != null:
		call_mom_btn.pressed.connect(_on_call_mom_pressed)
	_refresh_call_mom_button_visibility()
	if warehouse_bag_panel != null:
		if not warehouse_bag_panel.item_selected.is_connected(_on_warehouse_item_selected):
			warehouse_bag_panel.item_selected.connect(_on_warehouse_item_selected)
		warehouse_bag_panel.hide_panel()
	if pet_place_btn != null:
		pet_place_btn.pressed.connect(_on_pet_place_btn_pressed)
	if pet_place_panel != null:
		pet_place_panel.bind_save_manager(_save_manager)
		if not pet_place_panel.display_slots_changed.is_connected(_refresh_homestead_pets):
			pet_place_panel.display_slots_changed.connect(_refresh_homestead_pets)
		pet_place_panel.hide_panel()


func _setup_demo_data() -> void:
	farm_grid.crop_definitions = _load_all_crop_definitions()
	farm_grid.rebuild_crop_index()
	_seed_crop_by_item.clear()
	for crop in farm_grid.crop_definitions:
		if crop != null and not crop.seed_item_id.is_empty():
			_seed_crop_by_item[crop.seed_item_id] = crop


func _load_all_crop_definitions() -> Array[FarmCropResource]:
	var out: Array[FarmCropResource] = []
	var paths: Array[String] = []
	_collect_tres_paths_recursive("res://data/farm", paths)
	paths.sort()
	for path in paths:
		if not ResourceLoader.exists(path):
			continue
		var loaded: Resource = load(path)
		if loaded is FarmCropResource:
			out.append(loaded as FarmCropResource)
	return out


func _collect_tres_paths_recursive(dir_path: String, out_paths: Array[String]) -> void:
	# 使用靜態 API 以相容 HTML5/PCK 虛擬檔案系統（instance DirAccess.open 在部分 Godot 4.x HTML5 導出中無法遍歷子目錄）
	var files := DirAccess.get_files_at(dir_path)
	for f: String in files:
		if f.ends_with(".tres") or f.ends_with(".res"):
			out_paths.append(dir_path.path_join(f))
	var dirs := DirAccess.get_directories_at(dir_path)
	for d: String in dirs:
		if d.begins_with("."):
			continue
		_collect_tres_paths_recursive(dir_path.path_join(d), out_paths)


func _apply_visual_assets() -> void:
	if main_bg != null and ResourceLoader.exists("res://assets/ui/homestead_bg.png"):
		var bg: Texture2D = load("res://assets/ui/homestead_bg.png") as Texture2D
		if bg != null:
			main_bg.texture = bg
	if warehouse_btn != null and ResourceLoader.exists("res://assets/ui/warehouse_btn.png"):
		var icon: Texture2D = load("res://assets/ui/warehouse_btn.png") as Texture2D
		if icon != null:
			warehouse_btn.texture_normal = icon
			warehouse_btn.texture_pressed = icon
			warehouse_btn.texture_hover = icon
			warehouse_btn.ignore_texture_size = true

func _on_harvest_pressed() -> void:
	_suppress_harvest_signal_fx = true
	var harvested: Array[Dictionary] = farm_grid.harvest_ready_slots()
	_suppress_harvest_signal_fx = false
	for row in harvested:
		var slot_index: int = int((row as Dictionary).get("slot_index", -1))
		if slot_index < 0:
			continue
		var slot_node := farm_grid.get_slot_node(slot_index)
		if slot_node != null:
			_enqueue_harvest_fly(slot_node.global_position)


func _connect_runtime_signals() -> void:
	if farm_grid != null and not farm_grid.crop_harvested.is_connected(_on_crop_harvested):
		farm_grid.crop_harvested.connect(_on_crop_harvested)
	if has_node("/root/ProgressionSignals"):
		var prog: Node = get_node("/root/ProgressionSignals")
		if prog.has_signal("homestead_pet_refresh_requested") and not prog.homestead_pet_refresh_requested.is_connected(_on_homestead_pet_refresh_requested):
			prog.homestead_pet_refresh_requested.connect(_on_homestead_pet_refresh_requested)
		if prog.has_signal("pet_evolved") and not prog.pet_evolved.is_connected(_on_homestead_pet_evolved):
			prog.pet_evolved.connect(_on_homestead_pet_evolved)


func _on_crop_harvested(slot_index: int) -> void:
	if _suppress_harvest_signal_fx:
		return
	var slot_node := farm_grid.get_slot_node(slot_index)
	if slot_node != null:
		_enqueue_harvest_fly(slot_node.global_position)


func _on_homestead_pet_refresh_requested(_pet_instance_id: String) -> void:
	_refresh_homestead_pets()


func _on_homestead_pet_evolved(_pet_instance_id: String, _from_form_id: String, _to_form_id: String, _is_special: bool) -> void:
	_refresh_homestead_pets()


func _build_pet_form_map() -> void:
	_pet_form_map.clear()
	for row in _load_pet_roster():
		if not (row is Dictionary):
			continue
		var form_id: String = String((row as Dictionary).get("form_id", ""))
		if form_id.is_empty() or _pet_form_map.has(form_id):
			continue
		var resource_path := "res://data/pets/%s.tres" % form_id
		if resource_path.is_empty():
			continue
		var pet_res = load(resource_path)
		if pet_res is PetResource:
			_pet_form_map[form_id] = pet_res


func _load_pet_roster() -> Array:
	if _save_manager == null or not _save_manager.has_method("get_pet_roster"):
		return []
	var roster = _save_manager.call("get_pet_roster")
	if roster is Array:
		return roster
	return []


func _refresh_homestead_pets() -> void:
	if pet_area == null:
		return
	const MAX_SHOW: int = 5
	var slots: Array[AnimatedSprite2D] = []
	for child in pet_area.get_children():
		if child is AnimatedSprite2D:
			slots.append(child)
	if _save_manager == null or not _save_manager.is_tutorial_completed("prologue_mom_done"):
		for sprite in slots:
			sprite.visible = false
		if pet_more_btn != null:
			pet_more_btn.visible = false
		if pet_place_btn != null:
			pet_place_btn.visible = false
		if pet_interaction_controller != null and pet_interaction_controller.has_method("_bind_pet_inputs"):
			pet_interaction_controller.call("_bind_pet_inputs")
		return
	if pet_place_btn != null:
		pet_place_btn.visible = true
	var roster := _load_pet_roster()
	var roster_size: int = roster.size()
	var roster_by_id: Dictionary = {}
	for row in roster:
		var instance_id: String = String((row as Dictionary).get("instance_id", ""))
		if not instance_id.is_empty():
			roster_by_id[instance_id] = row
	var display_ids: Array[String] = []
	if _save_manager != null and _save_manager.has_method("get_homestead_display_slots"):
		display_ids = _save_manager.get_homestead_display_slots()
	for i in range(slots.size()):
		var sprite := slots[i]
		if i >= MAX_SHOW:
			sprite.visible = false
			continue
		var instance_id := ""
		if i < display_ids.size():
			instance_id = String(display_ids[i]).strip_edges()
		if instance_id.is_empty() or not roster_by_id.has(instance_id):
			sprite.visible = false
			continue
		var row: Dictionary = roster_by_id[instance_id] as Dictionary
		var form_id = String(row.get("form_id", ""))
		var pet_res: PetResource = _pet_form_map.get(form_id, null)
		if pet_res == null or pet_res.sprite_frames_path.is_empty():
			sprite.visible = true
			continue
		var frames = load(pet_res.sprite_frames_path)
		if frames is SpriteFrames:
			sprite.sprite_frames = frames
			sprite.visible = true
			if frames.has_animation("idle"):
				sprite.play("idle")
	if roster_size > MAX_SHOW:
		pet_more_btn.text = "+%d" % (roster_size - MAX_SHOW)
		pet_more_btn.visible = true
	else:
		pet_more_btn.visible = false
	if pet_interaction_controller != null and pet_interaction_controller.has_method("_bind_pet_inputs"):
		pet_interaction_controller.call("_bind_pet_inputs")


func _on_pet_more_pressed() -> void:
	var cs: Node = get_tree().current_scene
	if cs is MainShellScene:
		(cs as MainShellScene).call("_select_tab", MainShellScene.TabId.PET)
		return
	var shell_path: String = "res://scenes/MainShell.tscn"
	if ResourceLoader.exists(shell_path):
		if has_node("/root/SignalBus"):
			get_node("/root/SignalBus").emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_PET)
		get_tree().change_scene_to_file(shell_path)
	else:
		get_tree().change_scene_to_file("res://scenes/PetUpgradeScene.tscn")


func _on_pet_place_btn_pressed() -> void:
	if pet_place_panel == null:
		return
	if _save_manager == null or not _save_manager.is_tutorial_completed("prologue_mom_done"):
		return
	if pet_place_panel.visible:
		pet_place_panel.hide_panel()
	else:
		pet_place_panel.show_panel_refresh()


func _open_inventory_for_seeding() -> void:
	if _warehouse_state == WarehouseFlowState.OPENING or _warehouse_state == WarehouseFlowState.SELECTING:
		_cleanup_warehouse_flow(true)
		return
	if _warehouse_state != WarehouseFlowState.IDLE:
		return
	_run_warehouse_flow()


func _run_warehouse_flow() -> void:
	if _save_manager == null or warehouse_bag_panel == null:
		return
	_warehouse_state = WarehouseFlowState.OPENING
	_warehouse_selected_seed_item_id = ""
	_warehouse_selected_crop = null
	_warehouse_has_seed_inventory = false
	_hide_pet_place_btn_for_warehouse_overlay()
	_bounce_warehouse_btn()
	var entries := _collect_warehouse_inventory_entries()
	warehouse_bag_panel.set_inventory(entries, _seed_crop_by_item)
	warehouse_bag_panel.show_panel()
	_warehouse_has_seed_inventory = warehouse_bag_panel.has_crop_entries()
	await _open_warehouse_mom_greeting_dialogue()
	if _warehouse_dialogue_ui == null:
		_cleanup_warehouse_flow(true)
		return
	if not _warehouse_has_seed_inventory:
		_warehouse_dialogue_ui.set_next_button_text("關閉")
		_warehouse_dialogue_ui.set_next_button_disabled(false)
		_warehouse_dialogue_ui.replace_current_line("家裡現在沒有可播種種子，先去商店逛逛吧。", "媽媽")
	_warehouse_state = WarehouseFlowState.SELECTING
	await _await_dialogue_completed_id(DialogueIds.HOMESTEAD_WAREHOUSE_GREETING)
	if _warehouse_state == WarehouseFlowState.IDLE:
		_restore_pet_place_btn_if_homestead_unlocked()
		return
	if _warehouse_selected_crop == null:
		_cleanup_warehouse_flow(true)
		return
	_warehouse_state = WarehouseFlowState.PLANTING
	warehouse_bag_panel.hide_panel()
	farm_grid.set_selected_crop(_warehouse_selected_crop.crop_id)
	await _auto_plant_all_empty_slots()
	_warehouse_state = WarehouseFlowState.CLOSING
	await _play_warehouse_planting_closing()
	_cleanup_warehouse_flow(false)


func _collect_warehouse_inventory_entries() -> Array[Dictionary]:
	var all_inventory: Dictionary = _save_manager.get_all_inventory() if _save_manager.has_method("get_all_inventory") else {}
	var entries: Array[Dictionary] = []
	var sorted_item_ids: Array = all_inventory.keys()
	sorted_item_ids.sort()
	for item_id_variant in sorted_item_ids:
		var item_id: String = String(item_id_variant)
		var amount: int = int(all_inventory[item_id])
		if amount <= 0:
			continue
		var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
		var is_seed: bool = _seed_crop_by_item.has(item_id)
		if item_res != null:
			is_seed = is_seed or item_res.item_type == "seed" or item_res.tags.has("seed")
		entries.append({
			"item_id": item_id,
			"amount": amount,
			"item_res": item_res,
			"is_seed": is_seed
		})
	return entries


func _on_warehouse_item_selected(item_id: String, category: String, _amount: int) -> void:
	if _warehouse_state != WarehouseFlowState.SELECTING and _warehouse_state != WarehouseFlowState.OPENING:
		return
	if _warehouse_dialogue_ui == null:
		return
	if category == "tab_general" or (category == "empty_general" and item_id.is_empty()):
		_warehouse_selected_seed_item_id = ""
		_warehouse_selected_crop = null
		_set_warehouse_single_close_mode()
		_warehouse_dialogue_ui.replace_current_line("右上角小按鈕可以切換排序喔!", "媽媽")
		return
	if category == "tab":
		_warehouse_selected_seed_item_id = ""
		_warehouse_selected_crop = null
		_set_warehouse_single_close_mode()
		_warehouse_dialogue_ui.replace_current_line(WAREHOUSE_GREETING_LINE, "媽媽")
		return
	if category == "empty" or category == "empty_general" or item_id.is_empty():
		_warehouse_selected_seed_item_id = ""
		_warehouse_selected_crop = null
		_set_warehouse_single_close_mode()
		_warehouse_dialogue_ui.replace_current_line(_random_warehouse_empty_chat_line(), "媽媽")
		return
	if category != "crop" or not _seed_crop_by_item.has(item_id):
		_warehouse_selected_seed_item_id = ""
		_warehouse_selected_crop = null
		_set_warehouse_single_close_mode()
		_warehouse_dialogue_ui.replace_current_line(_build_item_description_line(item_id), "媽媽")
		return
	if farm_grid.get_empty_slot_count() <= 0:
		_warehouse_selected_seed_item_id = ""
		_warehouse_selected_crop = null
		_warehouse_prompt_harvest = true
		_set_warehouse_harvest_prompt_mode()
		_warehouse_dialogue_ui.replace_current_line("地都種滿囉，先收成再來種新的吧！", "媽媽")
		return
	var crop: FarmCropResource = _seed_crop_by_item[item_id] as FarmCropResource
	if crop == null:
		return
	_warehouse_selected_seed_item_id = item_id
	_warehouse_selected_crop = crop
	_set_warehouse_confirm_mode()
	_warehouse_dialogue_ui.replace_current_line(_build_crop_description_line(item_id, crop), "媽媽")


func _open_warehouse_mom_greeting_dialogue() -> void:
	_warehouse_presenter = get_node_or_null("/root/NpcDialoguePresenter")
	if _warehouse_presenter == null:
		return
	var mom_anchor := _mom_npc()
	if mom_anchor is Node2D:
		_warehouse_mom_actor = mom_anchor as Node2D
		_reparent_mom_npc_under_main_bg_if_needed()
		_warehouse_mom_base_scale = _warehouse_mom_actor.scale
		_warehouse_mom_actor.position = WAREHOUSE_MOM_HOME_POS + Vector2(0.0, WAREHOUSE_MOM_NUDGE_DOWN_PX)
		_warehouse_mom_actor.scale = _warehouse_mom_base_scale * WAREHOUSE_MOM_SCALE_RATIO
		_warehouse_mom_actor.z_index = 6
		_warehouse_mom_actor.visible = true
		if _warehouse_mom_actor is CanvasItem:
			var mom_canvas := _warehouse_mom_actor as CanvasItem
			mom_canvas.modulate.a = 0.0
		_warehouse_mom_sprite = _warehouse_mom_actor.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if _warehouse_mom_sprite != null:
			_warehouse_mom_sprite.visible = true
		if _warehouse_mom_actor.has_method("play_expression"):
			_warehouse_mom_actor.call("play_expression", "idle_down")
	if _warehouse_presenter.has_method("get_dialogue_ui"):
		_warehouse_dialogue_ui = _warehouse_presenter.get_dialogue_ui()
	if _warehouse_dialogue_ui == null:
		return
	if not _warehouse_dialogue_ui.secondary_action_pressed.is_connected(_on_warehouse_dialogue_secondary_action):
		_warehouse_dialogue_ui.secondary_action_pressed.connect(_on_warehouse_dialogue_secondary_action)
	if not _warehouse_dialogue_ui.primary_action_pressed.is_connected(_on_warehouse_dialogue_primary_action):
		_warehouse_dialogue_ui.primary_action_pressed.connect(_on_warehouse_dialogue_primary_action)
	_warehouse_dialogue_ui.set_theater_mode(true)
	_warehouse_dialogue_ui.open_dialogue(
		DialogueIds.HOMESTEAD_WAREHOUSE_GREETING,
		"媽媽",
		PackedStringArray([WAREHOUSE_GREETING_LINE])
	)
	_set_warehouse_single_close_mode()
	if _warehouse_mom_actor != null and is_instance_valid(_warehouse_mom_actor) and _warehouse_mom_actor is CanvasItem:
		var fade_in := create_tween()
		fade_in.set_parallel(true)
		fade_in.tween_property(_warehouse_mom_actor as CanvasItem, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fade_in.parallel().tween_property(_warehouse_mom_actor, "position:x", _warehouse_mom_actor.position.x + WAREHOUSE_MOM_NUDGE_RIGHT_PX, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		await fade_in.finished


func _await_dialogue_completed_id(dialogue_id: String) -> void:
	var signal_bus: Node = get_node_or_null("/root/SignalBus")
	if signal_bus != null:
		while true:
			var completed_id: String = await signal_bus.dialogue_completed
			if completed_id == dialogue_id:
				return
	if _warehouse_dialogue_ui != null:
		while true:
			var completed_fb: String = await _warehouse_dialogue_ui.dialogue_finished
			if completed_fb == dialogue_id:
				return


func _build_crop_description_line(item_id: String, crop: FarmCropResource) -> String:
	var qty: int = _get_inventory_amount(item_id)
	# 種子分頁：台詞用種子物品名（例：冰晶花種子）；成熟作物名僅作為資料缺漏時後備。
	var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	var label_name := item_res.display_name if item_res != null and not item_res.display_name.is_empty() else ""
	if label_name.is_empty():
		label_name = crop.display_name if crop != null and not crop.display_name.is_empty() else item_id
	var first_line := "%s，現在有 %d 個。" % [label_name, qty]
	var second_line := crop.mom_hint if crop != null else ""
	second_line = String(second_line).strip_edges()
	if second_line.is_empty():
		return first_line
	return "%s\n%s" % [first_line, second_line]


func _build_item_description_line(item_id: String) -> String:
	var qty: int = _get_inventory_amount(item_id)
	var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	var item_name := item_res.display_name if item_res != null and not item_res.display_name.is_empty() else item_id
	return "%s! 現在有 %d 個~" % [item_name, qty]


func _get_inventory_amount(item_id: String) -> int:
	if _save_manager == null or not _save_manager.has_method("get_all_inventory"):
		return 0
	var all_inventory: Dictionary = _save_manager.get_all_inventory()
	return int(all_inventory.get(item_id, 0))


func _play_warehouse_planting_closing() -> void:
	if _warehouse_dialogue_ui == null:
		return
	_warehouse_dialogue_ui.open_dialogue(
		DialogueIds.HOMESTEAD_WAREHOUSE_DONE,
		"媽媽",
		PackedStringArray([WAREHOUSE_PLANTING_DONE_LINE])
	)
	_warehouse_dialogue_ui.set_next_button_visible(false)
	_warehouse_dialogue_ui.set_next_button_disabled(true)
	await _await_warehouse_mom_encourage_finished()
	await _slide_and_fade_warehouse_mom_actor()
	if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
		_warehouse_dialogue_ui.dismiss_dialogue_silent()


func _slide_and_fade_warehouse_mom_actor() -> void:
	if _warehouse_mom_actor == null or not is_instance_valid(_warehouse_mom_actor):
		return
	if not (_warehouse_mom_actor is Node2D) or not (_warehouse_mom_actor is CanvasItem):
		return
	var actor_node := _warehouse_mom_actor as Node2D
	var actor_canvas := _warehouse_mom_actor as CanvasItem
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(actor_node, "position:x", actor_node.position.x + 96.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(actor_canvas, "modulate:a", 0.0, 0.45)
	await tw.finished


func _await_warehouse_mom_encourage_finished() -> void:
	if _warehouse_mom_sprite == null or _warehouse_mom_sprite.sprite_frames == null:
		return
	var frames := _warehouse_mom_sprite.sprite_frames
	if not frames.has_animation(&"encourage"):
		return
	if frames.get_animation_loop(&"encourage"):
		await get_tree().create_timer(0.8).timeout
		return
	if _warehouse_mom_sprite.animation != &"encourage":
		return
	while is_instance_valid(_warehouse_mom_sprite) and _warehouse_mom_sprite.animation == &"encourage" and _warehouse_mom_sprite.is_playing():
		await get_tree().process_frame


func _random_warehouse_empty_chat_line() -> String:
	if WAREHOUSE_EMPTY_CHAT_LINES.is_empty():
		return WAREHOUSE_GREETING_LINE
	return WAREHOUSE_EMPTY_CHAT_LINES[randi() % WAREHOUSE_EMPTY_CHAT_LINES.size()]


func _set_warehouse_single_close_mode() -> void:
	if _warehouse_dialogue_ui == null:
		return
	_warehouse_dialogue_ui.set_hold_on_last_line_primary_action(true)
	_warehouse_dialogue_ui.set_dual_action_mode(false, "關閉")
	_warehouse_dialogue_ui.set_next_button_sfx_role("cancel")
	_warehouse_dialogue_ui.set_next_button_visible(true)
	_warehouse_dialogue_ui.set_next_button_disabled(false)


func _set_warehouse_harvest_prompt_mode() -> void:
	if _warehouse_dialogue_ui == null:
		return
	_warehouse_dialogue_ui.set_hold_on_last_line_primary_action(true)
	_warehouse_dialogue_ui.set_dual_action_mode(true, "快速採收", "關閉")
	_warehouse_dialogue_ui.set_next_button_sfx_role("confirm")
	_warehouse_dialogue_ui.set_secondary_button_sfx_role("cancel")
	_warehouse_dialogue_ui.set_next_button_visible(true)
	_warehouse_dialogue_ui.set_next_button_disabled(false)
	_warehouse_dialogue_ui.set_secondary_button_disabled(false)


func _set_warehouse_confirm_mode() -> void:
	if _warehouse_dialogue_ui == null:
		return
	_warehouse_dialogue_ui.set_hold_on_last_line_primary_action(true)
	_warehouse_dialogue_ui.set_dual_action_mode(true, "確定種植", "取消")
	_warehouse_dialogue_ui.set_next_button_sfx_role("confirm")
	_warehouse_dialogue_ui.set_secondary_button_sfx_role("cancel")
	_warehouse_dialogue_ui.set_next_button_visible(true)
	_warehouse_dialogue_ui.set_next_button_disabled(false)
	_warehouse_dialogue_ui.set_secondary_button_disabled(false)


func _on_warehouse_dialogue_primary_action(dialogue_id: String) -> void:
	if dialogue_id != DialogueIds.HOMESTEAD_WAREHOUSE_GREETING:
		return
	if _warehouse_state != WarehouseFlowState.OPENING and _warehouse_state != WarehouseFlowState.SELECTING:
		return
	# 種滿提示模式：主按鈕代表「快速採收」。
	if _warehouse_prompt_harvest:
		_warehouse_prompt_harvest = false
		if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
			_warehouse_dialogue_ui.set_next_button_disabled(true)
			_warehouse_dialogue_ui.set_secondary_button_disabled(true)
		_on_harvest_pressed()
		_warehouse_dialogue_ui.replace_current_line("採收好了！現在可以重新播種囉～", "媽媽")
		_set_warehouse_single_close_mode()
		return
	# 有選作物時，主按鈕代表「確定種植」：不先關對話框，直接讓流程往下走。
	if _warehouse_selected_crop != null:
		if _warehouse_mom_actor != null and is_instance_valid(_warehouse_mom_actor) and _warehouse_mom_actor.has_method("play_expression"):
			_warehouse_mom_actor.call("play_expression", "encourage")
		if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
			_warehouse_dialogue_ui.set_next_button_disabled(true)
			_warehouse_dialogue_ui.set_secondary_button_disabled(true)
		_emit_warehouse_dialogue_completed(DialogueIds.HOMESTEAD_WAREHOUSE_GREETING)
		return
	# 沒選作物時，主按鈕代表「關閉」：走儀式感收尾（媽媽先淡出）。
	_warehouse_selected_seed_item_id = ""
	_warehouse_selected_crop = null
	await _cleanup_warehouse_flow(true)
	_emit_warehouse_dialogue_completed(DialogueIds.HOMESTEAD_WAREHOUSE_GREETING)


func _emit_warehouse_dialogue_completed(dialogue_id: String) -> void:
	var signal_bus: Node = get_node_or_null("/root/SignalBus")
	if signal_bus != null:
		signal_bus.emit_signal("dialogue_completed", dialogue_id)
		return
	if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
		_warehouse_dialogue_ui.emit_signal("dialogue_finished", dialogue_id)


func _on_warehouse_dialogue_secondary_action(dialogue_id: String) -> void:
	if dialogue_id != DialogueIds.HOMESTEAD_WAREHOUSE_GREETING:
		return
	if _warehouse_state != WarehouseFlowState.OPENING and _warehouse_state != WarehouseFlowState.SELECTING:
		return
	# 種滿提示模式：次要按鈕代表「關閉」，直接關閉倉庫流程。
	if _warehouse_prompt_harvest:
		_warehouse_prompt_harvest = false
		await _cleanup_warehouse_flow(true)
		_emit_warehouse_dialogue_completed(DialogueIds.HOMESTEAD_WAREHOUSE_GREETING)
		return
	_warehouse_selected_seed_item_id = ""
	_warehouse_selected_crop = null
	if warehouse_bag_panel != null:
		warehouse_bag_panel.clear_selection()
	_set_warehouse_single_close_mode()
	if _warehouse_dialogue_ui != null:
		_warehouse_dialogue_ui.replace_current_line(WAREHOUSE_GREETING_LINE, "媽媽")


func _cleanup_warehouse_flow(dismiss_dialogue: bool) -> void:
	_warehouse_state = WarehouseFlowState.CLOSING
	_warehouse_prompt_harvest = false
	hint_label.text = ""
	var should_ritual_close := dismiss_dialogue
	if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
		if _warehouse_dialogue_ui.secondary_action_pressed.is_connected(_on_warehouse_dialogue_secondary_action):
			_warehouse_dialogue_ui.secondary_action_pressed.disconnect(_on_warehouse_dialogue_secondary_action)
		if _warehouse_dialogue_ui.primary_action_pressed.is_connected(_on_warehouse_dialogue_primary_action):
			_warehouse_dialogue_ui.primary_action_pressed.disconnect(_on_warehouse_dialogue_primary_action)
		_warehouse_dialogue_ui.set_next_button_visible(true)
		_warehouse_dialogue_ui.set_hold_on_last_line_primary_action(false)
		_warehouse_dialogue_ui.set_next_button_disabled(should_ritual_close)
		_warehouse_dialogue_ui.set_secondary_button_disabled(should_ritual_close)
	if should_ritual_close and _warehouse_mom_actor != null and is_instance_valid(_warehouse_mom_actor) and _warehouse_mom_actor is CanvasItem:
		var fade_out := create_tween()
		fade_out.tween_property(_warehouse_mom_actor as CanvasItem, "modulate:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await fade_out.finished
	if warehouse_bag_panel != null:
		warehouse_bag_panel.hide_panel()
	if _warehouse_dialogue_ui != null and is_instance_valid(_warehouse_dialogue_ui):
		if dismiss_dialogue:
			_warehouse_dialogue_ui.dismiss_dialogue_silent()
		_warehouse_dialogue_ui.set_theater_mode(false)
		_warehouse_dialogue_ui.set_next_button_disabled(false)
		_warehouse_dialogue_ui.set_secondary_button_disabled(false)
	if _warehouse_mom_actor != null and is_instance_valid(_warehouse_mom_actor):
		_warehouse_mom_actor.position = WAREHOUSE_MOM_HOME_POS
		_warehouse_mom_actor.scale = _warehouse_mom_base_scale
		if _warehouse_mom_actor is CanvasItem:
			(_warehouse_mom_actor as CanvasItem).modulate = Color.WHITE
		_warehouse_mom_actor.visible = false
	if _warehouse_mom_sprite != null and is_instance_valid(_warehouse_mom_sprite):
		_warehouse_mom_sprite.visible = false
	_warehouse_mom_actor = null
	_warehouse_mom_sprite = null
	_warehouse_mom_base_scale = Vector2.ONE
	_warehouse_dialogue_ui = null
	_warehouse_presenter = null
	_warehouse_selected_seed_item_id = ""
	_warehouse_selected_crop = null
	_warehouse_has_seed_inventory = false
	_warehouse_state = WarehouseFlowState.IDLE
	_restore_pet_place_btn_if_homestead_unlocked()


func _auto_plant_all_empty_slots() -> void:
	# 選定種子後，自動把所有空地補種，降低重複點擊成本。
	await farm_grid.plant_selected_batch(15)


func _enqueue_harvest_fly(from_world_pos: Vector2) -> void:
	_harvest_fly_queue.append(from_world_pos)
	if not _harvest_fly_playing:
		_play_harvest_fly_queue()


func _play_harvest_fly_queue() -> void:
	if _harvest_fly_playing:
		return
	_harvest_fly_playing = true
	var launch_index := 0
	while not _harvest_fly_queue.is_empty():
		var from_world_pos: Vector2 = _harvest_fly_queue.pop_front()
		_play_harvest_fly_once(from_world_pos, launch_index)
		launch_index += 1
		if not _harvest_fly_queue.is_empty() and harvest_fly_gap_sec > 0.0:
			var gap: float = maxf(0.015, harvest_fly_gap_sec - float(mini(launch_index, 3)) * 0.012)
			await get_tree().create_timer(gap).timeout
	_harvest_fly_playing = false


func _make_harvest_lightball_animated_sprite() -> AnimatedSprite2D:
	return PrologueTheaterFx.build_lightball_animated_sprite(PrologueTheaterFx.LIGHTBALL_FRAME_SEC)


func _play_harvest_fly_once(from_world_pos: Vector2, launch_index: int) -> void:
	if warehouse_btn == null:
		return
	var fly: CanvasItem
	var ball_s := harvest_fly_lightball_base_scale
	var start_scale := Vector2(ball_s, ball_s)
	var anim_spr := _make_harvest_lightball_animated_sprite()
	if anim_spr != null:
		anim_spr.modulate = Color(1.0, 0.95, 0.55, 1.0)
		anim_spr.scale = start_scale
		fly = anim_spr
	if fly == null:
		var icon := Label.new()
		icon.text = "✦"
		icon.add_theme_font_size_override("font_size", 32)
		icon.modulate = Color(1.0, 0.95, 0.55, 1.0)
		icon.scale = start_scale
		fly = icon
	add_child(fly)
	fly.global_position = from_world_pos
	var target := warehouse_btn.global_position + (warehouse_btn.size * 0.5)
	var fly_dur := maxf(harvest_fly_min_duration_sec, harvest_fly_base_duration_sec - float(launch_index) * harvest_fly_accel_step_sec)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fly, "global_position", target, fly_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(fly, "scale", start_scale * harvest_fly_lightball_end_scale_ratio, fly_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(fly, "modulate:a", 0.0, fly_dur)
	await tw.finished
	fly.queue_free()
	_bounce_warehouse_btn()


func _bounce_warehouse_btn() -> void:
	warehouse_btn.pivot_offset = Vector2(warehouse_btn.size.x * 0.5, warehouse_btn.size.y)
	var tw := create_tween()
	tw.tween_property(warehouse_btn, "scale", Vector2(1.16, 0.9), 0.07)
	tw.tween_property(warehouse_btn, "scale", Vector2(0.94, 1.08), 0.08)
	tw.tween_property(warehouse_btn, "scale", Vector2.ONE, 0.09)


func _seed_test_inventory() -> void:
	if _save_manager == null:
		return
	var to_seed: Dictionary = {
		"seed_ice_flower": 25,
		"seed_honey_bloom": 25,
		"seed_golden_wheat": 25
	}
	for item_id in to_seed.keys():
		var current: int = int(_save_manager.get_inventory_item(item_id))
		var target: int = int(to_seed[item_id])
		if current < target:
			_save_manager.set_inventory_item(item_id, target)
	_save_manager.save_now("seed_test_inventory")


func _maybe_trigger_prologue() -> void:
	await NpcDialoguePresenter.run_homestead_prologue_if_needed(self)
	_refresh_call_mom_button_visibility()
	_refresh_homestead_pets()
