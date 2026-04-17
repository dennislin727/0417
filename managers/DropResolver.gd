extends Node

# 可插拔掉落解析介面：
# - 後續可替換為真正的權重隨機演算法
# - 本骨架不實作內部掉落邏輯，只提供呼叫契約

func resolve_stage_rewards(stage_id: String, run_count: int = 1) -> Array:
	var stage := _resolve_stage(stage_id)
	if stage == null:
		push_warning("DropResolver: stage not found: %s" % stage_id)
		return []

	var roll_count: int = maxi(run_count, 1)
	var totals: Dictionary = {}
	for _i in range(roll_count):
		for entry in stage.drop_table:
			if entry is not Dictionary:
				continue
			var item_id = String(entry.get("item_id", ""))
			if item_id.is_empty():
				continue
			var chance = clampf(float(entry.get("chance", 0.0)), 0.0, 1.0)
			if randf() > chance:
				continue
			var min_amount = maxi(int(entry.get("min", 1)), 0)
			var max_amount = maxi(int(entry.get("max", min_amount)), min_amount)
			var amount := randi_range(min_amount, max_amount)
			if amount <= 0:
				continue
			totals[item_id] = int(totals.get(item_id, 0)) + amount

	var rewards: Array = []
	for item_id in totals.keys():
		rewards.append({
			"item_id": String(item_id),
			"amount": int(totals[item_id])
		})
	return rewards

func _resolve_stage(stage_id: String) -> StageResource:
	if not has_node("/root/StageCatalog"):
		return null
	var catalog := get_node("/root/StageCatalog")
	if catalog.has_method("get_stage"):
		var stage = catalog.get_stage(stage_id)
		if stage is StageResource:
			return stage
	return null
