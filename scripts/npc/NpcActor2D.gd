extends Node2D
class_name NpcActor2D

@export var npc_data: NpcResource

@onready var animated_sprite: AnimatedSprite2D = %AnimatedSprite2D


func _ready() -> void:
	_apply_from_resource()


func set_npc_data(data: NpcResource) -> void:
	npc_data = data
	_apply_from_resource()


func play_expression(anim_name: String) -> void:
	if animated_sprite == null or animated_sprite.sprite_frames == null:
		return
	if animated_sprite.sprite_frames.has_animation(anim_name):
		animated_sprite.play(anim_name)


func _apply_from_resource() -> void:
	if animated_sprite == null or npc_data == null:
		return
	z_index = npc_data.z_index
	animated_sprite.offset = npc_data.sprite_offset
	if npc_data.sprite_frames_path.is_empty():
		return
	var frames = load(npc_data.sprite_frames_path)
	if frames is SpriteFrames:
		animated_sprite.sprite_frames = frames
	var target_anim := npc_data.default_animation
	if target_anim.is_empty():
		target_anim = "idle"
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(target_anim):
		animated_sprite.play(target_anim)
