extends CanvasLayer

@onready var btn_world: Button = %BtnWorldMap
@onready var btn_dessert: Button = %BtnDessert
@onready var btn_pet: Button = %BtnPetUpgrade


func _ready() -> void:
	visible = false
	if has_node("/root/StageSignals"):
		var bus: Node = get_node("/root/StageSignals")
		if bus.has_signal("stage_failed") and not bus.stage_failed.is_connected(_on_stage_failed):
			bus.stage_failed.connect(_on_stage_failed)
	btn_world.pressed.connect(_on_world_pressed)
	btn_dessert.pressed.connect(_on_dessert_pressed)
	btn_pet.pressed.connect(_on_pet_pressed)


func _on_stage_failed(_stage_id: String) -> void:
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_result_music"):
		bgm.call("play_result_music")
	visible = true


func _on_world_pressed() -> void:
	visible = false
	var shell_path: String = "res://scenes/MainShell.tscn"
	if ResourceLoader.exists(shell_path):
		if has_node("/root/SignalBus"):
			get_node("/root/SignalBus").emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_BATTLE)
		get_tree().change_scene_to_file(shell_path)
	else:
		get_tree().change_scene_to_file("res://scenes/WorldMapScene.tscn")


func _on_dessert_pressed() -> void:
	visible = false
	# TODO(美術): 商店街甜點專區場景就緒後，改為專用場景並切到甜點 tab；暫以家園代替。
	if has_node("/root/SignalBus"):
		var bus: Node = get_node("/root/SignalBus")
		bus.emit_signal("game_flow_homestead_shop_requested", "dessert")
		bus.emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_SHOP)
	_go_main_shell()


func _on_pet_pressed() -> void:
	visible = false
	var shell_path: String = "res://scenes/MainShell.tscn"
	if ResourceLoader.exists(shell_path):
		if has_node("/root/SignalBus"):
			get_node("/root/SignalBus").emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_PET)
		get_tree().change_scene_to_file(shell_path)
	else:
		get_tree().change_scene_to_file("res://scenes/PetUpgradeScene.tscn")


func _go_main_shell() -> void:
	var shell_path: String = "res://scenes/MainShell.tscn"
	if ResourceLoader.exists(shell_path):
		get_tree().change_scene_to_file(shell_path)
	else:
		get_tree().change_scene_to_file("res://scenes/HomesteadScene.tscn")
