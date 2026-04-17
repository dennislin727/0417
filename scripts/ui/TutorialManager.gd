extends Node

const TUTORIAL_IDS := [
	"T1_STAGE_ENTRY",
	"T2_FIRST_ATB_FULL",
	"T3_FIRST_DROP",
	"T4_FIRST_HOMESTEAD_OPEN",
	"T5_FIRST_DESSERT_OPEN",
	"T6_FIRST_PET_GET",
	"T7_FIRST_THREE_STAR"
]

@export var bubble_scene: PackedScene

func _ready() -> void:
	if bubble_scene == null:
		bubble_scene = load("res://scenes/ui/TooltipBubble.tscn")

func show_tutorial_once(tutorial_id: String, anchor: Control, text: String) -> void:
	if tutorial_id not in TUTORIAL_IDS:
		return
	if _is_completed(tutorial_id):
		return
	if bubble_scene == null or anchor == null:
		return

	var bubble := bubble_scene.instantiate()
	if bubble.has_method("setup"):
		bubble.call("setup", text, anchor)
	get_tree().current_scene.add_child(bubble)
	_set_completed(tutorial_id)
	_request_save()

func reset_all_tutorials() -> void:
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		save_manager.clear_tutorial_progress()
		save_manager.save_now("reset_tutorial")

func _is_completed(tutorial_id: String) -> bool:
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		return save_manager.is_tutorial_completed(tutorial_id)
	return false

func _set_completed(tutorial_id: String) -> void:
	if has_node("/root/SaveManager"):
		var save_manager: Node = get_node("/root/SaveManager")
		save_manager.set_tutorial_completed(tutorial_id, true)

func _request_save() -> void:
	if has_node("/root/SignalBus"):
		var signal_bus: Node = get_node("/root/SignalBus")
		signal_bus.emit_signal("save_requested", "tutorial_progress")
