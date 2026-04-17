extends Node
class_name HitFeedbackManager

@export var shake_target_path: NodePath
@export var damage_float_layer_path: NodePath
## 為 true 時不修改 Engine.time_scale（省電／弱機種）。
@export var is_performance_mode: bool = false

const STRONG_HITSTOP_GAME_SEC := 0.14
## 頓幀期間的 time_scale；配合 ignore_time_scale 計時，約等於 STRONG_HITSTOP_GAME_SEC 的戰鬥內體感長度。
const HITSTOP_TIME_SCALE := 0.1

var _shake_target: Node2D
var _float_layer: CanvasLayer
var _damage_preview_style: Label
var _hitstop_tween: Tween


func _exit_tree() -> void:
	if not is_performance_mode:
		Engine.time_scale = 1.0
	if _hitstop_tween != null and _hitstop_tween.is_valid():
		_hitstop_tween.kill()
	_hitstop_tween = null


func _ready() -> void:
	_shake_target = get_node_or_null(shake_target_path) as Node2D
	_float_layer = get_node_or_null(damage_float_layer_path) as CanvasLayer
	if _float_layer != null:
		_damage_preview_style = _float_layer.get_node_or_null("DamagePreview200") as Label
		if _damage_preview_style != null:
			_damage_preview_style.visible = false


func play_on_hit(
	defender: PetAnimController,
	damage: float,
	is_crit: bool,
	debuff_type: String,
	attacker_attribute: String,
	use_strong_hitstop: bool = false
) -> void:
	if use_strong_hitstop:
		_start_strong_hitstop()
	_screen_shake()
	if defender != null:
		_squash_stretch(defender)
	_spawn_damage_float(defender, damage, is_crit, debuff_type, attacker_attribute)


func _start_strong_hitstop() -> void:
	if is_performance_mode:
		return
	if _hitstop_tween != null and _hitstop_tween.is_valid():
		_hitstop_tween.kill()
	Engine.time_scale = 1.0
	_hitstop_tween = create_tween()
	_hitstop_tween.set_ignore_time_scale(true)
	_hitstop_tween.tween_callback(func() -> void:
		Engine.time_scale = HITSTOP_TIME_SCALE
	)
	var real_wait_sec: float = maxf(STRONG_HITSTOP_GAME_SEC * HITSTOP_TIME_SCALE, 0.001)
	_hitstop_tween.tween_interval(real_wait_sec)
	_hitstop_tween.tween_callback(func() -> void:
		Engine.time_scale = 1.0
		_hitstop_tween = null
	)


func _screen_shake() -> void:
	if _shake_target == null:
		return
	var base: Vector2 = _shake_target.position
	var tw: Tween = create_tween()
	_shake_target.position = base + Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
	tw.tween_property(_shake_target, "position", base, 0.1)


func _squash_stretch(target: PetAnimController) -> void:
	var tw: Tween = create_tween()
	target.scale = Vector2(1.3, 0.7)
	tw.tween_property(target, "scale", Vector2.ONE, 0.12)


func _spawn_damage_float(
	defender: PetAnimController,
	damage: float,
	is_crit: bool,
	debuff_type: String,
	attacker_attribute: String
) -> void:
	if _float_layer == null or defender == null:
		return
	var label: Label = Label.new()
	var dmg_int: int = int(floor(damage))
	label.text = str(dmg_int)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_damage_label_style(label, is_crit)
	if _damage_preview_style != null:
		var f2: Font = _damage_preview_style.get_theme_font("font")
		if f2 != null:
			label.add_theme_font_override("font", f2)
	if is_crit:
		label.modulate = Color(1.0, 0.92, 0.2, 1.0)
	else:
		label.modulate = _debuff_or_attribute_color(debuff_type, attacker_attribute)
	label.z_index = 2000
	label.z_as_relative = false
	_float_layer.add_child(label)
	var world_pos: Vector2 = defender.global_position + Vector2(0.0, -52.0)
	var vp: Viewport = get_viewport()
	var xf: Transform2D = vp.get_canvas_transform().affine_inverse()
	var local_pos: Vector2 = xf * world_pos
	label.position = local_pos
	var tw: Tween = label.create_tween()
	label.scale = Vector2(0.58, 0.58)
	tw.set_parallel(true)
	tw.tween_property(label, "scale", Vector2(1.42, 1.42), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2.ONE, 0.12).set_delay(0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(label, "position", local_pos + Vector2(0.0, -30.0), 0.6)
	tw.tween_property(label, "modulate:a", 0.0, 0.6)
	if is_crit:
		_spawn_critical_text(local_pos)
	tw.finished.connect(label.queue_free)


func _spawn_critical_text(anchor_pos: Vector2) -> void:
	if _float_layer == null:
		return
	var crit_label := Label.new()
	crit_label.text = "CRIT!"
	crit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crit_label.add_theme_font_size_override("font_size", 24)
	crit_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.35, 1.0))
	crit_label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	crit_label.add_theme_constant_override("outline_size", 7)
	if _damage_preview_style != null:
		var f: Font = _damage_preview_style.get_theme_font("font")
		if f != null:
			crit_label.add_theme_font_override("font", f)
	_float_layer.add_child(crit_label)
	crit_label.z_index = 2100
	crit_label.z_as_relative = false
	crit_label.position = anchor_pos + Vector2(-52.0, -40.0)
	crit_label.scale = Vector2(0.85, 0.85)
	var tw := crit_label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(crit_label, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(crit_label, "scale", Vector2.ONE, 0.12).set_delay(0.12)
	tw.tween_property(crit_label, "position", crit_label.position + Vector2(0.0, -22.0), 0.55)
	tw.tween_property(crit_label, "modulate:a", 0.0, 0.55)
	tw.finished.connect(crit_label.queue_free)


func _apply_damage_label_style(label: Label, is_crit: bool) -> void:
	if label == null:
		return
	if _damage_preview_style != null:
		var c := _damage_preview_style.get_theme_color("font_color")
		var oc := _damage_preview_style.get_theme_color("font_outline_color")
		var os := _damage_preview_style.get_theme_constant("outline_size")
		label.add_theme_color_override("font_color", c)
		label.add_theme_color_override("font_outline_color", oc)
		label.add_theme_constant_override("outline_size", os)
	var font_size: int = 38 if is_crit else 30
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 8 if is_crit else 6)


func _debuff_or_attribute_color(debuff_type: String, attacker_attribute: String) -> Color:
	var dt: String = debuff_type.to_lower()
	if dt == "burn":
		return Color(1.0, 0.45, 0.1, 1.0)
	if dt == "freeze" or dt == "frozen":
		return Color(0.35, 0.65, 1.0, 1.0)
	if dt == "wood" or dt == "poison":
		return Color(0.35, 0.85, 0.35, 1.0)
	var attr: String = attacker_attribute.to_lower()
	if attr == "fire":
		return Color(1.0, 0.55, 0.2, 1.0)
	if attr == "water":
		return Color(0.35, 0.55, 1.0, 1.0)
	if attr == "wood":
		return Color(0.4, 0.85, 0.45, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0)
