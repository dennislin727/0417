extends Control
class_name EvolutionAnimController

@export var overlay_path: NodePath
@export var flicker_shadow_path: NodePath
@export var particles_path: NodePath
@export var reveal_sprite_path: NodePath
@export var choice_panel_path: NodePath
@export var standard_button_path: NodePath
@export var special_button_path: NodePath

var _overlay: ColorRect
var _flicker_shadow: ColorRect
var _particles: GPUParticles2D
var _reveal_sprite: AnimatedSprite2D
var _choice_panel: Control
var _standard_button: Button
var _special_button: Button
var _choice_result: String = "standard"

func _ready() -> void:
	_overlay = get_node_or_null(overlay_path)
	_flicker_shadow = get_node_or_null(flicker_shadow_path)
	_particles = get_node_or_null(particles_path)
	_reveal_sprite = get_node_or_null(reveal_sprite_path)
	_choice_panel = get_node_or_null(choice_panel_path)
	_standard_button = get_node_or_null(standard_button_path)
	_special_button = get_node_or_null(special_button_path)

	if _standard_button != null and not _standard_button.pressed.is_connected(_on_standard_pressed):
		_standard_button.pressed.connect(_on_standard_pressed)
	if _special_button != null and not _special_button.pressed.is_connected(_on_special_pressed):
		_special_button.pressed.connect(_on_special_pressed)

	if _choice_panel != null:
		_choice_panel.visible = false
	if _overlay != null:
		_overlay.visible = false

func play_ritual_choice(has_special_option: bool) -> String:
	_choice_result = "standard"
	visible = true
	_reset_visual_state()

	# 1) 黑色遮罩淡入 500ms
	await _fade_overlay(0.0, 0.85, 0.5)

	# 2) 特殊進化可用時，顯示標準/特殊選擇
	if has_special_option and _choice_panel != null:
		_choice_panel.visible = true
		await _wait_for_choice()
		_choice_panel.visible = false

	# 3) 黑影閃動切換（8fps，1.5秒）
	await _play_shadow_flicker(1.5, 8.0)

	# 4) 劇烈震動 + 光點四散
	await _play_shake_and_particles()

	return _choice_result

func play_reveal(to_pet: PetResource) -> void:
	_reveal(to_pet)
	await get_tree().create_timer(0.75).timeout
	await _fade_overlay(0.85, 0.0, 0.35)
	visible = false

func _fade_overlay(from_alpha: float, to_alpha: float, duration_sec: float) -> void:
	if _overlay == null:
		return
	_overlay.visible = true
	_overlay.modulate.a = from_alpha
	var tween: Tween = create_tween()
	tween.tween_property(_overlay, "modulate:a", to_alpha, duration_sec)
	await tween.finished
	if is_equal_approx(to_alpha, 0.0):
		_overlay.visible = false

func _wait_for_choice() -> void:
	while _choice_panel != null and _choice_panel.visible:
		if not await _await_next_frame():
			return

func _play_shadow_flicker(duration_sec: float, fps: float) -> void:
	if _flicker_shadow == null:
		if not await _await_seconds(duration_sec):
			return
		return
	_flicker_shadow.visible = true
	var interval: float = 1.0 / maxf(fps, 1.0)
	var elapsed: float = 0.0
	var show_shadow: bool = true
	while elapsed < duration_sec:
		_flicker_shadow.modulate.a = 0.8 if show_shadow else 0.2
		show_shadow = not show_shadow
		if not await _await_seconds(interval):
			return
		elapsed += interval
	_flicker_shadow.visible = false

func _play_shake_and_particles() -> void:
	if _particles != null:
		_particles.restart()
		_particles.emitting = true

	var origin: Vector2 = position
	var elapsed: float = 0.0
	var duration_sec: float = 0.45
	while elapsed < duration_sec:
		position = origin + Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		if not await _await_seconds(0.03):
			return
		elapsed += 0.03
	position = origin

func _reveal(to_pet: PetResource) -> void:
	if _reveal_sprite == null:
		return
	if to_pet == null:
		return

	_reveal_sprite.visible = true
	var frames: Resource = load(to_pet.sprite_frames_path)
	if frames is SpriteFrames:
		_reveal_sprite.sprite_frames = frames
		if frames.has_animation("idle"):
			_reveal_sprite.play("idle")

func _reset_visual_state() -> void:
	position = Vector2.ZERO
	if _overlay != null:
		_overlay.modulate.a = 0.0
		_overlay.visible = false
	if _flicker_shadow != null:
		_flicker_shadow.visible = false
	if _reveal_sprite != null:
		_reveal_sprite.visible = false
	if _choice_panel != null:
		_choice_panel.visible = false

func _on_standard_pressed() -> void:
	_choice_result = "standard"
	if _choice_panel != null:
		_choice_panel.visible = false

func _on_special_pressed() -> void:
	_choice_result = "special"
	if _choice_panel != null:
		_choice_panel.visible = false

func _await_next_frame() -> bool:
	if not is_inside_tree():
		return false
	var tree := get_tree()
	if tree == null:
		return false
	await tree.process_frame
	return is_inside_tree()

func _await_seconds(sec: float) -> bool:
	if not is_inside_tree():
		return false
	var tree := get_tree()
	if tree == null:
		return false
	await tree.create_timer(maxf(sec, 0.0)).timeout
	return is_inside_tree()
