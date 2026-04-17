extends Node

var _npc_states: Dictionary = {}

func trigger_dialogue(dialogue_id: String, speaker: String) -> void:
	if has_node("/root/SignalBus"):
		var signal_bus: Node = get_node("/root/SignalBus")
		signal_bus.emit_signal("dialogue_triggered", dialogue_id, speaker)

func complete_dialogue(dialogue_id: String) -> void:
	if has_node("/root/SignalBus"):
		var signal_bus: Node = get_node("/root/SignalBus")
		signal_bus.emit_signal("dialogue_completed", dialogue_id)

func set_npc_unlocked(npc_id: String, unlocked: bool) -> void:
	_npc_states[npc_id] = {"unlocked": unlocked}

func is_npc_unlocked(npc_id: String) -> bool:
	return bool(_npc_states.get(npc_id, {}).get("unlocked", false))

func request_paper_doll_mode(npc_id: String) -> void:
	if has_node("/root/SignalBus"):
		var signal_bus: Node = get_node("/root/SignalBus")
		signal_bus.emit_signal("npc_paper_doll_mode_requested", npc_id)


func notify_npc_outfit_equipped(npc_id: String, item_id: String) -> void:
	if item_id == "item_crown" and npc_id == "researcher":
		trigger_dialogue("easter_egg_crown_researcher", "researcher")


func apply_favor_outfit(_npc_id: String, outfit_item_id: String) -> void:
	# 只保留介面：實際道具檢查由背包系統實作。
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_consumed", outfit_item_id, 1, "npc_outfit")
