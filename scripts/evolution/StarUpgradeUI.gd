extends Control
class_name StarUpgradeUI

@export var evolution_manager_path: NodePath
@export var pet_instance_id: String = ""
@export var essence_item_id: String = ""
@export var prefer_special_evolution: bool = false
@export var branch_form_id: String = ""

@onready var title_label: Label = %_deprecated_TitleLabel
@onready var star_label: Label = %_deprecated_StarLabel
@onready var essence_label: Label = %_deprecated_EssenceLabel
@onready var progress_bar: ProgressBar = %_deprecated_StarProgress
@onready var upgrade_button: Button = %_deprecated_UpgradeButton
@onready var evolve_button: Button = %_deprecated_EvolveButton

var _evolution_manager: EvolutionManager

func _ready() -> void:
	if _evolution_manager == null:
		_evolution_manager = get_node_or_null(evolution_manager_path) as EvolutionManager
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	evolve_button.pressed.connect(_on_evolve_pressed)
	_refresh()


func set_evolution_manager(m: EvolutionManager) -> void:
	_evolution_manager = m
	_refresh()

func bind_pet(instance_id: String, item_id: String) -> void:
	pet_instance_id = instance_id
	essence_item_id = item_id
	_refresh()

func set_evolution_preference(use_special: bool, branch_id: String = "") -> void:
	prefer_special_evolution = use_special
	branch_form_id = branch_id

func refresh_ui() -> void:
	_refresh()


func sync_evolution_manager_from_path() -> void:
	if evolution_manager_path.is_empty():
		return
	_evolution_manager = get_node_or_null(evolution_manager_path) as EvolutionManager
	_refresh()


func set_evolve_button_visible(visible_on: bool) -> void:
	evolve_button.visible = visible_on

func _refresh() -> void:
	if _evolution_manager == null or pet_instance_id.is_empty():
		_set_ui_enabled(false)
		return
	var state := _evolution_manager.get_pet_state(pet_instance_id)
	if state.is_empty():
		_set_ui_enabled(false)
		return

	var pet_resource: PetResource = state.get("pet_resource")
	var star_level = int(state.get("star_level", 1))
	var max_star := 5
	var need_for_next: int = 0
	if star_level < max_star:
		need_for_next = int(_evolution_manager.star_essence_costs.get(star_level, 0))
	var current_essence: int = _get_essence_count()

	title_label.text = String(pet_resource.display_name if pet_resource != null else pet_instance_id)
	star_label.text = "星級：%d/%d" % [star_level, max_star]
	if star_level >= max_star:
		essence_label.text = "精華：%d（已滿星）" % current_essence
	elif need_for_next <= 0:
		essence_label.text = "精華：%d / -" % current_essence
	else:
		essence_label.text = "精華：%d / %d" % [current_essence, need_for_next]

	progress_bar.max_value = max(need_for_next, 1)
	progress_bar.value = min(current_essence, need_for_next)
	upgrade_button.disabled = star_level >= max_star or need_for_next <= 0 or current_essence < need_for_next
	evolve_button.disabled = not _evolution_manager.can_evolve_now(pet_instance_id)

func _on_upgrade_pressed() -> void:
	if _evolution_manager == null:
		return
	var result := _evolution_manager.request_star_upgrade(pet_instance_id, essence_item_id)
	if bool(result.get("ok", false)):
		_emit_homestead_refresh()
		_refresh()

func _on_evolve_pressed() -> void:
	if _evolution_manager == null:
		return
	var _result = await _evolution_manager.request_evolution(pet_instance_id, prefer_special_evolution, branch_form_id)
	_emit_homestead_refresh()
	_refresh()

func _emit_homestead_refresh() -> void:
	if has_node("/root/ProgressionSignals"):
		get_node("/root/ProgressionSignals").emit_signal("homestead_pet_refresh_requested", pet_instance_id)

func _get_essence_count() -> int:
	if essence_item_id.is_empty():
		return 0
	if not has_node("/root/SaveManager"):
		return 0
	var save_manager := get_node("/root/SaveManager")
	if not save_manager.has_method("get_inventory_item"):
		return 0
	return int(save_manager.call("get_inventory_item", essence_item_id))

func _set_ui_enabled(enabled: bool) -> void:
	upgrade_button.disabled = not enabled
	evolve_button.disabled = not enabled
	title_label.text = "未綁定寵物"
	star_label.text = "星級：-"
	essence_label.text = "精華：-"
	progress_bar.max_value = 1
	progress_bar.value = 0
