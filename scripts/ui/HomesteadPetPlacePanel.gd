extends Control
class_name HomesteadPetPlacePanel

signal display_slots_changed

const MAX_PLACED := 5
const SLOT_SIZE := Vector2(39, 39)
const HOMESTEAD_CLICK_SFX_PATHS := [
	"res://assets/sfx/farm/sfxuihomestead_click_01.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_02.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_03.MP3",
]
const HOMESTEAD_CLICK_SFX_VOLUME_DB := -8.0

@onready var _grid: GridContainer = %PetGrid
@onready var _hint: Label = %HintLabel
@onready var inventory_scroll: ScrollContainer = %InventoryScroll
@onready var scroll_track_rect: TextureRect = %ScrollTrackRect
@onready var scroll_thumb_rect: TextureRect = %ScrollThumbRect
@onready var scroll_hit_area: Control = %ScrollHitArea

var _save_manager: Node
## 固定 MAX_PLACED 格；空字串 = 該槽未放寵物（保留陣型）。
var _display_slot_ids: Array[String] = []
var _scroll_track_tex: Texture2D
var _scroll_thumb_tex: Texture2D
var _slot_empty_tex: Texture2D
var _slot_selected_tex: Texture2D
var _scroll_area_dragging: bool = false


func _ready() -> void:
	visible = false
	_load_textures()
	_bind_scroll_ui()
	_apply_scroll_theme()
	_setup_scroll_visuals()
	if scroll_hit_area != null:
		scroll_hit_area.gui_input.connect(_on_scroll_hit_gui_input)
	set_process(false)


func _process(_delta: float) -> void:
	if not _scroll_area_dragging:
		set_process(false)
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_scroll_area_dragging = false
		set_process(false)


func bind_save_manager(sm: Node) -> void:
	_save_manager = sm


func show_panel_refresh() -> void:
	if _save_manager == null:
		return
	visible = true
	if _hint != null:
		_hint.text = ""
	_rebuild_grid()


func hide_panel() -> void:
	visible = false


func _load_textures() -> void:
	_scroll_track_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_scroll_track.png")
	_scroll_thumb_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_scroll_thumb.png")
	_slot_empty_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_slot_empty.png")
	_slot_selected_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_slot_selected.png")


func _load_texture_if_exists(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Resource = load(path)
	if tex is Texture2D:
		return tex as Texture2D
	return null


func _homestead_slot_bg_for_placed(placed: bool) -> Texture2D:
	if placed:
		return _slot_selected_tex if _slot_selected_tex != null else _slot_empty_tex
	return _slot_empty_tex if _slot_empty_tex != null else _slot_selected_tex


func _pet_in_any_display_slot(instance_id: String) -> bool:
	for s in _display_slot_ids:
		if String(s) == instance_id:
			return true
	return false


func _find_display_slot_index(instance_id: String) -> int:
	for i in range(_display_slot_ids.size()):
		if String(_display_slot_ids[i]) == instance_id:
			return i
	return -1


func _first_empty_display_slot_index() -> int:
	for i in range(_display_slot_ids.size()):
		if String(_display_slot_ids[i]).is_empty():
			return i
	return -1


func _filled_display_slot_count() -> int:
	var n := 0
	for s in _display_slot_ids:
		if not String(s).is_empty():
			n += 1
	return n


func _bind_scroll_ui() -> void:
	if inventory_scroll == null:
		return
	inventory_scroll.resized.connect(_on_scroll_layout_changed)
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.value_changed.connect(_on_scroll_value_changed)
		vbar.changed.connect(_on_scroll_layout_changed)


func _apply_scroll_theme() -> void:
	if inventory_scroll == null:
		return
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	vbar.custom_minimum_size = Vector2(19, 0)
	if _scroll_track_tex != null:
		var scroll_box := StyleBoxTexture.new()
		scroll_box.texture = _scroll_track_tex
		vbar.add_theme_stylebox_override("scroll", scroll_box)
	if _scroll_thumb_tex != null:
		var thumb_box := StyleBoxTexture.new()
		thumb_box.texture = _scroll_thumb_tex
		vbar.add_theme_stylebox_override("grabber", thumb_box)
		vbar.add_theme_stylebox_override("grabber_highlight", thumb_box)
		vbar.add_theme_stylebox_override("grabber_pressed", thumb_box)
	vbar.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	call_deferred("_scroll_refresh_after_layout")


func _setup_scroll_visuals() -> void:
	if scroll_track_rect == null or scroll_thumb_rect == null:
		return
	if _scroll_track_tex != null:
		scroll_track_rect.texture = _scroll_track_tex
		scroll_track_rect.custom_minimum_size = _scroll_track_tex.get_size()
	if _scroll_thumb_tex != null:
		scroll_thumb_rect.texture = _scroll_thumb_tex
		scroll_thumb_rect.custom_minimum_size = _scroll_thumb_tex.get_size()
	_update_scroll_visual()


func _on_scroll_value_changed(_value: float) -> void:
	_update_scroll_visual()


func _on_scroll_layout_changed() -> void:
	_update_scroll_visual()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and is_inside_tree():
		call_deferred("_scroll_refresh_after_layout")


func _scroll_refresh_after_layout() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	_update_scroll_visual()
	await get_tree().process_frame
	_update_scroll_visual()


func _pet_scrollable_distance() -> float:
	if inventory_scroll == null or _grid == null:
		return 0.0
	var vbar := inventory_scroll.get_v_scroll_bar()
	var from_bar := 0.0
	if vbar != null:
		from_bar = maxf(0.0, vbar.max_value - vbar.page)
	var ch := _grid.get_combined_minimum_size().y
	var vh := maxf(1.0, inventory_scroll.size.y)
	var from_content := maxf(0.0, ch - vh)
	return maxf(from_bar, from_content)


func _on_scroll_hit_gui_input(event: InputEvent) -> void:
	if inventory_scroll == null or scroll_hit_area == null:
		return
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	var track_h: float = maxf(1.0, scroll_hit_area.size.y)
	var scrollable: float = _pet_scrollable_distance()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if scrollable > 0.0:
				inventory_scroll.scroll_vertical = maxi(0, inventory_scroll.scroll_vertical - int(roundf(vbar.page * 0.35)))
			scroll_hit_area.accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if scrollable > 0.0:
				inventory_scroll.scroll_vertical += int(roundf(vbar.page * 0.35))
			scroll_hit_area.accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if scrollable > 0.0:
					_scroll_area_dragging = true
					set_process(true)
					_scroll_set_value_from_local_y(mb.position.y, track_h, scrollable)
				scroll_hit_area.accept_event()
			else:
				_scroll_area_dragging = false
				set_process(false)
				scroll_hit_area.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _scroll_area_dragging and scrollable > 0.0 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_scroll_set_value_from_local_y(mm.position.y, track_h, scrollable)
			scroll_hit_area.accept_event()


func _scroll_set_value_from_local_y(local_y: float, track_h: float, scrollable: float) -> void:
	var ratio := clampf(local_y / track_h, 0.0, 1.0)
	inventory_scroll.scroll_vertical = roundi(scrollable * ratio)


func _update_scroll_visual() -> void:
	if inventory_scroll == null or scroll_track_rect == null or scroll_thumb_rect == null:
		return
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	var scrollable_range: float = _pet_scrollable_distance()
	var need_scroll: bool = scrollable_range > 0.5
	scroll_track_rect.visible = need_scroll
	scroll_thumb_rect.visible = need_scroll
	if scroll_hit_area != null:
		scroll_hit_area.visible = need_scroll
	if not need_scroll:
		return
	var track_h := scroll_track_rect.size.y if scroll_track_rect.size.y > 0.0 else scroll_track_rect.custom_minimum_size.y
	var thumb_h := scroll_thumb_rect.size.y if scroll_thumb_rect.size.y > 0.0 else scroll_thumb_rect.custom_minimum_size.y
	var travel: float = maxf(0.0, track_h - thumb_h)
	var denom := maxf(0.001, scrollable_range)
	var ratio: float = clampf(float(inventory_scroll.scroll_vertical) / denom, 0.0, 1.0)
	scroll_thumb_rect.position.y = scroll_track_rect.position.y + travel * ratio


func _rebuild_grid() -> void:
	if _grid == null:
		return
	if inventory_scroll != null:
		inventory_scroll.scroll_vertical = 0
	for c in _grid.get_children():
		c.queue_free()
	_display_slot_ids.clear()
	var loaded: Array = []
	if _save_manager != null and _save_manager.has_method("get_homestead_display_slots"):
		loaded = _save_manager.get_homestead_display_slots()
	for i in range(MAX_PLACED):
		var sid := ""
		if i < loaded.size():
			sid = String(loaded[i]).strip_edges()
		_display_slot_ids.append(sid)
	var roster: Array = []
	if _save_manager != null and _save_manager.has_method("get_pet_roster"):
		roster = _save_manager.get_pet_roster()
	var roster_ids: Dictionary = {}
	for entry in roster:
		if entry is Dictionary:
			var rid: String = String((entry as Dictionary).get("instance_id", ""))
			if not rid.is_empty():
				roster_ids[rid] = true
	var seen: Dictionary = {}
	var pruned_any := false
	for si in range(_display_slot_ids.size()):
		var pid := String(_display_slot_ids[si]).strip_edges()
		if pid.is_empty():
			continue
		if not roster_ids.has(pid):
			_display_slot_ids[si] = ""
			pruned_any = true
		elif seen.has(pid):
			_display_slot_ids[si] = ""
			pruned_any = true
		else:
			seen[pid] = true
	if pruned_any:
		if _save_manager != null and _save_manager.has_method("set_homestead_display_slots"):
			_save_manager.set_homestead_display_slots(_display_slot_ids.duplicate())
		if _save_manager != null and _save_manager.has_method("save_now"):
			_save_manager.call("save_now", "homestead_pet_display_prune")
		display_slots_changed.emit()
	for entry in roster:
		if not (entry is Dictionary):
			continue
		var instance_id: String = String((entry as Dictionary).get("instance_id", ""))
		if instance_id.is_empty():
			continue
		var slot := _create_compact_pet_slot(entry as Dictionary, instance_id)
		_grid.add_child(slot)
		slot.pressed.connect(_on_pet_cell_pressed.bind(instance_id))
	call_deferred("_scroll_refresh_after_layout")


func _create_compact_pet_slot(entry: Dictionary, instance_id: String) -> Button:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = SLOT_SIZE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("instance_id", instance_id)
	btn.set_meta("form_id", String(entry.get("form_id", "")))
	var bg := TextureRect.new()
	bg.name = "SlotBg"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var placed: bool = _pet_in_any_display_slot(instance_id)
	bg.texture = _homestead_slot_bg_for_placed(placed)
	btn.add_child(bg)
	var icon_tex := _pet_preview_texture_from_entry(entry)
	if icon_tex != null:
		var icon := TextureRect.new()
		icon.name = "ItemIcon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = icon_tex
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 4.0
		icon.offset_top = 4.0
		icon.offset_right = -4.0
		icon.offset_bottom = -4.0
		btn.add_child(icon)
	return btn


func _pet_preview_texture_from_entry(entry: Dictionary) -> Texture2D:
	var form_id: String = String(entry.get("form_id", ""))
	if form_id.is_empty():
		return null
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if not (res is PetResource):
		return null
	var pet: PetResource = res as PetResource
	if pet.sprite_frames_path.is_empty():
		return null
	var sf: Resource = load(pet.sprite_frames_path)
	if not (sf is SpriteFrames):
		return null
	var frames: SpriteFrames = sf as SpriteFrames
	if frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
		return frames.get_frame_texture("idle", 0)
	if frames.get_frame_count("default") > 0:
		return frames.get_frame_texture("default", 0)
	return null


func _on_pet_cell_pressed(instance_id: String) -> void:
	if instance_id.is_empty():
		return
	var slot_i := _find_display_slot_index(instance_id)
	if slot_i >= 0:
		_display_slot_ids[slot_i] = ""
		_persist_and_update_badges(instance_id)
		_after_pet_slot_tapped(instance_id)
		return
	var empty_i := _first_empty_display_slot_index()
	if empty_i < 0:
		if _hint != null:
			_hint.text = "最多可展示五隻喔"
		_after_pet_slot_tapped(instance_id)
		return
	_display_slot_ids[empty_i] = instance_id
	if _hint != null:
		_hint.text = ""
	_persist_and_update_badges(instance_id)
	_after_pet_slot_tapped(instance_id)


func _after_pet_slot_tapped(instance_id: String) -> void:
	if not _try_play_pet_ui_cry(instance_id):
		_play_random_homestead_click_sfx()
	call_deferred("_bounce_slot_by_instance_id", instance_id)


func _try_play_pet_ui_cry(instance_id: String) -> bool:
	var slot := _find_slot_by_instance_id(instance_id)
	if slot == null:
		return false
	var form_id := String(slot.get_meta("form_id", ""))
	if form_id.is_empty():
		return false
	var tres_path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(tres_path):
		return false
	var res: Resource = load(tres_path)
	if not (res is PetResource):
		return false
	var cry_path: String = String((res as PetResource).ui_cry_sound_path)
	if cry_path.is_empty() or not ResourceLoader.exists(cry_path):
		return false
	var stream: AudioStream = load(cry_path) as AudioStream
	if stream == null:
		return false
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = HOMESTEAD_CLICK_SFX_VOLUME_DB
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return true


func _find_slot_by_instance_id(instance_id: String) -> Control:
	if _grid == null or instance_id.is_empty():
		return null
	for child in _grid.get_children():
		if not (child is Control):
			continue
		if child.is_queued_for_deletion():
			continue
		if String(child.get_meta("instance_id", "")) == instance_id:
			return child as Control
	return null


func _bounce_slot_by_instance_id(instance_id: String) -> void:
	var slot := _find_slot_by_instance_id(instance_id)
	_play_icon_bounce(slot)


func _play_icon_bounce(slot_btn: Control) -> void:
	if slot_btn == null or slot_btn.is_queued_for_deletion():
		return
	var icon := slot_btn.get_node_or_null("ItemIcon") as Control
	if icon == null:
		return
	icon.pivot_offset = SLOT_SIZE * 0.5
	var tw := icon.create_tween()
	tw.tween_property(icon, "scale", Vector2(0.72, 0.72), 0.07)
	tw.tween_property(icon, "scale", Vector2(1.22, 1.22), 0.10)
	tw.tween_property(icon, "scale", Vector2.ONE, 0.08)


func _play_random_homestead_click_sfx() -> void:
	if HOMESTEAD_CLICK_SFX_PATHS.is_empty():
		return
	var path := String(HOMESTEAD_CLICK_SFX_PATHS[randi() % HOMESTEAD_CLICK_SFX_PATHS.size()])
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = HOMESTEAD_CLICK_SFX_VOLUME_DB
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _persist_and_update_badges(changed_id: String) -> void:
	if _save_manager != null and _save_manager.has_method("set_homestead_display_slots"):
		_save_manager.set_homestead_display_slots(_display_slot_ids.duplicate())
	if _save_manager != null and _save_manager.has_method("save_now"):
		_save_manager.call("save_now", "homestead_pet_display")
	for child in _grid.get_children():
		if not (child is Button):
			continue
		var id: String = String(child.get_meta("instance_id", ""))
		var bg: TextureRect = child.get_node_or_null("SlotBg") as TextureRect
		if bg != null:
			bg.texture = _homestead_slot_bg_for_placed(_pet_in_any_display_slot(id))
	display_slots_changed.emit()
	var prog: Node = get_node_or_null("/root/ProgressionSignals")
	if prog != null and prog.has_signal("homestead_pet_refresh_requested"):
		prog.emit_signal("homestead_pet_refresh_requested", changed_id)
	call_deferred("_scroll_refresh_after_layout")
