extends CanvasLayer

const MAIN_SHELL_PATH: String = "res://scenes/MainShell.tscn"
const HOMESTEAD_PATH: String = "res://scenes/HomesteadScene.tscn"
const BACKPACK_MARKER: String = "TopBar/BackpackTarget"

@onready var dimmer: ColorRect = %Dimmer
@onready var stars_label: Label = %StarsLabel
@onready var rewards_list: VBoxContainer = %RewardsList
@onready var continue_button: Button = %ContinueButton
@onready var progress_list: VBoxContainer = %ProgressList

var _last_rewards: Array = []
var _last_item_rewards: Array = []
var _fly_layer: Control
var _last_stage_id: String = ""
var _last_stars: int = 0


func _ready() -> void:
	visible = false
	_fly_layer = Control.new()
	_fly_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fly_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fly_layer)
	if has_node("/root/StageSignals"):
		var bus: Node = get_node("/root/StageSignals")
		if bus.has_signal("stage_cleared") and not bus.stage_cleared.is_connected(_on_stage_cleared):
			bus.stage_cleared.connect(_on_stage_cleared)
		if bus.has_signal("stage_progression_applied") and not bus.stage_progression_applied.is_connected(
			_on_stage_progression_applied
		):
			bus.stage_progression_applied.connect(_on_stage_progression_applied)
	continue_button.pressed.connect(_on_continue_pressed)



func _on_stage_cleared(_stage_id: String, stars: int, rewards: Array) -> void:
	var cs: Node = get_tree().current_scene
	if cs == null:
		return
	var path_str: String = String(cs.scene_file_path)
	if path_str.find("BattleScene") < 0:
		return
	var bgm: Node = get_node_or_null("/root/BgmManager")
	if bgm != null and bgm.has_method("play_result_music"):
		bgm.call("play_result_music")
	_last_stage_id = _stage_id
	_last_stars = stars
	_last_rewards = rewards.duplicate(true) if rewards is Array else []
	_last_item_rewards = _extract_item_rewards_only(_last_rewards)
	stars_label.text = "星數：%d / 3" % clampi(stars, 0, 3)
	_rebuild_progress_placeholder()
	_rebuild_reward_rows(_last_item_rewards)
	visible = true
	move_child(_fly_layer, get_child_count() - 1)
	call_deferred("_play_essence_fly_animations", cs)


func _rebuild_progress_placeholder() -> void:
	for c in progress_list.get_children():
		c.queue_free()
	var wait: Label = Label.new()
	wait.text = "經驗結算中…"
	wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_list.add_child(wait)


func _on_stage_progression_applied(stage_id: String, summary: Dictionary) -> void:
	if stage_id != _last_stage_id or not visible:
		return
	for c in progress_list.get_children():
		c.queue_free()
	var lines: Variant = summary.get("pet_exp_lines", PackedStringArray())
	if lines is PackedStringArray:
		for i in range(lines.size()):
			var lb: Label = Label.new()
			lb.text = String(lines[i])
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			progress_list.add_child(lb)
	var note: String = String(summary.get("pet_pool_note", ""))
	if not note.is_empty():
		var nl: Label = Label.new()
		nl.text = note
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		progress_list.add_child(nl)
	var acc: int = int(summary.get("account_exp", 0))
	if acc > 0:
		var al: Label = Label.new()
		al.text = "帳號經驗  +%d" % acc
		al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		progress_list.add_child(al)
	if progress_list.get_child_count() == 0:
		var z: Label = Label.new()
		z.text = "（本關未配置戰鬥經驗池或帳號經驗）"
		z.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		z.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		progress_list.add_child(z)


func _extract_item_rewards_only(rewards: Array) -> Array:
	var out: Array = []
	for entry in rewards:
		if entry is not Dictionary:
			continue
		var dmeta: Dictionary = entry as Dictionary
		if String(dmeta.get("_kind", "")) == "progression_meta":
			continue
		var item_id: String = String(dmeta.get("item_id", ""))
		var amount: int = int(dmeta.get("amount", 0))
		if item_id.is_empty() or amount <= 0:
			continue
		out.append(dmeta)
	return out


func _rebuild_reward_rows(rewards: Array) -> void:
	for child in rewards_list.get_children():
		child.queue_free()
	var added: int = 0
	for entry in rewards:
		if entry is not Dictionary:
			continue
		var dmeta: Dictionary = entry as Dictionary
		var item_id: String = String(dmeta.get("item_id", ""))
		var amount: int = int(dmeta.get("amount", 0))
		if item_id.is_empty() or amount <= 0:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		var name_lbl: Label = Label.new()
		name_lbl.text = "%s  x%d" % [_display_name_for_item(item_id), amount]
		row.add_child(name_lbl)
		rewards_list.add_child(row)
		added += 1
	if added == 0:
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "（無額外掉落道具）"
		rewards_list.add_child(empty_lbl)


func _display_name_for_item(item_id: String) -> String:
	var ir: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if ir != null and not ir.display_name.is_empty():
		return ir.display_name
	return item_id


func _play_essence_fly_animations(battle_root: Node) -> void:
	var target: Node = battle_root.get_node_or_null(BACKPACK_MARKER)
	var target_pos: Vector2 = Vector2(32.0, 48.0)
	if target is Node2D:
		var n2: Node2D = target as Node2D
		var vp: Viewport = get_viewport()
		var xf: Transform2D = vp.get_canvas_transform().affine_inverse()
		target_pos = xf * n2.global_position
	var center: Vector2 = Vector2(180.0, 280.0)
	for entry in _last_item_rewards:
		if entry is not Dictionary:
			continue
		var d: Dictionary = entry as Dictionary
		var item_id: String = String(d.get("item_id", ""))
		var amount: int = int(d.get("amount", 0))
		if not _is_essence_item(item_id) or amount <= 0:
			continue
		for _i in range(mini(amount, 5)):
			_spawn_fly_icon(center, target_pos)


func _is_essence_item(item_id: String) -> bool:
	var ir: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if ir != null and (ir.tags.has("essence") or ir.item_type == "essence"):
		return true
	if item_id.contains("essence"):
		return true
	return false


func _spawn_fly_icon(from_pos: Vector2, to_pos: Vector2) -> void:
	var icon: ColorRect = ColorRect.new()
	icon.custom_minimum_size = Vector2(14.0, 14.0)
	icon.color = Color(0.85, 0.55, 1.0, 0.95)
	_fly_layer.add_child(icon)
	icon.position = from_pos
	var tw: Tween = icon.create_tween()
	tw.tween_property(icon, "position", to_pos, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.finished.connect(icon.queue_free)


func _on_continue_pressed() -> void:
	visible = false
	var sb: Node = get_node_or_null("/root/SignalBus")
	if sb != null and sb.has_signal("game_flow_shell_tab_requested"):
		sb.emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_BATTLE)
	if ResourceLoader.exists(MAIN_SHELL_PATH):
		get_tree().change_scene_to_file(MAIN_SHELL_PATH)
	else:
		get_tree().change_scene_to_file(HOMESTEAD_PATH)
