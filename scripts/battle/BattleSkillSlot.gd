extends Control
class_name BattleSkillSlot

const PATH_FRAME_NORMAL := "res://assets/fightscenes/fightscene_skill_button_frame_normal.png"
const PATH_FRAME_GOLD := "res://assets/fightscenes/fightscene_skill_button_frame_ready_gold.png"
const PATH_ATB_TRACK := "res://assets/fightscenes/fightscene_atb_bar_track.png"
const PATH_ATB_FILL_BLUE := "res://assets/fightscenes/fightscene_atb_bar_fill_normal.png"
const PATH_ATB_FILL_GOLD := "res://assets/fightscenes/fightscene_atb_bar_fill_ready_gold.png"

## 0=左、1=中、2=右；與 BattleManager.get_ally_index_for_skill_ui 對應
@export var ui_slot_index: int = 0
## 若留空或路徑失效，會沿父節點向上尋找同場景下的 BattleManager（避免深度算錯導致按鈕無法施放）
@export var battle_manager_path: NodePath = NodePath("")
## 一般框與滿能金框的按鈕最小尺寸（金框可較大）
@export var min_size_normal: Vector2 = Vector2(88, 40)
@export var min_size_ready: Vector2 = Vector2(102, 46)

@onready var _skill_button: TextureButton = $SkillButton
@onready var _cooldown_mask: ColorRect = $SkillButton/CooldownMask
@onready var _skill_label: Label = $SkillButton/SkillNameLabel
@onready var _skill_meter_bar: TextureProgressBar = $SkillMeterProgress

var _tex_frame_normal: Texture2D
var _tex_frame_gold: Texture2D
var _tex_atb_track: Texture2D
var _tex_atb_blue: Texture2D
var _tex_atb_gold: Texture2D


func _ready() -> void:
	_tex_frame_normal = _try_load_tex(PATH_FRAME_NORMAL)
	_tex_frame_gold = _try_load_tex(PATH_FRAME_GOLD)
	_tex_atb_track = _try_load_tex(PATH_ATB_TRACK)
	_tex_atb_blue = _try_load_tex(PATH_ATB_FILL_BLUE)
	_tex_atb_gold = _try_load_tex(PATH_ATB_FILL_GOLD)
	if _tex_atb_track != null and _skill_meter_bar != null:
		_skill_meter_bar.texture_under = _tex_atb_track
		_skill_meter_bar.nine_patch_stretch = false
		_skill_meter_bar.custom_minimum_size = Vector2(_tex_atb_track.get_width(), _tex_atb_track.get_height())
	if _tex_atb_blue != null and _skill_meter_bar != null:
		_skill_meter_bar.texture_progress = _tex_atb_blue
	if _tex_frame_normal != null:
		min_size_normal = Vector2(_tex_frame_normal.get_width(), _tex_frame_normal.get_height())
	if _tex_frame_gold != null:
		min_size_ready = Vector2(_tex_frame_gold.get_width(), _tex_frame_gold.get_height())
	if _skill_label != null:
		_skill_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _skill_button != null:
		_skill_button.focus_mode = Control.FOCUS_NONE
		_skill_button.mouse_filter = Control.MOUSE_FILTER_STOP
		if not _skill_button.pressed.is_connected(_on_skill_pressed):
			_skill_button.pressed.connect(_on_skill_pressed)


func _on_skill_pressed() -> void:
	var bm: BattleManager = _resolve_battle_manager()
	if bm == null:
		return
	var ally_i: int = bm.get_ally_index_for_skill_ui(ui_slot_index)
	if ally_i < 0:
		return
	if not _skill_button.disabled:
		_play_ready_button_bounce()
	bm.trigger_player_ultimate(ally_i)


func _resolve_battle_manager() -> BattleManager:
	if not battle_manager_path.is_empty():
		var by_path := get_node_or_null(battle_manager_path) as BattleManager
		if by_path != null:
			return by_path
	var n: Node = self
	while n != null:
		var ch: Node = n.get_node_or_null("BattleManager")
		if ch is BattleManager:
			return ch as BattleManager
		n = n.get_parent()
	return null


func _try_load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	if res is Texture2D:
		return res as Texture2D
	return null


## 由 BattleManager 每幀或狀態變更時呼叫
func refresh_from_manager(bm: BattleManager) -> void:
	if bm == null or _skill_button == null or _skill_label == null or _skill_meter_bar == null:
		return
	var ally_i: int = bm.get_ally_index_for_skill_ui(ui_slot_index)
	if ally_i < 0:
		visible = false
		return
	visible = true
	var actor: PetAnimController = bm.get_ally_actor(ally_i)
	if actor == null:
		visible = false
		return

	var skill: Dictionary = actor.get_active_skill()
	var skill_name: String = String(skill.get("name", "ULT"))
	var cd_rem: float = bm.get_ultimate_cooldown_for_ally(ally_i)
	var cd_max: float = bm.get_ultimate_cooldown_max_for_ally(ally_i)

	if cd_max <= 0.001:
		_skill_meter_bar.max_value = 1.0
		_skill_meter_bar.value = 1.0
	else:
		_skill_meter_bar.max_value = cd_max
		_skill_meter_bar.value = clampf(cd_max - cd_rem, 0.0, cd_max)

	if actor.is_dead:
		_skill_button.disabled = true
		_skill_label.text = "%s KO" % skill_name
		_apply_frame_visual(false)
		_update_cooldown_mask(1.0)
		if _tex_atb_blue != null:
			_skill_meter_bar.texture_progress = _tex_atb_blue
		return

	var active_ready: bool = cd_rem <= 0.001
	_skill_button.disabled = not active_ready
	_apply_frame_visual(active_ready)

	_skill_label.text = skill_name
	var rem_ratio: float = 0.0
	if cd_max > 0.001:
		rem_ratio = clampf(cd_rem / cd_max, 0.0, 1.0)
	_update_cooldown_mask(rem_ratio)

	if active_ready and _tex_atb_gold != null:
		_skill_meter_bar.texture_progress = _tex_atb_gold
	elif _tex_atb_blue != null:
		_skill_meter_bar.texture_progress = _tex_atb_blue


func _apply_frame_visual(ready_gold: bool) -> void:
	if ready_gold and _tex_frame_gold != null:
		_skill_button.texture_normal = _tex_frame_gold
		_skill_button.custom_minimum_size = min_size_ready
	elif _tex_frame_normal != null:
		_skill_button.texture_normal = _tex_frame_normal
		_skill_button.custom_minimum_size = min_size_normal
	else:
		_skill_button.custom_minimum_size = min_size_normal if not ready_gold else min_size_ready


func _update_cooldown_mask(rem_ratio: float) -> void:
	if _cooldown_mask == null or _skill_button == null:
		return
	var ratio: float = clampf(rem_ratio, 0.0, 1.0)
	if ratio <= 0.001:
		_cooldown_mask.visible = false
		return
	_cooldown_mask.visible = true
	var total_w: float = maxf(_skill_button.size.x, 1.0)
	var total_h: float = maxf(_skill_button.size.y, 1.0)
	var dark_w: float = total_w * ratio
	_cooldown_mask.position = Vector2(total_w - dark_w, 0.0)
	_cooldown_mask.size = Vector2(dark_w, total_h)


func _play_ready_button_bounce() -> void:
	if _skill_button == null:
		return
	_skill_button.pivot_offset = _skill_button.size * 0.5
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_skill_button, "scale", Vector2(0.9, 1.08), 0.05)
	tw.tween_property(_skill_button, "scale", Vector2(1.08, 0.94), 0.08)
	tw.tween_property(_skill_button, "scale", Vector2.ONE, 0.1)
