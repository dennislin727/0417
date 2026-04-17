extends Node2D
class_name PetInteractionController

@export var pet_container_path: NodePath
@export var head_pat_frame: int = 1
@export var tap_radius: float = 36.0

var _pet_container: Node
var _pets: Array[AnimatedSprite2D] = []

func _ready() -> void:
	if not pet_container_path.is_empty():
		_pet_container = get_node_or_null(pet_container_path)
	else:
		_pet_container = self
	_bind_pet_inputs()

func _bind_pet_inputs() -> void:
	if _pet_container == null:
		return
	_pets.clear()
	for child in _pet_container.get_children():
		if child is AnimatedSprite2D:
			_pets.append(child as AnimatedSprite2D)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mouse_pos := get_viewport().get_mouse_position()
		for sprite in _pets:
			if sprite.global_position.distance_to(mouse_pos) <= tap_radius:
				_play_head_pat(sprite)
				return

func _play_head_pat(sprite: AnimatedSprite2D) -> void:
	var original_frame := sprite.frame
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("special"):
		sprite.play("special")
	else:
		sprite.frame = mini(head_pat_frame, max(sprite.sprite_frames.get_frame_count("idle") - 1, 0)) if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle") else original_frame
	var base_y: float = sprite.position.y
	var tween := create_tween()
	tween.tween_property(sprite, "scale", Vector2(1.12, 1.12), 0.08)
	tween.parallel().tween_property(sprite, "position:y", base_y - 6.0, 0.08)
	tween.chain()
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.1)
	tween.parallel().tween_property(sprite, "position:y", base_y, 0.1)
	await tween.finished
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")
		sprite.frame = original_frame
