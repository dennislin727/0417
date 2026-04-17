extends Node
class_name EvolutionManager

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

@export var special_checker_path: NodePath
@export var ritual_controller_path: NodePath
@export var form_resource_map: Dictionary = {}
@export var star_essence_costs: Dictionary = {
	1: 10,
	2: 20,
	3: 30,
	4: 50
}

var _pet_instances: Dictionary = {}
var _special_checker: SpecialEvolutionChecker
var _ritual_controller: EvolutionAnimController

func _ready() -> void:
	_special_checker = get_node_or_null(special_checker_path)
	_ritual_controller = get_node_or_null(ritual_controller_path)

func clear_registered_instances() -> void:
	_pet_instances.clear()


func register_pet_instance(pet_instance_id: String, pet_form_id: String, star_level: int = 1, pet_level: int = 1) -> void:
	var pet_resource: PetResource = _resolve_pet_resource(pet_form_id)
	if pet_resource == null:
		return
	_pet_instances[pet_instance_id] = {
		"pet_resource": pet_resource,
		"form_id": pet_form_id,
		"star_level": clampi(star_level, 1, 5),
		"pet_level": clampi(pet_level, 1, _PetProgression.MAX_PET_LEVEL)
	}

func get_pet_state(pet_instance_id: String) -> Dictionary:
	return _pet_instances.get(pet_instance_id, {}).duplicate(true)

func request_star_upgrade(pet_instance_id: String, essence_item_id: String) -> Dictionary:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return {"ok": false, "reason": "pet_not_found"}

	var from_star: int = int(state.get("star_level", 1))
	if from_star >= 5:
		return {"ok": false, "reason": "already_max_star"}

	var cost: int = int(star_essence_costs.get(from_star, -1))
	if cost <= 0:
		return {"ok": false, "reason": "cost_not_configured"}

	if not _consume_essence(essence_item_id, cost):
		return {"ok": false, "reason": "essence_insufficient", "required": cost}

	var to_star: int = from_star + 1
	state["star_level"] = to_star
	if not state.has("pet_level"):
		state["pet_level"] = 1
	_pet_instances[pet_instance_id] = state

	if has_node("/root/ProgressionSignals"):
		get_node("/root/ProgressionSignals").emit_signal("pet_star_upgraded", pet_instance_id, from_star, to_star)
	if has_node("/root/SignalBus"):
		get_node("/root/SignalBus").emit_signal("save_requested", "pet_star_upgrade")
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		if save_manager.has_method("upsert_pet_entry"):
			var form_id: String = String(state.get("form_id", ""))
			var persisted_essence: String = essence_item_id
			if persisted_essence.is_empty():
				persisted_essence = resolve_star_essence_item_id(form_id)
			save_manager.call("upsert_pet_entry", pet_instance_id, form_id, to_star, persisted_essence)
			save_manager.call("save_now", "pet_star_upgrade")

	return {
		"ok": true,
		"from_star": from_star,
		"to_star": to_star,
		"cost": cost,
		"can_evolve": can_evolve_now(pet_instance_id)
	}

func can_evolve_now(pet_instance_id: String) -> bool:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return false
	var pet_resource: PetResource = state.get("pet_resource")
	var star_level: int = int(state.get("star_level", 1))
	if pet_resource == null or pet_resource.is_final_form:
		return false
	if not _get_standard_target_form_id(pet_resource, star_level).is_empty():
		return true
	if _special_checker != null:
		return not _special_checker.find_available_special_target(String(state.get("form_id", ""))).is_empty()
	return false

func get_evolution_options(pet_instance_id: String) -> Dictionary:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return {}
	var pet_resource: PetResource = state.get("pet_resource")
	var star_level: int = int(state.get("star_level", 1))
	var options: Dictionary = {
		"standard": _get_standard_target_form_id(pet_resource, star_level),
		"special": {}
	}
	if _special_checker != null:
		options["special"] = _special_checker.find_available_special_target(String(state.get("form_id", "")))
	return options


## 進化頁預覽用：忽略星級門檻與素材持有數，仍遵守「非最終形」與資料上有的路線。
func get_evolution_preview_options(pet_instance_id: String) -> Dictionary:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return {}
	var pet_resource: PetResource = state.get("pet_resource")
	if pet_resource == null or pet_resource.is_final_form:
		return {"standard": "", "special": {}}
	var star_level: int = int(state.get("star_level", 1))
	var out: Dictionary = {
		"standard": _get_standard_preview_form_id(pet_resource, star_level),
		"special": {}
	}
	if _special_checker != null:
		out["special"] = (_special_checker as SpecialEvolutionChecker).peek_special_evolution_rule(String(state.get("form_id", "")))
	return out

func request_evolution(pet_instance_id: String, prefer_special: bool = false, branch_form_id: String = "") -> Dictionary:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return {"ok": false, "reason": "pet_not_found"}
	var from_form_id: String = String(state.get("form_id", ""))
	var pet_resource: PetResource = state.get("pet_resource")
	var star_level: int = int(state.get("star_level", 1))
	if pet_resource == null or pet_resource.is_final_form:
		return {"ok": false, "reason": "final_form"}

	var standard_target: String = _get_standard_target_form_id(pet_resource, star_level, branch_form_id)
	var available_special: Dictionary = {}
	if _special_checker != null:
		available_special = _special_checker.find_available_special_target(from_form_id)
	var has_special_option: bool = not available_special.is_empty()
	var has_standard_option: bool = not standard_target.is_empty()

	if not has_standard_option and not has_special_option:
		return {"ok": false, "reason": "evolution_locked"}

	var ritual_choice: String = "special" if prefer_special else "standard"
	if _ritual_controller != null:
		ritual_choice = await _ritual_controller.play_ritual_choice(has_special_option)

	var is_special: bool = false
	var special_data: Dictionary = {}
	var to_form_id: String = ""
	if ritual_choice == "special" and has_special_option and _special_checker != null:
		special_data = _special_checker.consume_special_requirement(from_form_id)
		to_form_id = String(special_data.get("to_form_id", ""))
		is_special = not to_form_id.is_empty()

	if to_form_id.is_empty() and has_standard_option:
		to_form_id = standard_target
		is_special = false
		special_data = {}
	if to_form_id.is_empty():
		return {"ok": false, "reason": "special_requirement_missing"}

	var evolved_resource: PetResource = _resolve_pet_resource(to_form_id)
	if evolved_resource == null:
		return {"ok": false, "reason": "target_form_missing"}
	if _ritual_controller != null:
		await _ritual_controller.play_reveal(evolved_resource)

	state["pet_resource"] = evolved_resource
	state["form_id"] = to_form_id
	_pet_instances[pet_instance_id] = state

	if has_node("/root/ProgressionSignals"):
		get_node("/root/ProgressionSignals").emit_signal("pet_evolved", pet_instance_id, from_form_id, to_form_id, is_special)
	if has_node("/root/SignalBus"):
		get_node("/root/SignalBus").emit_signal("save_requested", "pet_evolution")

	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		if save_manager.has_method("request_save_evolution"):
			var final_star: int = int(state.get("star_level", 1))
			save_manager.call("request_save_evolution", pet_instance_id, to_form_id, final_star, resolve_star_essence_item_id(to_form_id))

	return {
		"ok": true,
		"from_form_id": from_form_id,
		"to_form_id": to_form_id,
		"is_special": is_special,
		"special_cost": special_data
	}

func build_scaled_stats(pet_instance_id: String) -> Dictionary:
	var state: Dictionary = _pet_instances.get(pet_instance_id, {})
	if state.is_empty():
		return {}
	var pet_resource: PetResource = state.get("pet_resource")
	if pet_resource == null:
		return {}

	var star_level: int = int(state.get("star_level", 1))
	var pet_level: int = clampi(int(state.get("pet_level", 1)), 1, _PetProgression.MAX_PET_LEVEL)
	var base_stats: Dictionary = pet_resource.base_stats.duplicate(true)
	return _PetProgression.apply_star_and_level_to_stats(base_stats, star_level, pet_level)

func _get_standard_target_form_id(pet_resource: PetResource, star_level: int, branch_form_id: String = "") -> String:
	if pet_resource == null:
		return ""
	if star_level >= 5 and pet_resource.evolution_branch_ids.is_empty():
		return ""

	if star_level >= 5 and not pet_resource.evolution_branch_ids.is_empty():
		if branch_form_id.is_empty():
			return String(pet_resource.evolution_branch_ids[0])
		for branch in pet_resource.evolution_branch_ids:
			if String(branch) == branch_form_id:
				return branch_form_id
		return ""

	if star_level >= 3:
		return String(pet_resource.evolution_id)
	return ""


func _get_standard_preview_form_id(pet_resource: PetResource, star_level: int) -> String:
	if pet_resource == null:
		return ""
	if not pet_resource.evolution_branch_ids.is_empty():
		if star_level >= 5:
			return String(pet_resource.evolution_branch_ids[0])
		if not String(pet_resource.evolution_id).is_empty():
			return String(pet_resource.evolution_id)
		return String(pet_resource.evolution_branch_ids[0])
	if not String(pet_resource.evolution_id).is_empty():
		return String(pet_resource.evolution_id)
	return ""

func _resolve_pet_resource(form_id: String) -> PetResource:
	var mapped_path: String = String(form_resource_map.get(form_id, ""))
	if mapped_path.is_empty():
		return null
	var resource: Resource = load(mapped_path)
	if resource is PetResource:
		return resource
	return null

func _consume_essence(item_id: String, amount: int) -> bool:
	if item_id.is_empty() or amount <= 0:
		return false
	if not has_node("/root/SaveManager"):
		return false
	var save_manager: Node = get_node("/root/SaveManager")
	if not save_manager.has_method("get_inventory_item") or not save_manager.has_method("set_inventory_item"):
		return false

	var current_amount: int = int(save_manager.call("get_inventory_item", item_id))
	if current_amount < amount:
		return false
	save_manager.call("set_inventory_item", item_id, current_amount - amount)
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_consumed", item_id, amount, "pet_star_upgrade")
	return true

func resolve_star_essence_item_id(form_id: String) -> String:
	var pet: PetResource = _resolve_pet_resource(form_id)
	if pet != null:
		if not pet.star_essence_item_id.is_empty():
			return pet.star_essence_item_id
		if not pet.species.is_empty():
			return "pet_essence_%s_001" % pet.species
	return _legacy_star_essence_item_id_for_form(form_id)


func _legacy_star_essence_item_id_for_form(form_id: String) -> String:
	# new format: "species/pet_species_001" → extract species before "/"
	var slash_idx := form_id.find("/")
	if slash_idx > 0:
		return "pet_essence_%s_001" % form_id.substr(0, slash_idx)
	# old format: "pet_water_001" → tokens[1] = "water"
	var tokens := form_id.split("_")
	if tokens.size() < 2:
		return ""
	return "pet_essence_%s_001" % String(tokens[1])
