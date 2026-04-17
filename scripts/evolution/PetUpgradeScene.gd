extends Control
class_name PetUpgradeScene

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

enum PetPageState { BAG, DETAIL, EVOLUTION }

@onready var evolution_manager: EvolutionManager = %PetEvolutionManager
@onready var star_ui: StarUpgradeUI = %StarUpgradePanel
@onready var standalone_exit_btn: Button = %StandaloneExitButton

@onready var _pet_bag_view: Control = %PetBagView
@onready var _pet_detail_view: Control = %PetDetailView
@onready var _pet_evo_view: Control = %PetEvoView

var view_stack: Array[PetPageState] = []
var _selected_instance_id: String = ""

var _pet_rows: Array[Dictionary] = []
var _focus_material_item_id: String = ""
var _star_ui_original_parent: Node
var _star_ui_original_index: int = 0


func _ready() -> void:
	standalone_exit_btn.pressed.connect(_on_standalone_exit_pressed)
	standalone_exit_btn.visible = _needs_standalone_exit_button()
	if star_ui != null:
		_star_ui_original_parent = star_ui.get_parent()
		_star_ui_original_index = star_ui.get_index()
	_focus_material_item_id = _consume_pending_focus_material()
	_load_pet_rows_from_save()
	_register_demo_pets()
	if star_ui != null:
		star_ui.set_evolution_manager(evolution_manager)
	_connect_signal_bus()
	if _pet_rows.is_empty():
		_apply_empty_roster_ui()
	else:
		var target_index: int = _find_focus_pet_index(_focus_material_item_id)
		if target_index < 0:
			target_index = 0
		_sync_star_ui_to_row_index(target_index)
	_bind_new_pet_views()
	_reset_nav_to_bag()


func _needs_standalone_exit_button() -> bool:
	var p: Node = get_parent()
	return not (p is SubViewport)


func _on_standalone_exit_pressed() -> void:
	if has_node("/root/SignalBus"):
		get_node("/root/SignalBus").emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_HOME)
	get_tree().change_scene_to_file("res://scenes/MainShell.tscn")


func switch_to(state: PetPageState) -> void:
	view_stack.append(state)
	_apply_visibility(state)


func go_back() -> void:
	if view_stack.size() <= 1:
		return
	view_stack.pop_back()
	_apply_visibility(view_stack.back())


func _reset_nav_to_bag() -> void:
	view_stack.clear()
	view_stack.append(PetPageState.BAG)
	_apply_visibility(PetPageState.BAG)
	if _pet_bag_view != null and _pet_bag_view.has_method("refresh"):
		_pet_bag_view.call("refresh")


func _apply_visibility(state: PetPageState) -> void:
	if _pet_bag_view != null:
		_pet_bag_view.visible = (state == PetPageState.BAG)
	if _pet_detail_view != null:
		_pet_detail_view.visible = (state == PetPageState.DETAIL)
	if _pet_evo_view != null:
		_pet_evo_view.visible = (state == PetPageState.EVOLUTION)
	if state == PetPageState.DETAIL and _pet_detail_view != null:
		_pet_detail_view.call("refresh", _selected_instance_id)
		_sync_star_ui_to_current_selection()
	if state == PetPageState.EVOLUTION and _pet_evo_view != null:
		_pet_evo_view.call("refresh", _selected_instance_id)


func _sync_star_ui_to_current_selection() -> void:
	if star_ui == null:
		return
	if _selected_instance_id.is_empty():
		star_ui.bind_pet("", "")
		return
	star_ui.bind_pet(_selected_instance_id, _essence_for_instance_id(_selected_instance_id))


func _sync_star_ui_to_row_index(row_index: int) -> void:
	if star_ui == null or row_index < 0 or row_index >= _pet_rows.size():
		if star_ui != null:
			star_ui.bind_pet("", "")
		return
	var row: Dictionary = _pet_rows[row_index]
	star_ui.bind_pet(String(row.get("instance_id", "")), String(row.get("essence", "")))


func _bind_new_pet_views() -> void:
	if _pet_bag_view != null and _pet_bag_view.has_signal("pet_slot_selected"):
		if not _pet_bag_view.pet_slot_selected.is_connected(_on_new_bag_slot_selected):
			_pet_bag_view.pet_slot_selected.connect(_on_new_bag_slot_selected)
	if _pet_detail_view != null:
		if _pet_detail_view.has_signal("back_pressed") and not _pet_detail_view.back_pressed.is_connected(go_back):
			_pet_detail_view.back_pressed.connect(go_back)
		if _pet_detail_view.has_signal("evolution_pressed") and not _pet_detail_view.evolution_pressed.is_connected(_on_detail_evolution_pressed):
			_pet_detail_view.evolution_pressed.connect(_on_detail_evolution_pressed)
		if _pet_detail_view.has_signal("release_pressed") and not _pet_detail_view.release_pressed.is_connected(_on_release_confirmed):
			_pet_detail_view.release_pressed.connect(_on_release_confirmed)
	if _pet_evo_view != null:
		if _pet_evo_view.has_signal("back_pressed") and not _pet_evo_view.back_pressed.is_connected(go_back):
			_pet_evo_view.back_pressed.connect(go_back)
		if _pet_evo_view.has_signal("confirm_evolution") and not _pet_evo_view.confirm_evolution.is_connected(_on_evo_confirm):
			_pet_evo_view.confirm_evolution.connect(_on_evo_confirm)


func _on_new_bag_slot_selected(instance_id: String) -> void:
	_selected_instance_id = instance_id
	switch_to(PetPageState.DETAIL)


func _on_detail_evolution_pressed() -> void:
	switch_to(PetPageState.EVOLUTION)


func _essence_for_instance_id(instance_id: String) -> String:
	for row in _pet_rows:
		if String(row.get("instance_id", "")) != instance_id:
			continue
		var e: String = String(row.get("essence", ""))
		if not e.is_empty():
			return e
		var fid: String = String(row.get("form_id", ""))
		if evolution_manager != null:
			return evolution_manager.resolve_star_essence_item_id(fid)
		return ""
	return ""


func _on_evo_confirm(prefer_special: bool, branch_id: String) -> void:
	if evolution_manager == null:
		return
	var result: Dictionary = await evolution_manager.request_evolution(_selected_instance_id, prefer_special, branch_id)
	if bool(result.get("ok", false)):
		_load_pet_rows_from_save()
		_register_demo_pets()
		go_back()
		if _pet_detail_view != null:
			_pet_detail_view.call("refresh", _selected_instance_id)
		if _pet_bag_view != null and _pet_bag_view.has_method("refresh"):
			_pet_bag_view.call("refresh")
		_sync_star_ui_to_current_selection()
	else:
		push_warning("進化失敗: " + str(result.get("reason", "")))
		if _pet_evo_view != null and _pet_evo_view.has_method("set_confirm_enabled"):
			_pet_evo_view.call("set_confirm_enabled", true)


func _on_release_confirmed() -> void:
	if _selected_instance_id.is_empty():
		return
	if not SaveManager.has_method("get_pet_roster") or not SaveManager.has_method("set_pet_roster") or not SaveManager.has_method("save_now"):
		return
	var released_id := _selected_instance_id
	var next: Array[Dictionary] = []
	for e in SaveManager.get_pet_roster():
		if String(e.get("instance_id", "")) == released_id:
			continue
		next.append(e)
	SaveManager.set_pet_roster(next)
	SaveManager.save_now("pet_release")
	_load_pet_rows_from_save()
	evolution_manager.clear_registered_instances()
	_register_demo_pets()
	_selected_instance_id = ""
	if star_ui != null:
		star_ui.bind_pet("", "")
	_reset_nav_to_bag()
	if has_node("/root/ProgressionSignals"):
		get_node("/root/ProgressionSignals").emit_signal("homestead_pet_refresh_requested", released_id)


func _register_demo_pets() -> void:
	evolution_manager.clear_registered_instances()
	for row in _pet_rows:
		evolution_manager.register_pet_instance(
			String(row.get("instance_id", "")),
			String(row.get("form_id", "")),
			int(row.get("star_level", row.get("star", 1))),
			int(row.get("pet_level", 1))
		)


func _load_pet_rows_from_save() -> void:
	if not has_node("/root/SaveManager"):
		return
	var save_manager := get_node("/root/SaveManager")
	if not save_manager.has_method("get_pet_roster"):
		return

	var roster = save_manager.call("get_pet_roster")
	if not (roster is Array) or roster.is_empty():
		_pet_rows.clear()
		return

	_pet_rows.clear()
	for entry in roster:
		if not (entry is Dictionary):
			continue
		var form_id = String(entry.get("form_id", ""))
		if form_id.is_empty():
			continue
		var instance_id = String(entry.get("instance_id", ""))
		var star_level = clampi(int(entry.get("star_level", 1)), 1, 5)
		var pet_level = clampi(int(entry.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL)
		var essence_item_id = String(entry.get("essence_item_id", ""))
		if essence_item_id.is_empty() and evolution_manager != null:
			essence_item_id = evolution_manager.resolve_star_essence_item_id(form_id)
		_pet_rows.append({
			"instance_id": instance_id,
			"form_id": form_id,
			"star_level": star_level,
			"pet_level": pet_level,
			"essence": essence_item_id
		})


func _apply_empty_roster_ui() -> void:
	if star_ui != null:
		star_ui.bind_pet("", "")


func _connect_signal_bus() -> void:
	if not has_node("/root/ProgressionSignals"):
		return
	var prog: Node = get_node("/root/ProgressionSignals")
	if prog.has_signal("homestead_pet_refresh_requested"):
		if not prog.homestead_pet_refresh_requested.is_connected(_on_pet_roster_refresh_requested):
			prog.homestead_pet_refresh_requested.connect(_on_pet_roster_refresh_requested)
	if prog.has_signal("pet_star_upgraded"):
		if not prog.pet_star_upgraded.is_connected(_on_bus_pet_star_or_level):
			prog.pet_star_upgraded.connect(_on_bus_pet_star_or_level)
	if prog.has_signal("pet_level_changed"):
		if not prog.pet_level_changed.is_connected(_on_bus_pet_star_or_level):
			prog.pet_level_changed.connect(_on_bus_pet_star_or_level)
	if prog.has_signal("pet_evolved"):
		if not prog.pet_evolved.is_connected(_on_bus_pet_evolved):
			prog.pet_evolved.connect(_on_bus_pet_evolved)


func _on_bus_pet_star_or_level(_instance_id: String, _from: int, _to: int) -> void:
	_refresh_after_progression_bus_event()


func _on_bus_pet_evolved(_instance_id: String, _from_form_id: String, _to_form_id: String, _is_special: bool) -> void:
	_refresh_after_progression_bus_event()


func _refresh_after_progression_bus_event() -> void:
	_load_pet_rows_from_save()
	_register_demo_pets()
	if _pet_bag_view != null and _pet_bag_view.has_method("refresh"):
		_pet_bag_view.call("refresh")
	if not _selected_instance_id.is_empty() and _pet_detail_view != null and _pet_detail_view.visible:
		_pet_detail_view.call("refresh", _selected_instance_id)
	if not _selected_instance_id.is_empty() and _pet_evo_view != null and _pet_evo_view.visible:
		_pet_evo_view.call("refresh", _selected_instance_id)
	_sync_star_ui_to_current_selection()
	if star_ui != null:
		star_ui.refresh_ui()


func _on_pet_roster_refresh_requested(_unused_instance_id: String) -> void:
	_load_pet_rows_from_save()
	_register_demo_pets()
	if _pet_rows.is_empty():
		_apply_empty_roster_ui()
	else:
		var still_has: bool = false
		if not _selected_instance_id.is_empty():
			for row in _pet_rows:
				if String(row.get("instance_id", "")) == _selected_instance_id:
					still_has = true
					break
		if not still_has:
			_selected_instance_id = ""
			_reset_nav_to_bag()
		else:
			_sync_star_ui_to_current_selection()
	if _pet_bag_view != null and _pet_bag_view.has_method("refresh"):
		_pet_bag_view.call("refresh")
	if not _selected_instance_id.is_empty() and _pet_detail_view != null and _pet_detail_view.visible:
		_pet_detail_view.call("refresh", _selected_instance_id)


func _consume_pending_focus_material() -> String:
	if not has_node("/root/GameFlow"):
		return ""
	var game_flow: Node = get_node("/root/GameFlow")
	if not game_flow.has_method("consume_pet_evolution_focus"):
		return ""
	return String(game_flow.call("consume_pet_evolution_focus"))


func _find_focus_pet_index(material_item_id: String) -> int:
	if _pet_rows.is_empty():
		return -1
	for i in range(_pet_rows.size()):
		var row: Dictionary = _pet_rows[i]
		var instance_id: String = String(row.get("instance_id", ""))
		if instance_id.is_empty():
			continue
		var options: Dictionary = evolution_manager.get_evolution_options(instance_id)
		var special_dict: Dictionary = options.get("special", {}) as Dictionary
		if special_dict.is_empty():
			continue
		var required_item_id: String = String(special_dict.get("required_item_id", ""))
		if material_item_id.is_empty() or required_item_id == material_item_id:
			return i
	for i in range(_pet_rows.size()):
		var row: Dictionary = _pet_rows[i]
		var instance_id: String = String(row.get("instance_id", ""))
		if instance_id.is_empty():
			continue
		if evolution_manager.can_evolve_now(instance_id):
			return i
	return -1
