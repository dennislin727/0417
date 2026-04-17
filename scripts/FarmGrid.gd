@tool
extends Node2D
class_name FarmGrid

signal crop_became_ready(slot_index: int)
signal crop_harvested(slot_index: int)
signal harvest_state_changed(ready_count: int)

const OFFLINE_GROWTH_CAP_SEC: int = 72 * 60 * 60
const WHEAT_MATURE_SEC: int = 5
const WHEAT_SEED_TEX_PATH := "res://assets/seed/wheat/01.png"
const WHEAT_GROWING_TEX_PATH := "res://assets/seed/wheat/02.png"
const WHEAT_MATURE_TEX_PATH := "res://assets/seed/wheat/03.png"
const SAPLING_FRAMES_PATH := "res://assets/items/seed/sapling/sapling_frames.tres"
const SEED_SCATTER_SFX_PATH := "res://assets/sfx/farm/fx_farm_seed_scatter.mp3"
const SPROUT_SFX_1_PATH := "res://assets/sfx/farm/sfx_farm_sprout_1.MP3"
const SPROUT_SFX_2_PATH := "res://assets/sfx/farm/sfx_farm_sprout_2.MP3"
const SPROUT_SFX_3_PATH := "res://assets/sfx/farm/sfx_farm_sprout_3.MP3"
const HOMESTEAD_CLICK_SFX_PATHS := [
	"res://assets/sfx/farm/sfxuihomestead_click_01.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_02.MP3",
	"res://assets/sfx/farm/sfxuihomestead_click_03.MP3",
]
const HOMESTEAD_CLICK_SFX_VOLUME_DB := -8.0
const CROP_PULL_SFX_PATH := "res://assets/sfx/farm/resassetssfxfarmcrop_pull_01.mp3"
const CROP_PULL_MIN_GAP_MSEC := 90
const HARVEST_SFX_BUS_NAME := "SFX"
const CROP_ANIM_SPROUT := "sprout"
const CROP_ANIM_MATURE := "mature"

@export_group("播種節奏（滿 15 株三波）")
## 第 1～13 株種下後，等多久再種 PlantSlot14；再等同樣時間種 PlantSlot15。須一次種滿 15 格才會分波。
@export_range(0.05, 1.5, 0.02) var batch_full_farm_wave_gap_sec: float = 0.32
@export_range(0.05, 1.2, 0.01) var seed_scatter_sfx_duration_sec: float = 0.42

@export_group("田區與操作")
@export var slot_count: int = 15
@export var crop_definitions: Array[FarmCropResource] = []
@export_range(8.0, 96.0, 1.0) var slot_pick_radius: float = 26.0
@export var pick_nearest_when_miss: bool = true
@export var use_slot_collision_areas: bool = true
@export var slot_collision_layer: int = 8
@export var slot_collision_mask: int = 0
@export_range(8.0, 96.0, 1.0) var slot_collision_radius: float = 24.0
@export_range(8.0, 96.0, 1.0) var harvest_swipe_radius: float = 30.0
@export var enable_direct_plant_input: bool = false

@export_group("作物貼圖（PlantAnim 未自訂 SpriteFrames 時）")
@export var sapling_sprite_frames: SpriteFrames
@export var sprout_texture: Texture2D
@export var mature_texture: Texture2D
@export var sprout_scale: Vector2 = Vector2(0.82, 0.82)
@export var mature_scale: Vector2 = Vector2(1.0, 1.0)
@export_range(0.0, 80.0, 1.0) var sprout_hint_extra_lift_px: float = 26.0

@export_group("小麥播種特效")
@export var seed_scatter_offset: Vector2 = Vector2.ZERO
@export_range(1, 8, 1) var seed_scatter_count: int = 4
@export_range(0.2, 3.0, 0.01) var seed_scatter_scale: float = 1.15

@export_group("成熟與粒子")
@export var mature_effect_offset: Vector2 = Vector2.ZERO
@export_range(0.0, 1.0, 0.01) var mature_slot_stagger_step_sec: float = 0.08
@export_range(1, 8, 1) var mature_slot_stagger_cycle: int = 4

@export_group("進階：多莖／備用座標（多數專案可忽略）")
@export_range(3, 4, 1) var mature_stem_min: int = 3
@export_range(3, 4, 1) var mature_stem_max: int = 4
@export_range(0.0, 42.0, 1.0) var stem_spread_x: float = 14.0
@export_range(0.0, 24.0, 1.0) var stem_spread_y: float = 8.0
@export_range(0.5, 1.8, 0.01) var mature_stem_scale_min: float = 0.86
@export_range(0.5, 1.8, 0.01) var mature_stem_scale_max: float = 1.08
@export_range(0.01, 0.4, 0.01) var mature_reveal_interval_sec: float = 0.12
@export var stem_positions: PackedVector2Array = PackedVector2Array([
	Vector2(6, 14), Vector2(26, 8), Vector2(46, 14), Vector2(18, 24),
	Vector2(72, 8), Vector2(92, 2), Vector2(112, 8), Vector2(84, 18),
	Vector2(4, 44), Vector2(24, 38), Vector2(44, 44), Vector2(16, 54),
	Vector2(74, 38), Vector2(94, 32), Vector2(114, 38)
])

@export_group("編輯器／偵錯")
@export var editor_show_pick_radius: bool = true
@export var editor_pick_radius_color: Color = Color(1.0, 0.77, 0.3, 0.72)
@export var editor_point_color: Color = Color(1.0, 0.96, 0.55, 0.95)
@export var debug_log_slot_alignment: bool = false

var _save_manager: Node
var _slots: Array[Dictionary] = []
var _dragging: bool = false
var _harvesting_gesture: bool = false
var _selected_crop_id: String = ""
var _crop_by_id: Dictionary = {}
var _slot_nodes: Array[Node2D] = []
var _slot_crop_visuals: Array[Node2D] = []
var _slot_stem_sprites: Array[Array] = []
var _slot_crop_anim_sigs: Array[String] = []
var _slot_areas: Array[Area2D] = []
var _plot_slots_cache: Array[Node2D] = []
var _last_mature_state: Dictionary = {}
var _last_sprout_hint_ms: Dictionary = {}
var _active_sprout_hint: Label
var _mature_glow_nodes: Dictionary = {}
var _wheat_seed_tex: Texture2D
var _wheat_growing_tex: Texture2D
var _wheat_mature_tex: Texture2D
var _sprout_sfx_queue: Array[String] = []
var _sprout_sfx_player: AudioStreamPlayer
var _slot_positions: PackedVector2Array = PackedVector2Array()
var _debug_last_stage_logged: Dictionary = {}
var _plant_sequence_counter: int = 0
var _mature_sfx_sequence_count: int = 0
var _sprout_sfx_locked_until_exit: bool = false
var _last_crop_pull_sfx_msec: int = -100000
var _seed_dot_tex: ImageTexture
var _float_tweens: Dictionary = {}

@onready var _grid: Node2D = $Grid


@warning_ignore("narrowing_conversion")
func _unix_seconds_int() -> int:
	return int(Time.get_unix_time_from_system())


func _unix_msec_int() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0)


func _valid_batch_wave_gap_sec() -> float:
	var g := batch_full_farm_wave_gap_sec
	if not is_finite(g):
		return 0.32
	return clampf(g, 0.05, 3.0)


func _ready() -> void:
	if _grid == null:
		push_error("FarmGrid: missing child node 'Grid'.")
		return
	if not is_finite(batch_full_farm_wave_gap_sec):
		batch_full_farm_wave_gap_sec = 0.32
	_load_wheat_textures()
	_build_seed_dot_tex()
	_load_sapling_frames()
	_build_crop_index()
	_build_slot_ui()
	_load_from_save()
	_refresh_all_labels()
	_ensure_harvest_sfx_compressor()
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.one_shot = false
	timer.autostart = true
	timer.timeout.connect(_refresh_all_labels)
	add_child(timer)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_global: Vector2 = event.global_position
		var idx: int = _pick_slot_from_global_pos(mouse_global)
		if event.pressed:
			_dragging = true
			_harvesting_gesture = _try_harvest_at_world(mouse_global)
			if idx >= 0:
				if _harvesting_gesture or _can_harvest_slot(idx):
					_harvesting_gesture = _try_harvest_slot(idx) or _harvesting_gesture
				elif enable_direct_plant_input:
					_try_plant(idx)
		else:
			_dragging = false
			_harvesting_gesture = false
			if idx >= 0:
				_jelly_if_sprout(idx)
	if event is InputEventMouseMotion and _dragging and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var harvested_mouse := _try_harvest_at_world(event.global_position)
		var idx: int = _pick_slot_from_global_pos(event.global_position)
		if idx >= 0:
			if _harvesting_gesture or harvested_mouse:
				_harvesting_gesture = _try_harvest_slot(idx) or harvested_mouse or _harvesting_gesture
			elif enable_direct_plant_input:
				_try_plant(idx)
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var touch_world := _screen_to_world(st.position)
		var idx_touch := _pick_slot_from_global_pos(touch_world)
		if st.pressed:
			_dragging = true
			_harvesting_gesture = _try_harvest_at_world(touch_world)
			if idx_touch >= 0:
				if _harvesting_gesture or _can_harvest_slot(idx_touch):
					_harvesting_gesture = _try_harvest_slot(idx_touch) or _harvesting_gesture
				elif enable_direct_plant_input:
					_try_plant(idx_touch)
		else:
			_dragging = false
			_harvesting_gesture = false
			if idx_touch >= 0:
				_jelly_if_sprout(idx_touch)
	if event is InputEventScreenDrag and _dragging:
		var sd := event as InputEventScreenDrag
		var drag_world := _screen_to_world(sd.position)
		var harvested_touch := _try_harvest_at_world(drag_world)
		var idx_drag := _pick_slot_from_global_pos(drag_world)
		if idx_drag >= 0:
			if _harvesting_gesture or harvested_touch:
				_harvesting_gesture = _try_harvest_slot(idx_drag) or harvested_touch or _harvesting_gesture
			elif enable_direct_plant_input:
				_try_plant(idx_drag)


func _draw() -> void:
	if not Engine.is_editor_hint() or not editor_show_pick_radius:
		return
	if _grid == null:
		return
	var marker_positions := _collect_plot_positions(_collect_plot_slots())
	var radius := maxf(slot_pick_radius, 1.0)
	for pos in marker_positions:
		var center := _grid.position + pos
		draw_arc(center, radius, 0.0, TAU, 28, editor_pick_radius_color, 1.5, true)
		draw_circle(center, 2.5, editor_point_color)


func bind_save_manager(save_manager: Node) -> void:
	_save_manager = save_manager
	_build_crop_index()
	_load_from_save()
	_refresh_all_labels()


func rebuild_crop_index() -> void:
	_build_crop_index()


func set_selected_crop(crop_id: String) -> void:
	_selected_crop_id = crop_id


func get_slot_node(slot_index: int) -> Node2D:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return null
	return _slot_nodes[slot_index]


func has_ready_slots() -> bool:
	var now_unix := _unix_seconds_int()
	for i in _slots.size():
		if _is_slot_mature(i, now_unix):
			return true
	return false


func get_crop_ids() -> PackedStringArray:
	return PackedStringArray(_crop_by_id.keys())


func get_empty_slot_count() -> int:
	var count := 0
	for i in _slots.size():
		if _slots[i].is_empty():
			count += 1
	return count


func begin_plant_drag(crop_id: String) -> void:
	_selected_crop_id = crop_id
	_dragging = true


func end_drag() -> void:
	_dragging = false


func plant_selected_batch(seed_cost: int = 15) -> bool:
	if _save_manager == null or _selected_crop_id.is_empty() or seed_cost <= 0:
		return false
	var crop: FarmCropResource = _crop_by_id.get(_selected_crop_id, null)
	if crop == null:
		return false
	var empty_slots: Array[int] = []
	for i in _slots.size():
		if _slots[i].is_empty():
			empty_slots.append(i)
	if empty_slots.is_empty():
		return false
	var to_plant: int = mini(seed_cost, empty_slots.size())
	var seed_count := int(_save_manager.get_inventory_item(crop.seed_item_id))
	to_plant = mini(to_plant, seed_count)
	if to_plant <= 0:
		return false
	_save_manager.set_inventory_item(crop.seed_item_id, seed_count - to_plant)
	_emit_item_consumed(crop.seed_item_id, to_plant, "farm_batch_plant")
	var slots_slice: Array[int] = []
	for i in to_plant:
		slots_slice.append(empty_slots[i])
	var use_three_wave := to_plant == 15
	var wave_main: Array[int] = []
	var wave_slot_14: Array[int] = []
	var wave_slot_15: Array[int] = []
	if use_three_wave:
		for si in slots_slice:
			if si == 13:
				wave_slot_14.append(si)
			elif si == 14:
				wave_slot_15.append(si)
			else:
				wave_main.append(si)
	else:
		wave_main = slots_slice.duplicate()
	var batch_play_fx := true
	var t_sync := _unix_seconds_int()
	var m_sync := _unix_msec_int()
	if use_three_wave:
		for si in wave_main:
			_plant_to_slot(si, crop, batch_play_fx, t_sync, m_sync)
			batch_play_fx = false
			await get_tree().process_frame
		if not wave_slot_14.is_empty():
			await get_tree().create_timer(_valid_batch_wave_gap_sec()).timeout
			var t2 := _unix_seconds_int()
			var m2 := _unix_msec_int()
			for si in wave_slot_14:
				_plant_to_slot(si, crop, batch_play_fx, t2, m2)
				batch_play_fx = false
				await get_tree().process_frame
		if not wave_slot_15.is_empty():
			await get_tree().create_timer(_valid_batch_wave_gap_sec()).timeout
			var t3 := _unix_seconds_int()
			var m3 := _unix_msec_int()
			for si in wave_slot_15:
				_plant_to_slot(si, crop, batch_play_fx, t3, m3)
				batch_play_fx = false
				await get_tree().process_frame
	else:
		for si in wave_main:
			_plant_to_slot(si, crop, batch_play_fx, t_sync, m_sync)
			batch_play_fx = false
			await get_tree().process_frame
	_persist_slots("farm_batch_plant")
	_refresh_all_labels()
	return true


func harvest_ready_slots() -> Array[Dictionary]:
	var harvested: Array[Dictionary] = []
	var harvested_count := 0
	var now_unix := _unix_seconds_int()
	for slot_index in _slots.size():
		if not _is_slot_mature(slot_index, now_unix):
			continue
		var slot: Dictionary = _slots[slot_index]
		var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
		if crop == null:
			continue
		_grant_item(crop.output_item_id, 1, "farm_harvest")
		crop_harvested.emit(slot_index)
		harvested.append({"slot_index": slot_index, "item_id": crop.output_item_id, "amount": 1})
		_slots[slot_index] = {}
		harvested_count += 1
	if harvested_count > 0:
		_play_crop_pull_sfx_for_count(harvested_count)
	_persist_slots("farm_harvest")
	_refresh_all_labels()
	return harvested


func _build_crop_index() -> void:
	_crop_by_id.clear()
	for crop in crop_definitions:
		if crop != null and not crop.crop_id.is_empty():
			_crop_by_id[crop.crop_id] = crop


func _build_slot_ui() -> void:
	var plot_slots := _collect_plot_slots()
	_plot_slots_cache = plot_slots
	_slot_positions = _collect_plot_positions(plot_slots)
	if _slot_positions.size() > 0:
		slot_count = _slot_positions.size()
	for child in _grid.get_children():
		if child is Node2D and String(child.name).begins_with("SlotVisual_"):
			child.queue_free()
	_slot_nodes.clear()
	_slot_crop_visuals.clear()
	_slot_stem_sprites.clear()
	_slot_areas.clear()
	_slot_crop_anim_sigs.clear()
	for slot_index in slot_count:
		var slot_node := Node2D.new()
		slot_node.name = "SlotVisual_%d" % slot_index
		var crop_vis: Node2D = null
		if slot_index < plot_slots.size() and plot_slots[slot_index] is FarmPlantSlot:
			var plt: FarmPlantSlot = plot_slots[slot_index] as FarmPlantSlot
			crop_vis = plt.get_plant_anim()
		else:
			var squash_pivot := Node2D.new()
			squash_pivot.name = "SquashPivot"
			slot_node.add_child(squash_pivot)
			var sprite := Sprite2D.new()
			sprite.centered = true
			sprite.modulate = Color(1, 1, 1, 0.08)
			squash_pivot.add_child(sprite)
			crop_vis = sprite
		var stem_sprites: Array = []
		for _s in 4:
			var stem_sprite := Sprite2D.new()
			stem_sprite.centered = true
			stem_sprite.modulate = Color(1, 1, 1, 0.0)
			stem_sprite.visible = false
			slot_node.add_child(stem_sprite)
			stem_sprites.append(stem_sprite)
		if use_slot_collision_areas:
			var slot_area := Area2D.new()
			slot_area.name = "SlotArea_%d" % slot_index
			slot_area.monitoring = false
			slot_area.collision_layer = slot_collision_layer
			slot_area.collision_mask = slot_collision_mask
			var slot_shape := CollisionShape2D.new()
			slot_shape.name = "SlotShape"
			var circle := CircleShape2D.new()
			circle.radius = slot_collision_radius
			slot_shape.shape = circle
			slot_area.add_child(slot_shape)
			slot_node.add_child(slot_area)
			_slot_areas.append(slot_area)
		else:
			_slot_areas.append(null)
		var host_parent: Node2D = _grid
		if slot_index < plot_slots.size():
			host_parent = plot_slots[slot_index]
		host_parent.add_child(slot_node)
		if slot_index < _slot_positions.size():
			slot_node.position = _slot_positions[slot_index]
		elif slot_index < stem_positions.size():
			slot_node.position = stem_positions[slot_index]
		_slot_nodes.append(slot_node)
		_slot_crop_visuals.append(crop_vis)
		_slot_stem_sprites.append(stem_sprites)
		_slot_crop_anim_sigs.append("")
		_last_mature_state[slot_index] = false
		_debug_last_stage_logged[slot_index] = -999
		if debug_log_slot_alignment:
			_debug_print_slot_alignment(slot_index, "build_slot_ui")


func _load_from_save() -> void:
	if _save_manager == null:
		_slots = _build_default_slots()
		return
	var loaded_slots: Array[Dictionary] = _save_manager.get_farm_slots()
	if loaded_slots.is_empty():
		_slots = _build_default_slots()
	else:
		_slots = loaded_slots
	if _slots.size() > slot_count:
		_slots = _slots.slice(0, slot_count)
	if _slots.size() < slot_count:
		for _i in (slot_count - _slots.size()):
			_slots.append({})
	_migrate_loaded_slot_flags()
	_apply_offline_progress()


func _build_default_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for _i in slot_count:
		slots.append({})
	return slots


func _migrate_loaded_slot_flags() -> void:
	for i in _slots.size():
		var slot: Dictionary = _slots[i]
		if slot.is_empty():
			continue
		if not slot.has("sprout_did_pop"):
			slot["sprout_did_pop"] = true
		_slots[i] = slot


func _apply_offline_progress() -> void:
	var now_unix := _unix_seconds_int()
	for index in _slots.size():
		var slot := _slots[index]
		if slot.is_empty():
			continue
		var planted_unix: int = int(slot.get("planted_unix", now_unix))
		var elapsed := clampi(now_unix - planted_unix, 0, OFFLINE_GROWTH_CAP_SEC)
		slot["effective_elapsed_sec"] = elapsed
		_slots[index] = slot


func _pick_slot_from_global_pos(global_pos: Vector2) -> int:
	if not _is_inside_interaction_area(global_pos):
		return -1
	return _pick_slot_from_world_pos(global_pos)


func _is_inside_interaction_area(world_pos: Vector2) -> bool:
	if _slot_nodes.is_empty():
		return false
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	for node in _slot_nodes:
		var p := node.global_position
		min_x = minf(min_x, p.x)
		min_y = minf(min_y, p.y)
		max_x = maxf(max_x, p.x)
		max_y = maxf(max_y, p.y)
	var pad := maxf(slot_pick_radius, 8.0)
	var hit_rect := Rect2(
		Vector2(min_x - pad, min_y - pad),
		Vector2((max_x - min_x) + pad * 2.0, (max_y - min_y) + pad * 2.0)
	)
	return hit_rect.has_point(world_pos)


func _pick_slot_from_world_pos(world_pos: Vector2) -> int:
	var hits: Array[int] = []
	for i in _slot_nodes.size():
		if _hit_pick_slot(i, world_pos):
			hits.append(i)
	if not hits.is_empty():
		var best_i: int = int(hits[0])
		var best_d2: float = _slot_nodes[best_i].global_position.distance_squared_to(world_pos)
		for hi in range(1, hits.size()):
			var ii: int = int(hits[hi])
			var d2: float = _slot_nodes[ii].global_position.distance_squared_to(world_pos)
			if d2 < best_d2:
				best_d2 = d2
				best_i = ii
		return best_i
	var best_index := -1
	var best_dist_sq := slot_pick_radius * slot_pick_radius
	var nearest_index := -1
	var nearest_dist_sq := INF
	for i in _slot_nodes.size():
		var center := _slot_nodes[i].global_position
		var d2 := center.distance_squared_to(world_pos)
		if d2 < nearest_dist_sq:
			nearest_dist_sq = d2
			nearest_index = i
		if d2 <= best_dist_sq:
			best_dist_sq = d2
			best_index = i
	if best_index < 0 and pick_nearest_when_miss:
		return nearest_index
	return best_index


func _hit_pick_slot(slot_index: int, world_pos: Vector2) -> bool:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return false
	if slot_index < _plot_slots_cache.size():
		var ps: Node2D = _plot_slots_cache[slot_index]
		if ps is FarmPlantSlot:
			return (ps as FarmPlantSlot).contains_world_point(world_pos)
	var center := _slot_nodes[slot_index].global_position
	return center.distance_squared_to(world_pos) <= slot_pick_radius * slot_pick_radius


func _hit_harvest_slot(slot_index: int, world_pos: Vector2) -> bool:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return false
	if slot_index < _plot_slots_cache.size():
		var ps: Node2D = _plot_slots_cache[slot_index]
		if ps is FarmPlantSlot:
			return (ps as FarmPlantSlot).contains_world_point(world_pos)
	var center := _slot_nodes[slot_index].global_position
	return center.distance_to(world_pos) <= harvest_swipe_radius


func _collect_plot_slots() -> Array[Node2D]:
	var slot_pairs: Array[Array] = []
	for child in _grid.get_children():
		if child is FarmPlotSlot:
			var ps := child as FarmPlotSlot
			slot_pairs.append([ps.slot_order, ps])
		elif child is FarmPlantSlot:
			var pp := child as FarmPlantSlot
			slot_pairs.append([pp.slot_order, pp])
	slot_pairs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var out: Array[Node2D] = []
	for pair in slot_pairs:
		out.append(pair[1] as Node2D)
	return out


func _collect_plot_positions(plot_slots: Array[Node2D]) -> PackedVector2Array:
	if not plot_slots.is_empty():
		var slot_positions := PackedVector2Array()
		for node in plot_slots:
			if node is FarmPlotSlot:
				slot_positions.append((node as FarmPlotSlot).get_anchor_local_position())
			elif node is FarmPlantSlot:
				slot_positions.append((node as FarmPlantSlot).get_anchor_local_position())
		return slot_positions
	var marker_pairs: Array[Array] = []
	for child in _grid.get_children():
		if child is Marker2D and String(child.name).begins_with("PlotPoint"):
			var marker_name := String(child.name)
			var suffix := marker_name.trim_prefix("PlotPoint")
			var order := int(suffix) if suffix.is_valid_int() else 9999
			marker_pairs.append([order, (child as Marker2D).position])
	marker_pairs.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	var positions := PackedVector2Array()
	for pair in marker_pairs:
		positions.append(pair[1] as Vector2)
	return positions


func _try_plant(slot_index: int) -> void:
	if _crop_by_id.is_empty():
		_build_crop_index()
	if slot_index < 0 or slot_index >= _slots.size():
		return
	if not _slots[slot_index].is_empty():
		return
	var crop: FarmCropResource = _resolve_crop_for_plant()
	if crop == null:
		return
	if _save_manager != null:
		var seed_count := int(_save_manager.get_inventory_item(crop.seed_item_id))
		if seed_count <= 0:
			return
		_save_manager.set_inventory_item(crop.seed_item_id, seed_count - 1)
	_emit_item_consumed(crop.seed_item_id, 1, "farm_plant")
	_plant_to_slot(slot_index, crop, true)
	_persist_slots("farm_plant")
	_refresh_all_labels()


func _try_harvest_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _slots.size():
		return false
	var now_unix := _unix_seconds_int()
	if not _is_slot_mature(slot_index, now_unix):
		return false
	var slot: Dictionary = _slots[slot_index]
	var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
	if crop == null:
		return false
	_grant_item(crop.output_item_id, 1, "farm_harvest_drag")
	crop_harvested.emit(slot_index)
	_slots[slot_index] = {}
	_play_crop_pull_sfx()
	_persist_slots("farm_harvest_drag")
	_refresh_all_labels()
	return true


func _try_harvest_at_world(world_pos: Vector2) -> bool:
	var now_unix := _unix_seconds_int()
	var harvested_any := false
	for slot_index in _slots.size():
		if not _is_slot_mature(slot_index, now_unix):
			continue
		if slot_index >= _slot_nodes.size():
			continue
		if not _hit_harvest_slot(slot_index, world_pos):
			continue
		_try_harvest_slot(slot_index)
		harvested_any = true
	return harvested_any


func _can_harvest_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _slots.size():
		return false
	return _is_slot_mature(slot_index, _unix_seconds_int())


func _plant_to_slot(slot_index: int, crop: FarmCropResource, with_fx: bool, sync_planted_unix_sec: int = -1, sync_planted_msec: int = -1) -> void:
	if slot_index < 0 or slot_index >= _slots.size():
		return
	_selected_crop_id = crop.crop_id
	var plant_unix: int = sync_planted_unix_sec if sync_planted_unix_sec >= 0 else _unix_seconds_int()
	var plant_msec: int = sync_planted_msec if sync_planted_msec >= 0 else _unix_msec_int()
	_slots[slot_index] = {
		"crop_id": crop.crop_id,
		"planted_unix": plant_unix,
		"planted_msec": plant_msec,
		"sprout_start_unix": plant_unix + ceili(seed_scatter_sfx_duration_sec),
		"stem_layout": _build_stem_layout_for_slot(slot_index),
		"mature_sfx_played": 0,
		"mature_delay_msec": _next_mature_delay_msec(),
		"sprout_did_pop": false
	}
	if debug_log_slot_alignment:
		_debug_print_slot_alignment(slot_index, "plant_to_slot")
	if with_fx and slot_index < _slot_nodes.size():
		_play_seed_scatter(_slot_nodes[slot_index].global_position, crop.crop_id)
		_play_one_shot_sfx(SEED_SCATTER_SFX_PATH)
		_refresh_slot_label(slot_index)


func _is_slot_mature(slot_index: int, now_unix: int) -> bool:
	if slot_index < 0 or slot_index >= _slots.size():
		return false
	var slot: Dictionary = _slots[slot_index]
	if slot.is_empty():
		return false
	var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
	if crop == null:
		return false
	var planted_unix: int = int(slot.get("planted_unix", now_unix))
	var sprout_start_unix: int = int(slot.get("sprout_start_unix", planted_unix))
	if now_unix < sprout_start_unix:
		return false
	var elapsed := clampi(now_unix - planted_unix, 0, OFFLINE_GROWTH_CAP_SEC)
	var mature_delay_sec := _slot_mature_delay_sec(slot)
	if _is_wheat_crop(crop.crop_id):
		return elapsed >= (WHEAT_MATURE_SEC + mature_delay_sec)
	return elapsed >= (_total_growth_sec(crop) + mature_delay_sec)


func _growth_stage(slot_index: int, now_unix: int) -> int:
	var slot: Dictionary = _slots[slot_index]
	if slot.is_empty():
		return -1
	var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
	if crop == null:
		return -1
	var planted_unix: int = int(slot.get("planted_unix", now_unix))
	var sprout_start_unix: int = int(slot.get("sprout_start_unix", planted_unix))
	if now_unix < sprout_start_unix:
		return -2
	var elapsed := clampi(now_unix - planted_unix, 0, OFFLINE_GROWTH_CAP_SEC)
	var mature_delay_sec := _slot_mature_delay_sec(slot)
	if _is_wheat_crop(crop.crop_id):
		return 0 if elapsed < (WHEAT_MATURE_SEC + mature_delay_sec) else 2
	var grow_sec := _total_growth_sec(crop)
	if elapsed < grow_sec + mature_delay_sec:
		return 0
	return 2


func _total_growth_sec(crop: FarmCropResource) -> int:
	if _is_wheat_crop(crop.crop_id):
		return WHEAT_MATURE_SEC
	var total := 0
	for sec in crop.stage_durations_sec:
		total += sec
	return maxi(total, 1)


func _persist_slots(reason: String) -> void:
	if _save_manager == null:
		return
	_save_manager.set_farm_slots(_slots)
	_save_manager.request_save(reason)


func _refresh_all_labels() -> void:
	var ready_count := 0
	var now_unix := _unix_seconds_int()
	for index in _slot_nodes.size():
		_refresh_slot_label(index)
		if _is_slot_mature(index, now_unix):
			ready_count += 1
	harvest_state_changed.emit(ready_count)


func _refresh_slot_label(slot_index: int) -> void:
	var vis: Node2D = _slot_crop_visuals[slot_index]
	var slot_node := _slot_nodes[slot_index]
	var slot: Dictionary = _slots[slot_index]
	if slot.is_empty():
		_clear_crop_visual(vis, 0.08)
		for stem in _slot_stem_sprites[slot_index]:
			var stem_sprite := stem as Sprite2D
			stem_sprite.texture = null
			stem_sprite.visible = false
		slot_node.scale = Vector2.ONE
		_set_plant_anim_scale_if_any(slot_index, Vector2.ONE)
		_reset_squash_scale(slot_index, slot_node)
		if slot_index < _slot_crop_anim_sigs.size():
			_slot_crop_anim_sigs[slot_index] = ""
		_last_mature_state[slot_index] = false
		_debug_last_stage_logged[slot_index] = -999
		_clear_float_tween(slot_index)
		_clear_mature_glow(slot_index)
		return
	var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
	if crop == null:
		_clear_crop_visual(vis, 0.12)
		for stem in _slot_stem_sprites[slot_index]:
			var stem_sprite := stem as Sprite2D
			stem_sprite.texture = null
			stem_sprite.visible = false
		slot_node.scale = Vector2.ONE
		_set_plant_anim_scale_if_any(slot_index, Vector2.ONE)
		_reset_squash_scale(slot_index, slot_node)
		if slot_index < _slot_crop_anim_sigs.size():
			_slot_crop_anim_sigs[slot_index] = ""
		_last_mature_state[slot_index] = false
		_debug_last_stage_logged[slot_index] = -999
		_clear_float_tween(slot_index)
		_clear_mature_glow(slot_index)
		return
	var stage := _growth_stage(slot_index, _unix_seconds_int())
	if debug_log_slot_alignment:
		var prev_stage: int = int(_debug_last_stage_logged.get(slot_index, -999))
		if prev_stage != stage:
			_debug_print_slot_alignment(slot_index, "stage_changed", stage)
			_debug_last_stage_logged[slot_index] = stage
	if stage < 0:
		_clear_crop_visual(vis, 0.0)
		for stem in _slot_stem_sprites[slot_index]:
			var stem_sprite := stem as Sprite2D
			stem_sprite.visible = false
		slot_node.scale = Vector2.ONE
		_set_plant_anim_scale_if_any(slot_index, Vector2.ONE)
		_reset_squash_scale(slot_index, slot_node)
		if slot_index < _slot_crop_anim_sigs.size():
			_slot_crop_anim_sigs[slot_index] = ""
		_last_mature_state[slot_index] = false
		_clear_float_tween(slot_index)
		_clear_mature_glow(slot_index)
		return
	var is_wheat: bool = _is_wheat_crop(String(slot.get("crop_id", "")))
	var spr_tex: Texture2D = _wheat_growing_tex if is_wheat else sprout_texture
	var mature_tex: Texture2D = mature_texture
	if crop.mature_texture != null:
		mature_tex = crop.mature_texture
	if stage < 2:
		_reset_squash_scale(slot_index, slot_node)
		slot_node.scale = Vector2.ONE if _uses_plant_anim_slot(slot_index) else sprout_scale
		_set_plant_anim_scale_if_any(slot_index, sprout_scale if _uses_plant_anim_slot(slot_index) else Vector2.ONE)
		_apply_crop_growing_visual(slot_index, vis, spr_tex, mature_tex, is_wheat)
		for stem in _slot_stem_sprites[slot_index]:
			var stem_sprite := stem as Sprite2D
			stem_sprite.visible = false
		_last_mature_state[slot_index] = false
		_apply_crop_visual_bottom_pivot(vis)
		_clear_float_tween(slot_index)
		_clear_mature_glow(slot_index)
		if stage >= 0 and not bool(slot.get("sprout_did_pop", false)):
			slot["sprout_did_pop"] = true
			_slots[slot_index] = slot
			var squash := _resolve_squash_pivot(slot_index, slot_node)
			if squash != null:
				_play_sprout_pop(squash)
		return
	var mat_tex: Texture2D = _wheat_mature_tex if is_wheat else mature_tex
	_reset_squash_scale(slot_index, slot_node)
	slot_node.scale = Vector2.ONE if _uses_plant_anim_slot(slot_index) else mature_scale
	_set_plant_anim_scale_if_any(slot_index, mature_scale if _uses_plant_anim_slot(slot_index) else Vector2.ONE)
	_apply_crop_mature_visual(slot_index, vis, mat_tex, is_wheat)
	_apply_crop_visual_bottom_pivot(vis)
	for stem in _slot_stem_sprites[slot_index]:
		var stem_sprite := stem as Sprite2D
		stem_sprite.visible = false
	_play_mature_sfx_chain_if_needed(slot_index, 1)
	_ensure_mature_glow(slot_index, slot_node.global_position)
	_ensure_float_tween(slot_index)
	if not bool(_last_mature_state.get(slot_index, false)):
		crop_became_ready.emit(slot_index)
	_last_mature_state[slot_index] = true


func _uses_plant_anim_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _plot_slots_cache.size():
		return false
	return _plot_slots_cache[slot_index] is FarmPlantSlot


func _set_plant_anim_scale_if_any(slot_index: int, scale_vec: Vector2) -> void:
	if not _uses_plant_anim_slot(slot_index):
		return
	var plt: FarmPlantSlot = _plot_slots_cache[slot_index] as FarmPlantSlot
	var anim := plt.get_plant_anim()
	if anim != null:
		anim.scale = scale_vec


func _resolve_squash_pivot(slot_index: int, slot_node: Node2D) -> Node2D:
	if slot_index >= 0 and slot_index < _plot_slots_cache.size() and _plot_slots_cache[slot_index] is FarmPlantSlot:
		var plt: FarmPlantSlot = _plot_slots_cache[slot_index] as FarmPlantSlot
		var sq := plt.get_crop_squash_pivot()
		return sq
	if slot_node == null:
		return null
	var n: Node = slot_node.get_node_or_null("SquashPivot")
	return n as Node2D if n is Node2D else null


func _reset_squash_scale(slot_index: int, slot_node: Node2D) -> void:
	var sq := _resolve_squash_pivot(slot_index, slot_node)
	if sq != null:
		sq.scale = Vector2.ONE


func _play_sprout_pop(target: Node2D) -> void:
	if target == null:
		return
	target.scale = Vector2.ZERO
	var tw: Tween = target.create_tween()
	tw.tween_property(target, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _plant_anim_uses_editor_frames(anim: AnimatedSprite2D) -> bool:
	if anim == null or anim.sprite_frames == null:
		return false
	# 動態建立的 SpriteFrames 沒有 resource_path；
	# 只有編輯器裡內嵌或外掛 .tres 的才算 "editor frames"。
	if anim.sprite_frames.resource_path.is_empty():
		return false
	var sf: SpriteFrames = anim.sprite_frames
	if not sf.has_animation(CROP_ANIM_SPROUT) or not sf.has_animation(CROP_ANIM_MATURE):
		return false
	return sf.get_frame_count(CROP_ANIM_SPROUT) > 0 and sf.get_frame_count(CROP_ANIM_MATURE) > 0


func _clear_crop_visual(vis: Node2D, alpha_hint: float) -> void:
	if vis == null:
		return
	if vis is Sprite2D:
		var s := vis as Sprite2D
		s.texture = null
		s.modulate = Color(1, 1, 1, alpha_hint)
	elif vis is AnimatedSprite2D:
		var a := vis as AnimatedSprite2D
		a.stop()
		if not _plant_anim_uses_editor_frames(a):
			a.sprite_frames = null
		a.visible = alpha_hint >= 0.5
		a.modulate = Color(1, 1, 1, clampf(alpha_hint, 0.0, 1.0))


func _make_crop_anim_sig(spr: Texture2D, mat: Texture2D) -> String:
	var ra := str(spr.get_rid()) if spr != null else ""
	var rb := str(mat.get_rid()) if mat != null else ""
	var pa := spr.resource_path if spr != null else ""
	var pb := mat.resource_path if mat != null else ""
	var pc := sapling_sprite_frames.resource_path if sapling_sprite_frames != null else ""
	return "%s|%s|%s|%s|%s" % [ra, rb, pa, pb, pc]


func _sync_plant_anim_two_frames(anim: AnimatedSprite2D, spr: Texture2D, mat: Texture2D) -> void:
	if anim == null:
		return
	if spr == null and mat == null and sapling_sprite_frames == null:
		anim.sprite_frames = null
		return
	var sf := SpriteFrames.new()
	sf.add_animation(CROP_ANIM_SPROUT)
	sf.set_animation_loop(CROP_ANIM_SPROUT, true)
	if sapling_sprite_frames != null and sapling_sprite_frames.has_animation(CROP_ANIM_SPROUT):
		sf.set_animation_speed(CROP_ANIM_SPROUT, sapling_sprite_frames.get_animation_speed(CROP_ANIM_SPROUT))
		for i in sapling_sprite_frames.get_frame_count(CROP_ANIM_SPROUT):
			sf.add_frame(CROP_ANIM_SPROUT,
					sapling_sprite_frames.get_frame_texture(CROP_ANIM_SPROUT, i),
					sapling_sprite_frames.get_frame_duration(CROP_ANIM_SPROUT, i))
	elif spr != null:
		sf.add_frame(CROP_ANIM_SPROUT, spr, 4.0)
	sf.add_animation(CROP_ANIM_MATURE)
	sf.set_animation_loop(CROP_ANIM_MATURE, true)
	var mat_eff: Texture2D = mat if mat != null else spr
	if mat_eff != null:
		sf.add_frame(CROP_ANIM_MATURE, mat_eff, 4.0)
	anim.sprite_frames = sf


func _apply_crop_growing_visual(slot_index: int, vis: Node2D, spr_tex: Texture2D, mat_tex: Texture2D, _is_wheat: bool) -> void:
	if vis is Sprite2D:
		var s := vis as Sprite2D
		s.texture = spr_tex
		s.modulate = Color(1, 1, 1, 0.98)
	elif vis is AnimatedSprite2D:
		var a := vis as AnimatedSprite2D
		if _plant_anim_uses_editor_frames(a):
			a.visible = true
			a.modulate = Color(1, 1, 1, 0.98)
			a.animation = CROP_ANIM_SPROUT
			a.play()
			if slot_index < _slot_crop_anim_sigs.size():
				_slot_crop_anim_sigs[slot_index] = "editor"
			return
		if spr_tex == null and sapling_sprite_frames == null:
			_clear_crop_visual(a, 0.0)
			return
		var sig := _make_crop_anim_sig(spr_tex, mat_tex)
		if slot_index >= _slot_crop_anim_sigs.size() or _slot_crop_anim_sigs[slot_index] != sig or a.sprite_frames == null:
			_sync_plant_anim_two_frames(a, spr_tex, mat_tex)
			if slot_index < _slot_crop_anim_sigs.size():
				_slot_crop_anim_sigs[slot_index] = sig
		a.visible = true
		a.modulate = Color(1, 1, 1, 0.98)
		if a.sprite_frames != null and a.sprite_frames.has_animation(CROP_ANIM_SPROUT):
			a.animation = CROP_ANIM_SPROUT
			a.play()


func _apply_crop_mature_visual(slot_index: int, vis: Node2D, mat_tex: Texture2D, is_wheat: bool) -> void:
	if vis is Sprite2D:
		var s := vis as Sprite2D
		s.texture = mat_tex
		s.modulate = Color(1, 1, 1, 1.0)
	elif vis is AnimatedSprite2D:
		var a := vis as AnimatedSprite2D
		if _plant_anim_uses_editor_frames(a):
			a.visible = true
			a.modulate = Color(1, 1, 1, 1.0)
			a.animation = CROP_ANIM_MATURE
			a.play()
			if slot_index < _slot_crop_anim_sigs.size():
				_slot_crop_anim_sigs[slot_index] = "editor"
			return
		if mat_tex == null:
			_clear_crop_visual(a, 0.0)
			return
		var spr_for_sig: Texture2D = _wheat_growing_tex if is_wheat else sprout_texture
		var sig := _make_crop_anim_sig(spr_for_sig, mat_tex)
		if slot_index >= _slot_crop_anim_sigs.size() or _slot_crop_anim_sigs[slot_index] != sig or a.sprite_frames == null:
			_sync_plant_anim_two_frames(a, spr_for_sig, mat_tex)
			if slot_index < _slot_crop_anim_sigs.size():
				_slot_crop_anim_sigs[slot_index] = sig
		a.visible = true
		a.modulate = Color(1, 1, 1, 1.0)
		if a.sprite_frames != null and a.sprite_frames.has_animation(CROP_ANIM_MATURE):
			a.animation = CROP_ANIM_MATURE
			a.play()


func _apply_crop_visual_bottom_pivot(vis: Node2D) -> void:
	if vis is Sprite2D:
		_apply_sprite_bottom_pivot(vis as Sprite2D)
	elif vis is AnimatedSprite2D:
		var a := vis as AnimatedSprite2D
		a.centered = true
		var tex := _animated_sprite_frame_texture(a)
		if tex == null:
			a.offset = Vector2.ZERO
			return
		a.offset = Vector2(0.0, -0.5 * float(tex.get_height()))


func _animated_sprite_frame_texture(anim: AnimatedSprite2D) -> Texture2D:
	if anim.sprite_frames == null:
		return null
	if not anim.sprite_frames.has_animation(anim.animation):
		return null
	return anim.sprite_frames.get_frame_texture(anim.animation, anim.frame)


func _crop_visual_pixel_height(slot_index: int) -> float:
	if slot_index < 0 or slot_index >= _slot_crop_visuals.size():
		return 32.0
	var vis := _slot_crop_visuals[slot_index]
	if vis is Sprite2D:
		var t := (vis as Sprite2D).texture
		return float(t.get_height()) if t != null else 32.0
	if vis is AnimatedSprite2D:
		var tex := _animated_sprite_frame_texture(vis as AnimatedSprite2D)
		return float(tex.get_height()) if tex != null else 32.0
	return 32.0


func _resolve_crop_for_plant() -> FarmCropResource:
	if not _selected_crop_id.is_empty():
		var selected: FarmCropResource = _crop_by_id.get(_selected_crop_id, null)
		if selected != null:
			if _save_manager == null:
				return selected
			if int(_save_manager.get_inventory_item(selected.seed_item_id)) > 0:
				return selected
	if _save_manager == null:
		return null
	for crop in crop_definitions:
		if crop == null or crop.seed_item_id.is_empty():
			continue
		if int(_save_manager.get_inventory_item(crop.seed_item_id)) > 0:
			return crop
	return null


func _play_seed_scatter(origin_world: Vector2, _crop_id: String) -> void:
	if _seed_dot_tex == null:
		return
	var origin_local := to_local(origin_world)
	var count := randi_range(4, 5)
	for i in count:
		var spr := Sprite2D.new()
		spr.texture = _seed_dot_tex
		spr.centered = true
		var sc := randf_range(0.6, 1.5)
		spr.scale = Vector2.ONE * sc
		spr.position = origin_local + seed_scatter_offset
		spr.z_index = 10
		add_child(spr)
		var target := origin_local + seed_scatter_offset + Vector2(randf_range(-16, 16), randf_range(14, 30))
		var dur := randf_range(0.30, 0.52)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(spr, "position", target, dur)
		tw.tween_property(spr, "modulate:a", 0.0, dur * 0.85)
		tw.chain().tween_callback(spr.queue_free)


func _jelly_if_sprout(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _slots.size():
		return
	if _slots[slot_index].is_empty():
		return
	var st := _growth_stage(slot_index, _unix_seconds_int())
	if st >= 2:
		return
	_play_random_homestead_click_sfx()
	var slot_node: Node2D = _slot_nodes[slot_index]
	var squash := _resolve_squash_pivot(slot_index, slot_node)
	if squash == null:
		_show_sprout_hint(slot_index, slot_node.global_position)
		return
	squash.scale = Vector2.ONE
	var tw: Tween = squash.create_tween()
	tw.tween_property(squash, "scale", Vector2(1.4, 0.62), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(squash, "scale", Vector2(0.88, 1.22), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(squash, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_sprout_hint(slot_index, slot_node.global_position)


func _show_sprout_hint(slot_index: int, slot_world_pos: Vector2) -> void:
	if _active_sprout_hint != null and is_instance_valid(_active_sprout_hint):
		return
	var now_ms := Time.get_ticks_msec()
	var last_ms: int = int(_last_sprout_hint_ms.get(slot_index, 0))
	if now_ms - last_ms < 450:
		return
	_last_sprout_hint_ms[slot_index] = now_ms
	var tip := Label.new()
	tip.text = "正在吸收陽光~~~"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	tip.add_theme_constant_override("shadow_offset_x", 0)
	tip.add_theme_constant_override("shadow_offset_y", 1)
	tip.modulate = Color(1, 1, 1, 0)
	tip.z_index = 40
	add_child(tip)
	_active_sprout_hint = tip
	var slot_local_pos := to_local(slot_world_pos)
	var scale_y := _slot_nodes[slot_index].scale.y
	if _uses_plant_anim_slot(slot_index):
		var plt2: FarmPlantSlot = _plot_slots_cache[slot_index] as FarmPlantSlot
		var pa := plt2.get_plant_anim()
		if pa != null:
			scale_y = maxf(scale_y, pa.scale.y)
	var lift_y := maxf(70.0, _crop_visual_pixel_height(slot_index) * 0.88 * maxf(1.0, scale_y))
	lift_y += sprout_hint_extra_lift_px
	tip.position = slot_local_pos + Vector2(-74.0, -lift_y)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(tip, "modulate:a", 1.0, 0.14)
	tw.tween_property(tip, "position:y", tip.position.y - 8.0, 0.55)
	tw.chain().tween_property(tip, "modulate:a", 0.0, 0.26)
	tw.tween_callback(func() -> void:
		if _active_sprout_hint == tip:
			_active_sprout_hint = null
		tip.queue_free()
	)


func _play_random_homestead_click_sfx() -> void:
	if HOMESTEAD_CLICK_SFX_PATHS.is_empty():
		return
	var path := String(HOMESTEAD_CLICK_SFX_PATHS[randi() % HOMESTEAD_CLICK_SFX_PATHS.size()])
	_play_one_shot_sfx(path, HOMESTEAD_CLICK_SFX_VOLUME_DB)


func _play_crop_pull_sfx() -> void:
	_play_crop_pull_sfx_for_count(1)


func _play_crop_pull_sfx_for_count(count: int) -> void:
	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_crop_pull_sfx_msec < CROP_PULL_MIN_GAP_MSEC:
		return
	_last_crop_pull_sfx_msec = now_msec
	if not ResourceLoader.exists(CROP_PULL_SFX_PATH):
		return
	var stream: AudioStream = load(CROP_PULL_SFX_PATH) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	if count > 1:
		p.volume_db = clampf(-1.5 * float(count - 1), -8.0, 0.0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _ensure_harvest_sfx_compressor() -> void:
	var bus_idx := AudioServer.get_bus_index(HARVEST_SFX_BUS_NAME)
	if bus_idx < 0:
		bus_idx = AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	var effect_count := AudioServer.get_bus_effect_count(bus_idx)
	for i in range(effect_count):
		var eff := AudioServer.get_bus_effect(bus_idx, i)
		if eff is AudioEffectCompressor:
			return
	# Guardrail compressor: tame rapid harvest bursts without flattening normal SFX.
	var comp := AudioEffectCompressor.new()
	comp.threshold = -8.0
	comp.ratio = 3.0
	comp.gain = 0.0
	comp.attack_us = 2000.0
	comp.release_ms = 120.0
	AudioServer.add_bus_effect(bus_idx, comp)


func _spawn_mature_spark(slot_world_pos: Vector2) -> void:
	var particles := GPUParticles2D.new()
	var particle_mat := ParticleProcessMaterial.new()
	particle_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	particle_mat.emission_sphere_radius = 12.0
	particle_mat.direction = Vector3(0, -1, 0)
	particle_mat.spread = 45.0
	particle_mat.initial_velocity_min = 14.0
	particle_mat.initial_velocity_max = 28.0
	particle_mat.scale_min = 0.7
	particle_mat.scale_max = 1.2
	particle_mat.color = Color(1.0, 0.92, 0.45, 1.0)
	particles.process_material = particle_mat
	particles.amount = 14
	particles.lifetime = 0.7
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.position = to_local(slot_world_pos) + mature_effect_offset
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


func _apply_sprite_bottom_pivot(sprite: Sprite2D) -> void:
	if sprite == null:
		return
	sprite.centered = true
	if sprite.texture == null:
		sprite.offset = Vector2.ZERO
		return
	sprite.offset = Vector2(0.0, -0.5 * float(sprite.texture.get_height()))


func _ensure_mature_glow(slot_index: int, slot_world_pos: Vector2) -> void:
	if _mature_glow_nodes.has(slot_index):
		var existing := _mature_glow_nodes[slot_index] as GPUParticles2D
		if existing != null and is_instance_valid(existing):
			existing.position = to_local(slot_world_pos) + mature_effect_offset
			return
		_mature_glow_nodes.erase(slot_index)
	var fireflies := GPUParticles2D.new()
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_radius = 24.0
	mat.emission_ring_inner_radius = 12.0
	mat.gravity = Vector3(0.0, -6.0, 0.0)
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = 130.0
	mat.initial_velocity_min = 3.0
	mat.initial_velocity_max = 18.0
	mat.scale_min = 0.9
	mat.scale_max = 2.0
	mat.color = Color(0.98, 0.95, 0.56, 0.75)
	fireflies.process_material = mat
	fireflies.amount = 11
	fireflies.lifetime = 4.0
	fireflies.preprocess = 2.0
	fireflies.one_shot = false
	fireflies.emitting = true
	fireflies.position = to_local(slot_world_pos) + mature_effect_offset
	add_child(fireflies)
	_mature_glow_nodes[slot_index] = fireflies


func _clear_mature_glow(slot_index: int) -> void:
	if not _mature_glow_nodes.has(slot_index):
		return
	var node := _mature_glow_nodes[slot_index] as GPUParticles2D
	_mature_glow_nodes.erase(slot_index)
	if node != null and is_instance_valid(node):
		node.queue_free()


func _build_seed_dot_tex() -> void:
	var size := 12
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	var center := Vector2(size * 0.5, size * 0.5)
	var radius := size * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if d < radius:
				var t := 1.0 - (d / radius)
				var alpha := pow(t, 1.4)
				var col := Color(0.28 + t * 0.38, 0.88 + t * 0.12, 0.18 + t * 0.12, alpha)
				img.set_pixel(x, y, col)
	_seed_dot_tex = ImageTexture.create_from_image(img)


func _load_sapling_frames() -> void:
	if sapling_sprite_frames != null:
		return
	if not ResourceLoader.exists(SAPLING_FRAMES_PATH):
		return
	var res: Resource = load(SAPLING_FRAMES_PATH)
	if res is SpriteFrames:
		sapling_sprite_frames = res as SpriteFrames


func _ensure_float_tween(slot_index: int) -> void:
	if _float_tweens.has(slot_index):
		var existing := _float_tweens[slot_index] as Tween
		if existing != null and existing.is_valid():
			return
		_float_tweens.erase(slot_index)
	if slot_index >= _slot_crop_visuals.size():
		return
	var vis := _slot_crop_visuals[slot_index]
	if vis == null:
		return
	vis.position.y = 0.0
	var tw := vis.create_tween().set_loops()
	tw.tween_property(vis, "position:y", -5.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(vis, "position:y", 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_float_tweens[slot_index] = tw


func _clear_float_tween(slot_index: int) -> void:
	if not _float_tweens.has(slot_index):
		return
	var tw := _float_tweens[slot_index] as Tween
	if tw != null and tw.is_valid():
		tw.kill()
	_float_tweens.erase(slot_index)
	if slot_index < _slot_crop_visuals.size():
		var vis := _slot_crop_visuals[slot_index]
		if vis != null:
			vis.position.y = 0.0


func _is_wheat_crop(crop_id: String) -> bool:
	return crop_id == "crop_wheat"


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var xf := get_viewport().get_canvas_transform()
	return xf.affine_inverse() * screen_pos


func _build_stem_layout_for_slot(slot_index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int((_unix_seconds_int() * 1000) + (slot_index * 97) + randi())
	var stem_count := rng.randi_range(mature_stem_min, mature_stem_max)
	var layout: Array = []
	var base_offsets: Array[Vector2] = [
		Vector2(0.0, 1.2),
		Vector2(-0.45, -0.24),
		Vector2(0.42, -0.30),
		Vector2(0.18, 0.34)
	]
	for i in stem_count:
		var base: Vector2 = base_offsets[i % base_offsets.size()]
		var jitter_x := rng.randf_range(-stem_spread_x * 0.16, stem_spread_x * 0.16)
		var jitter_y := rng.randf_range(-stem_spread_y * 0.16, stem_spread_y * 0.16)
		layout.append({
			"offset": Vector2(base.x * stem_spread_x + jitter_x, base.y * stem_spread_y + jitter_y),
			"scale": rng.randf_range(mature_stem_scale_min, mature_stem_scale_max)
		})
	return layout


func _get_or_create_stem_layout(slot_index: int) -> Array:
	if slot_index < 0 or slot_index >= _slots.size():
		return []
	var slot: Dictionary = _slots[slot_index]
	var layout: Array = slot.get("stem_layout", [])
	var force_count := mature_stem_min == mature_stem_max
	var needs_rebuild := layout.is_empty() or (force_count and layout.size() != mature_stem_min)
	if needs_rebuild:
		layout = _build_stem_layout_for_slot(slot_index)
		slot["stem_layout"] = layout
		_slots[slot_index] = slot
	return layout


func _current_mature_reveal_count(slot_index: int, stem_count: int) -> int:
	if stem_count <= 0:
		return 0
	var now_msec := _unix_msec_int()
	var slot: Dictionary = _slots[slot_index]
	var crop: FarmCropResource = _crop_by_id.get(String(slot.get("crop_id", "")), null)
	if crop == null:
		return stem_count
	var planted_msec: int = int(slot.get("planted_msec", int(slot.get("planted_unix", _unix_seconds_int())) * 1000))
	var mature_at_msec := planted_msec + int((_total_growth_sec(crop) + _slot_mature_delay_sec(slot)) * 1000.0)
	var passed_msec: int = maxi(0, now_msec - mature_at_msec)
	var interval_msec: int = maxi(60, int(mature_reveal_interval_sec * 1000.0))
	return clampi(1 + int(floor(float(passed_msec) / float(interval_msec))), 1, stem_count)


func _apply_mature_stems(slot_index: int, stem_layout: Array, reveal_count: int, is_wheat: bool) -> void:
	if slot_index < 0 or slot_index >= _slot_stem_sprites.size():
		return
	var stems: Array = _slot_stem_sprites[slot_index]
	for i in stems.size():
		var stem_sprite := stems[i] as Sprite2D
		if i >= stem_layout.size() or i >= reveal_count:
			stem_sprite.visible = false
			continue
		var row := stem_layout[i] as Dictionary
		stem_sprite.texture = _wheat_mature_tex if is_wheat else mature_texture
		stem_sprite.visible = true
		stem_sprite.modulate = Color(1, 1, 1, 1)
		_apply_sprite_bottom_pivot(stem_sprite)
		stem_sprite.position = row.get("offset", Vector2.ZERO)
		var scale_jitter: float = float(row.get("scale", 1.0))
		stem_sprite.scale = mature_scale * scale_jitter


func _play_mature_sfx_chain_if_needed(slot_index: int, reveal_count: int) -> void:
	if _sprout_sfx_locked_until_exit:
		return
	if slot_index < 0 or slot_index >= _slots.size():
		return
	var slot: Dictionary = _slots[slot_index]
	var played: int = int(slot.get("mature_sfx_played", 0))
	if reveal_count <= played:
		return
	if played < 1 and reveal_count >= 1:
		_mature_sfx_sequence_count += 1
		if _mature_sfx_sequence_count == 1:
			_enqueue_sprout_sfx(SPROUT_SFX_1_PATH)
		elif _mature_sfx_sequence_count == 2:
			_enqueue_sprout_sfx(SPROUT_SFX_2_PATH)
		elif _mature_sfx_sequence_count == 3:
			_enqueue_sprout_sfx(SPROUT_SFX_3_PATH)
			_sprout_sfx_locked_until_exit = true
	slot["mature_sfx_played"] = reveal_count
	_slots[slot_index] = slot


func _play_one_shot_sfx(path: String, volume_db: float = 0.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _enqueue_sprout_sfx(path: String) -> void:
	if _sprout_sfx_locked_until_exit:
		return
	if path.is_empty():
		return
	_sprout_sfx_queue.append(path)
	_play_next_sprout_sfx()


func _play_next_sprout_sfx() -> void:
	if _sprout_sfx_queue.is_empty():
		return
	if _sprout_sfx_player != null and _sprout_sfx_player.playing:
		return
	var path: String = String(_sprout_sfx_queue.pop_front())
	if not ResourceLoader.exists(path):
		_play_next_sprout_sfx()
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		_play_next_sprout_sfx()
		return
	if _sprout_sfx_player == null:
		_sprout_sfx_player = AudioStreamPlayer.new()
		add_child(_sprout_sfx_player)
		_sprout_sfx_player.finished.connect(_play_next_sprout_sfx)
	_sprout_sfx_player.stream = stream
	_sprout_sfx_player.play()


func _slot_mature_delay_sec(slot: Dictionary) -> float:
	return float(int(slot.get("mature_delay_msec", 0))) / 1000.0


func _next_mature_delay_msec() -> int:
	var cycle: int = maxi(1, mature_slot_stagger_cycle)
	var step_idx := _plant_sequence_counter % cycle
	_plant_sequence_counter += 1
	return int(round(float(step_idx) * mature_slot_stagger_step_sec * 1000.0))


func _load_wheat_textures() -> void:
	if ResourceLoader.exists(WHEAT_SEED_TEX_PATH):
		var seed_tex: Texture2D = load(WHEAT_SEED_TEX_PATH) as Texture2D
		if seed_tex != null:
			_wheat_seed_tex = seed_tex
	if ResourceLoader.exists(WHEAT_GROWING_TEX_PATH):
		var growing_tex: Texture2D = load(WHEAT_GROWING_TEX_PATH) as Texture2D
		if growing_tex != null:
			_wheat_growing_tex = growing_tex
	if ResourceLoader.exists(WHEAT_MATURE_TEX_PATH):
		var mature_tex: Texture2D = load(WHEAT_MATURE_TEX_PATH) as Texture2D
		if mature_tex != null:
			_wheat_mature_tex = mature_tex


func _grant_item(item_id: String, amount: int, source: String) -> void:
	if _save_manager != null:
		var current := int(_save_manager.get_inventory_item(item_id))
		_save_manager.set_inventory_item(item_id, current + amount)
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_granted", item_id, amount, source)


func _emit_item_consumed(item_id: String, amount: int, source: String) -> void:
	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_consumed", item_id, amount, source)


func _debug_print_slot_alignment(slot_index: int, reason: String, stage: int = -999) -> void:
	if slot_index < 0 or slot_index >= _slot_nodes.size():
		return
	var slot_node := _slot_nodes[slot_index]
	var vis: Node2D = _slot_crop_visuals[slot_index]
	var plot_slot: Node2D = null
	if slot_index < _plot_slots_cache.size():
		plot_slot = _plot_slots_cache[slot_index]
	var anchor_local := Vector2.ZERO
	var anchor_global := Vector2.ZERO
	var plot_global := Vector2.ZERO
	if plot_slot != null and plot_slot is FarmPlotSlot:
		var typed_slot := plot_slot as FarmPlotSlot
		anchor_local = typed_slot.get_anchor_local_position()
		anchor_global = typed_slot.to_global(anchor_local)
		plot_global = typed_slot.global_position
	elif plot_slot != null and plot_slot is FarmPlantSlot:
		var plant_slot := plot_slot as FarmPlantSlot
		anchor_local = plant_slot.get_anchor_local_position()
		anchor_global = plant_slot.to_global(anchor_local)
		plot_global = plant_slot.global_position
	var slot_visual_global := slot_node.global_position
	var sprite_global := vis.global_position if vis != null else Vector2.ZERO
	var stage_text := "" if stage == -999 else (" stage=%d" % stage)
	print(
		"[FarmGridDebug] reason=%s slot=%d%s grid_global=%s plot_global=%s anchor_local=%s anchor_global=%s slot_visual_global=%s sprite_global=%s slot_parent=%s" %
		[
			reason,
			slot_index,
			stage_text,
			str(_grid.global_position),
			str(plot_global),
			str(anchor_local),
			str(anchor_global),
			str(slot_visual_global),
			str(sprite_global),
			str(slot_node.get_parent().name)
		]
	)
