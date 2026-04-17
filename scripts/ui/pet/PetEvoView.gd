extends Control

signal back_pressed
signal confirm_evolution(prefer_special: bool, branch_form_id: String)

@export var evolution_manager_path: NodePath = NodePath("../../PetEvolutionManager")

@onready var _back_btn: Button = $VBox/TopBar/BackButton
@onready var _title: Label = $VBox/Title
@onready var _single: Control = $VBox/SingleRoot
@onready var _dual: Control = $VBox/DualRoot
@onready var _confirm: Button = $VBox/ConfirmButton

@onready var _single_slot: Button = $VBox/SingleRoot/CenterSlot
@onready var _dual_left: Button = $VBox/DualRoot/LeftCol/LeftSlot
@onready var _dual_right: Button = $VBox/DualRoot/RightCol/RightSlot
@onready var _single_mats: VBoxContainer = $VBox/SingleRoot/Materials
@onready var _dual_left_mats: VBoxContainer = $VBox/DualRoot/LeftCol/LeftMaterials
@onready var _dual_right_mats: VBoxContainer = $VBox/DualRoot/RightCol/RightMaterials
@onready var _obtain_btn: Button = $VBox/ObtainRow/ObtainButton
@onready var _obtain_popup: PetObtainPopup = $ObtainPopup

var _evolution_manager: EvolutionManager
var _current_id: String = ""
var _current_star: int = 1
var _mode: int = 0
var _prefer_special: bool = false
var _selected_branch_id: String = ""
var _dual_path_selected: bool = false
var _can_commit_evolution: bool = false
var _obtain_star_shortage: bool = false
var _obtain_material_shortages: Array[Dictionary] = []


func _ready() -> void:
	_evolution_manager = get_node_or_null(evolution_manager_path) as EvolutionManager
	_back_btn.pressed.connect(back_pressed.emit)
	_confirm.pressed.connect(_on_confirm_pressed)
	_dual_left.pressed.connect(_on_dual_left_pressed)
	_dual_right.pressed.connect(_on_dual_right_pressed)
	_obtain_btn.pressed.connect(_on_obtain_pressed)
	_obtain_popup.destination_chosen.connect(_on_obtain_destination_chosen)


func refresh(instance_id: String) -> void:
	_current_id = instance_id
	_prefer_special = false
	_selected_branch_id = ""
	_mode = 0
	_dual_path_selected = false
	_current_star = 1
	_can_commit_evolution = false
	_single.visible = false
	_dual.visible = false
	_confirm.disabled = true
	_obtain_star_shortage = false
	_obtain_material_shortages.clear()
	_obtain_btn.visible = false
	_clear_materials(_single_mats)
	_clear_materials(_dual_left_mats)
	_clear_materials(_dual_right_mats)
	_reset_slot_style(_single_slot)
	_reset_slot_style(_dual_left)
	_reset_slot_style(_dual_right)
	if _evolution_manager == null or instance_id.is_empty():
		return
	var st: Dictionary = _evolution_manager.get_pet_state(instance_id)
	_current_star = clampi(int(st.get("star_level", 1)), 1, 5)
	_can_commit_evolution = _evolution_manager.can_evolve_now(instance_id)
	var opts: Dictionary = _evolution_manager.get_evolution_preview_options(instance_id)
	var std: String = String(opts.get("standard", ""))
	var spec: Dictionary = opts.get("special", {}) as Dictionary
	var has_standard: bool = not std.is_empty()
	var has_special: bool = not spec.is_empty()
	if not has_standard and not has_special:
		_mode = 0
		_show_empty_preview()
		return
	if has_standard and not has_special:
		_mode = 1
		_show_standard_single(std)
	elif has_standard and has_special:
		_mode = 2
		_show_dual(std, spec)
	else:
		_mode = 3
		_show_special_single(spec)


func _refresh_confirm_state() -> void:
	if _mode == 0:
		_confirm.disabled = true
		return
	if _mode == 2 and not _dual_path_selected:
		_confirm.disabled = true
		return
	if _mode == 2 and _dual_path_selected and _evolution_manager != null:
		var opts2: Dictionary = _evolution_manager.get_evolution_options(_current_id)
		var can_std: bool = not String(opts2.get("standard", "")).is_empty()
		var spec2: Dictionary = opts2.get("special", {}) as Dictionary
		var can_spec: bool = not spec2.is_empty()
		if _prefer_special:
			_confirm.disabled = not can_spec
		else:
			_confirm.disabled = not can_std
		return
	_confirm.disabled = not _can_commit_evolution


func _show_empty_preview() -> void:
	_title.text = "進化預覽"
	_single.visible = true
	_dual.visible = false
	_setup_slot_preview(_single_slot, "")
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "此形態尚未設定可預覽的進化目標（無標準／特殊路線資料）。"
	_single_mats.add_child(lbl)
	_refresh_confirm_state()
	_finalize_obtain_button()


func _show_standard_single(target_form: String) -> void:
	_title.text = "進化預覽"
	_single.visible = true
	_dual.visible = false
	_prefer_special = false
	_selected_branch_id = ""
	_setup_slot_preview(_single_slot, target_form)
	_append_star_gate_row(_single_mats)
	_refresh_confirm_state()
	_finalize_obtain_button()


func _show_special_single(spec: Dictionary) -> void:
	_title.text = "特殊進化 · 預覽"
	_single.visible = true
	_dual.visible = false
	_prefer_special = true
	_selected_branch_id = ""
	var to_id: String = String(spec.get("to_form_id", ""))
	_setup_slot_preview(_single_slot, to_id)
	_append_special_materials(_single_mats, spec)
	_refresh_confirm_state()
	_finalize_obtain_button()


func _show_dual(std_form: String, spec: Dictionary) -> void:
	_title.text = "進化預覽 · 選擇路線"
	_single.visible = false
	_dual.visible = true
	_prefer_special = false
	_setup_slot_preview(_dual_left, std_form)
	var to_id: String = String(spec.get("to_form_id", ""))
	_setup_slot_preview(_dual_right, to_id)
	_append_star_gate_row(_dual_left_mats)
	_append_special_materials(_dual_right_mats, spec)
	_dim_dual(false, false)
	_refresh_confirm_state()
	_finalize_obtain_button()


func _on_dual_left_pressed() -> void:
	if _mode != 2:
		return
	_prefer_special = false
	_selected_branch_id = ""
	_dual_path_selected = true
	_dim_dual(true, false)
	_refresh_confirm_state()


func _on_dual_right_pressed() -> void:
	if _mode != 2:
		return
	_prefer_special = true
	_selected_branch_id = ""
	_dual_path_selected = true
	_dim_dual(false, true)
	_refresh_confirm_state()


func _on_confirm_pressed() -> void:
	if _confirm.disabled:
		return
	_confirm.disabled = true
	confirm_evolution.emit(_prefer_special, _selected_branch_id)


func set_confirm_enabled(on: bool) -> void:
	_confirm.disabled = not on


func _dim_dual(left_sel: bool, right_sel: bool) -> void:
	_dual_left.modulate = Color(1, 1, 1, 1) if left_sel else Color(0.45, 0.45, 0.5, 1)
	_dual_right.modulate = Color(1, 1, 1, 1) if right_sel else Color(0.45, 0.45, 0.5, 1)


func _reset_slot_style(btn: Button) -> void:
	btn.modulate = Color.WHITE


func _setup_slot_preview(btn: Button, form_id: String) -> void:
	var tex_rect: TextureRect = btn.get_node_or_null("Icon") as TextureRect
	if tex_rect == null:
		return
	tex_rect.texture = null
	if form_id.is_empty():
		return
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return
	var res: Resource = load(path)
	if res is PetResource:
		var pet: PetResource = res as PetResource
		if pet.sprite_frames_path.is_empty():
			return
		var sf: Resource = load(pet.sprite_frames_path)
		if sf is SpriteFrames:
			var frames: SpriteFrames = sf as SpriteFrames
			var tex: Texture2D = null
			if frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
				tex = frames.get_frame_texture("idle", 0)
			elif frames.get_animation_names().size() > 0:
				var an := frames.get_animation_names()[0]
				if frames.get_frame_count(an) > 0:
					tex = frames.get_frame_texture(an, 0)
			tex_rect.texture = tex


func _clear_materials(v: VBoxContainer) -> void:
	for c in v.get_children():
		c.queue_free()


func _append_star_gate_row(v: VBoxContainer) -> void:
	const need_star: int = 3
	if _current_star >= need_star:
		return
	_obtain_star_shortage = true
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", Color(1, 0.35, 0.35))
	lbl.text = "星級：目前%d／需要%d（不足）" % [_current_star, need_star]
	v.add_child(lbl)


func _append_special_materials(v: VBoxContainer, spec: Dictionary) -> void:
	var item_id: String = String(spec.get("required_item_id", ""))
	var amt: int = int(spec.get("required_amount", 1))
	if item_id.is_empty():
		return
	_add_material_row(v, item_id, amt, String(spec.get("source_stage_id", "")))


func _add_material_row(v: VBoxContainer, item_id: String, need: int, source_stage: String) -> void:
	var have := 0
	if SaveManager.has_method("get_inventory_item"):
		have = int(SaveManager.call("get_inventory_item", item_id))
	var disp := item_id
	var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
	if item_res != null and not item_res.display_name.is_empty():
		disp = item_res.display_name
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ok := have >= need
	lbl.add_theme_color_override("font_color", Color(1, 1, 1) if ok else Color(1, 0.35, 0.35))
	lbl.text = "%s：持有 %d / 需要 %d%s" % [disp, have, need, "" if ok else "（不足）"]
	v.add_child(lbl)
	if not ok:
		_track_material_shortage(item_id, need, source_stage)


func _track_material_shortage(item_id: String, need: int, source_stage: String) -> void:
	for e in _obtain_material_shortages:
		if String(e.get("item_id", "")) == item_id:
			return
	_obtain_material_shortages.append({
		"item_id": item_id,
		"need": need,
		"source_stage": source_stage
	})


func _finalize_obtain_button() -> void:
	_obtain_btn.visible = _obtain_star_shortage or not _obtain_material_shortages.is_empty()


func _on_obtain_pressed() -> void:
	var entries := _build_obtain_entries()
	var hint := "選擇要前往的地點（關卡可刷素材／升星，商店可購買部分道具）："
	_obtain_popup.present(entries, hint)


func _on_obtain_destination_chosen(screen: String, sub: String) -> void:
	SignalBus.request_navigation.emit(screen, sub)


func _build_obtain_entries() -> Array[Dictionary]:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for sid in _early_stage_ids_existing():
		_add_obtain_entry(out, seen, "戰鬥 · %s %s" % [_stage_badge(sid), _stage_title(sid)], "STAGE", sid)
	for row in _obtain_material_shortages:
		var iid: String = String(row.get("item_id", ""))
		var item_res: ItemResource = ItemDataHelper.load_item_by_id(iid)
		if item_res == null:
			continue
		for sid in item_res.source_stages:
			var s2 := String(sid)
			if s2.is_empty():
				continue
			_add_obtain_entry(out, seen, "關卡掉落 · %s %s" % [_stage_badge(s2), _stage_title(s2)], "STAGE", s2)
	var need_forge := false
	for row in _obtain_material_shortages:
		var ir: ItemResource = ItemDataHelper.load_item_by_id(String(row.get("item_id", "")))
		if ir != null and ir.tags.has("evolution_material"):
			need_forge = true
			break
	if need_forge:
		_add_obtain_entry(out, seen, "鐵匠鋪（製作／進化相關）", "SHOP", "blacksmith")
	_add_obtain_entry(out, seen, "商店街（購買商品）", "SHOP", "")
	return out


func _add_obtain_entry(out: Array[Dictionary], seen: Dictionary, title: String, screen: String, sub: String) -> void:
	var key := "%s|%s" % [screen, sub]
	if seen.has(key):
		return
	seen[key] = true
	out.append({"title": title, "screen": screen, "sub": sub})


func _early_stage_ids_existing() -> PackedStringArray:
	var want := PackedStringArray(["stage_1_1", "stage_1_2", "stage_1_3"])
	if not has_node("/root/StageCatalog"):
		return want
	var cat: Node = get_node("/root/StageCatalog")
	if not cat.has_method("get_stage"):
		return want
	var out := PackedStringArray()
	for sid in want:
		if cat.call("get_stage", sid) != null:
			out.append(sid)
	return out if out.size() > 0 else want


func _stage_badge(stage_id: String) -> String:
	var p := stage_id.split("_")
	if p.size() >= 3 and p[0] == "stage":
		return "%s-%s" % [p[1], p[2]]
	return stage_id


func _stage_title(stage_id: String) -> String:
	if not has_node("/root/StageCatalog"):
		return ""
	var cat: Node = get_node("/root/StageCatalog")
	if not cat.has_method("get_stage"):
		return ""
	var st: Resource = cat.call("get_stage", stage_id) as Resource
	if st is StageResource:
		return (st as StageResource).stage_name
	return ""
