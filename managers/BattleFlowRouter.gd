extends Node

const BATTLE_SCENE_PATH := "res://scenes/BattleScene.tscn"
const MAP_SCENE_PATH := "res://scenes/WorldMapScene.tscn"
const BATTLE_MANAGER_NODE := "BattleManager"

var _pending_stage_id: String = ""
var _is_switching: bool = false

func _ready() -> void:
	_connect_signal_bus()

func _connect_signal_bus() -> void:
	if not has_node("/root/StageSignals"):
		return
	var stage_bus: Node = get_node("/root/StageSignals")
	if not stage_bus.stage_started.is_connected(_on_stage_started):
		stage_bus.stage_started.connect(_on_stage_started)
	# 戰鬥結束後由 BattleScene 內 StageResultUI / StageFailedUI 負責轉場，不在此自動切換地圖。

func _on_stage_started(stage_id: String, is_sweep: bool) -> void:
	if is_sweep:
		return
	if _is_switching:
		return
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_battle_early_for_stage"):
		bgm.call("play_battle_early_for_stage", stage_id)

	_pending_stage_id = stage_id
	_is_switching = true
	call_deferred("_switch_to_battle_scene")

func _switch_to_battle_scene() -> void:
	var tree := get_tree()
	var err := tree.change_scene_to_file(BATTLE_SCENE_PATH)
	if err != OK:
		push_error("BattleFlowRouter: failed to change scene to battle. err=%d" % err)
		_is_switching = false
		return

	call_deferred("_apply_stage_context_to_battle_scene")

func _apply_stage_context_to_battle_scene() -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		_is_switching = false
		return

	var battle_manager := current_scene.get_node_or_null(BATTLE_MANAGER_NODE)
	if battle_manager == null:
		push_warning("BattleFlowRouter: BattleManager node not found in BattleScene.")
		_fallback_to_map("battle_manager_missing")
		_is_switching = false
		return

	var stage_resource := _resolve_stage_resource(_pending_stage_id)
	if stage_resource == null:
		push_warning("BattleFlowRouter: stage resource not found for id=%s" % _pending_stage_id)
		_fallback_to_map("stage_resource_missing")
		_is_switching = false
		return

	battle_manager.set("stage_data", stage_resource)
	_pending_stage_id = ""
	_is_switching = false

func _resolve_stage_resource(stage_id: String) -> StageResource:
	if has_node("/root/StageCatalog"):
		var catalog = get_node("/root/StageCatalog")
		if catalog.has_method("get_stage"):
			var stage = catalog.get_stage(stage_id)
			if stage is StageResource:
				return stage
	return null

func _fallback_to_map(reason: String) -> void:
	var err := get_tree().change_scene_to_file(MAP_SCENE_PATH)
	if err != OK:
		push_error("BattleFlowRouter: failed to fallback map. reason=%s err=%d" % [reason, err])
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("stage_failed", _pending_stage_id)
