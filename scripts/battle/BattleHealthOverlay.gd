@tool
extends CanvasLayer
class_name BattleHealthOverlay

const PATH_PET_TRACK := "res://assets/fightscenes/fightscene_pet_hp_bar_track.png"
const PATH_PET_FILL := "res://assets/fightscenes/fightscene_pet_hp_bar_fill_red.png"
const PATH_ENEMY_TRACK := "res://assets/fightscenes/fightscene_enemy_hp_bar_track.png"
const PATH_ENEMY_FILL := "res://assets/fightscenes/fightscene_enemy_hp_bar_fill_red.png"
const PATH_ATB_TRACK := "res://assets/fightscenes/fightscene_atb_bar_track.png"
const PATH_ATB_FILL_BLUE := "res://assets/fightscenes/fightscene_atb_bar_fill_normal.png"
const PATH_ATB_FILL_GOLD := "res://assets/fightscenes/fightscene_atb_bar_fill_ready_gold.png"

enum HpLayoutMode {
	## 跟著角色世界座標換算到螢幕（適合沒有固定 HUD 框時）
	FOLLOW_ACTOR,
	## 對齊底圖：敵方用固定中心；我方用角色欄位的螢幕 X + 固定螢幕 Y（單寵也會對到正確欄）
	FIXED_BOARD,
}

@export var battle_manager_path: NodePath
@export var overlay_layer: int = 30
@export var hp_layout_mode: HpLayoutMode = HpLayoutMode.FOLLOW_ACTOR
## FOLLOW：血條中心相對角色根；預設放在腳下附近（正值為往下）。
@export var ally_hp_offset_y: float = 18.0
## FOLLOW 模式：敵人血條相對根的 Y（預設也貼腳下，便於統一視線）。
@export var enemy_hp_offset_y: float = 18.0
## 我方腳下技能充能條（ATB）相對角色根 Y。
@export var ally_skill_offset_y: float = 30.0
## FIXED_BOARD：我方血條所在的螢幕 Y（血條垂直中心）
@export var ally_hp_screen_y: float = 452.0
## FIXED_BOARD：敵方長條血條中心（底圖框中心）
@export var enemy_hp_screen_center: Vector2 = Vector2(180, 128)
## 敵方血條相對 enemy_hp_screen_center 的位移（索引 = 第幾隻敵）；空則使用內建三格排版
@export var enemy_hp_slot_screen_offsets: PackedVector2Array = PackedVector2Array()
## 在 FIXED_BOARD 下微調我方血條螢幕 X（像素）
@export var ally_hp_screen_x_shift: float = 0.0
## 紋理載入失敗時的後援最小尺寸
@export var pet_bar_min_width: float = 52.0
@export var pet_bar_min_height: float = 12.0
@export var enemy_bar_min_width: float = 52.0
@export var enemy_bar_min_height: float = 12.0
## 敵方血條集中於此 Control（全螢幕）；須在 CanvasItem z_index 允許範圍內（約 ±4096）
@export var enemy_hp_dock_z_index: int = 400
## true：敵方血條只用固定螢幕座標，不跟敵人 root 移動／受擊位移
@export var enemy_hp_use_fixed_screen_positions: bool = true
## true：使用場景內血條節點的位置（可在 2D 編輯器直接拖拉）；false：沿用程式每幀計算位置
@export var use_scene_authored_positions: bool = true

var _battle_manager: BattleManager
var _tex_pet_track: Texture2D
var _tex_pet_fill: Texture2D
var _tex_enemy_track: Texture2D
var _tex_enemy_fill: Texture2D
var _tex_atb_track: Texture2D
var _tex_atb_blue: Texture2D
var _tex_atb_gold: Texture2D
var _ally_bars: Array[TextureProgressBar] = []
var _enemy_bars: Array[TextureProgressBar] = []
var _ally_skill_bars: Array[TextureProgressBar] = []
var _bars_root: Control
var _enemy_hp_dock: Control


func _ready() -> void:
	layer = overlay_layer
	_battle_manager = get_node_or_null(battle_manager_path) as BattleManager
	_tex_pet_track = _load_tex(PATH_PET_TRACK)
	_tex_pet_fill = _load_tex(PATH_PET_FILL)
	_tex_enemy_track = _load_tex(PATH_ENEMY_TRACK)
	_tex_enemy_fill = _load_tex(PATH_ENEMY_FILL)
	_tex_atb_track = _load_tex(PATH_ATB_TRACK)
	_tex_atb_blue = _load_tex(PATH_ATB_FILL_BLUE)
	_tex_atb_gold = _load_tex(PATH_ATB_FILL_GOLD)
	_bars_root = get_node_or_null("BarsRoot") as Control
	_enemy_hp_dock = get_node_or_null("EnemyHpBarsDock") as Control
	if _bars_root == null:
		_bars_root = Control.new()
		_bars_root.name = "BarsRoot"
		add_child(_bars_root)
		_bars_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_bars_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _enemy_hp_dock == null:
		_enemy_hp_dock = Control.new()
		_enemy_hp_dock.name = "EnemyHpBarsDock"
		add_child(_enemy_hp_dock)
		_enemy_hp_dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_enemy_hp_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_hp_dock.z_index = clampi(enemy_hp_dock_z_index, -4096, 4095)

	if enemy_hp_slot_screen_offsets.is_empty():
		enemy_hp_slot_screen_offsets = PackedVector2Array([
			Vector2(0, 0),
			Vector2(108, 18),
			Vector2(-108, 18),
		])

	_collect_or_create_bars()
	_apply_bar_styles()
	if Engine.is_editor_hint():
		_apply_editor_preview()


func _load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		return res as Texture2D
	return null


func _texture_bar_size(under: Texture2D, over: Texture2D, fallback: Vector2) -> Vector2:
	var w: float = 0.0
	var h: float = 0.0
	if under != null:
		w = maxf(w, float(under.get_width()))
		h = maxf(h, float(under.get_height()))
	if over != null:
		w = maxf(w, float(over.get_width()))
		h = maxf(h, float(over.get_height()))
	if w <= 0.0 or h <= 0.0:
		return fallback
	return Vector2(w, h)


func _collect_or_create_bars() -> void:
	_ally_bars.clear()
	_enemy_bars.clear()
	_ally_skill_bars.clear()
	for i in range(3):
		_ally_bars.append(_ensure_bar(true, i))
		_enemy_bars.append(_ensure_bar(false, i))
		_ally_skill_bars.append(_ensure_ally_skill_bar(i))


func _ensure_bar(is_pet: bool, index: int) -> TextureProgressBar:
	var parent: Control = _bars_root if is_pet else _enemy_hp_dock
	var base_name: String = "AllyBar" if is_pet else "EnemyBar"
	var node_name: String = "%s%d" % [base_name, index + 1]
	var bar: TextureProgressBar = parent.get_node_or_null(node_name) as TextureProgressBar
	if bar == null:
		bar = TextureProgressBar.new()
		bar.name = node_name
		parent.add_child(bar)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.min_value = 0.0
		bar.step = 0.01
		bar.nine_patch_stretch = false
		if is_pet:
			var x := 52.0 + 120.0 * index
			bar.position = Vector2(x, ally_hp_screen_y)
		else:
			bar.position = _enemy_fixed_center(index)
	return bar


func _apply_bar_styles() -> void:
	for bar in _ally_bars:
		_apply_bar_style(bar, true)
	for bar in _enemy_bars:
		_apply_bar_style(bar, false)
	for bar in _ally_skill_bars:
		_apply_ally_skill_bar_style(bar)


func _apply_bar_style(bar: TextureProgressBar, is_pet: bool) -> void:
	if bar == null:
		return
	bar.min_value = 0.0
	bar.step = 0.01
	bar.nine_patch_stretch = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_pet:
		if _tex_pet_track != null:
			bar.texture_under = _tex_pet_track
		if _tex_pet_fill != null:
			bar.texture_progress = _tex_pet_fill
		bar.custom_minimum_size = _texture_bar_size(_tex_pet_track, _tex_pet_fill, Vector2(pet_bar_min_width, pet_bar_min_height))
	else:
		if _tex_enemy_track != null:
			bar.texture_under = _tex_enemy_track
		if _tex_enemy_fill != null:
			bar.texture_progress = _tex_enemy_fill
		bar.custom_minimum_size = _texture_bar_size(_tex_enemy_track, _tex_enemy_fill, Vector2(enemy_bar_min_width, enemy_bar_min_height))


func _ensure_ally_skill_bar(index: int) -> TextureProgressBar:
	var node_name: String = "AllySkillBar%d" % (index + 1)
	var bar: TextureProgressBar = _bars_root.get_node_or_null(node_name) as TextureProgressBar
	if bar == null:
		bar = TextureProgressBar.new()
		bar.name = node_name
		_bars_root.add_child(bar)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.min_value = 0.0
		bar.step = 0.01
		bar.nine_patch_stretch = false
	return bar


func _apply_ally_skill_bar_style(bar: TextureProgressBar) -> void:
	if bar == null:
		return
	bar.min_value = 0.0
	bar.step = 0.01
	bar.nine_patch_stretch = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _tex_atb_track != null:
		bar.texture_under = _tex_atb_track
	if _tex_atb_blue != null:
		bar.texture_progress = _tex_atb_blue
	var fallback := Vector2(52.0, 10.0)
	bar.custom_minimum_size = _texture_bar_size(_tex_atb_track, _tex_atb_blue, fallback)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_apply_editor_preview()
		return
	if _battle_manager == null:
		return
	if not _battle_manager.has_method("get_ally_actors") or not _battle_manager.has_method("get_enemy_actors"):
		return
	_sync_team(_battle_manager.get_ally_actors(), _ally_bars, true)
	_sync_team(_battle_manager.get_enemy_actors(), _enemy_bars, false)
	_sync_ally_skill_bars(_battle_manager.get_ally_actors())


func _enemy_fixed_center(slot_index: int) -> Vector2:
	if slot_index >= 0 and slot_index < enemy_hp_slot_screen_offsets.size():
		return enemy_hp_screen_center + enemy_hp_slot_screen_offsets[slot_index]
	return enemy_hp_screen_center + Vector2((float(slot_index) - 1.0) * 100.0, float(slot_index) * 14.0)


func _sync_team(actors: Array, bars: Array[TextureProgressBar], is_pet: bool) -> void:
	var offset_y: float = ally_hp_offset_y if is_pet else enemy_hp_offset_y
	var vp: Viewport = get_viewport()
	var xf: Transform2D = vp.get_canvas_transform().affine_inverse()
	for i in range(bars.size()):
		var bar: TextureProgressBar = bars[i]
		if i >= actors.size():
			bar.visible = false
			continue
		var actor: PetAnimController = actors[i] as PetAnimController
		if actor == null or actor.is_dead:
			bar.visible = false
			continue
		if is_pet and actor.pet_data == null:
			bar.visible = false
			continue
		bar.visible = true
		var max_hp: float = max(actor.max_hp, 1.0)
		bar.max_value = max_hp
		bar.value = actor.current_hp
		var ratio: float = actor.current_hp / max_hp
		if ratio < 0.35:
			bar.modulate = Color(1.0, 0.82, 0.82, 1.0)
		else:
			bar.modulate = Color(1.0, 1.0, 1.0, 1.0)
		# FOLLOW：每幀跟隨角色；FIXED_BOARD + 場景手摆：維持編輯器座標不覆寫。
		var skip_auto_position: bool = use_scene_authored_positions and (
			(is_pet and hp_layout_mode == HpLayoutMode.FIXED_BOARD)
			or (not is_pet and enemy_hp_use_fixed_screen_positions)
		)
		if skip_auto_position:
			continue
		var w: float = bar.custom_minimum_size.x
		var h: float = bar.custom_minimum_size.y
		if w <= 0.0:
			w = maxf(bar.size.x, 1.0)
		if h <= 0.0:
			h = maxf(bar.size.y, 1.0)
		var bar_half: Vector2 = Vector2(w * 0.5, h * 0.5)
		var center: Vector2
		if not is_pet and enemy_hp_use_fixed_screen_positions:
			center = _enemy_fixed_center(i)
		elif hp_layout_mode == HpLayoutMode.FIXED_BOARD:
			if is_pet:
				var sample: Vector2 = actor.global_position + Vector2(0.0, offset_y)
				var screen_x: float = (xf * sample).x + ally_hp_screen_x_shift
				center = Vector2(screen_x, ally_hp_screen_y)
			else:
				if i == 0:
					center = enemy_hp_screen_center
				else:
					var sample_e: Vector2 = actor.global_position + Vector2(0.0, enemy_hp_offset_y)
					center = xf * sample_e
		else:
			var world_pos: Vector2 = actor.global_position + Vector2(0.0, offset_y)
			center = xf * world_pos
		bar.position = center - bar_half


func _sync_ally_skill_bars(allies: Array) -> void:
	var vp: Viewport = get_viewport()
	var xf: Transform2D = vp.get_canvas_transform().affine_inverse()
	for i in range(_ally_skill_bars.size()):
		var bar: TextureProgressBar = _ally_skill_bars[i]
		if i >= allies.size():
			bar.visible = false
			continue
		var actor: PetAnimController = allies[i] as PetAnimController
		if actor == null or actor.is_dead or actor.pet_data == null:
			bar.visible = false
			continue
		bar.visible = true
		var cd_max: float = _battle_manager.get_ultimate_cooldown_max_for_ally(i)
		var cd_rem: float = _battle_manager.get_ultimate_cooldown_for_ally(i)
		if cd_max <= 0.001:
			bar.max_value = 1.0
			bar.value = 1.0
		else:
			bar.max_value = cd_max
			bar.value = clampf(cd_max - cd_rem, 0.0, cd_max)
		var skill_ready: bool = cd_rem <= 0.001
		if skill_ready and _tex_atb_gold != null:
			bar.texture_progress = _tex_atb_gold
		elif _tex_atb_blue != null:
			bar.texture_progress = _tex_atb_blue
		var skip_auto_position: bool = use_scene_authored_positions and hp_layout_mode == HpLayoutMode.FIXED_BOARD
		if skip_auto_position:
			continue
		var w: float = bar.custom_minimum_size.x
		var h: float = bar.custom_minimum_size.y
		if w <= 0.0:
			w = maxf(bar.size.x, 1.0)
		if h <= 0.0:
			h = maxf(bar.size.y, 1.0)
		var center: Vector2
		if hp_layout_mode == HpLayoutMode.FIXED_BOARD:
			var sample: Vector2 = actor.global_position + Vector2(0.0, ally_skill_offset_y)
			var screen_x: float = (xf * sample).x + ally_hp_screen_x_shift
			center = Vector2(screen_x, ally_hp_screen_y + h + 3.0)
		else:
			var world_pos: Vector2 = actor.global_position + Vector2(0.0, ally_skill_offset_y)
			center = xf * world_pos
		bar.position = center - Vector2(w * 0.5, h * 0.5)


func _apply_editor_preview() -> void:
	if _ally_bars.is_empty() or _enemy_bars.is_empty():
		return
	for i in range(_ally_bars.size()):
		var hp_bar: TextureProgressBar = _ally_bars[i]
		if hp_bar == null:
			continue
		hp_bar.visible = true
		hp_bar.max_value = 100.0
		hp_bar.value = 72.0 - float(i) * 16.0
	for i in range(_ally_skill_bars.size()):
		var sk_bar: TextureProgressBar = _ally_skill_bars[i]
		if sk_bar == null:
			continue
		sk_bar.visible = true
		sk_bar.max_value = 1.0
		sk_bar.value = 0.22 + float(i) * 0.28
		if i == 2 and _tex_atb_gold != null:
			sk_bar.texture_progress = _tex_atb_gold
		elif _tex_atb_blue != null:
			sk_bar.texture_progress = _tex_atb_blue
	var enemy_bar: TextureProgressBar = _enemy_bars[0]
	if enemy_bar != null:
		enemy_bar.visible = true
		enemy_bar.max_value = 100.0
		enemy_bar.value = 76.0
	for i in range(1, _enemy_bars.size()):
		if _enemy_bars[i] != null:
			_enemy_bars[i].visible = false
