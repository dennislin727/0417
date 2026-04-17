extends Node

const DEFAULT_STAGE_STAMINA_COST: int = 3

func request_start_stage(stage_id: String, is_sweep: bool = false, stamina_cost: int = DEFAULT_STAGE_STAMINA_COST) -> bool:
	var final_cost: int = _resolve_stage_stamina_cost(stage_id, stamina_cost)
	var stamina_manager := _get_stamina_manager()
	if stamina_manager == null:
		push_warning("StageFlowService: StaminaManager not found.")
		return false

	var ok: bool = stamina_manager.consume_for_stage(stage_id, final_cost)
	if not ok:
		return false

	_emit_stage_started(stage_id, is_sweep)
	return true

func request_sweep(stage_id: String, count: int, stamina_cost_per_run: int = DEFAULT_STAGE_STAMINA_COST) -> bool:
	if not _is_sweep_unlocked(stage_id):
		return false
	var final_count: int = max(count, 1)
	var resolved_per_run_cost: int = _resolve_stage_stamina_cost(stage_id, stamina_cost_per_run)
	var total_cost: int = resolved_per_run_cost * final_count
	if not request_start_stage(stage_id, true, total_cost):
		return false

	_emit_sweep_requested(stage_id, final_count)
	# 掉落計算/結果寫檔由後續系統接手，這裡只保留流程接口。
	return true

func notify_stage_cleared(stage_id: String, stars: int, rewards: Array) -> void:
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("stage_cleared", stage_id, clampi(stars, 0, 3), rewards)
	if has_node("/root/SignalBus"):
		get_node("/root/SignalBus").emit_signal("save_requested", "stage_cleared")

func notify_stage_failed(stage_id: String) -> void:
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("stage_failed", stage_id)
	if has_node("/root/SignalBus"):
		get_node("/root/SignalBus").emit_signal("save_requested", "stage_failed")

func _emit_stage_started(stage_id: String, is_sweep: bool) -> void:
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("stage_started", stage_id, is_sweep)

func _emit_sweep_requested(stage_id: String, count: int) -> void:
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("sweep_requested", stage_id, count)

func _get_stamina_manager() -> Node:
	if has_node("/root/StaminaManager"):
		return get_node("/root/StaminaManager")
	return null

func _resolve_stage_stamina_cost(stage_id: String, fallback_cost: int) -> int:
	if has_node("/root/StageCatalog"):
		var catalog = get_node("/root/StageCatalog")
		if catalog.has_method("get_stage_stamina_cost"):
			return max(int(catalog.get_stage_stamina_cost(stage_id, fallback_cost)), 0)
	return max(fallback_cost, 0)

func _is_sweep_unlocked(stage_id: String) -> bool:
	if not has_node("/root/StageCatalog"):
		return true

	var stars := 0
	if has_node("/root/SaveManager"):
		var save_manager = get_node("/root/SaveManager")
		if save_manager.has_method("get_stage_stars"):
			stars = int(save_manager.get_stage_stars(stage_id))

	var catalog = get_node("/root/StageCatalog")
	if catalog.has_method("can_sweep"):
		return bool(catalog.can_sweep(stage_id, stars))
	return true
