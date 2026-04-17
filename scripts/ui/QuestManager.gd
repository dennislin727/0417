extends Node

enum QuestState { LOCKED, ACTIVE, COMPLETED, CLAIMED }

var _quest_states: Dictionary = {}

func activate_quest(quest_id: String) -> void:
	_quest_states[quest_id] = QuestState.ACTIVE
	_emit_quest_state(quest_id, "active")

func complete_quest(quest_id: String) -> void:
	_quest_states[quest_id] = QuestState.COMPLETED
	_emit_quest_state(quest_id, "completed")
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		save_manager.request_save_quest_completion(quest_id)

func claim_quest_reward(quest_id: String, reward: Dictionary) -> void:
	_quest_states[quest_id] = QuestState.CLAIMED
	_emit_quest_state(quest_id, "claimed")
	var item_id: String = str(reward.get("item_id", ""))
	var amount: int = int(reward.get("amount", 0))
	if item_id != "" and amount > 0 and has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_granted", item_id, amount, "quest_reward")

func get_quest_state(quest_id: String) -> int:
	return int(_quest_states.get(quest_id, QuestState.LOCKED))

func _emit_quest_state(quest_id: String, state: String) -> void:
	if has_node("/root/SignalBus"):
		var signal_bus: Node = get_node("/root/SignalBus")
		signal_bus.emit_signal("quest_state_changed", quest_id, state)
