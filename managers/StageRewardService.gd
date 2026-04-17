extends Node

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

func _ready() -> void:
	_connect_signal_bus()

func request_apply_stage_rewards(stage_id: String, rewards: Array, reason: String = "stage_rewards") -> void:
	_apply_rewards_to_inventory(rewards, "stage:%s" % stage_id)
	_request_save(reason)

func request_apply_sweep_rewards(stage_id: String, count: int, rewards: Array, reason: String = "sweep_rewards") -> void:
	_apply_rewards_to_inventory(rewards, "sweep:%s:x%d" % [stage_id, count])
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("sweep_resolved", stage_id, count, rewards)
	_request_save(reason)

func _on_stage_cleared(stage_id: String, stars: int, rewards: Array) -> void:
	_record_stage_progress(stage_id, stars, true)
	var split: Dictionary = _split_item_rewards_and_progression_meta(rewards)
	var final_rewards := _resolve_rewards_if_needed(stage_id, 1, split["items"] as Array)
	var summary: Dictionary = _apply_stage_progression_from_clear(stage_id, split["meta"] as Dictionary, 1)
	request_apply_stage_rewards(stage_id, final_rewards, "stage_cleared_rewards")
	_emit_progression_applied_next_frame(stage_id, summary)

func _on_sweep_requested(stage_id: String, count: int) -> void:
	var resolved_rewards := _resolve_rewards_if_needed(stage_id, count, [])
	var summary: Dictionary = _apply_stage_progression_from_clear(stage_id, {}, maxi(count, 1))
	request_apply_sweep_rewards(stage_id, count, resolved_rewards, "sweep_requested_rewards")
	_emit_progression_applied_next_frame(stage_id, summary)

func _apply_rewards_to_inventory(rewards: Array, source: String) -> void:
	# rewards 預期元素格式：
	# { "item_id": "ice_flower", "amount": 2 }
	for reward in rewards:
		if reward is not Dictionary:
			continue
		if String((reward as Dictionary).get("_kind", "")) == "progression_meta":
			continue
		var item_id = String(reward.get("item_id", ""))
		var amount = int(reward.get("amount", 0))
		if item_id.is_empty() or amount <= 0:
			continue
		_grant_item(item_id, amount, source)

func _grant_item(item_id: String, amount: int, source: String) -> void:
	if has_node("/root/SaveManager"):
		var save_manager = get_node("/root/SaveManager")
		if item_id == "gold" and save_manager.has_method("add_currency"):
			save_manager.add_currency("gold", amount)
		else:
			var current := 0
			if save_manager.has_method("get_inventory_item"):
				current = int(save_manager.get_inventory_item(item_id))
			if save_manager.has_method("set_inventory_item"):
				save_manager.set_inventory_item(item_id, current + amount)

	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_granted", item_id, amount, source)

func _record_stage_progress(stage_id: String, stars: int, is_clear: bool) -> void:
	if not has_node("/root/SaveManager"):
		return
	var save_manager = get_node("/root/SaveManager")
	if save_manager.has_method("record_stage_result"):
		save_manager.record_stage_result(stage_id, stars, is_clear)

func _request_save(reason: String) -> void:
	if has_node("/root/SignalBus"):
		var signal_bus := get_node("/root/SignalBus")
		signal_bus.emit_signal("save_requested", reason)
		return
	if has_node("/root/SaveManager"):
		var save_manager = get_node("/root/SaveManager")
		if save_manager.has_method("save_now"):
			save_manager.save_now(reason)
			return

func _connect_signal_bus() -> void:
	if not has_node("/root/StageSignals"):
		return
	var signal_bus := get_node("/root/StageSignals")
	if signal_bus.has_signal("stage_cleared") and not signal_bus.stage_cleared.is_connected(_on_stage_cleared):
		signal_bus.stage_cleared.connect(_on_stage_cleared)
	if signal_bus.has_signal("sweep_requested") and not signal_bus.sweep_requested.is_connected(_on_sweep_requested):
		signal_bus.sweep_requested.connect(_on_sweep_requested)

func _resolve_rewards_if_needed(stage_id: String, run_count: int, incoming_rewards: Array) -> Array:
	if not incoming_rewards.is_empty():
		return incoming_rewards
	if not has_node("/root/DropResolver"):
		return []
	var drop_resolver = get_node("/root/DropResolver")
	if drop_resolver.has_method("resolve_stage_rewards"):
		var rewards = drop_resolver.resolve_stage_rewards(stage_id, run_count)
		if rewards is Array:
			return rewards
	return []


func _split_item_rewards_and_progression_meta(rewards: Array) -> Dictionary:
	var items: Array = []
	var meta: Dictionary = {}
	for reward in rewards:
		if reward is not Dictionary:
			continue
		var d: Dictionary = reward as Dictionary
		if String(d.get("_kind", "")) == "progression_meta":
			meta = d
			continue
		items.append(d)
	return {"items": items, "meta": meta}


func _get_stage_resource(stage_id: String) -> StageResource:
	if not has_node("/root/StageCatalog"):
		return null
	var catalog: Node = get_node("/root/StageCatalog")
	if not catalog.has_method("get_stage"):
		return null
	var st: Variant = catalog.call("get_stage", stage_id)
	return st as StageResource


func _emit_progression_applied_next_frame(stage_id: String, summary: Dictionary) -> void:
	if not has_node("/root/StageSignals"):
		return
	var bus: Node = get_node("/root/StageSignals")
	if not bus.has_signal("stage_progression_applied"):
		return
	bus.call_deferred("emit_signal", "stage_progression_applied", stage_id, summary)


func _resolve_deployed_instance_ids(meta: Dictionary, save_manager: Node) -> Array:
	var deployed: Array = []
	if not meta.is_empty() and meta.has("deployed_instance_ids"):
		var raw_ids: Variant = meta.get("deployed_instance_ids", [])
		if raw_ids is Array:
			for id in raw_ids:
				deployed.append(String(id))
		elif raw_ids is PackedStringArray:
			for i in range(raw_ids.size()):
				deployed.append(String(raw_ids[i]))
	elif save_manager.has_method("get_battle_party_order"):
		var order: Variant = save_manager.call("get_battle_party_order")
		if order is PackedStringArray:
			for i in range(order.size()):
				var sid: String = String(order[i]).strip_edges()
				if not sid.is_empty():
					deployed.append(sid)
	return deployed


## 回傳供結算 UI 顯示的摘要（即使未套用任何經驗也回傳 account_exp 等）
func _apply_stage_progression_from_clear(stage_id: String, meta: Dictionary, run_count: int) -> Dictionary:
	var empty_summary: Dictionary = {
		"pet_exp_lines": PackedStringArray(),
		"account_exp": 0,
		"pet_pool_note": ""
	}
	if not has_node("/root/SaveManager"):
		return empty_summary
	var save_manager: Node = get_node("/root/SaveManager")
	var stage_res: StageResource = _get_stage_resource(stage_id)
	if stage_res == null:
		return empty_summary
	var deployed: Array = _resolve_deployed_instance_ids(meta, save_manager)
	var summary: Dictionary = _PetProgression.compute_clear_summary(
		save_manager, stage_res, deployed, run_count
	)
	_PetProgression.apply_stage_progression(save_manager, stage_id, stage_res, deployed, run_count)
	return summary
