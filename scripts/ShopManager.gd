extends Node
class_name ShopManager

signal craft_completed(recipe_id: String, count: int)

@export var recipes: Array[CraftRecipeResource] = []

var _save_manager: Node
var _recipe_by_id: Dictionary = {}
var _unlocked_recipe_ids: Dictionary = {}

func _ready() -> void:
	_index_recipes()

func bind_save_manager(save_manager: Node) -> void:
	_save_manager = save_manager
	_index_recipes()
	_load_unlocks_from_save()

func get_unlocked_recipe_ids() -> PackedStringArray:
	return PackedStringArray(_unlocked_recipe_ids.keys())

func on_new_material_obtained(item_id: String) -> void:
	var changed: bool = false
	for recipe in _indexed_recipes():
		if recipe == null:
			continue
		if recipe.unlock_item_ids.is_empty():
			continue
		if item_id in recipe.unlock_item_ids and not _unlocked_recipe_ids.has(recipe.recipe_id):
			_unlocked_recipe_ids[recipe.recipe_id] = true
			changed = true
	if changed:
		_persist_unlocks()

func craft(recipe_id: String, count: int = 1) -> bool:
	var recipe: CraftRecipeResource = _recipe_by_id.get(recipe_id, null)
	if recipe == null:
		return false
	if not _unlocked_recipe_ids.has(recipe_id) and not recipe.unlock_item_ids.is_empty():
		return false
	if _save_manager == null:
		return false
	var final_count: int = maxi(count, 1)
	if not _can_pay(recipe, final_count):
		return false

	for input in recipe.input_items:
		var item_id = String(input.get("item_id", ""))
		var amount: int = _resolved_input_amount(recipe, input) * final_count
		var current: int = int(_save_manager.get_inventory_item(item_id))
		_save_manager.set_inventory_item(item_id, current - amount)
		_emit_item_consumed(item_id, amount, "shop_%s" % recipe.shop_type)

	for output in recipe.output_items:
		var item_id = String(output.get("item_id", ""))
		var amount = int(output.get("amount", 0)) * final_count
		var current: int = int(_save_manager.get_inventory_item(item_id))
		_save_manager.set_inventory_item(item_id, current + amount)
		_emit_item_granted(item_id, amount, "shop_%s" % recipe.shop_type)

	_save_manager.request_save("shop_craft")
	craft_completed.emit(recipe_id, final_count)
	return true

func get_recipes_by_shop(shop_type: String) -> Array[CraftRecipeResource]:
	var out: Array[CraftRecipeResource] = []
	for recipe in _indexed_recipes():
		if recipe == null:
			continue
		if recipe.shop_type != shop_type:
			continue
		if recipe.unlock_item_ids.is_empty() or _unlocked_recipe_ids.has(recipe.recipe_id):
			out.append(recipe)
	return out

func get_recipe(recipe_id: String) -> CraftRecipeResource:
	return _recipe_by_id.get(recipe_id, null)


func is_equip_item(item_id: String) -> bool:
	return ItemDataHelper.item_has_tag(item_id, "equip")

func _index_recipes() -> void:
	_recipe_by_id.clear()
	for recipe in _resolved_recipe_sources():
		if recipe != null and not recipe.recipe_id.is_empty():
			_recipe_by_id[recipe.recipe_id] = recipe


func _indexed_recipes() -> Array[CraftRecipeResource]:
	var out: Array[CraftRecipeResource] = []
	for v in _recipe_by_id.values():
		if v is CraftRecipeResource:
			out.append(v as CraftRecipeResource)
	return out


func _resolved_recipe_sources() -> Array[CraftRecipeResource]:
	var resolved: Array[CraftRecipeResource] = []
	var seen: Dictionary = {}
	for recipe in recipes:
		if recipe == null or recipe.recipe_id.is_empty():
			continue
		if seen.has(recipe.recipe_id):
			continue
		seen[recipe.recipe_id] = true
		resolved.append(recipe)
	for recipe in _load_recipe_resources_from_data():
		if recipe == null or recipe.recipe_id.is_empty():
			continue
		if seen.has(recipe.recipe_id):
			continue
		seen[recipe.recipe_id] = true
		resolved.append(recipe)
	return resolved


func _load_recipe_resources_from_data() -> Array[CraftRecipeResource]:
	var found_paths: Array[String] = []
	_collect_tres_paths_recursive("res://data/recipes", found_paths)
	found_paths.sort()
	var out: Array[CraftRecipeResource] = []
	for path in found_paths:
		if not ResourceLoader.exists(path):
			continue
		var loaded: Resource = load(path)
		if loaded is CraftRecipeResource:
			out.append(loaded as CraftRecipeResource)
	return out


func _collect_tres_paths_recursive(dir_path: String, out_paths: Array[String]) -> void:
	# 使用靜態 API 以相容 HTML5/PCK 虛擬檔案系統
	var files := DirAccess.get_files_at(dir_path)
	for f: String in files:
		if f.ends_with(".tres") or f.ends_with(".res"):
			out_paths.append(dir_path.path_join(f))
	var dirs := DirAccess.get_directories_at(dir_path)
	for d: String in dirs:
		if d.begins_with("."):
			continue
		_collect_tres_paths_recursive(dir_path.path_join(d), out_paths)

func _load_unlocks_from_save() -> void:
	_unlocked_recipe_ids.clear()
	if _save_manager == null:
		return
	var unlocks: PackedStringArray = _save_manager.get_shop_unlocks()
	for recipe_id in unlocks:
		_unlocked_recipe_ids[recipe_id] = true

func _persist_unlocks() -> void:
	if _save_manager == null:
		return
	_save_manager.set_shop_unlocks(PackedStringArray(_unlocked_recipe_ids.keys()))
	_save_manager.request_save("shop_unlock")

func _can_pay(recipe: CraftRecipeResource, count: int) -> bool:
	for input in recipe.input_items:
		var item_id = String(input.get("item_id", ""))
		var amount: int = _resolved_input_amount(recipe, input) * count
		if _save_manager.get_inventory_item(item_id) < amount:
			return false
	return true


func _resolved_input_amount(recipe: CraftRecipeResource, input: Dictionary) -> int:
	var base_amount: int = int(input.get("amount", 0))
	return base_amount * _recipe_input_multiplier(recipe)


func _recipe_input_multiplier(recipe: CraftRecipeResource) -> int:
	if recipe == null:
		return 1
	if recipe.shop_type == "blacksmith":
		return _blacksmith_input_multiplier(recipe)
	if recipe.shop_type == "dessert":
		return _dessert_input_multiplier(recipe)
	return 1


func _blacksmith_input_multiplier(recipe: CraftRecipeResource) -> int:
	if recipe == null:
		return 1
	if recipe.shop_type != "blacksmith":
		return 1
	if _is_legendary_blacksmith_recipe(recipe):
		return 4
	if recipe.input_items.size() >= 3:
		return 3
	if recipe.input_items.size() >= 2:
		return 2
	return 1


func _dessert_input_multiplier(recipe: CraftRecipeResource) -> int:
	match _highest_output_rarity(recipe):
		"rare":
			return 2
		"special", "essence":
			return 3
		_:
			return 1


func _highest_output_rarity(recipe: CraftRecipeResource) -> String:
	if recipe == null:
		return "common"
	var best_score: int = 0
	var best_rarity := "common"
	for output in recipe.output_items:
		var output_item_id: String = String(output.get("item_id", ""))
		if output_item_id.is_empty():
			continue
		var output_item: ItemResource = ItemDataHelper.load_item_by_id(output_item_id)
		if output_item == null:
			continue
		var score: int = _rarity_score(output_item.rarity)
		if score > best_score:
			best_score = score
			best_rarity = output_item.rarity
	return best_rarity


func _rarity_score(rarity: String) -> int:
	match rarity:
		"rare":
			return 1
		"special":
			return 2
		"essence":
			return 3
		_:
			return 0


func _is_legendary_blacksmith_recipe(recipe: CraftRecipeResource) -> bool:
	if recipe == null:
		return false
	if recipe.input_items.size() >= 4:
		return true
	for output in recipe.output_items:
		var output_item_id: String = String(output.get("item_id", ""))
		if output_item_id.is_empty():
			continue
		var output_item: ItemResource = ItemDataHelper.load_item_by_id(output_item_id)
		if output_item != null and output_item.rarity == "special":
			return true
	return false

func _emit_item_consumed(item_id: String, amount: int, source: String) -> void:
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_consumed", item_id, amount, source)

func _emit_item_granted(item_id: String, amount: int, source: String) -> void:
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_granted", item_id, amount, source)
