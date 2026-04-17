extends PanelContainer
class_name ChapterStageListUI

@onready var title_label: Label = %TitleLabel
@onready var stage_list: VBoxContainer = %StageList
@onready var close_button: Button = %CloseButton
@onready var refill_stamina_button: Button = %RefillStaminaButton

var _chapter_id: int = 0
var _stages: Array[Dictionary] = []

var _deploy_window: Window
var _deploy_party_opts: Array[OptionButton] = []
var _deploy_status: Label
var _deploy_confirm: Button
var _deploy_cancel: Button
var _deploy_buff_button: Button
var _pending_stage_id: String = ""
var _selected_buff_item_id: String = ""

var _sweep_window: Window
var _sweep_stage_id: String = ""
var _sweep_result_window: Window
var _sweep_result_label: Label
var _buff_select_window: Window
var _buff_option: OptionButton
var _buff_desc_label: Label


func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	refill_stamina_button.pressed.connect(_on_refill_stamina_pressed)
	refill_stamina_button.visible = OS.is_debug_build()
	_connect_signal_bus()
	_build_deploy_party_window()
	_build_buff_select_window()
	_build_sweep_count_window()
	_build_sweep_result_window()
	visible = false


func show_chapter(chapter_id: int, stages: Array[Dictionary]) -> void:
	_chapter_id = chapter_id
	_stages = stages
	title_label.text = "Chapter %d" % chapter_id
	_rebuild_stage_nodes()
	visible = true


func focus_stage_row(stage_id: String) -> void:
	if stage_id.is_empty():
		return
	for child in stage_list.get_children():
		if str(child.get_meta("stage_id", "")) != stage_id:
			continue
		var par := stage_list.get_parent()
		if par is ScrollContainer:
			(par as ScrollContainer).call_deferred("ensure_control_visible", child)
		return


func _rebuild_stage_nodes() -> void:
	for child in stage_list.get_children():
		child.queue_free()

	for stage_data in _stages:
		var row := HBoxContainer.new()
		var stage_name := Label.new()
		var star_status := Label.new()
		var attr := Label.new()
		var enter_button := Button.new()

		var stage_id = str(stage_data.get("stage_id", ""))
		var unlocked = bool(stage_data.get("unlocked", false))
		var stars = int(stage_data.get("stars", 0))

		stage_name.text = str(stage_data.get("stage_name", stage_id))
		star_status.text = "Stars: %d/3" % stars
		attr.text = "Attr: %s" % str(stage_data.get("recommended_attribute", "-"))
		enter_button.text = "進入" if unlocked else "鎖定"
		enter_button.disabled = not unlocked
		enter_button.pressed.connect(_on_enter_stage.bind(stage_id))
		row.set_meta("stage_id", stage_id)

		var sweep_button := Button.new()
		sweep_button.text = "掃蕩"
		sweep_button.visible = unlocked and stars >= 3
		sweep_button.pressed.connect(_on_sweep_stage.bind(stage_id))

		row.add_child(stage_name)
		row.add_child(star_status)
		row.add_child(attr)
		row.add_child(enter_button)
		row.add_child(sweep_button)
		stage_list.add_child(row)


func _build_deploy_party_window() -> void:
	_deploy_window = Window.new()
	_deploy_window.title = "出戰編隊"
	_deploy_window.size = Vector2i(340, 220)
	_deploy_window.unresizable = true
	_deploy_window.visible = false
	_deploy_window.close_requested.connect(_on_deploy_cancel)
	add_child(_deploy_window)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_deploy_window.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	margin.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	for i in 3:
		var ob := OptionButton.new()
		ob.custom_minimum_size = Vector2(96, 0)
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.item_selected.connect(_on_deploy_option_item_selected.bind(i))
		_deploy_party_opts.append(ob)
		hb.add_child(ob)

	_deploy_status = Label.new()
	_deploy_status.add_theme_color_override("font_color", Color(0.85, 0.45, 0.35, 1))
	_deploy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_deploy_status)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 12)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(btn_row)
	_deploy_cancel = Button.new()
	_deploy_cancel.text = "取消"
	_deploy_buff_button = Button.new()
	_deploy_buff_button.text = "增益"
	_deploy_confirm = Button.new()
	_deploy_confirm.text = "出發"
	btn_row.add_child(_deploy_cancel)
	btn_row.add_child(_deploy_buff_button)
	btn_row.add_child(_deploy_confirm)
	_deploy_cancel.pressed.connect(_on_deploy_cancel)
	_deploy_buff_button.pressed.connect(_on_deploy_buff_pressed)
	_deploy_confirm.pressed.connect(_on_deploy_confirm)

func _build_buff_select_window() -> void:
	_buff_select_window = Window.new()
	_buff_select_window.title = "選擇增益"
	_buff_select_window.size = Vector2i(300, 170)
	_buff_select_window.unresizable = true
	_buff_select_window.visible = false
	_buff_select_window.close_requested.connect(func() -> void: _buff_select_window.hide())
	add_child(_buff_select_window)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_buff_select_window.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	var tip := Label.new()
	tip.text = "一次只能選一罐"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tip)

	_buff_option = OptionButton.new()
	_buff_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buff_option.item_selected.connect(_on_buff_option_selected)
	vb.add_child(_buff_option)

	_buff_desc_label = Label.new()
	_buff_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buff_desc_label.custom_minimum_size = Vector2(0, 44)
	vb.add_child(_buff_desc_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 10)
	vb.add_child(btn_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "取消"
	cancel_btn.pressed.connect(func() -> void: _buff_select_window.hide())
	btn_row.add_child(cancel_btn)

	var ok_btn := Button.new()
	ok_btn.text = "確定"
	ok_btn.pressed.connect(_on_buff_confirm_pressed)
	btn_row.add_child(ok_btn)


func _build_sweep_count_window() -> void:
	_sweep_window = Window.new()
	_sweep_window.title = "選擇掃蕩次數"
	_sweep_window.size = Vector2i(260, 130)
	_sweep_window.unresizable = true
	_sweep_window.visible = false
	_sweep_window.close_requested.connect(func() -> void: _sweep_window.hide())
	add_child(_sweep_window)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	_sweep_window.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var lbl := Label.new()
	lbl.text = "掃蕩次數："
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lbl)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)

	for count in [1, 3, 5]:
		var btn := Button.new()
		btn.text = "x%d" % count
		btn.custom_minimum_size = Vector2(60, 0)
		btn.pressed.connect(_on_sweep_count_confirmed.bind(count))
		hb.add_child(btn)


func _build_sweep_result_window() -> void:
	_sweep_result_window = Window.new()
	_sweep_result_window.title = "掃蕩結果"
	_sweep_result_window.size = Vector2i(280, 200)
	_sweep_result_window.unresizable = true
	_sweep_result_window.visible = false
	_sweep_result_window.close_requested.connect(func() -> void: _sweep_result_window.hide())
	add_child(_sweep_result_window)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	_sweep_result_window.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	_sweep_result_label = Label.new()
	_sweep_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sweep_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_sweep_result_label)

	var close_btn := Button.new()
	close_btn.text = "確定"
	close_btn.pressed.connect(func() -> void: _sweep_result_window.hide())
	vb.add_child(close_btn)


func _on_sweep_resolved(stage_id: String, count: int, rewards: Array) -> void:
	if not visible:
		return
	var lines: Array[String] = []
	lines.append("關卡：%s　×%d 次" % [stage_id, count])
	lines.append("─────────────")
	if rewards.is_empty():
		lines.append("（本次無道具掉落）")
	else:
		for r in rewards:
			if r is not Dictionary:
				continue
			var item_id: String = String((r as Dictionary).get("item_id", ""))
			var amount: int = int((r as Dictionary).get("amount", 0))
			if item_id.is_empty() or amount <= 0:
				continue
			lines.append("%s  ×%d" % [item_id, amount])
	_sweep_result_label.text = "\n".join(lines)
	_sweep_result_window.popup_centered()


func _on_enter_stage(stage_id: String) -> void:
	if _sweep_window != null and _sweep_window.visible:
		_sweep_window.hide()
	if _sweep_result_window != null and _sweep_result_window.visible:
		_sweep_result_window.hide()
	if not _roster_has_deployable_pet():
		title_label.text = "Chapter %d（尚無寵物可出戰，請先取得夥伴）" % _chapter_id
		return
	_pending_stage_id = stage_id
	_deploy_status.text = ""
	_load_saved_deploy_buff_selection()
	_populate_deploy_options_from_roster()
	_refresh_deploy_buff_button_label()
	_deploy_window.popup_centered()


func _roster_has_deployable_pet() -> bool:
	if not has_node("/root/SaveManager") or not SaveManager.has_method("get_pet_roster"):
		return false
	for e in SaveManager.get_pet_roster():
		if e is Dictionary and not String((e as Dictionary).get("instance_id", "")).is_empty():
			return true
	return false


func _populate_deploy_options_from_roster() -> void:
	var roster: Array[Dictionary] = []
	if SaveManager.has_method("get_pet_roster"):
		roster = SaveManager.get_pet_roster()
	var picks := _party_order_from_save_deduped_first_wins()
	_refresh_deploy_dropdowns(roster, picks)


func _party_order_from_save_deduped_first_wins() -> PackedStringArray:
	var out: Array[String] = ["", "", ""]
	if SaveManager.has_method("get_battle_party_order"):
		var raw: Variant = SaveManager.call("get_battle_party_order")
		if raw is PackedStringArray:
			for i in range(mini(3, raw.size())):
				out[i] = String(raw[i]).strip_edges()
	var seen: Dictionary = {}
	for i in range(out.size()):
		var id := out[i].strip_edges()
		if id.is_empty():
			continue
		if seen.has(id):
			out[i] = ""
		else:
			seen[id] = true
	return PackedStringArray(out)


func _read_deploy_selections_from_ui() -> PackedStringArray:
	var out: Array[String] = ["", "", ""]
	for i in range(_deploy_party_opts.size()):
		var ob: OptionButton = _deploy_party_opts[i]
		var idx: int = ob.selected
		if idx < 0:
			continue
		out[i] = String(ob.get_item_metadata(idx)).strip_edges()
	return PackedStringArray(out)


func _refresh_deploy_dropdowns(roster: Array[Dictionary], slot_iids: PackedStringArray) -> void:
	var picks: Array[String] = ["", "", ""]
	for i in range(mini(3, slot_iids.size())):
		picks[i] = String(slot_iids[i]).strip_edges()
	for s in range(_deploy_party_opts.size()):
		_fill_deploy_slot_dropdown(s, roster, picks)


func _fill_deploy_slot_dropdown(slot_index: int, roster: Array[Dictionary], picks: Array[String]) -> void:
	var ob: OptionButton = _deploy_party_opts[slot_index]
	var my_iid: String = ""
	if slot_index < picks.size():
		my_iid = picks[slot_index].strip_edges()
	var blocked: Dictionary = {}
	for j in range(mini(3, picks.size())):
		if j == slot_index:
			continue
		var other: String = picks[j].strip_edges()
		if not other.is_empty():
			blocked[other] = true
	ob.set_block_signals(true)
	ob.clear()
	ob.add_item("-- 空 --")
	ob.set_item_metadata(0, "")
	for entry in roster:
		if not (entry is Dictionary):
			continue
		var iid: String = String(entry.get("instance_id", ""))
		if iid.is_empty():
			continue
		if blocked.has(iid) and iid != my_iid:
			continue
		var form_id: String = String(entry.get("form_id", ""))
		var label := _pet_display_name(form_id, iid)
		var idx: int = ob.get_item_count()
		ob.add_item(label)
		ob.set_item_metadata(idx, iid)
	_select_option_by_instance_id(ob, my_iid)
	ob.set_block_signals(false)


func _on_deploy_option_item_selected(_item_index: int, slot_index: int) -> void:
	_dedupe_party_options_keep_slot(slot_index)
	var roster: Array[Dictionary] = []
	if SaveManager.has_method("get_pet_roster"):
		roster = SaveManager.get_pet_roster()
	_refresh_deploy_dropdowns(roster, _read_deploy_selections_from_ui())


## 玩家剛改的那一格優先保留；其他格若同 instance_id 改回「空」，避免三格同寵
func _dedupe_party_options_keep_slot(keep_slot: int) -> void:
	if keep_slot < 0 or keep_slot >= _deploy_party_opts.size():
		return
	var ob_keep: OptionButton = _deploy_party_opts[keep_slot]
	var idx_keep: int = ob_keep.selected
	if idx_keep < 0:
		return
	var keep_iid: String = String(ob_keep.get_item_metadata(idx_keep)).strip_edges()
	if keep_iid.is_empty():
		return
	for i in range(_deploy_party_opts.size()):
		if i == keep_slot:
			continue
		var ob: OptionButton = _deploy_party_opts[i]
		var idx: int = ob.selected
		if idx < 0:
			continue
		var iid: String = String(ob.get_item_metadata(idx)).strip_edges()
		if iid == keep_iid:
			ob.set_block_signals(true)
			ob.select(0)
			ob.set_block_signals(false)


func _select_option_by_instance_id(ob: OptionButton, instance_id: String) -> void:
	if instance_id.is_empty():
		ob.select(0)
		return
	for i in range(ob.get_item_count()):
		var meta: Variant = ob.get_item_metadata(i)
		if String(meta) == instance_id:
			ob.select(i)
			return
	ob.select(0)


func _pet_display_name(form_id: String, fallback: String) -> String:
	if form_id.is_empty():
		return fallback
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return form_id
	var pr: Resource = load(path)
	if pr is PetResource:
		var dn: String = (pr as PetResource).display_name
		if not dn.is_empty():
			return dn
	return form_id


func _on_deploy_cancel() -> void:
	_pending_stage_id = ""
	_deploy_window.hide()
	if _buff_select_window != null and _buff_select_window.visible:
		_buff_select_window.hide()
	if _sweep_window != null and _sweep_window.visible:
		_sweep_window.hide()
	if _sweep_result_window != null and _sweep_result_window.visible:
		_sweep_result_window.hide()

func _on_deploy_buff_pressed() -> void:
	_populate_buff_options()
	_buff_select_window.popup_centered()

func _populate_buff_options() -> void:
	if _buff_option == null:
		return
	_buff_option.clear()
	_buff_option.add_item("不使用增益")
	_buff_option.set_item_metadata(0, "")
	var selected_index: int = 0
	var all_inventory: Dictionary = {}
	if has_node("/root/SaveManager") and SaveManager.has_method("get_all_inventory"):
		all_inventory = SaveManager.get_all_inventory()
	var keys: Array = all_inventory.keys()
	keys.sort()
	for key in keys:
		var item_id: String = String(key).strip_edges()
		var amount: int = int(all_inventory.get(item_id, 0))
		if amount <= 0:
			continue
		var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
		if item_res == null:
			continue
		var is_buff_item := item_res.tags.has("elixir") or item_res.tags.has("dessert") or item_res.usable_in_battle
		if not is_buff_item:
			continue
		var item_name := item_res.display_name if not item_res.display_name.is_empty() else item_id
		var index: int = _buff_option.get_item_count()
		_buff_option.add_item("%s x%d" % [item_name, amount])
		_buff_option.set_item_metadata(index, item_id)
		if item_id == _selected_buff_item_id:
			selected_index = index
	_buff_option.select(selected_index)
	_on_buff_option_selected(selected_index)

func _on_buff_option_selected(index: int) -> void:
	if _buff_option == null or _buff_desc_label == null:
		return
	if index < 0:
		return
	var item_id: String = String(_buff_option.get_item_metadata(index))
	if item_id.is_empty():
		_buff_desc_label.text = "本場不使用增益。"
		return
	var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if item_res == null:
		_buff_desc_label.text = item_id
		return
	var item_name := item_res.display_name if not item_res.display_name.is_empty() else item_id
	var desc := item_res.short_desc.strip_edges()
	_buff_desc_label.text = item_name if desc.is_empty() else "%s\n%s" % [item_name, desc]

func _on_buff_confirm_pressed() -> void:
	if _buff_option == null:
		return
	var idx: int = _buff_option.selected
	if idx < 0:
		return
	_selected_buff_item_id = String(_buff_option.get_item_metadata(idx)).strip_edges()
	_refresh_deploy_buff_button_label()
	_buff_select_window.hide()

func _load_saved_deploy_buff_selection() -> void:
	_selected_buff_item_id = ""
	if not has_node("/root/SaveManager") or not SaveManager.has_method("get_battle_elixir_loadout"):
		return
	var raw: Variant = SaveManager.call("get_battle_elixir_loadout")
	if raw is PackedStringArray and raw.size() > 0:
		_selected_buff_item_id = String(raw[0]).strip_edges()
	elif raw is Array and (raw as Array).size() > 0:
		_selected_buff_item_id = String((raw as Array)[0]).strip_edges()

func _refresh_deploy_buff_button_label() -> void:
	if _deploy_buff_button == null:
		return
	if _selected_buff_item_id.is_empty():
		_deploy_buff_button.text = "增益"
		return
	var item_res: ItemResource = ItemDataHelper.load_item_by_id(_selected_buff_item_id)
	var item_name := _selected_buff_item_id
	if item_res != null and not item_res.display_name.is_empty():
		item_name = item_res.display_name
	_deploy_buff_button.text = "增益：%s" % item_name


func _on_deploy_confirm() -> void:
	if not SaveManager.has_method("set_battle_party_order") or not SaveManager.has_method("save_now"):
		return
	var picked: Array[String] = []
	for ob in _deploy_party_opts:
		var idx: int = ob.selected
		if idx < 0:
			picked.append("")
			continue
		picked.append(String(ob.get_item_metadata(idx)).strip_edges())
	var nonempty: Array[String] = []
	for s in picked:
		if not s.is_empty():
			nonempty.append(s)
	if nonempty.is_empty():
		_deploy_status.text = "請至少選擇一隻寵物上場。"
		return
	var seen: Dictionary = {}
	for s in nonempty:
		if seen.has(s):
			_deploy_status.text = "不可重複選擇同一寵物。"
			return
		seen[s] = true
	var order := PackedStringArray()
	for s in picked:
		order.append(s)
	SaveManager.set_battle_party_order(order)
	if SaveManager.has_method("set_battle_elixir_loadout"):
		SaveManager.set_battle_elixir_loadout(PackedStringArray([_selected_buff_item_id, ""]))
	SaveManager.save_now("battle_party_from_map")
	var stage_to_start := _pending_stage_id
	_pending_stage_id = ""
	_deploy_window.hide()
	if _buff_select_window != null and _buff_select_window.visible:
		_buff_select_window.hide()
	if _sweep_window != null and _sweep_window.visible:
		_sweep_window.hide()
	if _sweep_result_window != null and _sweep_result_window.visible:
		_sweep_result_window.hide()
	_start_stage_after_party_confirmed(stage_to_start)


func _start_stage_after_party_confirmed(stage_id: String) -> void:
	if stage_id.is_empty():
		return
	if has_node("/root/StageFlowService"):
		var stage_flow := get_node("/root/StageFlowService")
		if stage_flow.has_method("request_start_stage"):
			var started := bool(stage_flow.call("request_start_stage", stage_id, false))
			if not started:
				title_label.text = "Chapter %d（體力不足或未解鎖）" % _chapter_id
			return
	if has_node("/root/StageSignals"):
		get_node("/root/StageSignals").emit_signal("stage_started", stage_id, false)


func _on_sweep_stage(stage_id: String) -> void:
	if _deploy_window != null and _deploy_window.visible:
		_deploy_window.hide()
	if _sweep_result_window != null and _sweep_result_window.visible:
		_sweep_result_window.hide()
	_sweep_stage_id = stage_id
	_sweep_window.popup_centered()


func _on_sweep_count_confirmed(count: int) -> void:
	_sweep_window.hide()
	if _sweep_stage_id.is_empty():
		return
	if not has_node("/root/StageFlowService"):
		return
	var sfs: Node = get_node("/root/StageFlowService")
	if sfs.has_method("request_sweep"):
		sfs.call("request_sweep", _sweep_stage_id, count)
	_sweep_stage_id = ""


func _on_close_pressed() -> void:
	if _deploy_window != null and _deploy_window.visible:
		_on_deploy_cancel()
	if _buff_select_window != null and _buff_select_window.visible:
		_buff_select_window.hide()
	visible = false


func _connect_signal_bus() -> void:
	if not has_node("/root/StageSignals"):
		return
	var signal_bus: Node = get_node("/root/StageSignals")
	if not signal_bus.stamina_insufficient.is_connected(_on_stamina_insufficient):
		signal_bus.stamina_insufficient.connect(_on_stamina_insufficient)
	if signal_bus.has_signal("sweep_resolved") and not signal_bus.sweep_resolved.is_connected(_on_sweep_resolved):
		signal_bus.sweep_resolved.connect(_on_sweep_resolved)


func _on_stamina_insufficient(required: int, current: int, _stage_id: String) -> void:
	title_label.text = "Chapter %d（體力不足：%d/%d）" % [_chapter_id, current, required]


func _on_refill_stamina_pressed() -> void:
	if not OS.is_debug_build():
		return
	if has_node("/root/StaminaManager"):
		var stamina_manager: Node = get_node("/root/StaminaManager")
		if stamina_manager.has_method("refill_to_full"):
			stamina_manager.call("refill_to_full", "chapter_debug_refill")
			title_label.text = "Chapter %d（體力已補滿，請再試一次）" % _chapter_id
