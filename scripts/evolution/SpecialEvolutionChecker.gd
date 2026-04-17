extends Node
class_name SpecialEvolutionChecker

@export var special_evolution_rules: Array[Dictionary] = []

func find_available_special_target(pet_form_id: String) -> Dictionary:
	for rule in special_evolution_rules:
		if String(rule.get("from_form_id", "")) != pet_form_id:
			continue
		var required_item_id = String(rule.get("required_item_id", ""))
		if not _item_ok_evolution_material(required_item_id):
			continue
		var required_amount = int(rule.get("required_amount", 1))
		if _has_item(required_item_id, required_amount):
			return {
				"to_form_id": String(rule.get("to_form_id", "")),
				"required_item_id": required_item_id,
				"required_amount": required_amount
			}
	return {}


## 僅供 UI 預覽：不檢查持有數，讓玩家看到目標形態與需求後再去刷關／商店。
func peek_special_evolution_rule(pet_form_id: String) -> Dictionary:
	for rule in special_evolution_rules:
		if String(rule.get("from_form_id", "")) != pet_form_id:
			continue
		var required_item_id: String = String(rule.get("required_item_id", ""))
		if not _item_ok_evolution_material(required_item_id):
			continue
		return {
			"to_form_id": String(rule.get("to_form_id", "")),
			"required_item_id": required_item_id,
			"required_amount": int(rule.get("required_amount", 1))
		}
	return {}


func _item_ok_evolution_material(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	var item: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if item == null:
		return true
	return item.tags.has("evolution_material")


func consume_special_requirement(pet_form_id: String) -> Dictionary:
	var result := find_available_special_target(pet_form_id)
	if result.is_empty():
		return {}

	var item_id = String(result.get("required_item_id", ""))
	var amount = int(result.get("required_amount", 1))
	if not _consume_item(item_id, amount):
		return {}
	return result

func _has_item(item_id: String, amount: int) -> bool:
	if item_id.is_empty() or amount <= 0:
		return false
	if not has_node("/root/SaveManager"):
		return false
	var save_manager := get_node("/root/SaveManager")
	if not save_manager.has_method("get_inventory_item"):
		return false
	return int(save_manager.call("get_inventory_item", item_id)) >= amount

func _consume_item(item_id: String, amount: int) -> bool:
	if not has_node("/root/SaveManager"):
		return false
	var save_manager := get_node("/root/SaveManager")
	if not save_manager.has_method("get_inventory_item") or not save_manager.has_method("set_inventory_item"):
		return false

	var current_amount := int(save_manager.call("get_inventory_item", item_id))
	if current_amount < amount:
		return false

	save_manager.call("set_inventory_item", item_id, current_amount - amount)
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_consumed", item_id, amount, "special_evolution")
	return true
