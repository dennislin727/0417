extends Control
class_name WarehouseBagPanel

signal item_selected(item_id: String, category: String, amount: int)

const SLOT_SIZE := Vector2(39, 39)
const MIN_VISIBLE_SLOTS := 24
const SEED_TAB_TEXT := "持有種子"
const HOMESTEAD_CLICK_SFX_PATHS := [
	"res://assets/sfx/farm/sfxuihomestead_click_01.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_02.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_03.MP3",
]
const HOMESTEAD_CLICK_SFX_VOLUME_DB := -8.0
const SORT_TAG_CROP     := "crop"
const SORT_TAG_POTION   := "potion"
const SORT_TAG_HEADWEAR := "headwear"
const SORT_TAG_CLOTHING := "clothing"
enum SortMode { TIME, CROP, POTION, HEADWEAR, CLOTHING }

var _item_icon_path_candidates: Array[String] = [
	"res://assets/items/%s.png",
	"res://assets/items/seed/%s.png",
	"res://assets/ui/items/%s.png",
	"res://assets/ui/item/%s.png"
]

enum TabId { CROP, GENERAL }

@onready var crop_tab_btn: TextureButton = %CropTabBtn
@onready var general_tab_btn: TextureButton = %GeneralTabBtn
@onready var inventory_scroll: ScrollContainer = %InventoryScroll
@onready var inventory_grid: GridContainer = %InventoryGrid
@onready var crop_tab_label: Label = %CropTabLabel
@onready var general_tab_label: Label = %GeneralTabLabel
@onready var scroll_track_rect: TextureRect = %ScrollTrackRect
@onready var scroll_thumb_rect: TextureRect = %ScrollThumbRect
@onready var sort_btn: TextureButton = %SortBtn

var _tab_normal_tex: Texture2D
var _tab_selected_tex: Texture2D
var _slot_empty_tex: Texture2D
var _slot_selected_tex: Texture2D
var _scroll_track_tex: Texture2D
var _scroll_thumb_tex: Texture2D

var _active_tab: int = TabId.CROP
var _general_sort_mode: int = SortMode.TIME
var _seed_crop_lookup: Dictionary = {}
var _crop_entries: Array[Dictionary] = []
var _general_entries: Array[Dictionary] = []
var _selected_item_id: String = ""


func _ready() -> void:
	visible = false
	_load_textures()
	_bind_ui()
	_apply_tab_texts()
	_setup_scroll_visuals()
	_apply_scroll_theme()
	_refresh_tabs()
	_update_sort_btn_visibility()


func set_inventory(entries: Array[Dictionary], seed_crop_lookup: Dictionary) -> void:
	_seed_crop_lookup = seed_crop_lookup.duplicate()
	_crop_entries.clear()
	_general_entries.clear()
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var is_seed: bool = bool((entry as Dictionary).get("is_seed", false))
		if is_seed:
			_crop_entries.append((entry as Dictionary).duplicate())
		else:
			_general_entries.append((entry as Dictionary).duplicate())
	if not has_crop_entries() and has_general_entries():
		_active_tab = TabId.GENERAL
	else:
		_active_tab = TabId.CROP
	_selected_item_id = ""
	_refresh_tabs()
	_rebuild_slots()


func show_panel() -> void:
	visible = true


func hide_panel() -> void:
	visible = false


func has_crop_entries() -> bool:
	return not _crop_entries.is_empty()


func has_general_entries() -> bool:
	return not _general_entries.is_empty()


func get_first_crop_item_id() -> String:
	if _crop_entries.is_empty():
		return ""
	return String((_crop_entries[0] as Dictionary).get("item_id", ""))


func get_selected_crop_item_id() -> String:
	if _selected_item_id.is_empty():
		return ""
	for entry in _crop_entries:
		if String((entry as Dictionary).get("item_id", "")) == _selected_item_id:
			return _selected_item_id
	return ""


func select_item(item_id: String) -> void:
	if item_id.is_empty():
		return
	for entry in _current_entries():
		if String((entry as Dictionary).get("item_id", "")) != item_id:
			continue
		_selected_item_id = item_id
		_rebuild_slots()
		var amount: int = int((entry as Dictionary).get("amount", 0))
		item_selected.emit(item_id, _current_tab_category(), amount)
		return


func clear_selection() -> void:
	_selected_item_id = ""
	_rebuild_slots()


func _load_textures() -> void:
	_tab_normal_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_tab_normal.png")
	_tab_selected_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_tab_selected.png")
	_slot_empty_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_slot_empty.png")
	_slot_selected_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_slot_selected.png")
	_scroll_track_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_scroll_track.png")
	_scroll_thumb_tex = _load_texture_if_exists("res://assets/ui/itemslot/inv_scroll_thumb.png")


func _bind_ui() -> void:
	crop_tab_btn.pressed.connect(_on_crop_tab_pressed)
	general_tab_btn.pressed.connect(_on_general_tab_pressed)
	if sort_btn != null:
		sort_btn.pressed.connect(_on_sort_btn_pressed)
	inventory_scroll.resized.connect(_on_scroll_layout_changed)
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.value_changed.connect(_on_scroll_value_changed)
		vbar.changed.connect(_on_scroll_layout_changed)


func _apply_tab_texts() -> void:
	if crop_tab_label != null:
		crop_tab_label.text = SEED_TAB_TEXT


func _apply_scroll_theme() -> void:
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
	call_deferred("_update_scroll_visual")


func _refresh_tabs() -> void:
	_apply_tab_visual(crop_tab_btn, crop_tab_label, _active_tab == TabId.CROP)
	_apply_tab_visual(general_tab_btn, general_tab_label, _active_tab == TabId.GENERAL)


func _apply_tab_visual(btn: TextureButton, label: Label, selected: bool) -> void:
	if btn == null:
		return
	btn.texture_normal = _tab_selected_tex if selected else _tab_normal_tex
	btn.texture_hover = btn.texture_normal
	btn.texture_pressed = btn.texture_normal
	btn.texture_disabled = btn.texture_normal
	btn.modulate = Color.WHITE if selected else Color(0.95, 0.95, 0.95, 1.0)
	if label != null:
		label.modulate = Color(0.20, 0.12, 0.07, 1.0) if selected else Color(0.35, 0.24, 0.18, 1.0)


func _rebuild_slots() -> void:
	for child in inventory_grid.get_children():
		child.queue_free()
	var entries := _current_entries()
	var slot_count: int = maxi(MIN_VISIBLE_SLOTS, entries.size())
	for i in range(slot_count):
		var entry: Dictionary = entries[i] if i < entries.size() else {}
		var slot := _create_slot_node(entry)
		inventory_grid.add_child(slot)
	inventory_scroll.scroll_vertical = 0
	call_deferred("_update_scroll_visual")


func _create_slot_node(entry: Dictionary) -> Button:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = SLOT_SIZE
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var has_item: bool = not entry.is_empty()
	btn.modulate = Color.WHITE if has_item else Color(1.0, 1.0, 1.0, 0.94)

	var bg := TextureRect.new()
	bg.name = "SlotBg"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_KEEP
	bg.texture = _slot_empty_tex
	btn.add_child(bg)

	if has_item:
		var item_id: String = String(entry.get("item_id", ""))
		var amount: int = int(entry.get("amount", 0))
		btn.set_meta("item_id", item_id)
		var icon_tex: Texture2D = _resolve_entry_icon(entry)
		if icon_tex != null:
			var icon := TextureRect.new()
			icon.name = "ItemIcon"
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture = icon_tex
			icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon.offset_left = 4.0
			icon.offset_top = 4.0
			icon.offset_right = -4.0
			icon.offset_bottom = -4.0
			btn.add_child(icon)
		else:
			var fallback := Label.new()
			fallback.name = "ItemIcon"
			fallback.text = _entry_fallback_symbol(entry)
			fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			btn.add_child(fallback)
		var is_selected: bool = item_id == _selected_item_id
		bg.texture = _slot_selected_tex if is_selected and _slot_selected_tex != null else _slot_empty_tex
		btn.pressed.connect(_on_item_slot_pressed.bind(btn, item_id, amount))
	else:
		bg.texture = _slot_empty_tex
		btn.pressed.connect(_on_empty_slot_pressed.bind(btn))
	return btn


func _current_entries() -> Array[Dictionary]:
	if _active_tab == TabId.CROP:
		return _crop_entries
	return _get_sorted_general_entries()


func _current_tab_category() -> String:
	return "crop" if _active_tab == TabId.CROP else "general"


func _on_crop_tab_pressed() -> void:
	if _active_tab == TabId.CROP:
		return
	_active_tab = TabId.CROP
	_selected_item_id = ""
	_refresh_tabs()
	_rebuild_slots()
	_update_sort_btn_visibility()
	item_selected.emit("", "tab", 0)


func _on_general_tab_pressed() -> void:
	if _active_tab == TabId.GENERAL:
		return
	_active_tab = TabId.GENERAL
	_selected_item_id = ""
	_refresh_tabs()
	_rebuild_slots()
	_update_sort_btn_visibility()
	item_selected.emit("", "tab_general", 0)


func _on_sort_btn_pressed() -> void:
	_general_sort_mode = (_general_sort_mode + 1) % SortMode.size()
	_selected_item_id = ""
	_rebuild_slots()
	_play_random_homestead_click_sfx()
	_bounce_sort_btn()


func _bounce_sort_btn() -> void:
	if sort_btn == null or sort_btn.is_queued_for_deletion():
		return
	sort_btn.pivot_offset = sort_btn.size * 0.5
	var tw := sort_btn.create_tween()
	tw.tween_property(sort_btn, "scale", Vector2(0.72, 0.72), 0.07)
	tw.tween_property(sort_btn, "scale", Vector2(1.18, 1.18), 0.10)
	tw.tween_property(sort_btn, "scale", Vector2.ONE, 0.08)


func _update_sort_btn_visibility() -> void:
	if sort_btn != null:
		sort_btn.visible = _active_tab == TabId.GENERAL


func _get_sorted_general_entries() -> Array[Dictionary]:
	if _general_sort_mode == SortMode.TIME:
		return _general_entries
	var tag := _sort_mode_to_tag(_general_sort_mode)
	var top: Array[Dictionary] = []
	var rest: Array[Dictionary] = []
	for entry: Dictionary in _general_entries:
		if _entry_has_tag(entry, tag):
			top.append(entry)
		else:
			rest.append(entry)
	top.append_array(rest)
	return top


func _sort_mode_to_tag(mode: int) -> String:
	match mode:
		SortMode.CROP:     return SORT_TAG_CROP
		SortMode.POTION:   return SORT_TAG_POTION
		SortMode.HEADWEAR: return SORT_TAG_HEADWEAR
		SortMode.CLOTHING: return SORT_TAG_CLOTHING
	return ""


func _entry_has_tag(entry: Dictionary, tag: String) -> bool:
	var item_res: ItemResource = entry.get("item_res", null) as ItemResource
	if item_res == null:
		return false
	return tag in item_res.tags


func _on_item_slot_pressed(_slot_btn: Control, item_id: String, amount: int) -> void:
	# 先重建選取狀態，再對新建立的選中格播放彈跳，避免動畫被 queue_free 吃掉。
	_selected_item_id = item_id
	_rebuild_slots()
	call_deferred("_bounce_slot_by_item_id", item_id)
	_play_random_homestead_click_sfx()
	item_selected.emit(item_id, _current_tab_category(), amount)


func _on_empty_slot_pressed(slot_btn: Control) -> void:
	var slot_index := _get_live_index_of(slot_btn)
	_selected_item_id = ""
	_rebuild_slots()
	if slot_index >= 0:
		call_deferred("_bounce_empty_slot_at_index", slot_index)
	_play_random_homestead_click_sfx()
	var empty_cat := "empty_general" if _active_tab == TabId.GENERAL else "empty"
	item_selected.emit("", empty_cat, 0)


func _play_slot_bounce(slot_btn: Control) -> void:
	if slot_btn == null or slot_btn.is_queued_for_deletion():
		return
	# size 在 layout pass 前可能仍是 zero，直接用常數確保 pivot 在格子中心。
	slot_btn.pivot_offset = SLOT_SIZE * 0.5
	var tw := slot_btn.create_tween()
	tw.tween_property(slot_btn, "scale", Vector2(0.82, 0.82), 0.07)
	tw.tween_property(slot_btn, "scale", Vector2(1.12, 1.12), 0.09)
	tw.tween_property(slot_btn, "scale", Vector2.ONE, 0.07)


func _find_slot_by_item_id(item_id: String) -> Control:
	if inventory_grid == null or item_id.is_empty():
		return null
	for child in inventory_grid.get_children():
		if not (child is Control):
			continue
		if child.is_queued_for_deletion():
			continue
		if not child.has_meta("item_id"):
			continue
		if String(child.get_meta("item_id", "")) == item_id:
			return child as Control
	return null


func _bounce_slot_by_item_id(item_id: String) -> void:
	var selected_slot := _find_slot_by_item_id(item_id)
	_play_icon_bounce(selected_slot)


## call_deferred 觸發時 queue_free 的舊節點仍在 children 內；
## 這兩個輔助函式跳過待釋放節點，按「活著的子節點」邏輯索引來操作。
func _get_live_index_of(target: Control) -> int:
	var count := 0
	for child in inventory_grid.get_children():
		if child.is_queued_for_deletion():
			continue
		if child == target:
			return count
		count += 1
	return -1


func _get_live_child_at(index: int) -> Control:
	var count := 0
	for child in inventory_grid.get_children():
		if child.is_queued_for_deletion():
			continue
		if count == index:
			return child as Control
		count += 1
	return null


func _bounce_empty_slot_at_index(index: int) -> void:
	var slot := _get_live_child_at(index)
	if slot == null or slot.has_meta("item_id"):
		return
	var bg := slot.get_node_or_null("SlotBg") as TextureRect
	if bg != null and _slot_selected_tex != null:
		bg.texture = _slot_selected_tex
	_play_slot_bounce(slot)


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


func _entry_fallback_symbol(entry: Dictionary) -> String:
	var item_res: ItemResource = entry.get("item_res", null) as ItemResource
	if item_res != null and not item_res.display_name.is_empty():
		return item_res.display_name.left(1)
	var item_id: String = String(entry.get("item_id", ""))
	return item_id.left(1)


func _resolve_entry_icon(entry: Dictionary) -> Texture2D:
	var item_id: String = String(entry.get("item_id", ""))
	if _seed_crop_lookup.has(item_id):
		var crop: FarmCropResource = _seed_crop_lookup[item_id] as FarmCropResource
		if crop != null and crop.mature_texture != null:
			return crop.mature_texture
	for crop_any: Variant in _seed_crop_lookup.values():
		var crop2: FarmCropResource = crop_any as FarmCropResource
		if crop2 != null and crop2.output_item_id == item_id and crop2.mature_texture != null:
			return crop2.mature_texture
	for pattern: String in _item_icon_path_candidates:
		var icon_path: String = pattern % item_id
		if ResourceLoader.exists(icon_path):
			var icon: Resource = load(icon_path)
			if icon is Texture2D:
				return icon as Texture2D
	return null


func _load_texture_if_exists(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Resource = load(path)
	if tex is Texture2D:
		return tex as Texture2D
	return null


func _setup_scroll_visuals() -> void:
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


func _update_scroll_visual() -> void:
	var vbar := inventory_scroll.get_v_scroll_bar()
	if vbar == null:
		return
	var scrollable_range: float = maxf(0.0, vbar.max_value - vbar.page)
	var need_scroll: bool = scrollable_range > 0.0
	scroll_track_rect.visible = need_scroll
	scroll_thumb_rect.visible = need_scroll
	if not need_scroll:
		return
	var track_h := scroll_track_rect.size.y if scroll_track_rect.size.y > 0.0 else scroll_track_rect.custom_minimum_size.y
	var thumb_h := scroll_thumb_rect.size.y if scroll_thumb_rect.size.y > 0.0 else scroll_thumb_rect.custom_minimum_size.y
	var travel: float = maxf(0.0, track_h - thumb_h)
	var ratio: float = 0.0 if scrollable_range <= 0.0 else clampf(vbar.value / scrollable_range, 0.0, 1.0)
	scroll_thumb_rect.position.y = scroll_track_rect.position.y + travel * ratio
